import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

Future<bool> confirmAdminAction(
  BuildContext context, {
  required String title,
  required String detail,
  String? confirmationText,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AdminConfirmation(
        title: title,
        detail: detail,
        confirmationText: confirmationText,
      ),
    ) ==
    true;

class _AdminConfirmation extends StatefulWidget {
  const _AdminConfirmation({
    required this.title,
    required this.detail,
    this.confirmationText,
  });
  final String title, detail;
  final String? confirmationText;
  @override
  State<_AdminConfirmation> createState() => _AdminConfirmationState();
}

class _AdminConfirmationState extends State<_AdminConfirmation> {
  final password = TextEditingController();
  final typedName = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    password.clear();
    password.dispose();
    typedName.dispose();
    super.dispose();
  }

  Future<void> verify() async {
    if (busy) return;
    if (widget.confirmationText != null &&
        typedName.text.trim() != widget.confirmationText) {
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null || password.text.isEmpty) {
      setState(
        () => error = 'Informe a senha da conta administrativa conectada.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final policy = await FirebaseFirestore.instance
          .doc('configuracao_administrativa/seguranca')
          .get(const GetOptions(source: Source.server));
      if (policy.data()?['versao'] != 1) {
        throw StateError('Proteção pendente de publicação.');
      }
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(
          email: user.email!,
          password: password.text,
        ),
      );
      password.clear();
      final token = await user.getIdTokenResult(true);
      if (FirebaseAuth.instance.currentUser?.uid != user.uid ||
          token.claims?['admin'] != true) {
        throw StateError('Esta conta não possui permissão administrativa.');
      }
      if (mounted) Navigator.pop(context, true);
    } on FirebaseAuthException catch (e) {
      password.clear();
      if (mounted) {
        setState(
          () => error = switch (e.code) {
            'wrong-password' || 'invalid-credential' =>
              'Senha incorreta. A alteração não foi confirmada.',
            'too-many-requests' =>
              'Muitas tentativas. Aguarde antes de tentar novamente.',
            'network-request-failed' =>
              'Não foi possível confirmar a senha. Confira a conexão.',
            _ => 'Não foi possível confirmar esta conta administrativa.',
          },
        );
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        setState(
          () => error = e.code == 'permission-denied'
              ? 'A proteção administrativa ainda precisa ser publicada no Firebase. Nenhuma alteração foi realizada.'
              : 'Não foi possível consultar a proteção administrativa. Confira a conexão.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is StateError
              ? 'A proteção administrativa ainda precisa ser publicada no Firebase. Nenhuma alteração foi realizada.'
              : 'A autorização administrativa não pôde ser confirmada.',
        );
      }
    } finally {
      password.clear();
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.detail),
              if (widget.confirmationText != null) ...[
                const SizedBox(height: 16),
                Text('Digite exatamente: ${widget.confirmationText}'),
                TextField(
                  controller: typedName,
                  enabled: !busy,
                  autocorrect: false,
                  enableSuggestions: false,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Nome do cadastro',
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const Text(
                'Confirme com a senha da sua conta administrativa. A senha é validada pelo Firebase e não é salva no cadastro.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: password,
                enabled: !busy,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Senha administrativa',
                ),
                onSubmitted: (_) => verify(),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context, false),
          child: const Text('Voltar'),
        ),
        FilledButton(
          onPressed:
              busy ||
                  (widget.confirmationText != null &&
                      typedName.text.trim() != widget.confirmationText)
              ? null
              : verify,
          style: widget.confirmationText == null
              ? null
              : FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
          child: Text(
            busy
                ? 'Confirmando…'
                : widget.confirmationText != null
                ? 'Excluir definitivamente'
                : 'Confirmar alteração',
          ),
        ),
      ],
    ),
  );
}
