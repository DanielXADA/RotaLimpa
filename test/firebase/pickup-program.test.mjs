import {before, after, test} from 'node:test';
import {readFileSync} from 'node:fs';
import {initializeTestEnvironment, assertSucceeds, assertFails} from '@firebase/rules-unit-testing';
import {doc,setDoc,getDoc,getDocs,collection,serverTimestamp,Timestamp,updateDoc} from 'firebase/firestore';
let env;
const header = `rules_version = '2'; service cloud.firestore { match /databases/{database}/documents {
 function admin() { return request.auth != null && request.auth.token.get('admin',false) == true; }
 function recentAdmin() { return admin() && request.auth.token.auth_time >= request.time.toMillis() / 1000 - 300; }
 function driver() { return request.auth != null && get(/databases/$(database)/documents/usuarios/$(request.auth.uid)).data.tipo == 'motorista'; }
 function assignedRoute(id) { return request.auth != null && get(/databases/$(database)/documents/rotas/$(id)).data.motoristaUid == request.auth.uid; }
`;
const config = () => ({rotaId:'rota1',publicId:'rota1',motoristaUid:'driver',veiculoId:'truck',escalaId:'scale',
 habilitado:true,catalogoAprovado:true,somenteTeste:false,revisao:'rev1',
 validoDe:Timestamp.fromMillis(Date.now()-86400000),validoAte:Timestamp.fromMillis(Date.now()+86400000),
 diasSemana:[1,2,3,4,5,6,7],moradores:{citizen:true},passagensPermitidas:{p1:'rua1'}});
const payload = () => ({municipioId:1501402,sessaoId:'rota1_1791540000000',passagemId:'p1',ruaId:'rua1',revisao:'rev1',
 latitude:-1.45,longitude:-48.49,precisao:3,observadoEm:Timestamp.fromMillis(Date.now()-1000),
 atualizadoEm:serverTimestamp(),status:'coletando',publicado:true});
const execution = () => ({municipioId:1501402,sessaoId:'rota1_1791540000000',revisao:'rev1',
 iniciadoEm:serverTimestamp(),atualizadoEm:serverTimestamp(),status:'coletando'});
