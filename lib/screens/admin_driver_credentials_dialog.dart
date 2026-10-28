import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/driver_credentials.dart';
import '../models/saved_driver_access.dart';
import '../services/driver_credential_service.dart';
import '../services/driver_badge_document.dart';
import '../core/platform/driver_badge_printer.dart';
import 'admin_confirmation_dialog.dart';

Future<void> openDriverCredentials(
  BuildContext context, {
  required String uid,
  required String name,
  String? loginId,
}) async {
  if (!await confirmAdminAction(
        context,
        title: 'Consultar credenciais do motorista',
        detail:
            'Confirme seu acesso para consultar o crachá de $name. A consulta será registrada sem expor a senha no histórico.',
      ) ||
      !context.mounted) {
    return;
  }
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) =>
        AdminDriverCredentialsDialog(uid: uid, name: name, loginId: loginId),
  );
}

class AdminDriverCredentialsDialog extends StatefulWidget {
  const AdminDriverCredentialsDialog({
    super.key,
    required this.uid,
    required this.name,
    this.loginId,
    this.service,
    this.adminSession,
    this.badgePrinter,
  });
  final String uid, name;
  final String? loginId;
  final DriverCredentialService? service;
  final Stream<String?>? adminSession;
  final DriverBadgePrinter? badgePrinter;
  @override
  State<AdminDriverCredentialsDialog> createState() =>
      _AdminDriverCredentialsDialogState();
}

