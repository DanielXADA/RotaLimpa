import {before,after,test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertSucceeds,assertFails} from '@firebase/rules-unit-testing';
import {doc,setDoc,getDoc,writeBatch,serverTimestamp,updateDoc} from 'firebase/firestore';
let env;
const admin=(age=0)=>env.authenticatedContext('admin',{admin:true,auth_time:Math.floor(Date.now()/1000)-age}).firestore();
const scale=id=>({motoristaUid:'driver',veiculoId:'truck',linhaId:'TN:L1',terminalId:'TN',diasSemana:[2,4,6],turno:'Manhã',status:'Ativa',percursosIds:['p1'],rotasIds:[id+'_1'],etapas:[{rotaId:id+'_1',percursoId:'p1',ordem:1}]});
const reservation=(type,id,owner)=>({tipoRecurso:type,recursoId:id,escalaAlteradaId:owner,ocupacoes:{'2_manha':owner,'4_manha':owner,'6_manha':owner},atualizadoEm:serverTimestamp()});
async function seed(){await env.clearFirestore();await env.withSecurityRulesDisabled(async c=>{
 const db=c.firestore();
 for(const [path,data] of Object.entries({
  'configuracao_administrativa/reservas_semanais':{versao:1},'configuracao_administrativa/terminais':{versao:1},'percursos/p1':{arquivado:false},'percursos/p2':{arquivado:false},
  'terminais/TN':{ativo:true},'linhas/TN:L1':{nome:'Linha',codigo:'L1',ativo:true,terminalId:'TN',percursosIds:['p1'],versao:1,criadoEm:new Date(),atualizadoEm:new Date()},
  'usuarios/driver':{tipo:'motorista',ativo:true,terminalId:'TN'},
  'veiculos/truck':{ativo:true,terminalId:'TN'},'escalas/s1':{...scale('s1'),status:'Rascunho'},
 }))await setDoc(doc(db,path),data);
});}
function activation(db,id='s1',reserve=true){const batch=writeBatch(db);
 batch.set(doc(db,'escalas/'+id),scale(id));
 batch.update(doc(db,'usuarios/driver'),{escalaAtualId:id});batch.update(doc(db,'veiculos/truck'),{escalaAtualId:id});
 if(reserve)for(const [type,key] of [['motorista','driver'],['veiculo','truck'],['linha','TN:L1']])batch.set(doc(db,`reservas_semanais/${type}_${key}`),reservation(type,key,id));
 return batch.commit();}
before(async()=>{env=await initializeTestEnvironment({projectId:'demo-rotalimpa-weekly',firestore:{host:'127.0.0.1',port:8085,rules:readFileSync(process.env.RULES_PATH || '../../firestore.weekly-reservations.test.rules','utf8')}});});
after(async()=>env?.cleanup());
test('ativação exige as três reservas na mesma transação',async()=>{await seed();await assertFails(activation(admin(),'s1',false));await assertSucceeds(activation(admin()));});
test('reserva não pode ocupar recurso diferente da escala',async()=>{await seed();await assertSucceeds(activation(admin()));await assertFails(setDoc(doc(admin(),'reservas_semanais/veiculo_other'),reservation('veiculo','other','s1')));});
test('reserva não pode ser desviada para escala inexistente',async()=>{await seed();await assertSucceeds(activation(admin()));await assertFails(setDoc(doc(admin(),'reservas_semanais/veiculo_truck'),reservation('veiculo','truck','missing')));});
test('não permite remover reserva de escala ativa',async()=>{await seed();await assertSucceeds(activation(admin()));await assertFails(setDoc(doc(admin(),'reservas_semanais/veiculo_truck'),{...reservation('veiculo','truck','s1'),ocupacoes:{}}));});
test('cancelamento e liberação juntos são permitidos',async()=>{await seed();await assertSucceeds(activation(admin()));const db=admin(),batch=writeBatch(db);batch.update(doc(db,'escalas/s1'),{status:'Cancelada'});for(const [type,key] of [['motorista','driver'],['veiculo','truck'],['linha','TN:L1']])batch.set(doc(db,`reservas_semanais/${type}_${key}`),{...reservation(type,key,'s1'),ocupacoes:{}});await assertSucceeds(batch.commit());});
test('cidadão e motorista não acessam reservas; senha antiga não ativa',async()=>{await seed();for(const uid of ['citizen','driver'])await assertFails(getDoc(doc(env.authenticatedContext(uid).firestore(),'reservas_semanais/veiculo_truck')));await assertFails(activation(admin(600)));});
test('calendário ativo não pode ser alterado silenciosamente',async()=>{await seed();await assertSucceeds(activation(admin()));await assertFails(setDoc(doc(admin(),'escalas/s1'),{...scale('s1'),diasSemana:[1]}));});

test('sete dias completos cabem no orçamento das regras',async()=>{
 await seed();const db=admin(),batch=writeBatch(db);
 const days=[1,2,3,4,5,6,7];batch.update(doc(db,'escalas/s1'),{...scale('s1'),diasSemana:days});
 batch.update(doc(db,'usuarios/driver'),{escalaAtualId:'s1'});batch.update(doc(db,'veiculos/truck'),{escalaAtualId:'s1'});
 for(const [type,key] of [['motorista','driver'],['veiculo','truck'],['linha','TN:L1']])batch.set(doc(db,`reservas_semanais/${type}_${key}`),{...reservation(type,key,'s1'),ocupacoes:Object.fromEntries(days.map(d=>[`${d}_manha`,'s1']))});
 await assertSucceeds(batch.commit());
});

test('segunda escala não pode ocupar uma linha já reservada',async()=>{
 await seed();await assertSucceeds(activation(admin()));
 await env.withSecurityRulesDisabled(async c=>setDoc(doc(c.firestore(),'escalas/s2'),{...scale('s2'),status:'Rascunho'}));
 await assertFails(activation(admin(),'s2'));
});

test('linha ocupada permite nome mas impede mudança de percurso',async()=>{
 await seed();await assertSucceeds(activation(admin()));const db=admin();
 await assertSucceeds(updateDoc(doc(db,'linhas/TN:L1'),{nome:'Nome revisado',atualizadoEm:serverTimestamp()}));
 await assertFails(updateDoc(doc(db,'linhas/TN:L1'),{percursosIds:['p2'],atualizadoEm:serverTimestamp()}));
});
