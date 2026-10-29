import 'package:flutter/material.dart';
import '../screens/admin_confirmation_dialog.dart';
import '../services/admin_management_service.dart';

Future<bool> sendRecordToTrash(
  BuildContext context, {
  required String collection,
  required String id,
  required String name,
}) async {
  if (!await confirmAdminAction(
        context,
        title: 'Enviar à Lixeira',
        detail:
            'Excluir “$name” da lista de uso? Você poderá restaurar pela Lixeira. Escalas disponíveis serão retiradas das ofertas; uma coleta em andamento ou pausada precisa ser encerrada primeiro.',
      ) ||
      !context.mounted) {
    return false;
  }
  try {
    await AdminManagementService().moveToTrash(collection, id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enviado à Lixeira. Você pode restaurar pelo menu Lixeira.',
          ),
        ),
      );
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is StateError
                ? e.message.toString()
                : 'Não foi possível excluir. Confira a conexão e as permissões.',
          ),
        ),
      );
    }
    return false;
  }
}

class AdminTrashButton extends StatefulWidget {
  const AdminTrashButton({
    super.key,
    required this.collection,
    required this.id,
    required this.name,
    this.compact = false,
    this.onDeleted,
  });
  final String collection, id, name;
  final bool compact;
  final VoidCallback? onDeleted;
  @override
  State<AdminTrashButton> createState() => _AdminTrashButtonState();
}

class _AdminTrashButtonState extends State<AdminTrashButton> {
  bool busy = false;
  Future<void> remove() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (await sendRecordToTrash(
        context,
        collection: widget.collection,
        id: widget.id,
        name: widget.name,
      )) {
        widget.onDeleted?.call();
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => widget.compact
      ? IconButton(
          tooltip: 'Excluir — enviar à Lixeira',
          onPressed: busy ? null : remove,
          icon: const Icon(Icons.delete_outline),
        )
      : TextButton.icon(
          onPressed: busy ? null : remove,
          icon: const Icon(Icons.delete_outline),
          label: Text(busy ? 'Excluindo…' : 'Excluir'),
        );
}
