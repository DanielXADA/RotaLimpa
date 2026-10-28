import 'package:flutter/material.dart';
import '../services/admin_terminal_service.dart';
import 'admin_confirmation_dialog.dart';

class TerminalResourcesForm extends StatefulWidget {
  const TerminalResourcesForm({
    super.key,
    required this.service,
    required this.terminalId,
    required this.drivers,
    required this.vehicles,
  });
  final AdminTerminalService service;
  final String terminalId;
  final Map<String, String> drivers, vehicles;
  @override
  State<TerminalResourcesForm> createState() => _TerminalResourcesFormState();
}

class _TerminalResourcesFormState extends State<TerminalResourcesForm> {
  String? driverId, vehicleId, error;
  bool saving = false;
  Future<void> save() async {
    if (driverId == null || vehicleId == null) {
      setState(() => error = 'Escolha motorista e caminhão.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (!await confirmAdminAction(
        context,
        title: 'Confirmar vínculo ao terminal',
        detail:
            '${widget.terminalId}\nMotorista: ${widget.drivers[driverId]}\nCaminhão: ${widget.vehicles[vehicleId]}\nA escala, o percurso e os dias atuais serão preservados.',
      )) {
        return;
      }
      if (!mounted) return;
      await widget.service.bindResources(
        terminalId: widget.terminalId,
        driverId: driverId!,
        vehicleId: vehicleId!,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is StateError
              ? e.message.toString()
              : 'Não foi possível vincular. Confira a conexão e confirme novamente sua senha.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget selector(
    String label,
    Map<String, String> options,
    String? value,
    void Function(String?) onChanged,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: options.entries
        .map(
          (e) => DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
        )
        .toList(),
    onChanged: saving ? null : onChanged,
  );
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Vincular ao ${widget.terminalId}'),
    content: SizedBox(
      width: 560,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Selecione os cadastros. A escala e o calendário serão mantidos. Esta ação não cria nem ativa uma linha.',
            ),
            const SizedBox(height: 16),
            selector(
              'Motorista',
              widget.drivers,
              driverId,
              (v) => setState(() => driverId = v),
            ),
            const SizedBox(height: 12),
            selector(
              'Caminhão',
              widget.vehicles,
              vehicleId,
              (v) => setState(() => vehicleId = v),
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
    ),
    actions: [
      TextButton(
        onPressed: saving ? null : () => Navigator.pop(context),
        child: const Text('Voltar'),
      ),
      FilledButton(
        onPressed: saving ? null : save,
        child: Text(saving ? 'Vinculando…' : 'Confirmar vínculo'),
      ),
    ],
  );
}
