import {before,after,beforeEach,test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertSucceeds,assertFails} from '@firebase/rules-unit-testing';
import {collection,doc,getDoc,getDocs,query,runTransaction,serverTimestamp,setDoc,Timestamp,where,writeBatch} from 'firebase/firestore';

let env;
const email='rl-a1b2c3d4e5f6@motoristas.rotalimpa.internal';
const driver=()=>env.authenticatedContext('driver',{email}).firestore();
const other=()=>env.authenticatedContext('other',{email:'rl-b1b2c3d4e5f6@motoristas.rotalimpa.internal'}).firestore();
const admin=()=>env.authenticatedContext('admin',{admin:true,auth_time:Math.floor(Date.now()/1000)}).firestore();

const offer={
  modoAtribuicao:'reivindicacao',terminalId:'TN',linhaId:'TN:L1',
  turno:'Manhã',status:'Disponível',diasSemana:[1,2,3,4,5,6,7],
  horarioVariavel:true,percursosIds:['p1'],rotasIds:['s1_etapa_1'],
  etapas:[{rotaId:'s1_etapa_1',percursoId:'p1',ordem:1}],
  bairrosSequencia:['Bairro 1'],
};

before(async()=>{env=await initializeTestEnvironment({
  projectId:process.env.TEST_PROJECT_ID || 'demo-rotalimpa-driver-claims',
  firestore:{host:'127.0.0.1',port:8085,rules:readFileSync(process.env.RULES_PATH,'utf8')},
});});
after(async()=>env?.cleanup());
beforeEach(async()=>{
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async c=>{
    const db=c.firestore();
    for(const [path,data] of Object.entries({
      'usuarios/driver':{uid:'driver',tipo:'motorista',nome:'Motorista',email,ativo:true,arquivado:false,terminalId:'TN',fonteEscalas:'uid',escalaAtualId:''},
      'usuarios/other':{uid:'other',tipo:'motorista',nome:'Outro',email:'rl-b1b2c3d4e5f6@motoristas.rotalimpa.internal',ativo:true,arquivado:false,terminalId:'OUTRO',fonteEscalas:'uid',escalaAtualId:''},
      'terminais/TN':{ativo:true},
      'linhas/TN:L1':{ativo:true,terminalId:'TN',percursosIds:['p1']},
      'percursos/p1':{bairro:'Bairro 1',tempoEstimado:'2h',pontos:[{latitude:-1.4,longitude:-48.4},{latitude:-1.41,longitude:-48.41}],liberadoOperacao:true,arquivado:false},
      'escalas/s1':offer,
      'configuracao_administrativa/turnos_motoristas':{versao:1,turnos:{'Manhã':{inicio:'00:01',fim:'23:59',inicioMinutos:1,fimMinutos:1439,antecedenciaMinutos:1},'Tarde':{inicio:'12:00',fim:'17:00',inicioMinutos:720,fimMinutos:1020,antecedenciaMinutos:60},'Noite':{inicio:'17:00',fim:'22:00',inicioMinutos:1020,fimMinutos:1320,antecedenciaMinutos:60}},atualizadoEm:new Date()},
    })) await setDoc(doc(db,path),data);
  });
});

function claim(db, execution='EXEC-A1B2C3D4E5F60708') {
  return runTransaction(db,async tx=>{
    const profileRef=doc(db,'usuarios/driver');
    const scaleRef=doc(db,'escalas/s1');
    await tx.get(profileRef);await tx.get(scaleRef);
    const route={id:'s1_etapa_1',escalaId:'s1',ordemEtapa:1,dia:'Rota de hoje',bairro:'Bairro 1',tempoEstimado:'2h',motorista:'Motorista',emailMotorista:email,veiculo:execution,turno:'Manhã',status:'Pendente',motoristaUid:'driver',diasSemana:[1,2,3,4,5,6,7],horarioVariavel:true,pontos:[{latitude:-1.4,longitude:-48.4},{latitude:-1.41,longitude:-48.41}]};
    tx.set(doc(db,'rotas/s1_etapa_1'),route);
    tx.update(scaleRef,{status:'Ativa',motoristaUid:'driver',motorista:'Motorista',emailRegistro:email,veiculoId:'',identificadorExecucao:execution,reivindicadaEm:serverTimestamp(),reivindicadaAte:Timestamp.fromMillis(Date.now()+2*60*60*1000)});
    tx.update(profileRef,{escalaAtualId:'s1',atualizadoEm:serverTimestamp()});
    tx.set(doc(collection(db,'auditoria_administrativa')),{autorUid:'driver',cadastro:'escalas',recursoId:'s1',acao:'reivindicar',campos:['status','motoristaUid','identificadorExecucao'],criadoEm:serverTimestamp()});
  });
}

test('motorista vê somente ofertas do próprio terminal',async()=>{
  await assertSucceeds(getDocs(query(collection(driver(),'escalas'),where('terminalId','==','TN'),where('modoAtribuicao','==','reivindicacao'),where('status','==','Disponível'))));
  await assertFails(getDocs(query(collection(other(),'escalas'),where('terminalId','==','TN'),where('modoAtribuicao','==','reivindicacao'),where('status','==','Disponível'))));
});

test('reivindicação atômica atribui escala, rota e perfil',async()=>{
  await assertSucceeds(claim(driver()));
  await assertFails(claim(other()));
});

test('motorista não altera execução, terminal ou rota fora do contrato',async()=>{
  await assertFails(claim(driver(),'CAMINHAO-LIVRE'));
  const db=driver(),batch=writeBatch(db);
  batch.update(doc(db,'escalas/s1'),{terminalId:'OUTRO'});
  await assertFails(batch.commit());
});

