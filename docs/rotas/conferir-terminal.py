import json,urllib.request,subprocess
p='rota-limpa-gps'
token=subprocess.check_output(['gcloud','auth','print-access-token'],text=True).strip()
root='https://firestore.googleapis.com/v1/projects/'+p+'/databases/(default)/documents'
def api(path,body=None):
 r=urllib.request.Request(root+path,data=None if body is None else json.dumps(body).encode(),headers={'Authorization':'Bearer '+token,'Content-Type':'application/json'})
 with urllib.request.urlopen(r,timeout=30) as x:return json.load(x)
def query(collection,field,value):
 return api(':runQuery',{'structuredQuery':{'from':[{'collectionId':collection}],'where':{'fieldFilter':{'field':{'fieldPath':field},'op':'EQUAL','value':{'stringValue':value}}}}})
def show(rows,keys):
 for row in rows:
  d=row.get('document')
  if d:print(json.dumps({'id':d['name'].split('/')[-1],**{k:v for k,v in d.get('fields',{}).items() if k in keys}},ensure_ascii=False))
print('TERMINAL');show(query('terminais','codigo','TERMINAL-01'),['nome','codigo','ativo'])
print('MOTORISTA');show(query('usuarios','email','saobras@empresa.com'),['nome','tipo','ativo','arquivado','terminalId','escalaAtualId'])
print('CAMINHAO');show(query('veiculos','nome','Caminhão 05'),['nome','ativo','terminalId','escalaAtualId'])
