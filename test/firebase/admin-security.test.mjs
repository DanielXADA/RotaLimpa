import {before,after,test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {doc,setDoc,updateDoc,deleteDoc,getDoc,serverTimestamp} from 'firebase/firestore';
let env;
const now=()=>Math.floor(Date.now()/1000);
const admin=(age=0)=>env.authenticatedContext('admin',{admin:true,auth_time:now()-age}).firestore();
before(async()=>{
 env=await initializeTestEnvironment({projectId:'demo-rotalimpa-security',firestore:{host:'127.0.0.1',port:8085,rules:readFileSync(process.env.RULES_PATH || '../../firestore.admin-security.rules','utf8')}});
 await env.clearFirestore();
 await env.withSecurityRulesDisabled(async c=>{
  const d=c.firestore();
  await setDoc(doc(d,'veiculos/truck'),{nome:'Caminhão 05',ativo:true});
  await setDoc(doc(d,'usuarios/blocked'),{tipo:'motorista',ativo:false,email:'blocked@example.com'});
  await setDoc(doc(d,'rotas/route'),{emailMotorista:'blocked@example.com',veiculo:'Caminhão 05'});
  await setDoc(doc(d,'cronogramas_publicos/published'),{municipioId:1501402,bairro:'Canudos',diasSemana:[2,4,6],periodo:'Manhã',publicado:true,atualizadoEm:serverTimestamp()});
  await setDoc(doc(d,'usuarios/driver'),{tipo:'motorista',ativo:true});
  await setDoc(doc(d,'veiculos/ready'),{nome:'Disponível',ativo:true});
  await setDoc(doc(d,'escalas/scale'),{status:'Rascunho',motoristaUid:'driver',veiculoId:'ready'});
 });
});
after(async()=>env?.cleanup());
test('admin antigo ajusta somente metadados',async()=>assertSucceeds(updateDoc(doc(admin(600),'veiculos/truck'),{modelo:'Teste'})));
test('arquivamento exige autenticação recente',async()=>{await assertFails(updateDoc(doc(admin(600),'veiculos/truck'),{ativo:false,arquivado:true}));await assertSucceeds(updateDoc(doc(admin(),'veiculos/truck'),{ativo:false,arquivado:true}));});
test('token sem auth_time ou futuro não ativa escala',async()=>{for(const claims of [{admin:true},{admin:true,auth_time:now()+600}]) await assertFails(updateDoc(doc(env.authenticatedContext('admin',claims).firestore(),'escalas/scale'),{status:'Ativa'}));});
test('ativação exige token recente',async()=>{await assertFails(updateDoc(doc(admin(600),'escalas/scale'),{status:'Ativa'}));await assertSucceeds(updateDoc(doc(admin(),'escalas/scale'),{status:'Ativa'}));});
test('cronograma publicado exige confirmação',async()=>{await assertFails(updateDoc(doc(admin(600),'cronogramas_publicos/published'),{periodo:'Tarde',atualizadoEm:serverTimestamp()}));await assertSucceeds(updateDoc(doc(admin(),'cronogramas_publicos/published'),{periodo:'Tarde',atualizadoEm:serverTimestamp()}));});
test('motorista bloqueado lê perfil mas não rota',async()=>{const d=env.authenticatedContext('blocked',{email:'blocked@example.com'}).firestore();await assertSucceeds(getDoc(doc(d,'usuarios/blocked')));await assertFails(getDoc(doc(d,'rotas/route')));});
test('exclusão definitiva é recusada',async()=>assertFails(deleteDoc(doc(admin(),'veiculos/truck'))));
test('auditoria não aceita senha nem edição',async()=>{const ref=doc(admin(),'auditoria_administrativa/event');const data={autorUid:'admin',cadastro:'veiculos',recursoId:'truck',acao:'arquivar',campos:['ativo'],criadoEm:serverTimestamp()};await assertFails(setDoc(ref,{...data,senha:'segredo'}));await assertSucceeds(setDoc(ref,data));await assertFails(updateDoc(ref,{acao:'restaurar'}));});
test('cliente não ativa marcador de segurança',async()=>assertFails(setDoc(doc(admin(),'configuracao_administrativa/seguranca'),{versao:1})));

test('escala não pode ativar motorista bloqueado mesmo com admin recente',async()=>assertFails(updateDoc(doc(admin(),'escalas/scale'),{status:'Ativa',motoristaUid:'blocked'})));
