import {before, after, test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment, assertSucceeds, assertFails} from '@firebase/rules-unit-testing';
import {doc, setDoc, getDoc, getDocs, updateDoc, deleteDoc, collection, query, where, serverTimestamp, Timestamp, writeBatch, runTransaction} from 'firebase/firestore';
let env;
const email='saobras@empresa.com';
const route={emailMotorista:email,veiculo:'Caminhão 05',bairro:'São Brás'};
const active={veiculoId:'Caminhão 05',motoristaEmail:email,rotaId:'saobras',latitude:-1.45,longitude:-48.49,speed:1,heading:0,status:'em_rota',ultimaAtualizacao:'2026-10-03T12:00:00Z'};
const ping={id:'ping1',motoristaUid:'driver',rotaId:'saobras',veiculoId:'Caminhão 05',latitude:-1.45,longitude:-48.49,speed:0,heading:0,timestamp:'2026-10-03T12:00:00Z'};
const history={id:'h1',rotaId:'saobras',bairro:'São Brás',motorista:'Motorista São Brás',veiculo:'Caminhão 05',turno:'Manhã',tempoEstimado:'3h',tempoReal:'1min',distanciaPercorrida:'1km',trechosValidados:'10/116',progresso:0.09,status:'Parcialmente concluída',dataFinalizacao:Timestamp.now()};
const globalHistory={rotaId:'saobras',motoristaEmail:email,veiculoId:'Caminhão 05',inicio:'2026-10-03T12:00:00Z',fim:'2026-10-03T12:01:00Z',totalPontos:1,pontos:[{latitude:-1.45,longitude:-48.49}],criadoEm:serverTimestamp()};
function db(uid='driver', claims={email}) {return env.authenticatedContext(uid,claims.admin === true ? {auth_time:Math.floor(Date.now()/1000),...claims} : claims).firestore();}
before(async()=>{
 env=await initializeTestEnvironment({projectId:process.env.TEST_PROJECT_ID || 'demo-rotalimpa-security',firestore:{host:'127.0.0.1',port:8085,rules:readFileSync(process.env.RULES_PATH || '../../firestore.rules','utf8')}});
 await env.clearFirestore();
 await env.withSecurityRulesDisabled(async c=>{
 const d=c.firestore();
 await Promise.all([
 setDoc(doc(d,'usuarios/driver'),{uid:'driver',tipo:'motorista',email}),
 setDoc(doc(d,'usuarios/other'),{uid:'other',tipo:'motorista',email:'other@empresa.com'}),
 setDoc(doc(d,'usuarios/citizen'),{uid:'citizen',tipo:'cidadao',email:'citizen@example.com'}),
 setDoc(doc(d,'rotas/saobras'),route),
 setDoc(doc(d,'rotas/other'),{emailMotorista:'other@empresa.com',veiculo:'Caminhão 01'}),
 setDoc(doc(d,'historico_rotas/legacy'),{motoristaEmail:'Motorista Centro',rotaId:'other'}),
 setDoc(doc(d,'veiculos_ativos/foreign'),{...active,veiculoId:'foreign',motoristaEmail:'other@empresa.com'})]);
 });
});
after(async()=>{await env?.cleanup();});
test('sem login não lê perfil ou rota',async()=>{let d=env.unauthenticatedContext().firestore();await assertFails(getDoc(doc(d,'rotas/saobras')));await assertFails(getDoc(doc(d,'usuarios/driver')));});
test('motorista lê próprio perfil e rota',async()=>{await assertSucceeds(getDoc(doc(db(),'usuarios/driver')));await assertSucceeds(getDoc(doc(db(),'rotas/saobras')));});
test('motorista não lê outra conta ou rota',async()=>{await assertFails(getDoc(doc(db(),'usuarios/other')));await assertFails(getDoc(doc(db(),'rotas/other')));});
test('consulta filtrada do aplicativo funciona',async()=>{await assertSucceeds(getDocs(query(collection(db(),'rotas'),where('emailMotorista','==',email))));});
test('consulta geral e filtro de outro motorista negados',async()=>{await assertFails(getDocs(collection(db(),'rotas')));await assertFails(getDocs(query(collection(db(),'rotas'),where('emailMotorista','==','other@empresa.com'))));});
test('cidadão não recebe acesso operacional',async()=>{let d=db('citizen',{email:'citizen@example.com'});await assertSucceeds(getDoc(doc(d,'usuarios/citizen')));await assertFails(getDoc(doc(d,'rotas/saobras')));await assertFails(setDoc(doc(d,'veiculos_ativos/Caminhão 05'),active));});
test('novo cidadão pode cadastrar perfil próprio',async()=>{await assertSucceeds(setDoc(doc(db('new',{email:'new@example.com'}),'usuarios/new'),{uid:'new',email:'new@example.com',tipo:'cidadao',status:'ativo',rotaAtualId:null,criadoEm:serverTimestamp()}));});
test('cadastro público não cria motorista, admin ou assignment',async()=>{for(const tipo of ['motorista','admin']){await assertFails(setDoc(doc(db('bad',{email:'bad@example.com'}),'usuarios/bad'),{uid:'bad',email:'bad@example.com',tipo,rotaAtualId:null,criadoEm:serverTimestamp()}));}await assertFails(setDoc(doc(db('bad',{email:'bad@example.com'}),'usuarios/bad'),{uid:'bad',email:'bad@example.com',tipo:'cidadao',rotaAtualId:'saobras',criadoEm:serverTimestamp()}));});
test('perfil não pode conceder privilégios, trocar identidade ou status',async()=>{for(const patch of [{tipo:'admin'},{uid:'other'},{email:'other@empresa.com'},{status:'homologado'},{rotaAtualId:'other'},{admin:true}]){await assertFails(updateDoc(doc(db(),'usuarios/driver'),patch));}});
test('dados pessoais podem ser editados',async()=>{await assertSucceeds(updateDoc(doc(db(),'usuarios/driver'),{nome:'São Brás'}));});
test('cliente não cria, altera ou exclui rota',async()=>{await assertFails(setDoc(doc(db(),'rotas/new'),route));await assertFails(updateDoc(doc(db(),'rotas/saobras'),{emailMotorista:'other@empresa.com'}));await assertFails(deleteDoc(doc(db(),'rotas/saobras')));});
test('telemetria própria permite criar e atualizar',async()=>{await assertSucceeds(setDoc(doc(db(),'veiculos_ativos/Caminhão 05'),active));await assertSucceeds(setDoc(doc(db(),'veiculos_ativos/Caminhão 05'),{...active,speed:2},{merge:true}));});
test('telemetria não falsifica rota, veículo, autor ou posição',async()=>{for(const patch of [{rotaId:'other'},{veiculoId:'Caminhão 01'},{motoristaEmail:'other@empresa.com'},{latitude:91},{longitude:-181},{speed:-1},{heading:361},{status:'inventado'},{extra:true}]){await assertFails(setDoc(doc(db(),'veiculos_ativos/Caminhão 05'),{...active,...patch}));}});
test('não remove telemetria alheia',async()=>{await assertFails(deleteDoc(doc(db(),'veiculos_ativos/foreign')));});
test('histórico pessoal salva e consulta no caminho próprio',async()=>{await assertSucceeds(setDoc(doc(db(),'usuarios/driver/historico_rotas/h1'),history));await assertSucceeds(getDocs(collection(db(),'usuarios/driver/historico_rotas')));});
test('histórico pessoal não grava nem consulta outra conta',async()=>{await assertFails(setDoc(doc(db(),'usuarios/other/historico_rotas/h1'),history));await assertFails(getDocs(collection(db(),'usuarios/other/historico_rotas')));});
test('histórico pessoal não aceita rota alheia ou progresso inválido',async()=>{await assertFails(setDoc(doc(db(),'usuarios/driver/historico_rotas/h2'),{...history,id:'h2',rotaId:'other'}));await assertFails(setDoc(doc(db(),'usuarios/driver/historico_rotas/h2'),{...history,id:'h2',progresso:2}));});
test('histórico global cria registro próprio e impede adulteração',async()=>{await assertSucceeds(setDoc(doc(db(),'historico_rotas/own'),globalHistory));await assertSucceeds(getDoc(doc(db(),'historico_rotas/own')));await assertFails(updateDoc(doc(db(),'historico_rotas/own'),{totalPontos:99}));await assertFails(deleteDoc(doc(db(),'historico_rotas/own')));await assertFails(getDoc(doc(db(),'historico_rotas/legacy')));});
test('histórico global não falsifica motorista ou total',async()=>{await assertFails(setDoc(doc(db(),'historico_rotas/fake'),{...globalHistory,motoristaEmail:'other@empresa.com'}));await assertFails(setDoc(doc(db(),'historico_rotas/fake'),{...globalHistory,totalPontos:99}));});
test('fila offline aceita lote próprio e reenvio idêntico',async()=>{let d=db();let batch=writeBatch(d);batch.set(doc(d,'telemetria_pings/ping1'),ping);batch.set(doc(d,'telemetria_pings/ping2'),{...ping,id:'ping2'});await assertSucceeds(batch.commit());await assertSucceeds(setDoc(doc(d,'telemetria_pings/ping1'),ping));await assertFails(updateDoc(doc(d,'telemetria_pings/ping1'),{latitude:0}));});
test('fila offline nega rota alheia, ID falso e exclusão',async()=>{await assertFails(setDoc(doc(db(),'telemetria_pings/bad'),{...ping,id:'bad',rotaId:'other'}));await assertFails(setDoc(doc(db(),'telemetria_pings/bad'),ping));await assertFails(deleteDoc(doc(db(),'telemetria_pings/ping1')));});
test('coleção desconhecida fica fechada',async()=>{await assertFails(setDoc(doc(db(),'segredos/x'),{hello:true}));await assertFails(getDoc(doc(db(),'segredos/x')));});
test('admin precisa de claim confiável; tipo no perfil não basta',async()=>{await assertFails(getDocs(collection(db(),'usuarios')));let d=db('admin',{email:'admin@example.com',admin:true});await assertSucceeds(getDocs(collection(d,'usuarios')));await assertSucceeds(setDoc(doc(d,'rotas/admin-created'),route));});
test('limpeza de histórico próprio e veículo mantém fluxo atual',async()=>{await assertSucceeds(deleteDoc(doc(db(),'usuarios/driver/historico_rotas/h1')));await assertSucceeds(deleteDoc(doc(db(),'veiculos_ativos/Caminhão 05')));});

