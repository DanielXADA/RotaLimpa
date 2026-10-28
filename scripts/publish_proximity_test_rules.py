import hashlib, json, pathlib, subprocess, urllib.request
PROJECT = 'rota-limpa-gps'
FRAGMENT = "    // Controlled map tests: only administration writes; only the named participant reads.\n    match /testes_proximidade/{id} {\n      allow get: if admin() || (signedIn() && resource.data.participanteUid == request.auth.uid);\n      allow list: if admin();\n      allow create, update: if admin()\n        && request.resource.data.keys().hasAll(['percursoId','participanteUid','curso','sessaoId','status','latitude','longitude','distancia','atualizadoEm'])\n        && request.resource.data.keys().hasOnly(['percursoId','participanteUid','curso','sessaoId','status','latitude','longitude','distancia','atualizadoEm'])\n        && request.resource.data.percursoId is string && request.resource.data.percursoId.size() > 0 && request.resource.data.percursoId.size() <= 128\n        && request.resource.data.participanteUid is string && request.resource.data.participanteUid.size() > 0\n        && get(/databases/$(database)/documents/usuarios/$(request.resource.data.participanteUid)).data.tipo in ['cidadao','morador']\n        && request.resource.data.curso is map\n        && request.resource.data.curso.keys().hasAll(['bairro','tempoEstimado','pontos','ruasVizinhas','catalogoConferido','somenteTeste','liberadoOperacao'])\n        && request.resource.data.curso.keys().hasOnly(['bairro','tempoEstimado','pontos','ruasVizinhas','catalogoConferido','somenteTeste','liberadoOperacao'])\n        && request.resource.data.curso.bairro is string && request.resource.data.curso.bairro.size() > 0 && request.resource.data.curso.bairro.size() <= 100\n        && request.resource.data.curso.pontos is list && request.resource.data.curso.pontos.size() >= 2 && request.resource.data.curso.pontos.size() <= 400\n        && request.resource.data.curso.ruasVizinhas is list && request.resource.data.curso.ruasVizinhas.size() <= 12\n        && request.resource.data.curso.somenteTeste == true && request.resource.data.curso.catalogoConferido == true && request.resource.data.curso.liberadoOperacao == false\n        && request.resource.data.sessaoId is string && request.resource.data.sessaoId.size() > 0 && request.resource.data.sessaoId.size() <= 128\n        && request.resource.data.status in ['coletando','pausado','concluido']\n        && request.resource.data.latitude is number && request.resource.data.latitude >= -90 && request.resource.data.latitude <= 90\n        && request.resource.data.longitude is number && request.resource.data.longitude >= -180 && request.resource.data.longitude <= 180\n        && request.resource.data.distancia is number && request.resource.data.distancia >= 0 && request.resource.data.distancia <= 10000\n        && request.resource.data.atualizadoEm == request.time\n        && (!exists(/databases/$(database)/documents/testes_proximidade/$(id)) ||\n          (request.resource.data.participanteUid == resource.data.participanteUid && request.resource.data.percursoId == resource.data.percursoId && request.resource.data.curso == resource.data.curso));\n      allow delete: if false;\n    }\n"
token = subprocess.check_output(['gcloud','auth','print-access-token'], text=True).strip()
def api(path, method='GET', body=None):
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request('https://firebaserules.googleapis.com/v1/'+path, data=data, method=method, headers={'Authorization':'Bearer '+token, 'Content-Type':'application/json'})
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)
release_path = 'projects/'+PROJECT+'/releases/cloud.firestore'
release = api(release_path)
base_name = release['rulesetName']
files = api(base_name)['source']['files']
assert len(files)==1, 'Fonte inesperada; nenhuma regra publicada.'
base = files[0]['content']
assert 'function admin()' in base and 'function signedIn()' in base
assert 'match /testes_proximidade/' not in base, 'Canal ja existe; revisar antes de publicar.'
needle = '    match /cronogramas_publicos/{id} {'
assert base.count(needle)==1, 'Ponto de insercao inesperado.'
candidate = base.replace(needle, FRAGMENT+needle, 1)
pathlib.Path('rotalimpa-proximidade-base.rules').write_text(base, encoding='utf-8')
pathlib.Path('rotalimpa-proximidade-candidate.rules').write_text(candidate, encoding='utf-8')
pathlib.Path('rotalimpa-proximidade-release.json').write_text(json.dumps(release, indent=2), encoding='utf-8')
print('ROTALIMPA_BASE_RULESET='+base_name)
print('ROTALIMPA_BASE_SHA256='+hashlib.sha256(base.encode()).hexdigest())
created = api('projects/'+PROJECT+'/rulesets', 'POST', {'source':{'files':[{'name':files[0]['name'],'content':candidate}]}})
assert api(release_path)['rulesetName']==base_name, 'Regras alteradas durante a preparacao; publicacao interrompida.'
api(release_path, 'PATCH', {'release': {'name':release_path,'rulesetName':created['name']}})
assert api(release_path)['rulesetName']==created['name'], 'Confirmacao de publicacao falhou.'
print('ROTALIMPA_TEST_RULES_PUBLISHED='+created['name'])
print('ROTALIMPA_TEST_SHA256='+hashlib.sha256(candidate.encode()).hexdigest())
