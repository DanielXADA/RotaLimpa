import {onRequest} from 'firebase-functions/v2/https';
import {defineSecret} from 'firebase-functions/params';
import {initializeApp} from 'firebase-admin/app';
import {getAuth} from 'firebase-admin/auth';
import {getFirestore} from 'firebase-admin/firestore';
import {createHmac} from 'node:crypto';
import {authenticateCpf,LoginError} from './core.mjs';
initializeApp();
const authKey=defineSecret('CPF_AUTH_API_KEY');
const rateKey=defineSecret('CPF_RATE_HMAC_KEY');
export const cpfLogin=onRequest({region:'southamerica-east1',memory:'256MiB',minInstances:0,maxInstances:2,timeoutSeconds:30,secrets:[authKey,rateKey],cors:['http://127.0.0.1:8090','http://localhost:8090']},async(req,res)=>{
 res.set('Cache-Control','no-store');
 if(req.method!=='POST') { res.status(405).json({error:'method-not-allowed'});return; }
 const db=getFirestore();const auth=getAuth();
 try {
  if(!authKey.value() || rateKey.value().length<32) throw Error('Unavailable');
  const result=await authenticateCpf(req.body,{
   limit:async(cpf)=>{
    const now=Date.now();const window=15*60*1000;
    const keys=[['cpf',cpf,5],['ip',req.ip ?? 'unknown',20]].map(([kind,value,max])=>({ref:db.collection('_cpf_login_limits').doc(createHmac('sha256',rateKey.value()).update(kind+':'+value).digest('hex')),max}));
    await db.runTransaction(async tx=>{
     const snapshots=await Promise.all(keys.map(k=>tx.get(k.ref)));
     const next=snapshots.map(s=>{const d=s.data();return d && now-d.start<window ? {start:d.start,count:d.count+1} : {start:now,count:1};});
     if(next.some((d,i)=>d.count>keys[i].max)) throw new LoginError('too-many-requests');
     keys.forEach((k,i)=>tx.set(k.ref,next[i]));
    });
   },
   lookup:async(cpf)=>{const found=await db.collection('usuarios').where('cpf','==',cpf).limit(2).get();return found.docs.map(d=>({uid:d.id,tipo:d.data().tipo}));},
   user:(uid)=>auth.getUser(uid),
   verifyPassword:async(email,password)=>{
    const response=await fetch('https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key='+encodeURIComponent(authKey.value()),{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({email,password,returnSecureToken:true}),signal:AbortSignal.timeout(8000)});
    if(!response.ok) throw new LoginError();
    const data=await response.json();return {uid:data.localId};
   },
   token:(uid)=>auth.createCustomToken(uid),
  });
  res.status(200).json(result);
 } catch(error) {
  // Não registrar corpo, CPF, senha, email ou tokens.
  const limited=error instanceof LoginError && error.code==='too-many-requests';
  res.status(limited?429:401).json({error:limited?'too-many-requests':'invalid-credential'});
 }
});