test('conta sem perfil não assume papel de motorista',async()=>{await assertFails(getDoc(doc(db('missing'),'rotas/saobras')));await assertFails(setDoc(doc(db('missing'),'veiculos_ativos/Caminhão 05'),active));});
test('tipo admin no perfil não substitui claim administrativa',async()=>{await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'usuarios/fakeadmin'),{tipo:'admin',email:'fake@example.com'}));await assertFails(getDocs(collection(db('fakeadmin',{email:'fake@example.com'}),'usuarios')));await assertFails(setDoc(doc(db('fakeadmin',{email:'fake@example.com'}),'rotas/fake'),route));});
test('não toma veículo ocupado por outra conta',async()=>{await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'veiculos_ativos/Caminhão 05'),{...active,motoristaEmail:'other@empresa.com'}));await assertFails(setDoc(doc(db(),'veiculos_ativos/Caminhão 05'),active));await assertFails(deleteDoc(doc(db(),'veiculos_ativos/Caminhão 05')));});
test('retirada da atribuição revoga acesso e sincronização',async()=>{await env.withSecurityRulesDisabled(c=>updateDoc(doc(c.firestore(),'rotas/saobras'),{emailMotorista:'other@empresa.com'}));await assertFails(getDoc(doc(db(),'rotas/saobras')));await assertFails(setDoc(doc(db(),'telemetria_pings/revoked'),{...ping,id:'revoked'}));await assertFails(setDoc(doc(db(),'historico_rotas/revoked'),globalHistory));});