function db(uid, claims={}) {return env.authenticatedContext(uid,claims).firestore();}
before(async()=>{
 env=await initializeTestEnvironment({projectId:'demo-rotalimpa-real',firestore:{host:'127.0.0.1',port:8085,
 rules:header+readFileSync('../../firestore.pickup-program.patch.rules','utf8')+'}}'}});
 await env.withSecurityRulesDisabled(async c=>{
 const d=c.firestore();
 await Promise.all([
 setDoc(doc(d,'usuarios/driver'),{tipo:'motorista'}),
 setDoc(doc(d,'usuarios/other'),{tipo:'motorista'}),
 setDoc(doc(d,'usuarios/citizen'),{tipo:'cidadao',endereco:{pontoColeta:{latitude:-1.45,longitude:-48.49}}}),
 setDoc(doc(d,'rotas/rota1'),{motoristaUid:'driver'}),
 setDoc(doc(d,'veiculos/truck'),{ativo:true}),
 setDoc(doc(d,'escalas/scale'),{status:'Ativa',motoristaUid:'driver',veiculoId:'truck',rotasIds:['rota1'],diasSemana:[1,2,3,4,5,6,7]}),
 setDoc(doc(d,'vinculos_acompanhamento/rota1'),config()),
 setDoc(doc(d,'vinculos_moradores/citizen'),{aprovado:true,moradorUid:'citizen',configuracao:config(),atendimentos:{rota1:{configuracao:config(),passagensIds:['p1']}},pontoColeta:{latitude:-1.45,longitude:-48.49}}),
 ]);
 });
});
after(async()=>{await env?.cleanup();});
test('somente motorista escalado publica posição mínima',async()=>{
 await assertSucceeds(setDoc(doc(db('driver'),'acompanhamento_publico/rota1'),payload()));
 await assertFails(setDoc(doc(db('other'),'acompanhamento_publico/rota1'),payload()));
 await assertFails(setDoc(doc(db('citizen'),'acompanhamento_publico/rota1'),payload()));
});
test('morador associado lê caminhão; outros e consultas à frota são bloqueados',async()=>{
 await assertSucceeds(getDoc(doc(db('citizen'),'acompanhamento_publico/rota1')));
 await assertFails(getDoc(doc(db('stranger'),'acompanhamento_publico/rota1')));
 await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(),'acompanhamento_publico/rota1')));
 await assertFails(getDocs(collection(db('citizen'),'acompanhamento_publico')));
});
test('início da execução chega ao morador antes da primeira posição',async()=>{
 const ref=doc(db('driver'),'execucoes_coleta/rota1');
 await assertSucceeds(setDoc(ref,execution()));
 await assertSucceeds(getDoc(doc(db('citizen'),'execucoes_coleta/rota1')));
 await assertFails(getDoc(doc(db('stranger'),'execucoes_coleta/rota1')));
 await assertFails(getDocs(collection(db('citizen'),'execucoes_coleta')));
 await assertFails(setDoc(doc(db('other'),'execucoes_coleta/rota1'),execution()));
 await assertSucceeds(updateDoc(ref,{status:'pausado',atualizadoEm:serverTimestamp()}));
});
test('morador registra apenas o próprio feedback do atendimento aprovado',async()=>{
 const feedback={moradorUid:'citizen',rotaId:'rota1',passagemId:'p1',sessaoId:'rota1_1791540000000',revisao:'rev1',resposta:'coletado',registradoEm:serverTimestamp()};
 const ref=doc(db('citizen'),'feedback_coletas/citizen:rota1_1791540000000:p1');
 await assertSucceeds(setDoc(ref,feedback));
 await assertSucceeds(getDoc(ref));
 await assertSucceeds(updateDoc(ref,{resposta:'perdeu',registradoEm:serverTimestamp()}));
 await assertFails(setDoc(doc(db('stranger'),'feedback_coletas/invasao'),{...feedback,moradorUid:'stranger'}));
 await assertFails(setDoc(doc(db('citizen'),'feedback_coletas/rua-errada'),{...feedback,passagemId:'p2'}));
 await assertFails(setDoc(doc(db('citizen'),'feedback_coletas/sessao-errada'),{...feedback,sessaoId:'inventada'}));
 await assertFails(getDocs(collection(db('citizen'),'feedback_coletas')));
});
test('associação não é gravável pelo próprio morador ou motorista',async()=>{
 await assertFails(setDoc(doc(db('citizen'),'vinculos_moradores/citizen'),{aprovado:true,moradorUid:'citizen'}));
 await assertFails(updateDoc(doc(db('driver'),'vinculos_acompanhamento/rota1'),{habilitado:true}));
 await assertSucceeds(getDoc(doc(db('citizen'),'vinculos_moradores/citizen')));
 await assertFails(getDoc(doc(db('stranger'),'vinculos_moradores/citizen')));
});
test('associação exige administrador com confirmação recente',async()=>{
 await assertSucceeds(setDoc(doc(db('admin',{admin:true,auth_time:Math.floor(Date.now()/1000)}),'vinculos_acompanhamento/rota1'),config()));
 await assertFails(setDoc(doc(db('oldAdmin',{admin:true,auth_time:1}),'vinculos_acompanhamento/rota1'),config()));
});
test('posição antiga, imprecisa, rua incorreta e dados pessoais são rejeitados',async()=>{
 for (const patch of [{precisao:30},{ruaId:'vizinha'},{revisao:'old'},{sessaoId:'inventada'},
 {observadoEm:Timestamp.fromMillis(Date.now()-60000)},{email:'privado@example.com'},{latitude:91}]) {
 await assertFails(setDoc(doc(db('driver'),'acompanhamento_publico/rota1'),{...payload(),...patch}));
 }
});
test('dia de Belém e percurso de teste impedem publicação fora da escala',async()=>{
 const day=((new Date(Date.now()-3*3600000).getUTCDay()+6)%7)+1;
 await env.withSecurityRulesDisabled(async c=>{
  await updateDoc(doc(c.firestore(),'vinculos_acompanhamento/rota1'),{diasSemana:[day]});
  await updateDoc(doc(c.firestore(),'escalas/scale'),{diasSemana:[day]});
 });
 await assertSucceeds(setDoc(doc(db('driver'),'acompanhamento_publico/rota1'),payload()));
 const otherDay=(day%7)+1;
 await env.withSecurityRulesDisabled(async c=>{
  await updateDoc(doc(c.firestore(),'vinculos_acompanhamento/rota1'),{diasSemana:[otherDay]});
  await updateDoc(doc(c.firestore(),'escalas/scale'),{diasSemana:[otherDay]});
 });
 await assertFails(setDoc(doc(db('driver'),'acompanhamento_publico/rota1'),payload()));
 await env.withSecurityRulesDisabled(async c=>{
  await updateDoc(doc(c.firestore(),'vinculos_acompanhamento/rota1'),{diasSemana:[1,2,3,4,5,6,7],somenteTeste:true});
  await updateDoc(doc(c.firestore(),'escalas/scale'),{diasSemana:[1,2,3,4,5,6,7]});
 });
 await assertFails(setDoc(doc(db('driver'),'acompanhamento_publico/rota1'),payload()));
 await env.withSecurityRulesDisabled(c=>updateDoc(doc(c.firestore(),'vinculos_acompanhamento/rota1'),{somenteTeste:false}));
});
test('mudar ponto, suspender escala ou revisão retira acesso do morador',async()=>{
 await env.withSecurityRulesDisabled(c=>updateDoc(doc(c.firestore(),'usuarios/citizen'),{'endereco.pontoColeta.latitude':-1.44}));
 await assertFails(getDoc(doc(db('citizen'),'acompanhamento_publico/rota1')));
 await env.withSecurityRulesDisabled(c=>updateDoc(doc(c.firestore(),'usuarios/citizen'),{'endereco.pontoColeta.latitude':-1.45}));
 await env.withSecurityRulesDisabled(c=>updateDoc(doc(c.firestore(),'escalas/scale'),{status:'Cancelada'}));
 await assertFails(getDoc(doc(db('citizen'),'acompanhamento_publico/rota1')));
 await assertFails(setDoc(doc(db('driver'),'acompanhamento_publico/rota1'),payload()));
 await env.withSecurityRulesDisabled(c=>updateDoc(doc(c.firestore(),'escalas/scale'),{status:'Ativa'}));
 await env.withSecurityRulesDisabled(c=>updateDoc(doc(c.firestore(),'vinculos_acompanhamento/rota1'),{revisao:'rev2'}));
 await assertFails(getDoc(doc(db('citizen'),'acompanhamento_publico/rota1')));
});


