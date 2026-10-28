import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../utils/app_colors.dart';
import '../models/public_schedule.dart';
import '../services/public_schedule_service.dart';
import '../models/citizen_address.dart';

class CitizenCollectionCard extends StatefulWidget {
  const CitizenCollectionCard({
    super.key,
    this.schedules,
    this.preference,
    this.registeredAddress,
    this.savePreference,
  });
  final Stream<List<PublicSchedule>>? schedules;
  final Stream<String?>? preference;
  final Stream<String?>? registeredAddress;
  final Future<void> Function(String)? savePreference;
  @override
  State<CitizenCollectionCard> createState() => _CitizenCollectionCardState();
}

class _CitizenCollectionCardState extends State<CitizenCollectionCard> {
  late final Stream<List<PublicSchedule>> schedules;
  late final Stream<String?> preference;
  late final Stream<String?> registeredAddress;
  bool saving = false;
  @override
  void initState() {
    super.initState();
    schedules = widget.schedules ?? const PublicScheduleService().watch();
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      registeredAddress =
          widget.registeredAddress ??
          (widget.preference != null || uid == null
              ? Stream.value(null)
              : FirebaseFirestore.instance
                    .collection('usuarios')
                    .doc(uid)
                    .snapshots()
                    .map((s) => registeredNeighborhood(s.data())));
      preference =
          widget.preference ??
          (uid == null
              ? Stream.value(null)
              : FirebaseFirestore.instance
                    .collection('usuarios')
                    .doc(uid)
                    .collection('preferencias')
                    .doc('coleta')
                    .snapshots()
                    .map((s) => s.data()?['bairroColeta'] as String?));
    } catch (error) {
      registeredAddress =
          widget.registeredAddress ??
          (widget.preference != null
              ? Stream.value(null)
              : Stream.error(error));
      preference = widget.preference ?? Stream.error(error);
    }
  }

  Future<void> save(String bairro) async {
    if (saving) return;
    setState(() {
      saving = true;
    });
    try {
      if (widget.savePreference != null) {
        await widget.savePreference!(bairro);
      } else {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid == null) {
          throw StateError('Sem sessão');
        }
        await FirebaseFirestore.instance
            .collection('usuarios')
            .doc(uid)
            .collection('preferencias')
            .doc('coleta')
            .set({
              'bairroColeta': bairro,
              'municipioId': 1501402,
              'atualizadoEm': FieldValue.serverTimestamp(),
            });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível salvar o bairro. Tente novamente.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: StreamBuilder<String?>(
        stream: registeredAddress,
        builder: (context, address) => StreamBuilder<String?>(
          stream: preference,
          builder: (context, pref) => StreamBuilder<List<PublicSchedule>>(
            stream: schedules,
            builder: (context, data) {
              final bairro = address.data ?? pref.data;
              final list = data.data ?? const <PublicSchedule>[];
              final selected = list
                  .where(
                    (s) =>
                        s.publicado &&
                        neighborhoodKey(s.bairro) ==
                            neighborhoodKey(bairro ?? ""),
                  )
                  .toList();
              final bairros =
                  list
                      .where((s) => s.publicado)
                      .map((s) => s.bairro)
                      .toSet()
                      .toList()
                    ..sort();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Programação de Coleta',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  if (address.hasError ||
                      (address.data == null && pref.hasError) ||
                      data.hasError)
                    const Text(
                      'Não foi possível consultar a programação. Confira a conexão.',
                    )
                  else if (address.connectionState == ConnectionState.waiting ||
                      (address.data == null &&
                          pref.connectionState == ConnectionState.waiting) ||
                      data.connectionState == ConnectionState.waiting)
                    const LinearProgressIndicator()
                  else ...[
                    if (bairro == null)
                      const Text(
                        'Escolha seu bairro para acompanhar a programação.',
                      )
                    else
                      Text(
                        bairro,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    if (bairro != null && selected.isEmpty)
                      const Text(
                        'Programação ainda não disponível para este bairro.',
                      ),
                    for (final s in selected) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Chip(
                              avatar: const Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                                color: AppColors.blueDark,
                              ),
                              label: Text(s.diasDescricao),
                              backgroundColor: AppColors.blue.withValues(
                                alpha: .10,
                              ),
                            ),
                            Chip(
                              avatar: const Icon(
                                Icons.wb_sunny_outlined,
                                size: 18,
                                color: AppColors.operationalGreenDark,
                              ),
                              label: Text(s.periodo),
                              backgroundColor: AppColors.mint,
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (selected.isNotEmpty)
                      const Text('O horário de chegada depende da operação.'),
                    const SizedBox(height: 12),
                    if (address.data != null)
                      const Text(
                        'Programação vinculada ao endereço do cadastro.',
                      )
                    else
                      DropdownButtonFormField<String>(
                        initialValue: bairros.contains(bairro) ? bairro : null,
                        key: ValueKey('$bairro-${bairros.join(',')}'),
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Bairro com cronograma publicado',
                        ),
                        items: bairros
                            .map(
                              (b) => DropdownMenuItem(value: b, child: Text(b)),
                            )
                            .toList(),
                        onChanged: saving
                            ? null
                            : (value) {
                                if (value != null) save(value);
                              },
                      ),
                    if (bairros.isEmpty)
                      const Text(
                        'Nenhum bairro com cronograma publicado no momento.',
                      ),
                    if (saving) const LinearProgressIndicator(),
                  ],
                  const SizedBox(height: 12),
                  const Text('Localização do caminhão ainda indisponível'),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