test('ping retém UID e não pode ser enviado como outra conta após reconexão',async()=>{
 await assertFails(setDoc(doc(db('other',{email:'other@empresa.com'}),'telemetria_pings/troca-conta'),{...ping,id:'troca-conta'}));
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'rotas/other'),{emailMotorista:email,veiculo:'Caminhão 01'}));
 await assertFails(setDoc(doc(db(),'telemetria_pings/uid-falso'),{...ping,id:'uid-falso',motoristaUid:'other',rotaId:'other',veiculoId:'Caminhão 01'}));
});
test('transação verifica ausência sem expor histórico pessoal de outra conta',async()=>{
 await assertSucceeds(getDoc(doc(db(),'historico_rotas/not-created')));
 await assertSucceeds(getDoc(doc(db(),'veiculos_ativos/not-created')));
 await assertFails(getDoc(doc(db('citizen',{email:'citizen@example.com'}),'historico_rotas/not-created')));
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'usuarios/other/historico_rotas/private-existing'),{secret:true}));
 await assertFails(getDoc(doc(db(),'usuarios/other/historico_rotas/private-existing')));
 await assertFails(getDoc(doc(db(),'usuarios/other/historico_rotas/not-created')));
});
test('encerramento atômico cria ambos os históricos e repetição usa mesmo recibo',async()=>{
 const d=db();const rid='finalization-route';const vehicle='Finalization vehicle';const id='atomic-finish';
 await env.withSecurityRulesDisabled(async c=>{await setDoc(doc(c.firestore(),'rotas/'+rid),{...route,veiculo:vehicle});await setDoc(doc(c.firestore(),'veiculos_ativos/'+vehicle),{...active,veiculoId:vehicle,rotaId:rid});});
 const personalRef=doc(d,'usuarios/driver/historico_rotas/'+id);const globalRef=doc(d,'historico_rotas/driver_'+id);const activeRef=doc(d,'veiculos_ativos/'+vehicle);
 let created=0;
 const finish=()=>runTransaction(d,async tx=>{
  const receipt=await tx.get(globalRef);await tx.get(personalRef);if(receipt.exists()) return;
  await tx.get(activeRef);
  tx.set(personalRef,{...history,id,rotaId:rid,veiculo:vehicle});tx.set(globalRef,{...globalHistory,rotaId:rid,veiculoId:vehicle});tx.delete(activeRef);created++;
 });
 await assertSucceeds(finish());await assertSucceeds(finish());
 if(created!==1 || !(await getDoc(personalRef)).exists() || !(await getDoc(globalRef)).exists() || (await getDoc(activeRef)).exists())throw Error('Resultado não atômico');
 await assertFails(updateDoc(globalRef,{totalPontos:2}));await assertFails(getDoc(doc(db('other',{email:'other@empresa.com'}),'historico_rotas/driver_'+id)));
});
test('negação de parte do encerramento não cria histórico parcial',async()=>{
 const d=db(),id='atomic-rejected';
 const batch=writeBatch(d);
 batch.set(doc(d,'usuarios/driver/historico_rotas/'+id),{...history,id,rotaId:'finalization-route',veiculo:'Finalization vehicle'});
 batch.set(doc(d,'historico_rotas/driver_'+id),{...globalHistory,rotaId:'finalization-route',veiculoId:'Finalization vehicle',motoristaEmail:'other@empresa.com'});
 await assertFails(batch.commit());
 if((await getDoc(doc(d,'usuarios/driver/historico_rotas/'+id))).exists())throw Error('Histórico parcial criado');
});
async function migratedFixture() {
 await env.withSecurityRulesDisabled(async c=>{
  const d=c.firestore();
  await Promise.all([
   setDoc(doc(d,'usuarios/uiddriver'),{tipo:'motorista',fonteEscalas:'uid',escalaAtualId:'scaleuid',email:'old@empresa.com'}),
   setDoc(doc(d,'escalas/scaleuid'),{motoristaUid:'uiddriver',veiculoId:'truckuid',rotasIds:['uidroute'],percursosIds:['courseuid']}),
   setDoc(doc(d,'escalas/scaleother'),{motoristaUid:'other'}),
   setDoc(doc(d,'veiculos/truckuid'),{nome:'UID Truck',ativo:true}),
   setDoc(doc(d,'percursos/courseuid'),{bairro:'São Brás'}),
   setDoc(doc(d,'percursos/foreigncourse'),{bairro:'Outro'}),
   setDoc(doc(d,'veiculos/foreigntruck'),{nome:'Outro'}),
   setDoc(doc(d,'rotas/uidroute'),{emailMotorista:'old@empresa.com',veiculo:'Antigo'})
  ]);
 });
 return db('uiddriver',{email:'new@empresa.com'});
}
test('escala, percurso e caminhão são lidos por UID após mudança do e-mail',async()=>{
 const d=await migratedFixture();
 for(const path of ['escalas/scaleuid','percursos/courseuid','veiculos/truckuid','rotas/uidroute'])await assertSucceeds(getDoc(doc(d,path)));
 await assertSucceeds(getDocs(query(collection(d,'escalas'),where('motoristaUid','==','uiddriver'))));
});
test('UID não acessa escala ou catálogos de outro atendimento',async()=>{
 const d=await migratedFixture();
 for(const path of ['escalas/scaleother','percursos/foreigncourse','veiculos/foreigntruck','rotas/other'])await assertFails(getDoc(doc(d,path)));
 for(const path of ['escalas','percursos','veiculos'])await assertFails(getDocs(collection(d,path)));
});
test('cliente não altera escala, catálogo nem ponte administrativa do perfil',async()=>{
 const d=await migratedFixture();
 for(const path of ['escalas/scaleuid','percursos/courseuid','veiculos/truckuid'])await assertFails(updateDoc(doc(d,path),{extra:true}));
 for(const patch of [{fonteEscalas:'email'},{escalaAtualId:'scaleother'}])await assertFails(updateDoc(doc(d,'usuarios/uiddriver'),patch));
});
test('cidadão e visitante não recebem acesso aos novos cadastros',async()=>{
 await migratedFixture();
 for(const d of [env.unauthenticatedContext().firestore(),db('citizen',{email:'citizen@example.com'})]){
  for(const path of ['escalas/scaleuid','percursos/courseuid','veiculos/truckuid'])await assertFails(getDoc(doc(d,path)));
 }
});
test('telemetria usa caminhão da escala e atribuição por UID',async()=>{
 const d=await migratedFixture();
 const p={...ping,id:'uid-ping',motoristaUid:'uiddriver',rotaId:'uidroute',veiculoId:'UID Truck'};
 await assertSucceeds(setDoc(doc(d,'telemetria_pings/uid-ping'),p));
 await assertFails(setDoc(doc(d,'telemetria_pings/uid-fake'),{...p,id:'uid-fake',veiculoId:'Antigo'}));
});
test('ponte para escala de outra conta falha sem fallback por email',async()=>{
 const d=await migratedFixture();
 await env.withSecurityRulesDisabled(c=>updateDoc(doc(c.firestore(),'usuarios/uiddriver'),{escalaAtualId:'scaleother'}));
 await assertFails(getDoc(doc(d,'percursos/courseuid')));
 await assertFails(setDoc(doc(d,'telemetria_pings/uid-revoked'),{...ping,id:'uid-revoked',motoristaUid:'uiddriver',rotaId:'uidroute',veiculoId:'UID Truck'}));
});
test('admin continua provisionando novos catálogos e escalas',async()=>{
 const d=db('admin',{admin:true,email:'admin@example.com'});
 await assertSucceeds(setDoc(doc(d,'escalas/adminscale'),{status:'Rascunho'}));
 await assertSucceeds(setDoc(doc(d,'percursos/admincourse'),{liberadoOperacao:false}));
 await assertSucceeds(setDoc(doc(d,'veiculos/admintruck'),{nome:'Caminhão teste',ativo:true}));
});

