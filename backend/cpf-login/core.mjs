export class LoginError extends Error {
  constructor(code='invalid-credential') { super(code); this.code=code; }
}
export function validCpf(input) {
  if (typeof input !== 'string' || !/^[0-9.\-\s]+$/.test(input)) return null;
  const cpf=input.replace(/\D/g,'');
  if(cpf.length!==11 || /^(\d)\1{10}$/.test(cpf)) return null;
  for(let n=9;n<11;n++) {
    let sum=0;for(let i=0;i<n;i++) sum+=Number(cpf[i])*(n+1-i);
    const digit=(sum*10)%11%10;if(digit!==Number(cpf[n])) return null;
  }
  return cpf;
}
export async function authenticateCpf(input, deps) {
  const cpf=validCpf(input?.cpf);
  const password=input?.password;
  if(!cpf || typeof password!=='string' || password.length<6 || password.length>4096) throw new LoginError();
  await deps.limit(cpf);
  const profiles=await deps.lookup(cpf);
  if(profiles.length!==1 || profiles[0].tipo!=='cidadao') throw new LoginError();
  const user=await deps.user(profiles[0].uid);
  if(!user.email || user.disabled || user.customClaims?.admin===true) throw new LoginError();
  const verified=await deps.verifyPassword(user.email,password);
  if(verified.uid!==user.uid) throw new LoginError();
  return {customToken:await deps.token(user.uid)};
}
