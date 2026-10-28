"""Cloud Shell: compile an additive patch against the live rules before publication.

Upload this file and firestore.fleet-plans.patch.rules to the same folder.
Run without flags to inspect the base/candidate hashes; publish only with approval
and --publish --expected-base-sha256 HASH printed in the preparation step.
"""
import argparse
import hashlib
import json
import pathlib
import subprocess
import urllib.request

parser = argparse.ArgumentParser()
parser.add_argument('--publish', action='store_true')
parser.add_argument('--expected-base-sha256')
args = parser.parse_args()
token = subprocess.check_output(['gcloud', 'auth', 'print-access-token'], text=True).strip()
root = 'https://firebaserules.googleapis.com/v1/'


def api(path, method='GET', body=None):
    request = urllib.request.Request(root + path,
        data=None if body is None else json.dumps(body).encode(), method=method,
        headers={'Authorization': 'Bearer ' + token, 'Content-Type': 'application/json'})
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)


release = 'projects/rota-limpa-gps/releases/cloud.firestore'
base_name = api(release)['rulesetName']
files = api(base_name)['source']['files']
assert len(files) == 1, 'Multiple source files: review before patching.'
base = files[0]['content']
base_hash = hashlib.sha256(base.encode()).hexdigest()
assert 'match /planos_frota/' not in base, 'Fleet plan rules already exist; review them instead of appending.'
marker = 'match /databases/{database}/documents {'
assert base.count(marker) == 1, 'Unexpected rules structure.'
patch = pathlib.Path(__file__).with_name('firestore.fleet-plans.patch.rules').read_text(encoding='utf-8')
candidate = base.replace(marker, marker + '\n' + patch, 1)
source = {'files': [{'name': files[0]['name'], 'content': candidate}]}
checked = api('projects/rota-limpa-gps:test', 'POST', {'source': source, 'testSuite': {'testCases': []}})
assert not checked.get('issues'), json.dumps(checked.get('issues'))
pathlib.Path('fleet-plans-rules-before.json').write_text(json.dumps({'ruleset': base_name, 'source': files}), encoding='utf-8')
pathlib.Path('fleet-plans-candidate.rules').write_text(candidate, encoding='utf-8')
print('Compiled additive fleet-plan rules against live source.')
print('Base ruleset:', base_name)
print('Base SHA256:', base_hash)
print('Candidate SHA256:', hashlib.sha256(candidate.encode()).hexdigest())
if not args.publish:
    print('No publication performed. Review the candidate before --publish.')
    raise SystemExit()
assert args.expected_base_sha256 == base_hash, 'Live base does not match the reviewed hash.'
assert api(release)['rulesetName'] == base_name, 'Live rules changed during preparation.'
created = api('projects/rota-limpa-gps/rulesets', 'POST', {'source': source})
assert api(release)['rulesetName'] == base_name, 'Live rules changed before publication.'
api(release, 'PATCH', {'release': {'name': release, 'rulesetName': created['name']}})
assert api(release)['rulesetName'] == created['name'], 'Publication verification failed.'
print('Publication verified:', created['name'])