test('histórico e veículo ativo por UID sobrevivem à mudança de email',async()=>{
 const d=await migratedFixture();
 await env.withSecurityRulesDisabled(c=>updateDoc(doc(c.firestore(),'escalas/scaleuid'),{emailRegistro:'old@empresa.com'}));
 const a={...active,motoristaUid:'uiddriver',motoristaEmail:'old@empresa.com',rotaId:'uidroute',veiculoId:'UID Truck'};
 const h={...globalHistory,motoristaUid:'uiddriver',motoristaEmail:'old@empresa.com',rotaId:'uidroute',veiculoId:'UID Truck'};
 await assertSucceeds(setDoc(doc(d,'veiculos_ativos/UID Truck'),a));
 await assertSucceeds(setDoc(doc(d,'historico_rotas/uiddriver_changed'),h));
 await assertSucceeds(getDoc(doc(d,'historico_rotas/uiddriver_changed')));
 await assertFails(getDoc(doc(db('other',{email:'old@empresa.com'}),'historico_rotas/uiddriver_changed')));
 await assertFails(setDoc(doc(d,'historico_rotas/uiddriver_forged'),{...h,motoristaUid:'other'}));
 await assertSucceeds(deleteDoc(doc(d,'veiculos_ativos/UID Truck')));
});

