import {before,after,beforeEach,test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertSucceeds,assertFails} from '@firebase/rules-unit-testing';
import {collection,doc,getDoc,getDocs,setDoc,updateDoc,deleteDoc,serverTimestamp,writeBatch} from 'firebase/firestore';
let env;
const admin=(age=0)=>env.authenticatedContext('admin',{admin:true,auth_time:Math.floor(Date.now()/1000)-age}).firestore();
const driver=()=>env.authenticatedContext('driver',{email:'rl-aabbccddeeff@motoristas.rotalimpa.internal'}).firestore();
const key=(c,id)=>c+'__'+id;
const job=(c,id)=>({colecao:c,recursoId:id,operacaoId:'operation1',autorUid:'admin',fase:'preparada',criadoEm:serverTimestamp(),atualizadoEm:serverTimestamp()});
before(async()=>env=await initializeTestEnvironment({projectId:'demo-admin-trash',firestore:{host:'127.0.0.1',port:8085,rules:readFileSync(process.env.RULES_PATH,'utf8')}}));
after(async()=>env?.cleanup());
beforeEach(async()=>{await env.clearFirestore();await env.withSecurityRulesDisabled(async c=>{
 const db=c.firestore();
 for(const [p,d]of Object.entries({
  'usuarios/driver':{tipo:'motorista',nome:'Driver',email:'rl-aabbccddeeff@motoristas.rotalimpa.internal',loginId:'RL-AABBCCDDEEFF',ativo:false,arquivado:true,escalaAtualId:''},
  'usuarios/citizen':{tipo:'cidadao',ativo:false,arquivado:true},
  'usuarios/admin':{tipo:'motorista',ativo:false,arquivado:true},
  'veiculos/truck':{nome:'Caminhão',ativo:false,arquivado:true,aparelhoId:''},
  'veiculos/active':{nome:'Ativo',ativo:true},
  'percursos/course':{bairro:'Bairro',arquivado:true,liberadoOperacao:false},
  'escalas/scale':{status:'Arquivada',arquivado:true},
  'cronogramas_publicos/calendar':{municipioId:1501402,bairro:'Bairro',diasSemana:[1],periodo:'Manhã',publicado:false,arquivado:true},
  'credenciais_motoristas/driver':{motoristaUid:'driver',loginId:'RL-AABBCCDDEEFF',senha:'ABCD2345',emailAuth:'rl-aabbccddeeff@motoristas.rotalimpa.internal',versao:1},
  'acessos_motoristas/RL-AABBCCDDEEFF':{emailAuth:'rl-aabbccddeeff@motoristas.rotalimpa.internal',ativo:true},
  'acessos_motoristas/RL-112233445566':{emailAuth:'rl-other@motoristas.rotalimpa.internal',ativo:true},
  'usuarios/driver/preferencias/coleta':{bairroColeta:'Bairro',municipioId:1501402},
  'usuarios/citizen/preferencias/coleta':{bairroColeta:'Privado'},
 }))await setDoc(doc(db,p),d);
});});
const prepare=(db,c,id)=>setDoc(doc(db,'exclusoes_administrativas/'+key(c,id)),job(c,id));
function finish(db,c,id,{extra=[]}={}){const b=writeBatch(db);for(const p of extra)b.delete(doc(db,p));b.delete(doc(db,c+'/'+id));b.update(doc(db,'exclusoes_administrativas/'+key(c,id)),{fase:'concluida',atualizadoEm:serverTimestamp()});return b.commit();}
test('registro ativo não pode ser excluído nem preparado para exclusão',async()=>{
 await assertFails(deleteDoc(doc(admin(),'veiculos/active')));await assertFails(prepare(admin(),'veiculos','active'));
 await assertFails(deleteDoc(doc(admin(),'veiculos/truck')));
});
test('somente administração recente prepara e conclui exclusão',async()=>{
 for(const db of [admin(301),driver(),env.unauthenticatedContext().firestore()])await assertFails(prepare(db,'veiculos','truck'));
 const db=admin();await assertSucceeds(prepare(db,'veiculos','truck'));await assertFails(finish(admin(301),'veiculos','truck'));
 await assertSucceeds(finish(db,'veiculos','truck'));assert.equal((await getDoc(doc(db,'veiculos/truck'))).exists(),false);
});
test('preparação congela restauração e edição concorrente',async()=>{
 const db=admin();await assertSucceeds(prepare(db,'veiculos','truck'));
 await assertFails(updateDoc(doc(db,'veiculos/truck'),{ativo:true,arquivado:false}));
 await assertFails(updateDoc(doc(db,'veiculos/truck'),{modelo:'Outro'}));
 await assertSucceeds(finish(db,'veiculos','truck'));
});
test('recibo concluído e remoção do cadastro exigem a mesma operação',async()=>{
 const db=admin();await assertSucceeds(prepare(db,'percursos','course'));
 await assertFails(deleteDoc(doc(db,'percursos/course')));
 await assertFails(updateDoc(doc(db,'exclusoes_administrativas/percursos__course'),{fase:'concluida',atualizadoEm:serverTimestamp()}));
 await assertSucceeds(finish(db,'percursos','course'));
});
test('diário recusa segredos, troca de alvo e enumeração por motorista',async()=>{
 const db=admin();await assertFails(setDoc(doc(db,'exclusoes_administrativas/veiculos__truck'),{...job('veiculos','truck'),senha:'segredo'}));
 await assertSucceeds(prepare(db,'veiculos','truck'));
 await assertFails(updateDoc(doc(db,'exclusoes_administrativas/veiculos__truck'),{recursoId:'active'}));
 await assertFails(getDocs(collection(driver(),'exclusoes_administrativas')));
});
test('morador e conta administrativa conectada são protegidos',async()=>{
 await assertFails(prepare(admin(),'usuarios','citizen'));await assertFails(prepare(admin(),'usuarios','admin'));
});
test('motorista exige etapa do login antes de remover perfil ou credencial',async()=>{
 const db=admin();await assertSucceeds(prepare(db,'usuarios','driver'));
 await assertFails(finish(db,'usuarios','driver',{extra:['credenciais_motoristas/driver']}));
 await assertSucceeds(updateDoc(doc(db,'exclusoes_administrativas/usuarios__driver'),{fase:'auth_excluido',atualizadoEm:serverTimestamp()}));
 await assertFails(deleteDoc(doc(db,'credenciais_motoristas/driver')));
 await assertFails(finish(db,'usuarios','driver',{extra:['credenciais_motoristas/driver']}));
 await assertSucceeds(setDoc(doc(db,'exclusoes_aliases/RL-AABBCCDDEEFF'),{motoristaUid:'driver',operacaoId:'operation1'}));
 await assertSucceeds(deleteDoc(doc(db,'acessos_motoristas/RL-AABBCCDDEEFF')));
 await assertSucceeds(finish(db,'usuarios','driver',{extra:['credenciais_motoristas/driver','exclusoes_aliases/RL-AABBCCDDEEFF']}));
});
test('aliases exigem vínculo ao motorista certo e exclusão do login preparada',async()=>{
 const db=admin();await assertSucceeds(prepare(db,'usuarios','driver'));
 const marker={motoristaUid:'driver',operacaoId:'operation1'};
 await assertFails(setDoc(doc(db,'exclusoes_aliases/RL-AABBCCDDEEFF'),marker));
 await assertSucceeds(updateDoc(doc(db,'exclusoes_administrativas/usuarios__driver'),{fase:'auth_excluido',atualizadoEm:serverTimestamp()}));
 await assertFails(setDoc(doc(db,'exclusoes_aliases/RL-112233445566'),marker));
 await assertSucceeds(setDoc(doc(db,'exclusoes_aliases/RL-AABBCCDDEEFF'),marker));
 await assertSucceeds(deleteDoc(doc(db,'acessos_motoristas/RL-AABBCCDDEEFF')));
 await assertFails(deleteDoc(doc(db,'exclusoes_aliases/RL-AABBCCDDEEFF')));
 await assertSucceeds(finish(db,'usuarios','driver',{extra:['credenciais_motoristas/driver','exclusoes_aliases/RL-AABBCCDDEEFF']}));
});
test('preferências de moradores continuam privadas; limpeza do motorista é restrita',async()=>{
 const db=admin();await assertFails(getDoc(doc(db,'usuarios/citizen/preferencias/coleta')));
 await assertFails(deleteDoc(doc(db,'usuarios/driver/preferencias/coleta')));
 await assertSucceeds(prepare(db,'usuarios','driver'));await assertSucceeds(updateDoc(doc(db,'exclusoes_administrativas/usuarios__driver'),{fase:'auth_excluido',atualizadoEm:serverTimestamp()}));
 await assertSucceeds(deleteDoc(doc(db,'usuarios/driver/preferencias/coleta')));
});
test('caminhão vinculado ou em coleta pausada impede preparação',async()=>{
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'veiculos/truck'),{aparelhoId:'A'.repeat(48)},{merge:true}));
 await assertFails(prepare(admin(),'veiculos','truck'));
 await env.withSecurityRulesDisabled(async c=>{await updateDoc(doc(c.firestore(),'veiculos/truck'),{aparelhoId:''});await setDoc(doc(c.firestore(),'caminhoes_operacao/truck'),{status:'pausado'});});
 await assertFails(prepare(admin(),'veiculos','truck'));
});
test('escala em execução e controle pausado nunca são apagados',async()=>{
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'escalas/scale/controle/execucao'),{status:'pausado'}));
 await assertFails(prepare(admin(),'escalas','scale'));
 await assertFails(deleteDoc(doc(admin(),'escalas/scale/controle/execucao')));
});
test('cronograma arquivado pode ser removido mantendo recibo administrativo',async()=>{
 const db=admin();await assertSucceeds(prepare(db,'cronogramas_publicos','calendar'));await assertSucceeds(finish(db,'cronogramas_publicos','calendar'));
 const saved=await getDoc(doc(db,'exclusoes_administrativas/cronogramas_publicos__calendar'));assert.equal(saved.data().fase,'concluida');
});
test('rascunho incompleto vai à Lixeira e restaura sem revalidar atribuições apagadas',async()=>{
 await env.withSecurityRulesDisabled(c=>setDoc(doc(c.firestore(),'escalas/incomplete'),{status:'Rascunho',arquivado:false,modoAtribuicao:'administrativa',motoristaUid:'',veiculoId:'',linhaId:'TN:L1'}));
 const db=admin();await assertSucceeds(updateDoc(doc(db,'escalas/incomplete'),{status:'Arquivada',arquivado:true,atualizadoEm:serverTimestamp()}));
 await assertSucceeds(updateDoc(doc(db,'escalas/incomplete'),{status:'Rascunho',arquivado:false,atualizadoEm:serverTimestamp()}));
 await assertFails(updateDoc(doc(db,'escalas/incomplete'),{status:'Ativa',arquivado:false,atualizadoEm:serverTimestamp()}));
});