test('várias linhas: lê o calendário também fora do dia, sem acesso a terceiros', async()=> {
 const days=[1,2,3,4,5,6,7];
 const cfg={...config(),revisao:'rev3',diasSemana:days};
 await env.withSecurityRulesDisabled(async c=>{
  const d=c.firestore();
  await setDoc(doc(d,'vinculos_acompanhamento/rota1'),cfg);
  await updateDoc(doc(d,'vinculos_moradores/citizen'),{configuracao:{...cfg,publicId:'outra'},atendimentos:{rota1:{configuracao:cfg,passagensIds:['p1']}}});
  await setDoc(doc(d,'programacao_pontos/rota1'),{linhaNome:'LINHA-01',revisao:'rev3',diasSemana:days,validoAte:cfg.validoAte});
 });
 await assertSucceeds(getDoc(doc(db('citizen'),'programacao_pontos/rota1')));
 await assertFails(getDoc(doc(db('stranger'),'programacao_pontos/rota1')));
 await assertFails(getDocs(collection(db('citizen'),'programacao_pontos')));
 await assertFails(updateDoc(doc(db('citizen'),'programacao_pontos/rota1'),{diasSemana:[2]}));
 await env.withSecurityRulesDisabled(c=>updateDoc(doc(c.firestore(),'escalas/scale'),{status:'Cancelada'}));
 await assertFails(getDoc(doc(db('citizen'),'programacao_pontos/rota1')));
 await env.withSecurityRulesDisabled(c=>updateDoc(doc(c.firestore(),'escalas/scale'),{status:'Ativa'}));
 await env.withSecurityRulesDisabled(c=>updateDoc(doc(c.firestore(),'usuarios/citizen'),{'endereco.pontoColeta.latitude':-1.44}));
 await assertFails(getDoc(doc(db('citizen'),'programacao_pontos/rota1')));
});

test('calendário fora do dia e escrita administrativa coerente com a escala',async()=>{
 const day=((new Date(Date.now()-3*3600000).getUTCDay()+6)%7)+1;
 const days=[day%7+1]; const cfg={...config(),diasSemana:days,revisao:'rev4'};
 await env.withSecurityRulesDisabled(async c=>{
  const d=c.firestore();
  await updateDoc(doc(d,'usuarios/citizen'),{'endereco.pontoColeta.latitude':-1.45});
  await updateDoc(doc(d,'escalas/scale'),{diasSemana:days,status:'Ativa'});
  await setDoc(doc(d,'vinculos_acompanhamento/rota1'),cfg);
  await updateDoc(doc(d,'vinculos_moradores/citizen'),{atendimentos:{rota1:{configuracao:cfg,passagensIds:['p1']}}});
 });
 const admin=db('admin',{admin:true,auth_time:Math.floor(Date.now()/1000)});
 await assertSucceeds(setDoc(doc(admin,'programacao_pontos/rota1'),{linhaNome:'LINHA-01',revisao:'rev4',diasSemana:days,validoAte:cfg.validoAte}));
 await assertSucceeds(getDoc(doc(db('citizen'),'programacao_pontos/rota1')));
 await assertFails(setDoc(doc(db('driver'),'acompanhamento_publico/rota1'),{...payload(),revisao:'rev4'}));
 await assertFails(updateDoc(doc(admin,'programacao_pontos/rota1'),{diasSemana:[day]}));
 await assertFails(updateDoc(doc(admin,'programacao_pontos/rota1'),{motoristaUid:'driver'}));
});