const publicSchedule = {municipioId:1501402,bairro:'São Brás',diasSemana:[2,4,6],periodo:'Horário variável',publicado:true,atualizadoEm:serverTimestamp()};
test('admin publica cronograma e cidadão consulta somente publicações',async()=>{
 const a=db('calendar-admin',{admin:true}); const c=db('citizen',{email:'citizen@example.com'});
 await assertSucceeds(setDoc(doc(a,'cronogramas_publicos/public'),publicSchedule));
 await assertSucceeds(setDoc(doc(a,'cronogramas_publicos/draft'),{...publicSchedule,publicado:false}));
 await assertSucceeds(getDoc(doc(c,'cronogramas_publicos/public')));
 await assertSucceeds(getDocs(query(collection(c,'cronogramas_publicos'),where('publicado','==',true))));
 await assertFails(getDoc(doc(c,'cronogramas_publicos/draft')));
 await assertFails(getDocs(collection(c,'cronogramas_publicos')));
 await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(),'cronogramas_publicos/public')));
 await assertFails(setDoc(doc(c,'cronogramas_publicos/fake'),publicSchedule));
 await assertFails(setDoc(doc(db(),'cronogramas_publicos/fake'),publicSchedule));
 await assertSucceeds(updateDoc(doc(a,'cronogramas_publicos/public'),{publicado:false,atualizadoEm:serverTimestamp()}));
 await assertFails(getDoc(doc(c,'cronogramas_publicos/public')));
});
test('cronograma nega dados privados, dias inválidos e data falsificada até para admin',async()=>{
 const a=db('calendar-admin',{admin:true});
 for(const patch of [{motoristaUid:'driver'},{email:'private@example.com'},{latitude:-1.45},{diasSemana:[]},{diasSemana:[2,2]},{diasSemana:[0]},{municipioId:1},{periodo:'19:30'},{atualizadoEm:Timestamp.fromMillis(1)}]){
  await assertFails(setDoc(doc(a,'cronogramas_publicos/invalid'),{...publicSchedule,...patch}));
 }
});

test('preferência de coleta é privada por conta e possui formato limitado',async()=>{
 const c=db('citizen',{email:'citizen@example.com'});
 const path='usuarios/citizen/preferencias/coleta';
 const preference={bairroColeta:'São Brás',municipioId:1501402,atualizadoEm:serverTimestamp()};
 await assertSucceeds(setDoc(doc(c,path),preference));
 await assertSucceeds(getDoc(doc(c,path)));
 await assertFails(getDoc(doc(db('other'),path)));
 await assertFails(getDoc(doc(db('pref-admin',{admin:true}),path)));
 await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(),path)));
 await assertFails(setDoc(doc(db('other'),path),preference));
 for(const patch of [{bairroColeta:''},{bairroColeta:1},{municipioId:1},{latitude:-1.4},{admin:true},{atualizadoEm:Timestamp.fromMillis(1)}]) await assertFails(setDoc(doc(c,path),{...preference,...patch}));
 await assertFails(setDoc(doc(c,'usuarios/citizen/preferencias/outro'),preference));
 await assertSucceeds(setDoc(doc(c,path),{...preference,bairroColeta:'Outro bairro'}));
});
async function feedFixture(id='feed-approved', enabled=true, uidMode=false) {
 const scaleId='scale-'+id;
 const pickup={latitude:-1.45,longitude:-48.498};
 await env.withSecurityRulesDisabled(async c=>{
  const d=c.firestore();
  await Promise.all([
   setDoc(doc(d,'usuarios/feed-driver'),{tipo:'motorista',email:uidMode?'old@empresa.com':'feed@example.com',...(uidMode?{fonteEscalas:'uid',escalaAtualId:scaleId}:{})}),
   setDoc(doc(d,'rotas/'+id),{emailMotorista:uidMode?'old@empresa.com':'feed@example.com',veiculo:'Feed Truck'}),
   setDoc(doc(d,'veiculos/feed-truck'),{nome:'Feed Truck',ativo:true}),
   setDoc(doc(d,'escalas/'+scaleId),{status:'Ativa',motoristaUid:'feed-driver',veiculoId:'feed-truck',rotasIds:[id],diasSemana:[1,2,3,4,5,6,7]}),
   setDoc(doc(d,'usuarios/citizen'),{endereco:{pontoColeta:pickup}},{merge:true}),
   setDoc(doc(d,'vinculos_acompanhamento/'+id),{
    rotaId:id,publicId:id,escalaId:scaleId,veiculoId:'feed-truck',habilitado:enabled,revisao:'v1',
    catalogoAprovado:true,somenteTeste:false,diasSemana:[1,2,3,4,5,6,7],
    validoDe:Timestamp.fromMillis(Date.now()-86400000),validoAte:Timestamp.fromMillis(Date.now()+86400000),
    passagensPermitidas:{p1:'street1'},moradores:{citizen:true},
   }),
   setDoc(doc(d,'vinculos_moradores/citizen'),{aprovado:true,moradorUid:'citizen',configuracao:{publicId:id,revisao:'v1'},pontoColeta:pickup}),
  ]);
 });
 return db('feed-driver',{email:uidMode?'new@empresa.com':'feed@example.com'});
}
function feedData(id='feed-approved',patch={}) {return {municipioId:1501402,sessaoId:id+'_1791540000000',passagemId:'p1',ruaId:'street1',revisao:'v1',latitude:-1.45,longitude:-48.498,precisao:3,observadoEm:Timestamp.fromMillis(Date.now()-1000),atualizadoEm:serverTimestamp(),status:'coletando',publicado:true,...patch};}