class _AdminDriverCredentialsDialogState
    extends State<AdminDriverCredentialsDialog>
    with WidgetsBindingObserver {
  late final service = widget.service ?? DriverCredentialService();
  late final badgePrinter = widget.badgePrinter ?? createDriverBadgePrinter();
  final oldPassword = TextEditingController(),
      newId = TextEditingController(),
      newPassword = TextEditingController();
  SavedDriverAccess? access;
  bool busy = false,
      loading = true,
      loaded = false,
      visible = false,
      expired = false;
  String? error;
  Timer? timer;
  StreamSubscription<String?>? auth;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer(const Duration(minutes: 4), conceal);
    String? owner;
    final session =
        widget.adminSession ??
        FirebaseAuth.instance.idTokenChanges().asyncMap((user) async {
          if (user == null) return null;
          return (await user.getIdTokenResult()).claims?['admin'] == true
              ? user.uid
              : null;
        });
    auth = session.listen((uid) {
      owner ??= uid;
      if (uid == null || uid != owner) conceal();
    }, onError: (Object _) => conceal());
    load();
  }

  void conceal() {
    if (!mounted || expired) return;
    setState(() {
      expired = true;
      visible = false;
      access = null;
      oldPassword.clear();
      newPassword.clear();
    });
    if (!busy) Navigator.of(context).pop();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) conceal();
  }

  String explain(Object e) {
    if (e is StateError) return e.message.toString();
    if (e is FormatException) return e.message;
    if (e is FirebaseAuthException &&
        ['wrong-password', 'invalid-credential'].contains(e.code)) {
      return 'A senha atual não confere. Ela não foi vinculada. Se foi perdida, solicite recuperação assistida.';
    }
    return 'Não foi possível confirmar a operação. Confira a conexão e reabra as credenciais. Se houver renovação pendente, continue a mesma operação.';
  }

  Future<void> load() async {
    try {
      final saved = await service.reveal(widget.uid);
      if (!mounted || expired) return;
      setState(() {
        access = saved;
        newId.text = saved?.id ?? widget.loginId ?? '';
        loading = false;
        loaded = true;
      });
    } catch (e) {
      if (mounted && !expired) {
        setState(() {
          error = explain(e);
          loading = false;
        });
      }
    }
  }

  Future<void> perform(Future<SavedDriverAccess> Function() action) async {
    if (busy || expired) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final saved = await action();
      if (mounted && !expired) {
        setState(() {
          access = saved;
          newId.text = saved.id;
          newPassword.clear();
          oldPassword.clear();
          visible = false;
        });
      }
    } catch (e) {
      if (mounted && !expired) {
        setState(() => error = explain(e));
        // Releitura do servidor mantém a renovação recuperável visível.
        try {
          final saved = await service.reveal(widget.uid);
          if (mounted && !expired) setState(() => access = saved);
        } catch (_) {}
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
        if (expired) Navigator.of(context).pop();
      }
    }
  }

  Future<void> renew() async {
    if (!await confirmAdminAction(
          context,
          title: 'Renovar ID, senha e QR Code',
          detail:
              'A senha e o QR Code anteriores deixarão de funcionar. O motorista precisará entrar novamente. Para usar um ID diferente, atualize antes o GPSColetaRT para 1.2.5 ou superior.',
        ) ||
        !mounted ||
        expired) {
      return;
    }
    // O diálogo de confirmação pode ter deixado o aplicativo inativo.
    await perform(
      () =>
          service.renew(widget.uid, id: newId.text, password: newPassword.text),
    );
  }

  Future<void> printBadge() async {
    if (busy || expired || !badgePrinter.supported) return;
    setState(() => visible = false);
    await perform(() async {
      // Revalida no servidor para não imprimir um QR que acabou de ser renovado.
      final saved = await service.reveal(widget.uid);
      if (!mounted || expired) {
        throw StateError('Reabra a consulta para imprimir.');
      }
      if (saved == null) {
        throw StateError('Vincule a credencial atual antes de imprimir.');
      }
      if (saved.pending != null) {
        throw StateError('Conclua a renovação pendente antes de imprimir.');
      }
      final html = buildDriverBadgeHtml(name: widget.name, access: saved);
      try {
        await badgePrinter.printHtml(html);
      } catch (_) {
        throw StateError(
          'Não foi possível concluir a janela de impressão. Recarregue a plataforma e tente novamente.',
        );
      }
      return saved;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    auth?.cancel();
    access = null;
    oldPassword.clear();
    newPassword.clear();
    oldPassword.dispose();
    newPassword.dispose();
    newId.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saved = access;
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        title: const Text('Credenciais e QR Code'),
        content: SizedBox(
          width: 520,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .7,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  if (loading || busy) const LinearProgressIndicator(),
                  if (expired)
                    const Text(
                      'Consulta encerrada. Reabra e confirme seu acesso.',
                    )
                  else if (!loading && !loaded) ...[
                    const Text(
                      'A consulta não foi confirmada. Reabra as credenciais e confirme seu acesso.',
                    ),
                  ] else if (!loading && saved == null) ...[
                    const Text(
                      'As credenciais deste cadastro ainda não estão guardadas.',
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Se você conhece a senha atual, vincule-a para consultar o crachá novamente. Se ela foi perdida, solicite recuperação assistida. A senha antiga não pode ser extraída do Firebase.',
                    ),
                    if (widget.loginId != null &&
                        DriverCredentials.validId(widget.loginId!)) ...[
                      const SizedBox(height: 16),
                      SelectableText('ID atual: ${widget.loginId}'),
                      TextField(
                        controller: oldPassword,
                        enabled: !busy,
                        obscureText: true,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: const InputDecoration(
                          labelText: 'Senha atual do motorista',
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: busy
                            ? null
                            : () => perform(
                                () => service.attach(
                                  widget.uid,
                                  oldPassword.text,
                                ),
                              ),
                        icon: const Icon(Icons.link_rounded),
                        label: const Text('Vincular credencial atual'),
                      ),
                    ] else
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text(
                          'Este cadastro antigo também precisa de um ID no formato atual. Solicite recuperação assistida para emitir o novo crachá.',
                        ),
                      ),
                  ] else if (saved != null && saved.pending != null) ...[
                    const Text(
                      'Renovação pendente',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'O acesso do motorista está temporariamente bloqueado. Continue esta operação para confirmar a senha e o crachá. Não inicie outra renovação.',
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: busy
                          ? null
                          : () => perform(() => service.resume(widget.uid)),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Continuar renovação pendente'),
                    ),
                  ] else if (saved != null) ...[
                    SelectableText(
                      'ID: ${saved.id}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: busy
                          ? null
                          : () => Clipboard.setData(
                              ClipboardData(text: saved.id),
                            ),
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Copiar ID'),
                    ),
                    OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () => setState(() => visible = !visible),
                      icon: Icon(
                        visible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                      label: Text(
                        visible
                            ? 'Ocultar senha e QR Code'
                            : 'Exibir senha e QR Code',
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (badgePrinter.supported) ...[
                      FilledButton.icon(
                        onPressed: busy ? null : printBadge,
                        icon: const Icon(Icons.print_outlined),
                        label: const Text('Imprimir crachá'),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'O crachá inclui ID, senha e QR Code. Você poderá escolher a impressora ou salvar em PDF. Entregue somente ao motorista.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ] else
                      const Text(
                        'Para imprimir o crachá, abra a plataforma web.',
                      ),
                    if (visible) ...[
                      const SizedBox(height: 12),
                      SelectableText(
                        'Senha: ${saved.password}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: busy
                            ? null
                            : () => Clipboard.setData(
                                ClipboardData(text: saved.password),
                              ),
                        icon: const Icon(Icons.copy_rounded),
                        label: const Text('Copiar senha'),
                      ),
                      Center(
                        child: QrImageView(
                          data: DriverCredentials.qrPayload(
                            saved.id,
                            saved.password,
                          ),
                          size: 210,
                          semanticsLabel: 'QR Code de acesso do motorista',
                          backgroundColor: Colors.white,
                        ),
                      ),
                      const Text(
                        'Entregue o crachá somente ao motorista. O QR Code contém a credencial de acesso.',
                      ),
                    ],
                    const Divider(height: 28),
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Renovar acesso'),
                      subtitle: const Text(
                        'Gerar outra senha e, se necessário, outro ID',
                      ),
                      children: [
                        const Text(
                          'Remova a atribuição ativa e resolva as execuções pendentes antes de renovar. O histórico e o cadastro do motorista serão preservados.',
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: newId,
                          enabled: !busy,
                          maxLength: 15,
                          decoration: const InputDecoration(
                            labelText: 'ID de login',
                            helperText:
                                'Formato RL-XXXXXXXXXXXX. O ID atual pode ser mantido.',
                          ),
                        ),
                        TextButton.icon(
                          onPressed: busy
                              ? null
                              : () => setState(
                                  () => newId.text =
                                      DriverCredentials.generateId(),
                                ),
                          icon: const Icon(Icons.badge_outlined),
                          label: const Text('Gerar outro ID'),
                        ),
                        TextField(
                          controller: newPassword,
                          enabled: !busy,
                          obscureText: true,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: const InputDecoration(
                            labelText: 'Nova senha (8 caracteres)',
                            helperText:
                                'Use Gerar nova senha para evitar caracteres ambíguos.',
                          ),
                        ),
                        TextButton.icon(
                          onPressed: busy
                              ? null
                              : () => setState(
                                  () => newPassword.text =
                                      DriverCredentials.generatePassword(),
                                ),
                          icon: const Icon(Icons.password_rounded),
                          label: const Text('Gerar nova senha'),
                        ),
                        FilledButton.icon(
                          onPressed: busy ? null : renew,
                          icon: const Icon(Icons.lock_reset_rounded),
                          label: const Text('Salvar novo acesso'),
                        ),
                      ],
                    ),
                  ],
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
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }
}
