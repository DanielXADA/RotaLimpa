import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment,assertSucceeds,assertFails} from '@firebase/rules-unit-testing';
import {initializeApp,deleteApp} from 'firebase/app';
import {getAuth,connectAuthEmulator,signInWithEmailAndPassword,signOut,updatePassword} from 'firebase/auth';
import {getFirestore,connectFirestoreEmulator,doc,getDoc,writeBatch,serverTimestamp} from 'firebase/firestore';
import {initializeApp as adminApp,deleteApp as deleteAdminApp} from 'firebase-admin/app';
import {getAuth as adminAuth} from 'firebase-admin/auth';

test('Auth e Firestore locais: senha renovada, QR antigo inválido, novo ID preserva UID e dados', {timeout:45000}, async()=>{
 const projectId='demo-rotalimpa-device';
 assert.equal(projectId.startsWith('demo-'),true);
 process.env.FIREBASE_AUTH_EMULATOR_HOST='127.0.0.1:9099';
 const env=await initializeTestEnvironment({projectId,firestore:{host:'127.0.0.1',port:8085,rules:readFileSync(process.env.RULES_PATH,'utf8')}});
 const backend=adminApp({projectId},'credential-integration-admin');const authority=adminAuth(backend);
 const clients=[];
 function client(name){const app=initializeApp({projectId,apiKey:'fake-api-key',authDomain:projectId+'.firebaseapp.com'},name);clients.push(app);const auth=getAuth(app);connectAuthEmulator(auth,'http://127.0.0.1:9099',{disableWarnings:true});const db=getFirestore(app);connectFirestoreEmulator(db,'127.0.0.1',8085);return {auth,db};}
 const manager=client('manager'), truck=client('truck'), secondary=client('isolated-driver-session'), reader=client('anonymous-alias');
 const oldId='RL-AABBCCDDEEFF',newId='RL-112233445566',email='rl-aabbccddeeff@motoristas.rotalimpa.internal',oldPassword='ABCD2345',newPassword='WXYZ6789';
 try {
  await env.clearFirestore();
  for(const uid of ['admin','driver']){try{await authority.deleteUser(uid);}catch(e){if(e.code!=='auth/user-not-found')throw e;}}
  await authority.createUser({uid:'admin',email:'admin@integration.example.test',password:'AdminTestOnly2345'});await authority.setCustomUserClaims('admin',{admin:true});
  await authority.createUser({uid:'driver',email,password:oldPassword});
  await signInWithEmailAndPassword(manager.auth,'admin@integration.example.test','AdminTestOnly2345');
  const initial=writeBatch(manager.db);
  initial.set(doc(manager.db,'usuarios/driver'),{uid:'driver',tipo:'motorista',email,loginId:oldId,ativo:true,escalaAtualId:''});
  initial.set(doc(manager.db,'credenciais_motoristas/driver'),{motoristaUid:'driver',loginId:oldId,senha:oldPassword,emailAuth:email,versao:1,atualizadoPor:'admin',atualizadoEm:serverTimestamp()});
  initial.set(doc(manager.db,'acessos_motoristas/'+oldId),{emailAuth:email,ativo:true});
  initial.set(doc(manager.db,'rotas/r'),{emailMotorista:email,veiculo:'Caminhão fictício'});
  await assertSucceeds(initial.commit());
  await signInWithEmailAndPassword(truck.auth,email,oldPassword);
  await assertSucceeds(getDoc(doc(truck.db,'rotas/r')));
  await assertFails(getDoc(doc(truck.db,'credenciais_motoristas/driver')));
  await assertFails(getDoc(doc(reader.db,'credenciais_motoristas/driver')));
  const begin=writeBatch(manager.db);
  begin.update(doc(manager.db,'usuarios/driver'),{credencialEmAtualizacao:true,credencialOperacaoId:'operation'});
  begin.update(doc(manager.db,'credenciais_motoristas/driver'),{pendente:{operacaoId:'operation',loginId:newId,senha:newPassword},atualizadoEm:serverTimestamp(),atualizadoPor:'admin'});
  begin.set(doc(manager.db,'acessos_motoristas/'+newId),{emailAuth:email,ativo:false});
  await assertSucceeds(begin.commit());await assertFails(getDoc(doc(truck.db,'rotas/r')));
  const signed=await signInWithEmailAndPassword(secondary.auth,email,oldPassword);assert.equal(signed.user.uid,'driver');await updatePassword(signed.user,newPassword);await signOut(secondary.auth);
  // Simula perda de resposta: só o Auth mudou. O journal continua no servidor.
  const pending=(await getDoc(doc(manager.db,'credenciais_motoristas/driver'))).data();assert.equal(pending.pendente.senha,newPassword);
  await assert.rejects(signInWithEmailAndPassword(secondary.auth,email,oldPassword));
  assert.equal((await signInWithEmailAndPassword(secondary.auth,email,pending.pendente.senha)).user.uid,'driver');
  const finish=writeBatch(manager.db);
  finish.set(doc(manager.db,'credenciais_motoristas/driver'),{motoristaUid:'driver',loginId:newId,senha:newPassword,emailAuth:email,versao:2,atualizadoPor:'admin',atualizadoEm:serverTimestamp()});
  finish.update(doc(manager.db,'usuarios/driver'),{loginId:newId,credencialEmAtualizacao:false,credenciaisRevogadasEm:serverTimestamp()});
  finish.set(doc(manager.db,'acessos_motoristas/'+oldId),{emailAuth:email,ativo:false});finish.set(doc(manager.db,'acessos_motoristas/'+newId),{emailAuth:email,ativo:true});
  await assertSucceeds(finish.commit());await assertFails(getDoc(doc(truck.db,'rotas/r')));
  await new Promise(r=>setTimeout(r,1100));await signOut(secondary.auth);
  const alias=(await getDoc(doc(reader.db,'acessos_motoristas/'+newId))).data();assert.deepEqual(alias,{emailAuth:email,ativo:true});
  const current=await signInWithEmailAndPassword(secondary.auth,alias.emailAuth,newPassword);assert.equal(current.user.uid,'driver');await assertSucceeds(getDoc(doc(secondary.db,'rotas/r')));
  assert.equal((await getDoc(doc(reader.db,'acessos_motoristas/'+oldId))).data().ativo,false);
  assert.equal(manager.auth.currentUser.uid,'admin');
  console.log('DRIVER_ACCESS_INTEGRATION:emulatorOnly=true:productionWrites=false:oldPasswordRejected=true:oldSessionBlocked=true:newIdSameUid=true:adminSessionPreserved=true');
 } finally {for(const app of clients)await deleteApp(app);await deleteAdminApp(backend);await env.cleanup();}
});
