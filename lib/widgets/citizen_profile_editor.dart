import 'package:flutter/material.dart';

/// Controllers live until the dialog's exit animation has finished.
class CitizenProfileEditor extends StatefulWidget {
  const CitizenProfileEditor({
    super.key,
    required this.name,
    required this.phone,
    required this.save,
  });
  final String name, phone;
  final Future<void> Function(String name, String phone) save;
  @override
  State<CitizenProfileEditor> createState() => _EditorState();
}

class _EditorState extends State<CitizenProfileEditor> {
  late final name = TextEditingController(text: widget.name),
      phone = TextEditingController(text: widget.phone);
  bool saving = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: AlertDialog(
      title: const Text('Editar meus dados'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              enabled: !saving,
              decoration: const InputDecoration(labelText: 'Nome completo'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              enabled: !saving,
              decoration: const InputDecoration(labelText: 'Telefone com DDD'),
            ),
            const SizedBox(height: 12),
            const Text(
              'O e-mail de acesso e o ponto de coleta são mantidos. Revise seu ponto pela opção correspondente no perfil.',
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: saving
              ? null
              : () async {
                  final digits = phone.text.replaceAll(RegExp(r'\D'), '');
                  if (name.text.trim().split(RegExp(r'\s+')).length < 2 ||
                      name.text.trim().length < 5 ||
                      digits.length < 10 ||
                      digits.length > 11) {
                    setState(
                      () => error =
                          'Informe nome e sobrenome e um telefone com DDD.',
                    );
                    return;
                  }
                  setState(() {
                    saving = true;
                    error = null;
                  });
                  try {
                    await widget.save(name.text.trim(), digits);
                    if (context.mounted) Navigator.pop(context);
                  } catch (_) {
                    if (mounted) {
                      setState(() {
                        saving = false;
                        error =
                            'Não confirmamos o salvamento. Confira a conexão e tente novamente.';
                      });
                    }
                  }
                },
          child: Text(saving ? 'Salvando…' : 'Salvar alterações'),
        ),
      ],
    ),
  );
}
