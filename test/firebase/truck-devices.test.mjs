import {before,after,beforeEach,test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertSucceeds,assertFails} from '@firebase/rules-unit-testing';
import {collection,doc,getDoc,getDocs,runTransaction,serverTimestamp,setDoc,Timestamp,writeBatch} from 'firebase/firestore';
let env;
const device='A'.repeat(48), second='B'.repeat(48), truck='truck1', execution='EXEC-A1B2C3D4E5F60708';
const admin=(age=0)=>env.authenticatedContext('admin',{admin:true,auth_time:Math.floor(Date.now()/1000)-age}).firestore();
const driver=(uid='driver')=>env.authenticatedContext(uid,{email:uid+'@example.com'}).firestore();
const day=()=>new Date(Date.now()-3*3600000).toISOString().slice(0,10);
const data=(uid='driver',scale='s1',route='r1')=>({execucaoId:route+'_'+day(),sessaoId:route+'_'+(Date.now()-1000),escalaId:scale,rotaId:route,motoristaUid:uid,veiculoId:execution,diaOperacao:day(),iniciadoEm:Timestamp.fromMillis(Date.now()-1000),atualizadoEm:serverTimestamp(),status:'coletando',aparelhoId:device,caminhaoId:truck,caminhaoNome:'Caminhão 05',motoristaNome:uid,percursoNome:'Percurso'});
before(async()=>env=await initializeTestEnvironment({projectId:'demo-truck-devices',firestore:{host:'127.0.0.1',port:8085,rules:readFileSync(process.env.RULES_PATH,'utf8')}}));
after(async()=>env?.cleanup());
beforeEach(async()=>{await env.clearFirestore();await env.withSecurityRulesDisabled(async c=>{
 const db=c.firestore();
 for(const uid of ['driver','other']) {
  await setDoc(doc(db,'usuarios/'+uid),{tipo:'motorista',nome:uid,ativo:true,terminalId:'TN',fonteEscalas:'uid',escalaAtualId:uid==='driver'?'s1':'s2'});
  const s=uid==='driver'?'s1':'s2',r=uid==='driver'?'r1':'r2';
  await setDoc(doc(db,'escalas/'+s),{status:'Ativa',motoristaUid:uid,emailRegistro:uid+'@example.com',terminalId:'TN',veiculoId:'',identificadorExecucao:execution,rotasIds:[r],diasSemana:[1,2,3,4,5,6,7]});
  await setDoc(doc(db,'rotas/'+r),{emailMotorista:uid+'@example.com',motoristaUid:uid,veiculo:execution});
 }
 await setDoc(doc(db,'usuarios/citizen'),{tipo:'cidadao'});
 await setDoc(doc(db,'veiculos/'+truck),{nome:'Caminhão 05',ativo:true,terminalId:'TN',aparelhoId:device});
 await setDoc(doc(db,'aparelhos_caminhoes/'+device),{caminhaoId:truck,nome:'Caminhão 05',terminalId:'TN',ativo:true,vinculadoEm:Timestamp.now(),autorUid:'admin'});
});});
function start(db,d,{omitTruck=false}={}) {return runTransaction(db,async tx=>{
 for(const p of ['execucoes_diarias/'+d.execucaoId,'escalas/'+d.escalaId+'/controle/execucao','caminhoes_operacao/'+truck])await tx.get(doc(db,p));
 tx.set(doc(db,'execucoes_diarias/'+d.execucaoId),d);tx.set(doc(db,'escalas/'+d.escalaId+'/controle/execucao'),d);
 if(!omitTruck)tx.set(doc(db,'caminhoes_operacao/'+truck),d);
});}
test('vínculo é pontual, sem acesso de morador ou enumeração pelo motorista',async()=>{
 await assertSucceeds(getDoc(doc(driver(),'aparelhos_caminhoes/'+device)));
 await assertFails(getDocs(collection(driver(),'aparelhos_caminhoes')));
 for(const db of [driver('citizen'),env.unauthenticatedContext().firestore()])await assertFails(getDoc(doc(db,'aparelhos_caminhoes/'+device)));
 await assertFails(setDoc(doc(driver(),'aparelhos_caminhoes/'+device),{ativo:true}));
});
test('novo início exige aparelho, caminhão e reservas atômicas',async()=>{
 const d=data();await assertFails(start(driver(),d,{omitTruck:true}));
 const legacy={...d};for(const k of ['aparelhoId','caminhaoId','caminhaoNome','motoristaNome','percursoNome'])delete legacy[k];
 await assertFails(start(driver(),legacy,{omitTruck:true}));
 await assertSucceeds(start(driver(),d));
});
test('não aceita aparelho revogado, forjado, outro terminal ou caminhão inativo',async()=>{
 const d=data();await assertFails(start(driver(),{...d,aparelhoId:second}));
 for(const [path,patch] of [['aparelhos_caminhoes/'+device,{ativo:false}],['aparelhos_caminhoes/'+device,{ativo:true,terminalId:'OTHER'}],['aparelhos_caminhoes/'+device,{ativo:true,terminalId:'TN'}],['veiculos/'+truck,{ativo:false}]]){
  await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),path),patch,{merge:true}));
  if(path.startsWith('veiculos')||patch.ativo===false||patch.terminalId==='OTHER')await assertFails(start(driver(),d));
 }
});
test('concorrência de motoristas no mesmo caminhão tem apenas um vencedor',async()=>{
 const results=await Promise.allSettled([start(driver(),data()),start(driver('other'),data('other','s2','r2'))]);
 assert.equal(results.filter(r=>r.status==='fulfilled').length,1);
});
test('pausa retém caminhão e não permite trocar aparelho na execução',async()=>{
 const db=driver(),d=data();await assertSucceeds(start(db,d));
 await assertSucceeds(start(db,{...d,status:'pausado'}));
 await assertFails(start(driver('other'),data('other','s2','r2')));
 await assertFails(start(db,{...d,aparelhoId:second}));
 await assertSucceeds(start(db,d));
});
function revoke(db) {const b=writeBatch(db);b.update(doc(db,'aparelhos_caminhoes/'+device),{ativo:false,revogadoEm:serverTimestamp()});b.update(doc(db,'veiculos/'+truck),{aparelhoId:'',atualizadoEm:serverTimestamp()});return b.commit();}
test('revogação requer admin recente e não interrompe coleta ativa',async()=>{
 await assertFails(revoke(admin(301)));await assertFails(revoke(driver()));
 await assertSucceeds(start(driver(),data()));await assertFails(revoke(admin()));
});
test('admin revoga aparelho livre sem apagar histórico',async()=>{
 await assertSucceeds(revoke(admin()));assert.equal((await getDoc(doc(admin(),'aparelhos_caminhoes/'+device))).data().ativo,false);
 await assertFails(start(driver(),data()));
});
test('pedido de vínculo pertence ao motorista e vence em até 16 minutos',async()=>{
 const request={motoristaUid:'driver',terminalId:'TN',solicitadoEm:serverTimestamp(),expiraEm:Timestamp.fromMillis(Date.now()+900000)};
 await assertSucceeds(setDoc(doc(driver(),'solicitacoes_aparelhos/'+second),request));
 await assertFails(setDoc(doc(driver(),'solicitacoes_aparelhos/'+second),{...request,motoristaUid:'other'}));
 await assertFails(setDoc(doc(driver(),'solicitacoes_aparelhos/'+second),{...request,expiraEm:Timestamp.fromMillis(Date.now()+3600000)}));
 await assertFails(getDocs(collection(driver(),'solicitacoes_aparelhos')));
});
test('aprovação é administrativa, exige pedido válido e um aparelho por caminhão',async()=>{
 await assertSucceeds(setDoc(doc(driver(),'solicitacoes_aparelhos/'+second),{motoristaUid:'driver',terminalId:'TN',solicitadoEm:serverTimestamp(),expiraEm:Timestamp.fromMillis(Date.now()+900000)}));
 const bind=(db,id=truck)=>{const b=writeBatch(db);b.set(doc(db,'aparelhos_caminhoes/'+second),{caminhaoId:id,nome:'Caminhão 05',terminalId:'TN',ativo:true,vinculadoEm:serverTimestamp(),autorUid:'admin'});b.set(doc(db,'veiculos/'+id),{nome:'Caminhão 05',ativo:true,terminalId:'TN',aparelhoId:second});return b.commit();};
 await assertFails(bind(driver(),'newtruck'));await assertFails(bind(admin(301),'newtruck'));
 await assertFails(bind(admin()));await assertSucceeds(bind(admin(),'newtruck'));
});
test('encerramento exige recibo e libera o caminhão atomicamente',async()=>{
 const db=driver(),d=data();await assertSucceeds(start(db,d));
 const finish=(omitTruck=false)=>{
  const b=writeBatch(db),done={...d,status:'concluido',reciboId:'driver_h1',atualizadoEm:serverTimestamp()};
  b.set(doc(db,'historico_rotas/driver_h1'),{rotaId:d.rotaId,motoristaEmail:'driver@example.com',motoristaUid:'driver',veiculoId:execution,inicio:d.iniciadoEm.toDate().toISOString(),fim:new Date().toISOString(),totalPontos:0,pontos:[],criadoEm:serverTimestamp()});
  b.set(doc(db,'execucoes_diarias/'+d.execucaoId),done);b.set(doc(db,'escalas/s1/controle/execucao'),done);
  if(!omitTruck)b.set(doc(db,'caminhoes_operacao/'+truck),done);return b.commit();
 };
 await assertFails(finish(true));await assertSucceeds(finish());
 await assertSucceeds(start(driver('other'),data('other','s2','r2')));
});
test('novo aparelho não pode substituir vínculo em caminhão pausado',async()=>{
 const d=data();await assertSucceeds(start(driver(),d));await assertSucceeds(start(driver(),{...d,status:'pausado'}));
 await assertFails(revoke(admin()));
 await assertFails(start(driver(),{...d,caminhaoNome:'Outro nome'}));
 await assertFails(setDoc(doc(admin(),'veiculos/'+truck),{ativo:false},{merge:true}));
});
test('vínculo não pode ser aprovado sem pedido ou com pedido vencido',async()=>{
 const bind=()=>{const db=admin(),b=writeBatch(db);b.set(doc(db,'aparelhos_caminhoes/'+second),{caminhaoId:'truck2',nome:'Caminhão 05',terminalId:'TN',ativo:true,vinculadoEm:serverTimestamp(),autorUid:'admin'});b.set(doc(db,'veiculos/truck2'),{nome:'Caminhão 05',ativo:true,terminalId:'TN',aparelhoId:second});return b.commit();};
 await assertFails(bind());
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'solicitacoes_aparelhos/'+second),{motoristaUid:'driver',terminalId:'TN',expiraEm:Timestamp.fromMillis(Date.now()-1000)}));
 await assertFails(bind());
});
test('aprovação também bloqueia acompanhamento do protocolo antigo',async()=>{
 const db=admin();
 await assertSucceeds(setDoc(doc(driver(),'solicitacoes_aparelhos/'+second),{motoristaUid:'driver',terminalId:'TN',solicitadoEm:serverTimestamp(),expiraEm:Timestamp.fromMillis(Date.now()+900000)}));
 await env.withSecurityRulesDisabled(async c=>{
  await setDoc(doc(c.firestore(),'veiculos/truck2'),{nome:'Outro caminhão',ativo:true,terminalId:'TN'});
  await setDoc(doc(c.firestore(),'veiculos_ativos/Outro caminhão'),{status:'parado'});
 });
 const b=writeBatch(db);b.set(doc(db,'aparelhos_caminhoes/'+second),{caminhaoId:'truck2',nome:'Outro caminhão',terminalId:'TN',ativo:true,vinculadoEm:serverTimestamp(),autorUid:'admin'});b.update(doc(db,'veiculos/truck2'),{aparelhoId:second});
 await assertFails(b.commit());
});
