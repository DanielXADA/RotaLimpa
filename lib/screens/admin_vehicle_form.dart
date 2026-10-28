import 'package:flutter/material.dart';
import '../models/admin_insights.dart';
import '../services/admin_vehicle_service.dart';

class AdminVehicleForm extends StatefulWidget {
  const AdminVehicleForm({super.key, this.vehicle});
  final AdminRecord? vehicle;
  @override
  State<AdminVehicleForm> createState() => _AdminVehicleFormState();
}

class _AdminVehicleFormState extends State<AdminVehicleForm> {
  final name = TextEditingController(),
      plate = TextEditingController(),
      model = TextEditingController(),
      capacity = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    final data = widget.vehicle?.data;
    name.text = (data?['nome'] ?? '').toString();
    plate.text = (data?['placa'] ?? '').toString();
    model.text = (data?['modelo'] ?? '').toString();
    capacity.text = (data?['capacidade'] ?? '').toString();
  }

  @override
  void dispose() {
    name.dispose();
    plate.dispose();
    model.dispose();
    capacity.dispose();
    super.dispose();
  }

  Future<void> save() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final details = AdminVehicleDetails(
        name: name.text,
        plate: plate.text,
        model: model.text,
        capacity: capacity.text,
      );
      await AdminVehicleService().save(details, id: widget.vehicle?.id);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is FormatException
              ? e.message
              : e is StateError
              ? e.message.toString()
              : 'Não foi possível salvar. Confira a conexão e as permissões.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.vehicle == null ? 'Cadastrar veículo' : 'Detalhes do veículo',
    ),
    content: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              enabled: !busy && widget.vehicle == null,
              decoration: const InputDecoration(
                labelText: 'Nome do veículo',
                helperText: 'Identificação usada nas escalas e no GPS',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: plate,
              enabled: !busy,
              decoration: const InputDecoration(labelText: 'Placa (opcional)'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: model,
              enabled: !busy,
              decoration: const InputDecoration(labelText: 'Modelo (opcional)'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: capacity,
              enabled: !busy,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Capacidade em toneladas (opcional)',
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Cadastrar ou atualizar os detalhes não atribui uma rota nem modifica a escala do caminhão.',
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
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Voltar'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: Text(busy ? 'Salvando…' : 'Salvar veículo'),
      ),
    ],
  );
}
