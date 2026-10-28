"""Conferir ou autorizar a conta administrativa pelo Firebase Admin SDK.
Executar em ambiente confiável autenticado. Sem --apply, apenas consulta.
"""
import argparse
import json
import firebase_admin
from firebase_admin import auth

PROJECT = 'rota-limpa-gps'
EMAIL = 'edu.ardocastro2705@gmail.com'
parser = argparse.ArgumentParser()
parser.add_argument('--apply', action='store_true')
args = parser.parse_args()
app = firebase_admin.initialize_app(options={'projectId': PROJECT})
user = auth.get_user_by_email(EMAIL, app=app)
if user.email != EMAIL or user.disabled:
    raise SystemExit('Conta divergente ou desativada; nenhuma alteração feita.')
claims = dict(user.custom_claims or {})
print(json.dumps({'project': PROJECT, 'email': user.email, 'uid': user.uid,
                  'adminAtual': claims.get('admin', False)}, ensure_ascii=False))
if args.apply:
    claims['admin'] = True
    auth.set_custom_user_claims(user.uid, claims, app=app)
    confirmed = auth.get_user(user.uid, app=app)
    if not confirmed.custom_claims or confirmed.custom_claims.get('admin') is not True:
        raise SystemExit('Permissão não confirmada.')
    print('Permissão administrativa confirmada. Entre novamente no painel.')
else:
    print('Somente conferência. Nenhuma permissão alterada.')