test('canal público: pequena diferença entre relógio do aparelho e servidor é aceita',async()=>{
 const id='clock-skew-small',d=await feedFixture(id);
 await assertSucceeds(setDoc(doc(d,'acompanhamento_publico/'+id),feedData(id)));
 await assertSucceeds(setDoc(doc(d,'acompanhamento_publico/'+id),feedData(id,{observadoEm:Timestamp.fromMillis(Date.now()+1000)})));
});
test('canal público: margem de relógio não aceita GPS muito futuro ou antigo',async()=>{
 const id='clock-skew-large',d=await feedFixture(id);
 await assertFails(setDoc(doc(d,'acompanhamento_publico/'+id),feedData(id,{observadoEm:Timestamp.fromMillis(Date.now()+10000)})));
 await assertFails(setDoc(doc(d,'acompanhamento_publico/'+id),feedData(id,{observadoEm:Timestamp.fromMillis(Date.now()-31000)})));
});

test('canal público: somente motorista atribuído publica vínculo aprovado',async()=>{
 const d=await feedFixture();
 await assertSucceeds(setDoc(doc(d,'acompanhamento_publico/feed-approved'),feedData()));
 for(const outsider of [db('citizen',{email:'citizen@example.com'}),db('other'),env.unauthenticatedContext().firestore()]) await assertFails(setDoc(doc(outsider,'acompanhamento_publico/feed-approved'),feedData()));
 await assertFails(setDoc(doc(d,'acompanhamento_publico/no-link'),feedData('no-link')));
});

test('canal público: cidadão lê documento aprovado, sem listar frota ou vínculo privado',async()=>{
 const id='feed-readable',d=await feedFixture(id);
 await assertSucceeds(setDoc(doc(d,'acompanhamento_publico/'+id),feedData(id)));
 const c=db('citizen',{email:'citizen@example.com'});
 await assertSucceeds(getDoc(doc(c,'acompanhamento_publico/'+id)));
 await assertFails(getDocs(collection(c,'acompanhamento_publico')));
 await assertFails(getDoc(doc(c,'vinculos_acompanhamento/'+id)));
 await assertFails(getDoc(doc(c,'veiculos_ativos/foreign')));
 await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(),'acompanhamento_publico/'+id)));
 await assertFails(getDoc(doc(db('other-resident'),'acompanhamento_publico/'+id)));
});

test('canal público: identidade, precisão, horário e campos privados são limitados',async()=>{
 const id='feed-invalid',d=await feedFixture(id);
 await assertSucceeds(setDoc(doc(d,'acompanhamento_publico/'+id),feedData(id)));
 const invalid=[{email:'secret@example.com'},{motoristaUid:'feed-driver'},{cpf:'123'},{rotaId:id},{veiculoId:'Feed Truck'},{municipioId:1},{precisao:0},{precisao:16},{latitude:91},{longitude:181},{sessaoId:'other'},{passagemId:'p2'},{ruaId:'street2'},{revisao:'v2'},{status:'fake'},{publicado:false},{observadoEm:Timestamp.fromMillis(Date.now()-60000)},{observadoEm:Timestamp.fromMillis(Date.now()+60000)},{atualizadoEm:Timestamp.fromMillis(1)}];
 for(const patch of invalid) await assertFails(setDoc(doc(d,'acompanhamento_publico/'+id),feedData(id,patch)));
 const incomplete=feedData(id);delete incomplete.precisao;
 await assertFails(setDoc(doc(d,'acompanhamento_publico/'+id),incomplete));
});

