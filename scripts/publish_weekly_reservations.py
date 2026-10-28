"""Run in authorized Cloud Shell. Downloads production rules before applying only the weekly reservation patch."""
import argparse,hashlib,json,pathlib,subprocess,urllib.request
from prepare_weekly_reservations import patch
PROJECT='rota-limpa-gps'
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--publish',action='store_true')
args=parser.parse_args()
token=subprocess.check_output(['gcloud','auth','print-access-token'],text=True).strip()
def api(url,method='GET',body=None):
 request=urllib.request.Request(url,data=None if body is None else json.dumps(body).encode(),method=method,headers={'Authorization':'Bearer '+token,'Content-Type':'application/json'})
 with urllib.request.urlopen(request,timeout=60) as response: return json.load(response)
root='https://firebaserules.googleapis.com/v1/'
release_path='projects/'+PROJECT+'/releases/cloud.firestore'
release=api(root+release_path);base_name=release['rulesetName']
files=api(root+base_name)['source']['files']
assert len(files)==1,'Unexpected rules source; stopped.'
base=files[0]['content'];candidate=patch(base)
pathlib.Path('rotalimpa-weekly-base.rules').write_text(base,encoding='utf-8')
pathlib.Path('rotalimpa-weekly-candidate.rules').write_text(candidate,encoding='utf-8')
pathlib.Path('rotalimpa-weekly-release.json').write_text(json.dumps(release,indent=2),encoding='utf-8')
print('Base ruleset: '+base_name)
print('Candidate SHA256: '+hashlib.sha256(candidate.encode()).hexdigest())
if not args.publish: print('Review prepared candidate before using --publish. No publication.');raise SystemExit()
created=api(root+'projects/'+PROJECT+'/rulesets','POST',{'source':{'files':[{'name':files[0]['name'],'content':candidate}]}})
assert api(root+release_path)['rulesetName']==base_name,'Production changed during preparation; stopped.'
api(root+release_path,'PATCH',{'release':{'name':release_path,'rulesetName':created['name']}})
assert api(root+release_path)['rulesetName']==created['name'],'Publication verification failed.'
# Trusted Google OAuth credential writes a policy marker only AFTER verified rules publication.
marker='https://firestore.googleapis.com/v1/projects/'+PROJECT+'/databases/(default)/documents/configuracao_administrativa/reservas_semanais'
api(marker,'PATCH',{'fields':{'versao':{'integerValue':'1'},'ruleset':{'stringValue':created['name']}}})
verified_marker=api(marker)['fields']
assert verified_marker['versao']['integerValue']=='1' and verified_marker['ruleset']['stringValue']==created['name'],'Marker verification failed.'
print('Weekly reservation protection published: '+created['name'])
print('Weekly reservation enabled and verified: version 1')
