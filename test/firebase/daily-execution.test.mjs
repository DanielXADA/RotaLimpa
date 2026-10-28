import {before,after,beforeEach,test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertSucceeds,assertFails} from '@firebase/rules-unit-testing';
import {collection,doc,getDoc,getDocs,runTransaction,serverTimestamp,setDoc,Timestamp,writeBatch} from 'firebase/firestore';
let env;
const execution='EXEC-A1B2C3D4E5F60708', email='driver@example.com';
const driver=()=>env.authenticatedContext('driver',{email}).firestore();
const admin=()=>env.authenticatedContext('admin',{admin:true,auth_time:Math.floor(Date.now()/1000)}).firestore();
const day=()=>new Date(Date.now()-3*3600000).toISOString().slice(0,10);
const data=(route='r1',time=Date.now()-1000)=>({execucaoId:route+'_'+day(),sessaoId:route+'_'+time,escalaId:'s1',rotaId:route,motoristaUid:'driver',veiculoId:execution,diaOperacao:day(),iniciadoEm:Timestamp.fromMillis(time),atualizadoEm:serverTimestamp(),status:'coletando'});
const lock='escalas/s1/controle/execucao';
before(async()=>{env=await initializeTestEnvironment({projectId:'demo-rotalimpa-daily',firestore:{host:'127.0.0.1',port:8085,rules:readFileSync(process.env.RULES_PATH,'utf8')}});});
after(async()=>env?.cleanup());
beforeEach(async()=>{
 await env.clearFirestore();
 await env.withSecurityRulesDisabled(async c=>{
  const db=c.firestore();
  for(const [path,value] of Object.entries({
   // Compatibility contract for explicitly authorized legacy installations.
   'configuracao_administrativa/migracao_aparelhos':{permitirLegado:true},
   'usuarios/driver':{uid:'driver',tipo:'motorista',email,ativo:true,fonteEscalas:'uid',escalaAtualId:'s1'},
   'usuarios/other':{tipo:'motorista',email:'other@example.com',ativo:true,fonteEscalas:'uid',escalaAtualId:'s2'},
   'usuarios/citizen':{tipo:'cidadao'},
   'escalas/s1':{status:'Ativa',modoAtribuicao:'reivindicacao',motoristaUid:'driver',emailRegistro:email,veiculoId:'',identificadorExecucao:execution,rotasIds:['r1','r2'],diasSemana:[1,2,3,4,5,6,7]},
   'rotas/r1':{motoristaUid:'driver',emailMotorista:email,veiculo:execution},
   'rotas/r2':{motoristaUid:'driver',emailMotorista:email,veiculo:execution},
  })) await setDoc(doc(db,path),value);
 });
});
function reserve(db,d,{dailyOnly=false}={}) {return runTransaction(db,async tx=>{
 await tx.get(doc(db,'escalas/s1'));await tx.get(doc(db,lock));await tx.get(doc(db,'execucoes_diarias/'+d.execucaoId));
 tx.set(doc(db,'execucoes_diarias/'+d.execucaoId),d);if(!dailyOnly)tx.set(doc(db,lock),d);
});}
function transition(db,d,status,{finish=false,omitLock=false}={}) {
 const value={...d,status,atualizadoEm:serverTimestamp(),...(finish?{reciboId:'driver_h1'}:{})};
 const batch=writeBatch(db);
 if(finish)batch.set(doc(db,'historico_rotas/driver_h1'),{rotaId:d.rotaId,motoristaEmail:email,motoristaUid:'driver',veiculoId:execution,inicio:d.iniciadoEm.toDate().toISOString(),fim:new Date().toISOString(),totalPontos:0,pontos:[],criadoEm:serverTimestamp()});
 batch.set(doc(db,'execucoes_diarias/'+d.execucaoId),value);if(!omitLock)batch.set(doc(db,lock),value);
 return batch.commit();
}
function cancel(db) {const b=writeBatch(db);b.update(doc(db,'escalas/s1'),{status:'Cancelada',atualizadoEm:serverTimestamp()});b.update(doc(db,'usuarios/driver'),{escalaAtualId:''});return b.commit();}

test('início exige execução e reserva atômicas antes do GPS',async()=>{
 const d=data();await assertFails(reserve(driver(),d,{dailyOnly:true}));await assertSucceeds(reserve(driver(),d));
 await assertFails(cancel(admin()));
});
test('pausa conserva reserva e retomada mantém identidade',async()=>{
 const d=data(), db=driver();await assertSucceeds(reserve(db,d));await assertSucceeds(transition(db,d,'pausado'));
 await assertFails(cancel(admin()));await assertFails(reserve(db,data('r2')));await assertSucceeds(transition(db,d,'coletando'));
});
test('duas sessões concorrentes para a mesma etapa não vencem juntas',async()=>{
 const first=data('r1'),second=data('r1',Date.now()-2000);
 const result=await Promise.allSettled([reserve(driver(),first),reserve(driver(),second)]);
 assert.equal(result.filter(v=>v.status==='fulfilled').length,1);
});
test('início e cancelamento concorrentes preservam um resultado consistente',async()=>{
 const d=data();const result=await Promise.allSettled([reserve(driver(),d),cancel(admin())]);
 assert.equal(result.filter(v=>v.status==='fulfilled').length,1);
 const s=(await getDoc(doc(admin(),'escalas/s1'))).data();
 const l=await getDoc(doc(admin(),lock));assert.equal(s.status==='Ativa',l.exists());
});
test('somente a conta atribuída lê ou inicia a execução',async()=>{
 const d=data();await assertSucceeds(reserve(driver(),d));
 for(const uid of ['other','citizen']){
  const db=env.authenticatedContext(uid,{email:'other@example.com'}).firestore();
  await assertFails(getDoc(doc(db,'execucoes_diarias/'+d.execucaoId)));
  await assertFails(transition(db,d,'pausado'));
 }
 await assertFails(getDocs(collection(driver(),'execucoes_diarias')));
});
test('cliente não altera dia, motorista, geometria nem sessão na retomada',async()=>{
 const d=data(),db=driver();await assertSucceeds(reserve(db,d));
 for(const patch of [{motoristaUid:'other'},{veiculoId:'other'},{diaOperacao:'2000-01-01'},{sessaoId:'r1_1234567890123'},{latitude:-1.4}]){
  await assertFails(transition(db,{...d,...patch},'pausado'));
 }
});
test('encerramento exige recibo novo e libera a próxima etapa',async()=>{
 const d=data(),db=driver();await assertSucceeds(reserve(db,d));
 await assertFails(transition(db,d,'concluido'));await assertFails(transition(db,d,'concluido',{finish:true,omitLock:true}));
 await assertSucceeds(transition(db,d,'concluido',{finish:true}));
 await assertFails(transition(db,d,'coletando'));
 await assertSucceeds(reserve(db,data('r2')));
});
test('escala cancelada e perfil revogado bloqueiam início e retomada',async()=>{
 const d=data(),db=driver();await assertSucceeds(reserve(db,d));
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'usuarios/driver'),{escalaAtualId:''},{merge:true}));
 await assertFails(transition(db,d,'coletando'));
});
test('conclusão confirmada permite cancelamento sem eliminar o registro diário',async()=>{
 const d=data(),db=driver();await assertSucceeds(reserve(db,d));await assertSucceeds(transition(db,d,'concluido',{finish:true}));
 await assertSucceeds(cancel(admin()));await assertSucceeds(getDoc(doc(db,'execucoes_diarias/'+d.execucaoId)));
});
