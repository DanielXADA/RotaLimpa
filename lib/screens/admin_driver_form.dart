import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'admin_confirmation_dialog.dart';
import '../models/driver_credentials.dart';
import '../services/driver_credential_service.dart';

class AdminDriverForm extends StatefulWidget {
  const AdminDriverForm({super.key, this.id, this.data});
  final String? id;
  final Map<String, dynamic>? data;
  @override
  State<AdminDriverForm> createState() => _AdminDriverFormState();
}

class _AdminDriverFormState extends State<AdminDriverForm> {
  final name = TextEditingController(),
      email = TextEditingController(),
      phone = TextEditingController(),
      password = TextEditingController();
  late final String loginId =
      widget.data?['loginId'] as String? ?? DriverCredentials.generateId();
  String? terminalId;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    name.text = '${widget.data?['nome'] ?? ''}';
    email.text =
        '${widget.data?['emailContato'] ?? widget.data?['email'] ?? ''}';
    phone.text = '${widget.data?['telefone'] ?? ''}';
    terminalId = widget.data?['terminalId']?.toString();
    if (widget.id == null) password.text = DriverCredentials.generatePassword();
  }

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    phone.dispose();
    password.clear();
    password.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    if (name.text.trim().isEmpty ||
        name.text.trim().length > 100 ||
        terminalId == null ||
        terminalId!.isEmpty ||
        (widget.id == null &&
            (!email.text.trim().contains('@') ||
                !DriverCredentials.validPin(password.text)))) {
      setState(
        () => error =
            'Informe nome e e-mail de contato válidos. Gere uma senha de oito caracteres.',
      );
      return;
    }
    if (widget.id == null &&
        (!await confirmAdminAction(
              context,
              title: 'Criar conta do motorista',
              detail:
                  'Será criada uma conta interna, sem permissões administrativas e sem escala ativa.',
            ) ||
            !mounted)) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    FirebaseApp? app;
    User? created;
    bool profileSaved = false;
    try {
      final db = FirebaseFirestore.instance;
      if (widget.id != null) {
        await db.runTransaction((tx) async {
          final ref = db.collection('usuarios').doc(widget.id);
          final current = await tx.get(ref);
          if (current.data()?['tipo'] != 'motorista') {
            throw StateError('Cadastro não é de motorista.');
          }
          final currentTerminal = current.data()?['terminalId']?.toString();
          final activeScale =
              current.data()?['escalaAtualId']?.toString() ?? '';
          if (activeScale.isNotEmpty && currentTerminal != terminalId) {
            throw StateError(
              'Conclua a escala atual antes de trocar o terminal.',
            );
          }
          tx.update(ref, {
            'nome': name.text.trim(),
            'telefone': phone.text.trim(),
            'terminalId': terminalId,
            'atualizadoEm': FieldValue.serverTimestamp(),
          });
        });
      } else {
        app = await Firebase.initializeApp(
          name: 'motorista-${DateTime.now().microsecondsSinceEpoch}',
          options: Firebase.app().options,
        );
        final secondary = FirebaseAuth.instanceFor(app: app);
        created = (await secondary.createUserWithEmailAndPassword(
          email: DriverCredentials.authEmail(loginId),
          password: password.text,
        )).user;
        if (created == null) {
          throw StateError('Não foi possível criar a conta.');
        }
        await DriverCredentialService().createProfile(
          created.uid,
          {
            'uid': created.uid,
            'nome': name.text.trim(),
            'email': created.email,
            'emailContato': email.text.trim(),
            'loginId': loginId,
            'telefone': phone.text.trim(),
            'terminalId': terminalId,
            'tipo': 'motorista',
            'ativo': true,
            'status': 'ativo',
            'fonteEscalas': 'uid',
            'escalaAtualId': '',
            'qrLoginVersao': 1,
            'criadoEm': FieldValue.serverTimestamp(),
          },
          loginId,
          password.text,
        );
        profileSaved = true;
      }
      if (mounted && widget.id == null && profileSaved) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Credenciais do motorista'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(
                  'Motorista: ${name.text.trim()}\nID: $loginId\nSenha: ${password.text}',
                ),
                const SizedBox(height: 16),
                Center(
                  child: QrImageView(
                    data: DriverCredentials.qrPayload(loginId, password.text),
                    size: 220,
                    semanticsLabel: 'QR Code de acesso do motorista',
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'As credenciais ficaram guardadas na área Credenciais e QR Code deste motorista, com acesso exclusivo aos administradores. Entregue o crachá somente ao motorista. Em caso de perda, renove a senha e o QR Code.',
                ),
              ],
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Credenciais anotadas'),
              ),
            ],
          ),
        );
      }
      if (mounted) Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        setState(
          () => error = e.code == 'email-already-in-use'
              ? 'Este e-mail já possui uma conta. Edite o cadastro existente.'
              : 'Não foi possível criar a conta. Confira os dados e a conexão.',
        );
      }
    } catch (exception) {
      if (mounted && error == null) {
        setState(
          () => error = exception is StateError
              ? exception.message.toString()
              : 'Não foi possível salvar. Confira a conexão e as permissões.',
        );
      }
    } finally {
      if (created != null && !profileSaved) {
        try {
          final saved = await FirebaseFirestore.instance
              .collection('usuarios')
              .doc(created.uid)
              .get(const GetOptions(source: Source.server));
          if (!saved.exists) {
            await created.delete();
          } else if (mounted) {
            setState(
              () => error =
                  'O cadastro existe no servidor. Reabra o motorista na lista antes de tentar criar outra conta.',
            );
          }
        } catch (_) {
          if (mounted) {
            setState(
              () => error =
                  'Não foi possível confirmar o cadastro. Confira o motorista na lista antes de tentar novamente. Nenhuma conta foi apagada sem confirmação.',
            );
          }
        }
      }
      password.clear();
      if (app != null) {
        try {
          await FirebaseAuth.instanceFor(app: app).signOut();
          await app.delete();
        } catch (_) {}
      }
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.id == null ? 'Novo motorista' : 'Editar motorista'),
    content: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              enabled: !busy,
              maxLength: 100,
              decoration: const InputDecoration(labelText: 'Nome'),
            ),
            TextField(
              controller: email,
              enabled: !busy && widget.id == null,
              decoration: const InputDecoration(labelText: 'E-mail de contato'),
            ),
            TextField(
              controller: phone,
              enabled: !busy,
              decoration: const InputDecoration(labelText: 'Telefone'),
            ),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('terminais')
                  .where('ativo', isEqualTo: true)
                  .snapshots(),
              builder: (context, snapshot) {
                final terminals = snapshot.data?.docs ?? const [];
                return DropdownButtonFormField<String>(
                  initialValue: terminals.any((item) => item.id == terminalId)
                      ? terminalId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Terminal de trabalho',
                    helperText:
                        'As escalas disponíveis serão as deste terminal.',
                  ),
                  items: [
                    for (final terminal in terminals)
                      DropdownMenuItem(
                        value: terminal.id,
                        child: Text(
                          terminal.data()['nome']?.toString() ?? terminal.id,
                        ),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (value) => setState(() => terminalId = value),
                );
              },
            ),
            if (widget.id != null && widget.data?['loginId'] != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: SelectableText('ID de login: $loginId'),
              ),
            if (widget.id == null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: SelectableText('ID de login: $loginId'),
              ),
              TextField(
                controller: password,
                enabled: !busy,
                readOnly: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Senha inicial gerada (8 caracteres)',
                  helperText: 'Letras e números sem caracteres ambíguos',
                ),
              ),
            ],
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Voltar'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: Text(busy ? 'Salvando…' : 'Salvar'),
      ),
    ],
  );
}
