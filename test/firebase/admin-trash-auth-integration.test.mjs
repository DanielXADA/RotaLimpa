import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment} from '@firebase/rules-unit-testing';
import {initializeApp,deleteApp} from 'firebase/app';
import {getAuth,connectAuthEmulator,signInWithEmailAndPassword,deleteUser} from 'firebase/auth';
import {getFirestore,connectFirestoreEmulator,doc,setDoc,getDoc,updateDoc,deleteDoc,writeBatch,serverTimestamp} from 'firebase/firestore';
import {initializeApp as adminApp,deleteApp as deleteAdminApp} from 'firebase-admin/app';
import {getAuth as adminAuth} from 'firebase-admin/auth';

test('Auth e Firestore: login do motorista é removido sem trocar a sessão administrativa', {timeout:60000}, async()=>{
 const projectId='demo-admin-trash';
 assert.ok(projectId.startsWith('demo-'));
 process.env.FIREBASE_AUTH_EMULATOR_HOST='127.0.0.1:9099';
 const environment=await initializeTestEnvironment({projectId,firestore:{host:'127.0.0.1',port:8085,rules:readFileSync(process.env.RULES_PATH,'utf8')}});
 const server=adminApp({projectId},'trash-auth-admin');const authority=adminAuth(server);const clients=[];
 const client=(name)=>{const app=initializeApp({projectId,apiKey:'fake-api-key',authDomain:projectId+'.firebaseapp.com'},name);clients.push(app);const auth=getAuth(app);connectAuthEmulator(auth,'http://127.0.0.1:9099',{disableWarnings:true});const db=getFirestore(app);connectFirestoreEmulator(db,'127.0.0.1',8085);return{app,auth,db};};
 try{
  await authority.createUser({uid:'admin',email:'admin@example.com',password:'TEST2345'});await authority.setCustomUserClaims('admin',{admin:true});
  await authority.createUser({uid:'driver',email:'rl-aabbccddeeff@motoristas.rotalimpa.internal',password:'ABCD2345'});
  const primary=client('trash-primary'),secondary=client('trash-secondary');
  await signInWithEmailAndPassword(primary.auth,'admin@example.com','TEST2345');
  await environment.withSecurityRulesDisabled(async context=>{const db=context.firestore();
   await setDoc(doc(db,'usuarios/driver'),{tipo:'motorista',ativo:false,arquivado:true,email:'rl-aabbccddeeff@motoristas.rotalimpa.internal',loginId:'RL-AABBCCDDEEFF',escalaAtualId:''});
   await setDoc(doc(db,'credenciais_motoristas/driver'),{motoristaUid:'driver',emailAuth:'rl-aabbccddeeff@motoristas.rotalimpa.internal',loginId:'RL-AABBCCDDEEFF',senha:'ABCD2345',versao:1});
   await setDoc(doc(db,'acessos_motoristas/RL-AABBCCDDEEFF'),{emailAuth:'rl-aabbccddeeff@motoristas.rotalimpa.internal',ativo:true});
  });
  const db=primary.db,job=doc(db,'exclusoes_administrativas/usuarios__driver');
  await setDoc(job,{colecao:'usuarios',recursoId:'driver',operacaoId:'auth-operation',autorUid:'admin',fase:'preparada',criadoEm:serverTimestamp(),atualizadoEm:serverTimestamp()});
  const signed=await signInWithEmailAndPassword(secondary.auth,'rl-aabbccddeeff@motoristas.rotalimpa.internal','ABCD2345');
  assert.equal(signed.user.uid,'driver');assert.notEqual((await signed.user.getIdTokenResult()).claims.admin,true);assert.equal(primary.auth.currentUser.uid,'admin');
  await deleteUser(signed.user);
  await assert.rejects(authority.getUser('driver'),error=>error.code==='auth/user-not-found');
  assert.equal(primary.auth.currentUser.uid,'admin');assert.equal((await primary.auth.currentUser.getIdTokenResult()).claims.admin,true);
  await updateDoc(job,{fase:'auth_excluido',atualizadoEm:serverTimestamp()});
  await setDoc(doc(db,'exclusoes_aliases/RL-AABBCCDDEEFF'),{motoristaUid:'driver',operacaoId:'auth-operation'});
  await deleteDoc(doc(db,'acessos_motoristas/RL-AABBCCDDEEFF'));
  const batch=writeBatch(db);batch.delete(doc(db,'usuarios/driver'));batch.delete(doc(db,'credenciais_motoristas/driver'));batch.delete(doc(db,'exclusoes_aliases/RL-AABBCCDDEEFF'));batch.update(job,{fase:'concluida',atualizadoEm:serverTimestamp()});await batch.commit();
  assert.equal((await getDoc(doc(db,'usuarios/driver'))).exists(),false);assert.equal((await getDoc(doc(db,'credenciais_motoristas/driver'))).exists(),false);assert.equal((await getDoc(job)).data().fase,'concluida');
  await assert.rejects(signInWithEmailAndPassword(secondary.auth,'rl-aabbccddeeff@motoristas.rotalimpa.internal','ABCD2345'));
  assert.equal((await authority.getUser('admin')).customClaims.admin,true);
 }finally{
  await authority.deleteUsers(['driver','admin']);for(const app of clients)await deleteApp(app);await deleteAdminApp(server);await environment.cleanup();
 }
});
