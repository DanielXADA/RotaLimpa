import {before, after, test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment, assertFails, assertSucceeds} from '@firebase/rules-unit-testing';
import {doc, setDoc, getDoc, getDocs, collection, updateDoc, deleteDoc, writeBatch, serverTimestamp} from 'firebase/firestore';
let env;
const admin = (age=0) => env.authenticatedContext('admin', {admin:true, auth_time:Math.floor(Date.now()/1000)-age}).firestore();
const plan = (count=1) => ({nome:'Plano', versao:1, status:'Rascunho', bairros:['Canudos'], objetivo:'balanceJourneys', estrategia:'ordem do percurso', setores:[{numero:1, etapasIds:['v1_e1'], trechosColeta:['a']}], quantidadeEtapas:count, trechosObrigatorios:['a'], metros:100, metrosDeslocamento:10, maiorPercursoMetros:100, autorUid:'admin', criadoEm:serverTimestamp()});
const stage = (order=1, sector=1) => ({bairro:'Veículo '+sector, pontos:[{latitude:-1.45,longitude:-48.46},{latitude:-1.4501,longitude:-48.46}], ruasVizinhas:[], catalogoConferido:false, somenteTeste:true, liberadoOperacao:false, setor:sector, ordem:order});
function save(db, id, count=1, invalid=false) {
  const batch=writeBatch(db);
  batch.set(doc(db,'planos_frota/'+id),plan(count));
  for(let i=0;i<count;i++) batch.set(doc(db,`planos_frota/${id}/etapas/v${Math.floor(i/60)+1}_e${i%60+1}`), {...stage(i%60+1,Math.floor(i/60)+1), ...(invalid && i===count-1 ? {liberadoOperacao:true} : {})});
  return batch.commit();
}
before(async()=>{
  const patch=readFileSync('../../firestore.fleet-plans.patch.rules','utf8');
  env=await initializeTestEnvironment({projectId:'demo-rotalimpa-fleet', firestore:{host:'127.0.0.1', port:8085, rules:`rules_version = '2'; service cloud.firestore { match /databases/{database}/documents { ${patch} } }`}});
});
after(async()=>env?.cleanup());
test('recent admin atomically saves and can list a plan with stages', async()=>{
  await assertSucceeds(save(admin(),'ok',3));
  await assertSucceeds(getDocs(collection(admin(600),'planos_frota')));
  await assertSucceeds(getDoc(doc(admin(),'planos_frota/ok/etapas/v1_e1')));
});
test('maximum 360-stage batch fits rule access budget', async()=>assertSucceeds(save(admin(),'large',360)));
test('invalid stage rejects whole plan without partial writes', async()=>{
  await assertFails(save(admin(),'invalid',2,true));
  const snapshot=await getDoc(doc(admin(),'planos_frota/invalid'));
  if(snapshot.exists()) throw new Error('Partial plan persisted');
});
test('citizens, drivers and anonymous users cannot read or save plans', async()=>{
  for(const db of [env.unauthenticatedContext().firestore(), env.authenticatedContext('citizen').firestore(), env.authenticatedContext('driver').firestore()]) {
    await assertFails(getDoc(doc(db,'planos_frota/ok')));
    await assertFails(getDoc(doc(db,'planos_frota/ok/etapas/v1_e1')));
    await assertFails(save(db,'forbidden'));
  }
});
test('old authentication, forged author or active status are rejected', async()=>{
  await assertFails(save(admin(600),'expired'));
  await assertFails(setDoc(doc(admin(),'planos_frota/forged'),{...plan(),autorUid:'other'}));
  await assertFails(setDoc(doc(admin(),'planos_frota/active'),{...plan(),status:'Ativa'}));
});
test('original plans and stages cannot be changed or supplemented', async()=>{
  await assertFails(updateDoc(doc(admin(),'planos_frota/ok'),{nome:'Changed'}));
  await assertFails(deleteDoc(doc(admin(),'planos_frota/ok')));
  await assertFails(updateDoc(doc(admin(),'planos_frota/ok/etapas/v1_e1'),{pontos:[]}));
  await assertFails(setDoc(doc(admin(),'planos_frota/ok/etapas/new'),stage()));
  await assertFails(setDoc(doc(admin(),'planos_frota/missing/etapas/orphan'),stage()));
});