test('canal público: motorista não habilita nem altera autorização administrativa',async()=>{
 const id='feed-disabled',d=await feedFixture(id,false);
 await assertFails(setDoc(doc(d,'acompanhamento_publico/'+id),feedData(id)));
 await assertFails(updateDoc(doc(d,'vinculos_acompanhamento/'+id),{habilitado:true}));
 await assertFails(setDoc(doc(d,'vinculos_acompanhamento/self-grant'),{habilitado:true}));
 await assertFails(deleteDoc(doc(d,'vinculos_acompanhamento/'+id)));
 await assertSucceeds(getDoc(doc(d,'vinculos_acompanhamento/'+id)));
 await assertFails(getDocs(collection(d,'vinculos_acompanhamento')));
});

test('canal público: revogação impede atualização e leitura pelo cidadão',async()=>{
 const id='feed-revoked',d=await feedFixture(id);
 await assertSucceeds(setDoc(doc(d,'acompanhamento_publico/'+id),feedData(id)));
 await assertSucceeds(updateDoc(doc(db('feed-admin',{admin:true}),'vinculos_acompanhamento/'+id),{habilitado:false}));
 await assertFails(setDoc(doc(d,'acompanhamento_publico/'+id),feedData(id)));
 await assertFails(getDoc(doc(db('citizen',{email:'citizen@example.com'}),'acompanhamento_publico/'+id)));
});

test('canal público: retirada da rota impede envio, pausa e conclusão mantêm contrato',async()=>{
 const id='feed-status',d=await feedFixture(id);
 for(const status of ['pausado','concluido']) await assertSucceeds(setDoc(doc(d,'acompanhamento_publico/'+id),feedData(id,{status})));
 await env.withSecurityRulesDisabled(c=>updateDoc(doc(c.firestore(),'rotas/'+id),{emailMotorista:'other@empresa.com'}));
 await assertFails(setDoc(doc(d,'acompanhamento_publico/'+id),feedData(id)));
});

test('canal público: administrador revoga e exclui, sem publicar posição pelo motorista',async()=>{
 const id='feed-admin',d=await feedFixture(id);
 await assertSucceeds(setDoc(doc(d,'acompanhamento_publico/'+id),feedData(id)));
 const a=db('feed-admin',{admin:true});
 await assertFails(setDoc(doc(a,'acompanhamento_publico/'+id),feedData(id,{email:'private@example.com'})));
 await assertFails(setDoc(doc(a,'acompanhamento_publico/'+id),feedData(id,{publicado:false,status:'concluido'})));
 await assertSucceeds(updateDoc(doc(a,'vinculos_acompanhamento/'+id),{habilitado:false}));
 await assertFails(getDoc(doc(db('citizen',{email:'citizen@example.com'}),'acompanhamento_publico/'+id)));
 await assertFails(deleteDoc(doc(d,'acompanhamento_publico/'+id)));
 await assertSucceeds(deleteDoc(doc(a,'acompanhamento_publico/'+id)));
});

test('canal público: atribuição por UID permanece válida após troca de e-mail',async()=>{
 const id='feed-uid',d=await feedFixture(id,true,true);
 await assertSucceeds(setDoc(doc(d,'acompanhamento_publico/'+id),feedData(id)));
 await assertFails(setDoc(doc(db(),'acompanhamento_publico/'+id),feedData(id)));
});

function controlledTest(uid='testCitizen') {return {
 percursoId:'manualTest',participanteUid:uid,
 curso:{bairro:'Teste',tempoEstimado:'Percurso de teste',pontos:[{latitude:-1.45,longitude:-48.49},{latitude:-1.451,longitude:-48.49}],ruasVizinhas:[],catalogoConferido:true,somenteTeste:true,liberadoOperacao:false},
 sessaoId:'test-session',status:'pausado',latitude:-1.45,longitude:-48.49,distancia:0,atualizadoEm:serverTimestamp()
};}
test('teste de mapa permite somente participante e administração; não expõe catálogo privado',async()=>{
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'usuarios/testCitizen'),{tipo:'cidadao',email:'test@example.com'}));
 const adminDb=db('admin',{admin:true});
 await assertSucceeds(setDoc(doc(adminDb,'testes_proximidade/map1'),controlledTest()));
 await assertSucceeds(getDoc(doc(db('testCitizen'), 'testes_proximidade/map1')));
 await assertFails(getDoc(doc(db('other'), 'testes_proximidade/map1')));
 await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(),'testes_proximidade/map1')));
 await assertFails(getDocs(collection(db('testCitizen'),'testes_proximidade')));
 await assertFails(getDoc(doc(db('testCitizen'),'percursos/manualTest')));
});
test('morador não publica nem manipula o caminhão simulado; campos extras e horários falsos falham',async()=>{
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'usuarios/testCitizen'),{tipo:'cidadao'}));
 await assertFails(setDoc(doc(db('testCitizen'),'testes_proximidade/forged'),controlledTest()));
 const adminDb=db('admin',{admin:true});
 await assertFails(setDoc(doc(adminDb,'testes_proximidade/extra'),{...controlledTest(),cpf:'secret'}));
 await assertFails(setDoc(doc(adminDb,'testes_proximidade/old'),{...controlledTest(),atualizadoEm:Timestamp.fromMillis(0)}));
 await assertFails(setDoc(doc(adminDb,'testes_proximidade/bad'),{...controlledTest(),latitude:91}));
});
test('teste mantém destinatário e geometria; pausa e avanço usam confirmação do servidor',async()=>{
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'usuarios/testCitizen'),{tipo:'cidadao'}));
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'usuarios/secondCitizen'),{tipo:'cidadao'}));
 const adminDb=db('admin',{admin:true}), ref=doc(adminDb,'testes_proximidade/stable');
 await assertSucceeds(setDoc(ref,controlledTest()));
 await assertSucceeds(updateDoc(ref,{status:'coletando',distancia:30,atualizadoEm:serverTimestamp()}));
 await assertFails(updateDoc(ref,{participanteUid:'secondCitizen',atualizadoEm:serverTimestamp()}));
 await assertFails(updateDoc(ref,{'curso.bairro':'Alterado',atualizadoEm:serverTimestamp()}));
 await assertFails(updateDoc(doc(db('testCitizen'),'testes_proximidade/stable'),{status:'coletando',atualizadoEm:serverTimestamp()}));
 await assertSucceeds(updateDoc(ref,{status:'pausado',atualizadoEm:serverTimestamp()}));
});

