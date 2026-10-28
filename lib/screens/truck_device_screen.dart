import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../services/truck_device_service.dart';
import 'admin_confirmation_dialog.dart';

String truckDeviceMessage(Object e) => e is StateError
    ? e.message.toString()
    : e is FormatException
    ? e.message.toString()
    : 'Não foi possível consultar ou salvar o vínculo. Confira a conexão e atualize a plataforma.';

Future<void> showTruckPairing(
  BuildContext context,
  TruckDeviceService service,
) async {
  try {
    final code = await service.requestPairing();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Identificar este caminhão'),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Peça à administração para abrir Caminhões e aparelhos e vincular este código ao caminhão. Válido por 15 minutos. O vínculo permanece ao sair da conta.',
                ),
                const SizedBox(height: 12),
                QrImageView(
                  data: code,
                  size: 190,
                  backgroundColor: Colors.white,
                ),
                SelectableText(
                  code,
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
                TextButton.icon(
                  onPressed: () => Clipboard.setData(ClipboardData(text: code)),
                  icon: const Icon(Icons.copy),
                  label: const Text('Copiar código'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Concluído'),
          ),
        ],
      ),
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(truckDeviceMessage(e))));
    }
  }
}

class TruckDevicesScreen extends StatelessWidget {
  const TruckDevicesScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Caminhões e aparelhos')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Um aparelho fixo por caminhão. A identificação permanece quando o motorista troca de conta. Não é necessário preencher placa, modelo ou capacidade para começar.',
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => const _PairTruckDialog(),
          ),
          icon: const Icon(Icons.add_link),
          label: const Text('Vincular aparelho ao caminhão'),
        ),
        const SizedBox(height: 16),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('aparelhos_caminhoes')
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text(
                'Não foi possível carregar os aparelhos. Confira a conexão e as permissões.',
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final devices = snapshot.data!.docs
                .where((d) => d.data()['ativo'] == true)
                .toList();
            if (devices.isEmpty) {
              return const Text(
                'Nenhum aparelho vinculado. Gere o código no GPSColetaRT e faça o primeiro vínculo.',
              );
            }
            return Column(
              children: [
                for (final device in devices)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            device.data()['nome'].toString(),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            'Terminal: ${device.data()['terminalId']} • Aparelho vinculado',
                          ),
                          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                            stream: FirebaseFirestore.instance
                                .doc(
                                  'caminhoes_operacao/${device.data()['caminhaoId']}',
                                )
                                .snapshots(),
                            builder: (context, execution) {
                              if (execution.hasError) {
                                return const Text(
                                  'Situação da coleta indisponível',
                                );
                              }
                              if (!execution.hasData) {
                                return const Text('Consultando operação…');
                              }
                              final data = execution.data!.data();
                              if (data == null ||
                                  data['status'] == 'concluido') {
                                return const Text(
                                  'Livre • sem coleta em andamento',
                                );
                              }
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    data['status'] == 'pausado'
                                        ? 'Coleta pausada • caminhão reservado'
                                        : 'Coleta em andamento',
                                  ),
                                  Text(
                                    'Motorista: ${data['motoristaNome'] ?? data['motoristaUid']}',
                                  ),
                                  Text(
                                    'Percurso: ${data['percursoNome'] ?? data['rotaId']}',
                                  ),
                                ],
                              );
                            },
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.link_off),
                            label: const Text('Revogar vínculo'),
                            onPressed: () async {
                              if (!await confirmAdminAction(
                                    context,
                                    title: 'Revogar aparelho',
                                    detail:
                                        'O aparelho deixará de iniciar coletas neste caminhão. O histórico será preservado. Coletas em andamento precisam ser encerradas.',
                                  ) ||
                                  !context.mounted) {
                                return;
                              }
                              try {
                                await TruckDeviceService().revoke(device.id);
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(truckDeviceMessage(e)),
                                    ),
                                  );
                                }
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _PairTruckDialog extends StatefulWidget {
  const _PairTruckDialog();
  @override
  State<_PairTruckDialog> createState() => _PairTruckDialogState();
}

class _PairTruckDialogState extends State<_PairTruckDialog> {
  final code = TextEditingController(), name = TextEditingController();
  String? truckId, error;
  bool busy = false;
  late final trucks = FirebaseFirestore.instance
      .collection('veiculos')
      .where('ativo', isEqualTo: true)
      .get();
  @override
  void dispose() {
    code.dispose();
    name.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    if (!TruckDeviceService.validCode(
          TruckDeviceService.normalizeCode(code.text),
        ) ||
        name.text.trim().isEmpty) {
      setState(
        () => error =
            'Cole o código completo do aparelho e informe a identificação do caminhão.',
      );
      return;
    }
    if (!await confirmAdminAction(
          context,
          title: 'Autorizar aparelho fixo',
          detail:
              'Este aparelho poderá operar o caminhão identificado, com um motorista autorizado do mesmo terminal.',
        ) ||
        !mounted) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await TruckDeviceService().approve(
        code: code.text,
        name: name.text,
        existingTruckId: truckId,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => error = truckDeviceMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Vincular aparelho'),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'No GPSColetaRT, entre como motorista e toque em Identificar este caminhão. Cole abaixo o código gerado.',
            ),
            TextField(
              controller: code,
              enabled: !busy,
              decoration: const InputDecoration(
                labelText: 'Código do aparelho',
              ),
            ),
            FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
              future: trucks,
              builder: (context, snapshot) => DropdownButtonFormField<String>(
                initialValue: truckId ?? '',
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Caminhão'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Criar identificação simples'),
                  ),
                  ...?snapshot.data?.docs.map(
                    (d) => DropdownMenuItem(
                      value: d.id,
                      child: Text(d.data()['nome'].toString()),
                    ),
                  ),
                ],
                onChanged: busy
                    ? null
                    : (value) => setState(() {
                        truckId = value == '' ? null : value;
                        if (truckId != null) {
                          name.text = snapshot.data!.docs
                              .firstWhere((d) => d.id == truckId)
                              .data()['nome']
                              .toString();
                        }
                      }),
              ),
            ),
            TextField(
              controller: name,
              enabled: !busy && truckId == null,
              decoration: const InputDecoration(
                labelText: 'Identificação',
                hintText: 'Caminhão 05',
              ),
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
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: Text(busy ? 'Vinculando…' : 'Autorizar vínculo'),
      ),
    ],
  );
}
