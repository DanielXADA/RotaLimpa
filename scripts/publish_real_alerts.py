"""Executar no Cloud Shell autorizado. Publicar somente após confirmação desta alteração."""
import argparse, hashlib, json, pathlib, subprocess, urllib.request
PROJECT = 'rota-limpa-gps'
p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--publish', action='store_true')
args = p.parse_args()
token = subprocess.check_output(['gcloud', 'auth', 'print-access-token'], text=True).strip()
root = 'https://firebaserules.googleapis.com/v1/'
def api(path, method='GET', body=None):
    req = urllib.request.Request(root + path, data=None if body is None else json.dumps(body).encode(),
        method=method, headers={'Authorization': 'Bearer ' + token, 'Content-Type': 'application/json'})
    with urllib.request.urlopen(req, timeout=60) as response:
        return json.load(response)
release_path = 'projects/' + PROJECT + '/releases/cloud.firestore'
base_release = json.loads(pathlib.Path('/tmp/rotalimpa-real-base-release.json').read_text())
candidate = pathlib.Path('/tmp/rotalimpa-real-candidate.rules').read_text()
print('Candidate SHA256:', hashlib.sha256(candidate.encode()).hexdigest())
assert api(release_path)['rulesetName'] == base_release['rulesetName'], 'As regras atuais mudaram. Refazer revisão.'
checked = api('projects/' + PROJECT + ':test', 'POST', {'source': {'files': [{'name': 'firestore.rules', 'content': candidate}]}, 'testSuite': {'testCases': []}})
assert not checked.get('issues'), 'A compilação precisa de revisão.'
if not args.publish:
    print('Compilação verificada. Publicação não executada.')
    raise SystemExit()
created = api('projects/' + PROJECT + '/rulesets', 'POST', {'source': {'files': [{'name': 'firestore.rules', 'content': candidate}]}})
assert api(release_path)['rulesetName'] == base_release['rulesetName'], 'As regras mudaram durante a preparação.'
api(release_path, 'PATCH', {'release': {'name': release_path, 'rulesetName': created['name']}})
assert api(release_path)['rulesetName'] == created['name'], 'Não foi possível confirmar a publicação.'
print('Alertas reais: regras publicadas e verificadas.', created['name'])
