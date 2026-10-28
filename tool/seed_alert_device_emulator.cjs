// Synthetic fixtures ONLY. No production credentials, endpoints, or user data.
const {createRequire}=require('node:module');
const path=require('node:path');
const requireTest=createRequire(path.resolve(__dirname,'../test/firebase/package.json'));
const projectId='demo-rotalimpa-device';
process.env.FIRESTORE_EMULATOR_HOST='127.0.0.1:8085';
process.env.FIREBASE_AUTH_EMULATOR_HOST='127.0.0.1:9099';
const {initializeApp}=requireTest('firebase-admin/app');
const {getAuth}=requireTest('firebase-admin/auth');
const {getFirestore,Timestamp}=requireTest('firebase-admin/firestore');
(async()=>{
 const app=initializeApp({projectId});
 if(!app.options.projectId.startsWith('demo-'))throw Error('Only demo projects allowed');
 const auth=getAuth(app),db=getFirestore(app);
 if(process.argv.includes('--verify')||process.argv.includes('--verify-daily')){
  const [event,sample,feedback]=await Promise.all([
   db.doc('execucoes_coleta/validation-route').get(),
   db.doc('acompanhamento_publico/validation-route').get(),
   db.collection('feedback_coletas').where('moradorUid','==','validation-resident').get(),
  ]);
  const e=event.data(),s=sample.data();
  if(e?.status!=='concluido'||s?.sessaoId!==e?.sessaoId)throw Error('Public session not completed consistently');
  const answers=feedback.docs.map(d=>d.data()).filter(d=>d.sessaoId===e.sessaoId);
  if(answers.length!==1||answers[0].rotaId!=='validation-route'||answers[0].passagemId!=='test-pass'||answers[0].resposta!=='coletado'||!answers[0].registradoEm)throw Error('Feedback not confirmed on emulator');
  const result={checkedAt:new Date().toISOString(),projectId,emulatorOnly:true,publicSessionCompleted:true,
   feedbackConfirmed:true,feedbackDocumentsForSession:answers.length,productionWrites:false};
  if(process.argv.includes('--verify-daily')){
   const day=new Date(Date.now()-3*3600000).toISOString().slice(0,10);
   const [daily,lock,active,pings,histories]=await Promise.all([
    db.doc('execucoes_diarias/validation-route_'+day).get(),db.doc('escalas/validation-scale/controle/execucao').get(),
    db.doc('veiculos_ativos/Caminhão fictício').get(),db.collection('telemetria_pings').where('motoristaUid','==','validation-driver').get(),
    db.collection('historico_rotas').where('rotaId','==','validation-route').get(),
   ]);
   const d=daily.data(),l=lock.data();
   if(d?.status!=='concluido'||l?.status!=='concluido'||d.sessaoId!==e.sessaoId||d.reciboId!==l.reciboId||active.exists)throw Error('Daily execution, mutex or active vehicle inconsistent');
   const receipt=await db.doc('historico_rotas/'+d.reciboId).get();
   const personal=await db.doc('usuarios/validation-driver/historico_rotas/'+d.reciboId.slice('validation-driver_'.length)).get();
   if(!personal.exists||personal.data()?.progresso!==1||receipt.data()?.totalPontos!==5||pings.size!==5||histories.size!==1)throw Error('History or telemetry incomplete or duplicated');
   Object.assign(result,{dailyExecutionCompleted:true,mutexCompleted:true,globalAndPersonalHistory:true,historyCount:histories.size,telemetryPoints:pings.size,activeVehicleRemoved:true});
  }
  const reportFile=process.argv.includes('--verify-daily')?'daily-integrated-emulator-result.json':'alert-firebase-emulator-result.json';
  require('node:fs').writeFileSync(path.resolve(__dirname,'../build/'+reportFile),JSON.stringify(result,null,2));
  console.log(JSON.stringify(result));await app.delete();return;
 }
 for(const role of ['driver','resident']){
  const uid='validation-'+role;
  try{await auth.createUser({uid,email:role+'@alerts.example.test',password:'EmulatorOnly-NotARealSecret-123'});}
  catch(e){if(e.code!=='auth/uid-already-exists')throw e;}
 }
 const id='validation-route',pickup={latitude:-1.45,longitude:-48.497,precisao:3};
 const points=[{latitude:-1.45,longitude:-48.5},{latitude:-1.45,longitude:-48.49}];
 const cfg={rotaId:id,publicId:id,motoristaUid:'validation-driver',escalaId:'validation-scale',veiculoId:'validation-truck',
  linhaNome:'SIMULAÇÃO — linha fictícia',habilitado:true,catalogoAprovado:true,somenteTeste:false,revisao:'test-v1',
  diasSemana:[1,2,3,4,5,6,7],validoDe:Timestamp.fromMillis(Date.now()-3600000),validoAte:Timestamp.fromMillis(Date.now()+86400000),
  passagensPermitidas:{'test-pass':'test-street'},moradores:{'validation-resident':true},
  passagens:[{id:'test-pass',ruaId:'test-street',coletando:true,ladoColeta:'ambos',pontos:points}],
  ruasReferencia:[{id:'test-street',pontos:points}],
  cobertura:{sudoeste:{latitude:-1.46,longitude:-48.51},nordeste:{latitude:-1.44,longitude:-48.48}}};
 const docs={
  'usuarios/validation-driver':{tipo:'motorista',nome:'Motorista fictício',email:'driver@alerts.example.test',fonteEscalas:'uid',escalaAtualId:'validation-scale',ativo:true},
  'usuarios/validation-resident':{tipo:'morador',nome:'Morador fictício',email:'resident@alerts.example.test',endereco:{pontoColeta:pickup}},
  'veiculos/validation-truck':{nome:'Caminhão fictício',ativo:true},
  'rotas/validation-route':{motoristaUid:'validation-driver',emailMotorista:'driver@alerts.example.test',veiculo:'Caminhão fictício',escalaId:'validation-scale'},
  'escalas/validation-scale':{status:'Ativa',motoristaUid:'validation-driver',emailRegistro:'driver@alerts.example.test',veiculoId:'validation-truck',rotasIds:[id],diasSemana:cfg.diasSemana},
  'vinculos_acompanhamento/validation-route':cfg,
  'vinculos_moradores/validation-resident':{aprovado:true,moradorUid:'validation-resident',configuracao:cfg,pontoColeta:pickup,passagemId:'test-pass',atendimentos:{[id]:{configuracao:cfg,passagensIds:['test-pass']}}},
 };
 const batch=db.batch();for(const [p,data]of Object.entries(docs))batch.set(db.doc(p),data);await batch.commit();
 console.log(JSON.stringify({projectId,emulatorOnly:true,syntheticDocuments:Object.keys(docs).length,roles:['driver','resident']}));
 await app.delete();
})().catch(e=>{console.error(e.message);process.exitCode=1;});