test('reivindicação fora do dia programado é recusada pelo servidor',async()=>{
  const local=new Date(new Date().toLocaleString('en-US',{timeZone:'America/Belem'}));
  const current=local.getDay()===0?7:local.getDay();
  const otherDay=current===7?1:current+1;
  await env.withSecurityRulesDisabled(async c=>setDoc(doc(c.firestore(),'escalas/s1'),{...offer,diasSemana:[otherDay]}));
  await assertFails(claim(driver()));
});

test('configuração de turnos é legível, mas somente admin recente grava',async()=>{
  await assertSucceeds(getDoc(doc(driver(),'configuracao_administrativa/turnos_motoristas')));
  await assertFails(setDoc(doc(driver(),'configuracao_administrativa/turnos_motoristas'),{versao:1,turnos:{},atualizadoEm:serverTimestamp()}));
});

test('admin cria e disponibiliza oferta sem motorista ou veículo',async()=>{
  const db=admin();
  await assertSucceeds(setDoc(doc(db,'escalas/s2'),{...offer,status:'Rascunho'}));
  const batch=writeBatch(db);
  batch.update(doc(db,'escalas/s2'),{status:'Disponível',publicadoEm:serverTimestamp()});
  batch.set(doc(collection(db,'auditoria_administrativa')),{autorUid:'admin',cadastro:'escalas',recursoId:'s2',acao:'disponibilizar',campos:['status','turno','diasSemana','linhaId'],criadoEm:serverTimestamp()});
  await assertSucceeds(batch.commit());
});

async function cancelOffer(db,{release=true,extra={}}={}) {
  const batch=writeBatch(db);
  batch.update(doc(db,'escalas/s1'),{status:'Cancelada',atualizadoEm:serverTimestamp(),...extra});
  if(release) batch.update(doc(db,'usuarios/driver'),{escalaAtualId:''});
  return batch.commit();
}

test('admin recente retira oferta sem motorista ou veículo',async()=>{
  await assertSucceeds(cancelOffer(admin(),{release:false}));
});

test('cancelamento da escala assumida libera perfil atomicamente',async()=>{
  await assertSucceeds(claim(driver()));
  await assertFails(cancelOffer(admin(),{release:false}));
  await assertSucceeds(cancelOffer(admin()));
});

test('acompanhamento ativo ou pausado impede cancelamento pelo servidor',async()=>{
  await assertSucceeds(claim(driver()));
  for(const status of ['em_rota','pausado','desvio']) {
    await env.withSecurityRulesDisabled(async c=>setDoc(doc(c.firestore(),'veiculos_ativos/EXEC-A1B2C3D4E5F60708'),{status}));
    await assertFails(cancelOffer(admin()));
  }
  await env.withSecurityRulesDisabled(async c=>setDoc(doc(c.firestore(),'veiculos_ativos/EXEC-A1B2C3D4E5F60708'),{status:'concluido'}));
  await assertSucceeds(cancelOffer(admin()));
});

test('motorista e admin com autenticação antiga não cancelam oferta',async()=>{
  await assertFails(cancelOffer(driver(),{release:false}));
  const expired=env.authenticatedContext('admin',{admin:true,auth_time:Math.floor(Date.now()/1000)-600}).firestore();
  await assertFails(cancelOffer(expired,{release:false}));
});

test('cancelamento não permite alterar terminal, motorista ou percurso',async()=>{
  for(const extra of [{terminalId:'OUTRO'},{motoristaUid:'other'},{percursosIds:['other']},{modoAtribuicao:'administrativa'},{veiculoId:'truck'}]) {
    await assertFails(cancelOffer(admin(),{release:false,extra}));
  }
});

test('cancelamento preserva perfil com uma atribuição posterior',async()=>{
  await assertSucceeds(claim(driver()));
  await env.withSecurityRulesDisabled(async c=>setDoc(doc(c.firestore(),'usuarios/driver'),{escalaAtualId:'new'},{merge:true}));
  await assertSucceeds(cancelOffer(admin(),{release:false}));
});

test('arquivar exige cancelar e restaurar mantém cancelamento e vínculos históricos',async()=>{
  const db=admin();
  let batch=writeBatch(db);
  batch.update(doc(db,'escalas/s1'),{status:'Arquivada',arquivado:true,atualizadoEm:serverTimestamp()});
  await assertFails(batch.commit());
  await assertSucceeds(claim(driver()));
  await assertSucceeds(cancelOffer(db));
  batch=writeBatch(db);
  batch.update(doc(db,'escalas/s1'),{status:'Arquivada',arquivado:true,atualizadoEm:serverTimestamp()});
  await assertSucceeds(batch.commit());
  batch=writeBatch(db);
  batch.update(doc(db,'escalas/s1'),{status:'Rascunho',arquivado:false,atualizadoEm:serverTimestamp()});
  await assertFails(batch.commit());
  batch=writeBatch(db);
  batch.update(doc(db,'escalas/s1'),{status:'Cancelada',arquivado:false,atualizadoEm:serverTimestamp()});
  await assertSucceeds(batch.commit());
});

test('oferta com execução ativa não pode ser reivindicada novamente',async()=>{
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'escalas/s1/controle/execucao'),{status:'pausado'}));
 await assertFails(claim(driver()));
});
test('motorista não abandona execução anterior mesmo com oferta disponível',async()=>{
 await env.withSecurityRulesDisabled(async c=>{
  await setDoc(doc(c.firestore(),'usuarios/driver'),{escalaAtualId:'old'},{merge:true});
  await setDoc(doc(c.firestore(),'escalas/old/controle/execucao'),{status:'coletando'});
 });
 await assertFails(claim(driver()));
});
