"""Preparar no Cloud Shell. --publish somente após aprovação da publicação desta etapa."""
import argparse,base64,hashlib,json,pathlib,subprocess,urllib.request
parser=argparse.ArgumentParser()
parser.add_argument('--publish',action='store_true')
a=parser.parse_args()
token=subprocess.check_output(['gcloud','auth','print-access-token'],text=True).strip()
root='https://firebaserules.googleapis.com/v1/'
def api(path,method='GET',body=None):
 req=urllib.request.Request(root+path,data=None if body is None else json.dumps(body).encode(),method=method,headers={'Authorization':'Bearer '+token,'Content-Type':'application/json'})
 with urllib.request.urlopen(req,timeout=60) as r:return json.load(r)
release='projects/rota-limpa-gps/releases/cloud.firestore'
expected='projects/rota-limpa-gps/rulesets/ec2d9e03-2c02-4704-8b2d-5a8f2033db1a'
assert api(release)['rulesetName']==expected,'As regras atuais mudaram. Reavaliar a candidata.'
current=api(expected)['source']['files'][0]['content']
assert hashlib.sha256(current.encode()).hexdigest()=='80d2c14d2793f5dedce8d5b7675e875a324ea54515778c1f7794ccc3f29c4c25','Base inesperada.'
base=api('projects/rota-limpa-gps/rulesets/cf8d5923-112d-41ef-b9f5-81e1df95d9cf')['source']['files'][0]['content']
addition=pathlib.Path('/tmp/rotalimpa-pickup-program.patch.rules').read_text()
marker='match /databases/{database}/documents {'
assert base.count(marker)==1
candidate=base.replace(marker,marker+'\n'+addition,1)
checked=api('projects/rota-limpa-gps:test','POST',{'source':{'files':[{'name':'firestore.rules','content':candidate}]},'testSuite':{'testCases':[]}})
assert not checked.get('issues'),json.dumps(checked.get('issues'))
print('Programacao por ponto: compilacao verificada.')
print('Candidata SHA256:',hashlib.sha256(candidate.encode()).hexdigest())
if not a.publish:
 print('Publicacao nao executada. Aguardando confirmacao.')
 raise SystemExit()
created=api('projects/rota-limpa-gps/rulesets','POST',{'source':{'files':[{'name':'firestore.rules','content':candidate}]}})
assert api(release)['rulesetName']==expected,'Base alterada durante preparacao.'
api(release,'PATCH',{'release':{'name':release,'rulesetName':created['name']}})
assert api(release)['rulesetName']==created['name']
print('Programacao por ponto: regras publicadas e verificadas.',created['name'])
