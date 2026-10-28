import {before,after,test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {doc,setDoc,updateDoc,deleteDoc,getDoc,serverTimestamp} from 'firebase/firestore';
let env;
const now=()=>Math.floor(Date.now()/1000);
const admin=(age=0,extra={})=>env.authenticatedContext('admin',{admin:true,auth_time:now()-age,...extra}).firestore();
const terminal=code=>({nome:'Terminal teste',codigo:code,ativo:true,versao:1,criadoEm:serverTimestamp(),atualizadoEm:serverTimestamp()});
const line=(code='L2',courses=['p1'])=>({nome:'Linha teste',codigo:code,terminalId:'TN',percursosIds:courses,ativo:true,versao:1,criadoEm:serverTimestamp(),atualizadoEm:serverTimestamp()});
before(async()=>{
 env=await initializeTestEnvironment({projectId:'demo-rotalimpa-terminal',firestore:{host:'127.0.0.1',port:8085,rules:readFileSync('../../firestore.terminal-structure.test.rules','utf8')}});
 await env.withSecurityRulesDisabled(async c=>{
   const db=c.firestore(); await setDoc(doc(db,'configuracao_administrativa/terminais'),{versao:1});
   await setDoc(doc(db,'terminais/TN'),terminal('TN'));
   for(let i=1;i<=8;i++) await setDoc(doc(db,`percursos/p${i}`),{bairro:'Teste',arquivado:false});
   await setDoc(doc(db,'percursos/archived'),{arquivado:true});
   await setDoc(doc(db,'usuarios/citizen'),{tipo:'cidadao'});
 });
});
after(async()=>env?.cleanup());
test('admin recente cria terminal; senha antiga não cria',async()=>{
 await assertSucceeds(setDoc(doc(admin(),'terminais/TS'),terminal('TS')));
 await assertFails(setDoc(doc(admin(600),'terminais/OLD'),terminal('OLD')));
});
test('cidadão e motorista não leem nem criam terminal',async()=>{
 for(const uid of ['citizen','driver']) {const db=env.authenticatedContext(uid,{email:`${uid}@example.com`}).firestore();
 await assertFails(getDoc(doc(db,'terminais/TN'))); await assertFails(setDoc(doc(db,`terminais/${uid.toUpperCase()}`),terminal(uid.toUpperCase())));}
});
test('conta restrita a terminal não ganha administração geral',async()=>{
 const db=admin(0,{terminalId:'TN',adminEscopo:'terminal'});
 await assertFails(getDoc(doc(db,'terminais/TN')));
 await assertFails(setDoc(doc(db,'terminais/NO'),terminal('NO')));
});
test('linha exige terminal existente e percursos válidos',async()=>{
 await assertSucceeds(setDoc(doc(admin(),'linhas/TN:L2'),line()));
 await assertFails(setDoc(doc(admin(),'linhas/MISSING:L2'),{...line(),terminalId:'MISSING'}));
 await assertFails(setDoc(doc(admin(),'linhas/TN:MISSING'),line('MISSING',['missing'])));
 await assertFails(setDoc(doc(admin(),'linhas/TN:ARCHIVED'),line('ARCHIVED',['archived'])));
});
test('o limite de oito percursos cabe no orçamento de regras',async()=>{
 await assertSucceeds(setDoc(doc(admin(),'linhas/TN:EIGHT'),line('EIGHT',Array.from({length:8},(_,i)=>`p${i+1}`))));
 await assertFails(setDoc(doc(admin(),'linhas/TN:REPEAT'),line('REPEAT',['p1','p1'])));
});
test('identidade imutável e exclusão recusada',async()=>{
 await assertSucceeds(updateDoc(doc(admin(),'terminais/TN'),{nome:'Nome ajustado',atualizadoEm:serverTimestamp()}));
 await assertFails(updateDoc(doc(admin(),'terminais/TN'),{codigo:'OTHER',atualizadoEm:serverTimestamp()}));
 await assertFails(deleteDoc(doc(admin(),'terminais/TN')));
 await assertFails(updateDoc(doc(admin(),'linhas/TN:L2'),{terminalId:'TS',atualizadoEm:serverTimestamp()}));
});
test('auditagem das novas coleções não aceita senha',async()=>{
 const data={autorUid:'admin',cadastro:'terminais',recursoId:'TN',acao:'cadastrar',campos:['nome'],criadoEm:serverTimestamp()};
 await assertSucceeds(setDoc(doc(admin(),'auditoria_administrativa/newterminal'),data));
 await assertFails(setDoc(doc(admin(),'auditoria_administrativa/secret'),{...data,senha:'invalid'}));
});
test('nenhum cliente habilita o módulo',async()=>assertFails(setDoc(doc(admin(),'configuracao_administrativa/terminais'),{versao:1})));