test('evento público: motorista atribuído lê ausência e usa transação para iniciar',async()=>{
 const id='event-start',d=await feedFixture(id),ref=doc(d,'execucoes_coleta/'+id);
 await assertSucceeds(runTransaction(d,async tx=>{
  const s=await tx.get(ref);if(s.exists())throw Error('Unexpected existing execution');
  tx.set(ref,{municipioId:1501402,sessaoId:id+'_1791540000000',revisao:'v1',iniciadoEm:serverTimestamp(),atualizadoEm:serverTimestamp(),status:'coletando'});
 }));
 await assertSucceeds(getDoc(ref));
 await assertSucceeds(getDoc(doc(db('citizen'),'execucoes_coleta/'+id)));
 await assertFails(getDoc(doc(db('other'),'execucoes_coleta/'+id)));
 await assertFails(getDocs(collection(d,'execucoes_coleta')));
});

test('evento público: retomada conserva início e pacote antigo não troca a sessão',async()=>{
 const id='event-resume',d=await feedFixture(id),ref=doc(d,'execucoes_coleta/'+id);
 await assertSucceeds(setDoc(ref,{municipioId:1501402,sessaoId:id+'_1791540000000',revisao:'v1',iniciadoEm:serverTimestamp(),atualizadoEm:serverTimestamp(),status:'coletando'}));
 const before=(await getDoc(ref)).data().iniciadoEm;
 await assertSucceeds(updateDoc(ref,{status:'pausado',atualizadoEm:serverTimestamp()}));
 await assertSucceeds(runTransaction(d,async tx=>{await tx.get(ref);tx.update(ref,{status:'coletando',atualizadoEm:serverTimestamp()});}));
 if(!(await getDoc(ref)).data().iniciadoEm.isEqual(before))throw Error('Start time changed');
 await assertFails(updateDoc(ref,{sessaoId:id+'_1791540000010',status:'pausado',atualizadoEm:serverTimestamp()}));
 await assertFails(updateDoc(ref,{sessaoId:id+'_1791540000010',status:'coletando',atualizadoEm:serverTimestamp()}));
});

test('evento público: conclusão é terminal e nova sessão exige início novo do servidor',async()=>{
 const id='event-complete',d=await feedFixture(id),ref=doc(d,'execucoes_coleta/'+id);
 const payload={municipioId:1501402,sessaoId:id+'_1791540000000',revisao:'v1',iniciadoEm:serverTimestamp(),atualizadoEm:serverTimestamp(),status:'coletando'};
 await assertSucceeds(setDoc(ref,payload));
 await assertSucceeds(updateDoc(ref,{status:'concluido',atualizadoEm:serverTimestamp()}));
 await assertFails(updateDoc(ref,{status:'pausado',atualizadoEm:serverTimestamp()}));
 await assertFails(updateDoc(ref,{status:'coletando',atualizadoEm:serverTimestamp()}));
 await assertSucceeds(setDoc(ref,{...payload,sessaoId:id+'_1791540000010'}));
});

test('evento público: autorização retirada revoga leitura transacional e escrita',async()=>{
 const id='event-revoked',d=await feedFixture(id),ref=doc(d,'execucoes_coleta/'+id);
 await assertSucceeds(setDoc(ref,{municipioId:1501402,sessaoId:id+'_1791540000000',revisao:'v1',iniciadoEm:serverTimestamp(),atualizadoEm:serverTimestamp(),status:'coletando'}));
 await assertSucceeds(updateDoc(doc(db('feed-admin',{admin:true}),'vinculos_acompanhamento/'+id),{habilitado:false}));
 await assertFails(getDoc(ref));
 await assertFails(getDoc(doc(db('citizen'),'execucoes_coleta/'+id)));
 await assertFails(updateDoc(ref,{status:'concluido',atualizadoEm:serverTimestamp()}));
});
