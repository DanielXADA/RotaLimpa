import 'package:flutter/material.dart';

import '../models/driver_shift_configuration.dart';
import '../screens/admin_confirmation_dialog.dart';
import '../services/driver_shift_configuration_service.dart';

class AdminShiftSettings extends StatefulWidget {
  const AdminShiftSettings({super.key, this.service});
  final DriverShiftConfigurationService? service;

  @override
  State<AdminShiftSettings> createState() => _AdminShiftSettingsState();
}

class _AdminShiftSettingsState extends State<AdminShiftSettings> {
  late final service = widget.service ?? DriverShiftConfigurationService();
  late Future<DriverShiftConfiguration> future = service.load();

  Future<int?> _time(String title, int initial) async {
    final selected = await showTimePicker(
      context: context,
      helpText: title,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
    );
    return selected == null ? null : selected.hour * 60 + selected.minute;
  }

  Future<void> _edit(DriverShiftConfiguration current) async {
    var windows = [...current.windows];
    final result = await showDialog<DriverShiftConfiguration>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Horários dos turnos'),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < windows.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(windows[i].name),
                    subtitle: Text(
                      '${windows[i].start}–${windows[i].end} • abre ${windows[i].claimLeadMinutes} min antes',
                    ),
                    trailing: Wrap(
                      children: [
                        TextButton(
                          onPressed: () async {
                            final value = await _time(
                              'Início de ${windows[i].name}',
                              windows[i].startMinutes,
                            );
                            if (value != null) {
                              setDialogState(
                                () => windows[i] = windows[i].copyWith(
                                  startMinutes: value,
                                ),
                              );
                            }
                          },
                          child: const Text('Início'),
                        ),
                        TextButton(
                          onPressed: () async {
                            final value = await _time(
                              'Fim de ${windows[i].name}',
                              windows[i].endMinutes,
                            );
                            if (value != null) {
                              setDialogState(
                                () => windows[i] = windows[i].copyWith(
                                  endMinutes: value,
                                ),
                              );
                            }
                          },
                          child: const Text('Fim'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Voltar'),
            ),
            FilledButton(
              onPressed: () {
                try {
                  final value = DriverShiftConfiguration.fromMap({
                    'turnos': {
                      for (final window in windows) window.name: window.toMap(),
                    },
                  });
                  Navigator.pop(context, value);
                } catch (_) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Confira os horários.')),
                  );
                }
              },
              child: const Text('Continuar'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    if (!await confirmAdminAction(
          context,
          title: 'Alterar horários dos turnos',
          detail:
              'A mudança afeta quando os motoristas poderão reivindicar novas escalas.',
        ) ||
        !mounted) {
      return;
    }
    try {
      await service.save(result);
      if (!mounted) return;
      setState(() => future = Future.value(result));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Horários dos turnos atualizados.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<DriverShiftConfiguration>(
    future: future,
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        if (snapshot.hasError) {
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.error_outline),
            title: const Text('Não foi possível consultar os turnos'),
            trailing: TextButton(
              onPressed: () => setState(() => future = service.load()),
              child: const Text('Tentar novamente'),
            ),
          );
        }
        return const Center(child: CircularProgressIndicator());
      }
      final configuration = snapshot.data!;
      return Column(
        children: [
          for (final window in configuration.windows)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule_outlined),
              title: Text('${window.name}: ${window.start}–${window.end}'),
              subtitle: Text('Reivindicação a partir de ${window.claimStart}'),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => _edit(configuration),
              icon: const Icon(Icons.edit_calendar_outlined),
              label: const Text('Alterar horários'),
            ),
          ),
        ],
      );
    },
  );
}
