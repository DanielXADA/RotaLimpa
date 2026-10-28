import {test} from 'node:test';
import assert from 'node:assert/strict';
import {authenticateCpf,validCpf} from './core.mjs';
const cpf='52998224725';
function fixture(patch={}) {
 const calls=[];
 const deps={limit:async()=>{},lookup:async()=>[{uid:'u',tipo:'cidadao'}],user:async()=>({uid:'u',email:'private@example.test'}),verifyPassword:async(email,password)=>{calls.push({email,password});return {uid:'u'};},token:async()=>{calls.push('mint');return 'test-custom-token';},...patch};
 return {deps,calls};
}
test('CPF formatado normalizado; repetidos, letras e dígitos inválidos negados',()=>{
 assert.equal(validCpf('529.982.247-25'),cpf);
 for(const bad of ['11111111111','52998224724','abc52998224725','']) assert.equal(validCpf(bad),null);
});
test('retorna só token após senha válida e preserva espaços da senha',async()=>{
 const {deps,calls}=fixture();
 assert.deepEqual(await authenticateCpf({cpf,password:' senha '},deps),{customToken:'test-custom-token'});
 assert.equal(calls[0].password,' senha ');assert.equal(calls.at(-1),'mint');
});
test('CPF inexistente ou duplicado não emite token',async()=>{
 for(const profiles of [[],[{uid:'u',tipo:'cidadao'},{uid:'v',tipo:'cidadao'}]]) {
  const {deps,calls}=fixture({lookup:async()=>profiles});
  await assert.rejects(authenticateCpf({cpf,password:'senha123'},deps),{code:'invalid-credential'});
  assert.equal(calls.length,0);
 }
});
test('motorista, administrador e usuário desativado são negados',async()=>{
 for(const patch of [{lookup:async()=>[{uid:'u',tipo:'motorista'}]},{user:async()=>({email:'x',disabled:true})},{user:async()=>({email:'x',customClaims:{admin:true}})}]) {
  const {deps,calls}=fixture(patch);await assert.rejects(authenticateCpf({cpf,password:'senha123'},deps));assert.equal(calls.length,0);
 }
});
test('senha errada e UID divergente não emitem token',async()=>{
 for(const patch of [{verifyPassword:async()=>{throw Error('failed');}},{verifyPassword:async()=>({uid:'another'})}]) {
  const {deps,calls}=fixture(patch);await assert.rejects(authenticateCpf({cpf,password:'senha123'},deps));assert.equal(calls.includes('mint'),false);
 }
});
test('limite impede consulta e token',async()=>{
 const {deps,calls}=fixture({limit:async()=>{throw Error('limit');}});await assert.rejects(authenticateCpf({cpf,password:'senha123'},deps));assert.equal(calls.length,0);
});
