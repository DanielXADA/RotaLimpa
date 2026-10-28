"""Prepara só um rascunho com cadastros conferidos; nunca ativa nem libera percurso."""
import json,math,subprocess,urllib.request,urllib.error,urllib.parse
PROJECT='rota-limpa-gps'
root=f'https://firestore.googleapis.com/v1/projects/{PROJECT}/databases/(default)/documents'
prefix=f'projects/{PROJECT}/databases/(default)/documents/'
token=subprocess.check_output(['gcloud','auth','print-access-token'],text=True).strip()
def api(path,body=None):
 req=urllib.request.Request(root+path,data=None if body is None else json.dumps(body).encode(),headers={'Authorization':'Bearer '+token,'Content-Type':'application/json'})
 with urllib.request.urlopen(req,timeout=30) as response:return json.load(response)
def decode(v):
 if 'stringValue' in v:return v['stringValue']
 if 'booleanValue' in v:return v['booleanValue']
 if 'integerValue' in v:return int(v['integerValue'])
 if 'doubleValue' in v:return v['doubleValue']
 if 'arrayValue' in v:return [decode(x) for x in v['arrayValue'].get('values',[])]
 if 'mapValue' in v:return {k:decode(x) for k,x in v['mapValue'].get('fields',{}).items()}
 return None
def encode(v):
 if isinstance(v,bool):return {'booleanValue':v}
 if isinstance(v,int):return {'integerValue':str(v)}
 if isinstance(v,str):return {'stringValue':v}
 if isinstance(v,list):return {'arrayValue':{'values':[encode(x) for x in v]}}
 if isinstance(v,dict):return {'mapValue':{'fields':{k:encode(x) for k,x in v.items()}}}
 raise ValueError('Tipo não suportado no rascunho')
draft_id='escala_terminal01_linha01_caminhao05_tqs'
transaction=api(':beginTransaction',{})['transaction']
def read(path):
 doc=api('/'+path+'?'+urllib.parse.urlencode({'transaction':transaction}))
 return {k:decode(v) for k,v in doc.get('fields',{}).items()}
terminal=read('terminais/TERMINAL-01')
line=read('linhas/TERMINAL-01:LINHA-01')
driver=read('usuarios/y52c1teaYbdK0WT8hQ2vBKPU00N2')
truck=read('veiculos/caminhao_05')
current=read('escalas/escala_caminhao05_tqs')
assert terminal.get('ativo') is True and line.get('ativo') is True and line.get('terminalId')=='TERMINAL-01'
assert driver.get('terminalId')==truck.get('terminalId')=='TERMINAL-01'
assert driver.get('tipo')=='motorista' and driver.get('ativo',True) is not False and not driver.get('arquivado',False)
assert truck.get('ativo') is True and not truck.get('arquivado',False)
assert driver.get('escalaAtualId')==truck.get('escalaAtualId')=='escala_caminhao05_tqs'
assert current.get('motoristaUid')=='y52c1teaYbdK0WT8hQ2vBKPU00N2' and current.get('veiculoId')=='caminhao_05'
assert current.get('diasSemana')==[2,4,6] and current.get('turno')=='Manhã' and current.get('status')=='Ativa'
course_ids=line['percursosIds'];assert 1<=len(course_ids)<=8 and len(set(course_ids))==len(course_ids)
neighborhoods=[]
for cid in course_ids:
 assert isinstance(cid,str) and cid and '/' not in cid
 course=read('percursos/'+cid);assert not course.get('arquivado',False)
 points=course.get('pontos')
 if points is None:points=json.loads(course['pontosJson'])
 assert isinstance(points,list) and len(points)>=2
 for point in points:
  for key,limit in [('latitude',90),('longitude',180)]:
   value=point[key];assert isinstance(value,(int,float)) and not isinstance(value,bool) and math.isfinite(value) and abs(value)<=limit
 assert isinstance(course.get('bairro'),str) and course['bairro'].strip()
 assert isinstance(course.get('tempoEstimado'),str) and course['tempoEstimado'].strip()
 neighborhoods.append(course['bairro'])
stages=[{'rotaId':f'{draft_id}_etapa_{i+1}','percursoId':cid,'ordem':i+1} for i,cid in enumerate(course_ids)]
data={'terminalId':'TERMINAL-01','linhaId':'TERMINAL-01:LINHA-01','motoristaUid':current['motoristaUid'],
 'motorista':current['motorista'],'emailRegistro':current['emailRegistro'],'veiculoId':'caminhao_05',
 'turno':'Manhã','diasSemana':[2,4,6],'horarioVariavel':True,'status':'Rascunho','etapas':stages,
 'rotasIds':[s['rotaId'] for s in stages],'percursosIds':course_ids,'bairrosSequencia':neighborhoods,'veiculoNome':truck['nome']}
try:
 existing=read('escalas/'+draft_id)
 assert all(existing.get(k)==v for k,v in data.items()),'Rascunho existente diferente; revisão necessária.'
 api(':rollback',{'transaction':transaction})
 print('Rascunho existente conferido: '+draft_id)
except urllib.error.HTTPError as error:
 if error.code!=404:raise
 api(':commit',{'transaction':transaction,'writes':[{'update':{'name':prefix+'escalas/'+draft_id,'fields':{k:encode(v) for k,v in data.items()}},'currentDocument':{'exists':False},'updateTransforms':[{'fieldPath':key,'setToServerValue':'REQUEST_TIME'} for key in ['criadoEm','atualizadoEm']]}]})
 saved=api('/escalas/'+draft_id)
 assert saved['fields']['status']['stringValue']=='Rascunho'
 print('Rascunho criado e verificado: '+draft_id)
print('Escala atual preservada. Percurso de teste não liberado. Nenhuma reserva ativada.')
