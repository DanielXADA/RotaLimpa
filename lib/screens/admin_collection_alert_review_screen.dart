import '../models/course_access_plan.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../features/citizen/data/operational_collection_link.dart';
import '../features/citizen/domain/collection_approach.dart';
import '../features/tracking/domain/models/telemetry_point.dart';
import 'admin_confirmation_dialog.dart';
import '../services/browser_error.dart';
import '../services/firestore_value_comparison.dart';

/// Revisão explícita das ocorrências de ruas: não converte uma linha inteira em uma rua.
class AdminCollectionAlertReviewScreen extends StatefulWidget {
  const AdminCollectionAlertReviewScreen({
    super.key,
    required this.courseId,
    required this.course,
  });
  final String courseId;
  final Map<String, dynamic> course;
  @override
  State<AdminCollectionAlertReviewScreen> createState() =>
      _AdminCollectionAlertReviewScreenState();
}

class _AdminCollectionAlertReviewScreenState
    extends State<AdminCollectionAlertReviewScreen> {
  final street = TextEditingController(), email = TextEditingController();
  final passes = <Map<String, dynamic>>[], neighbors = <Map<String, dynamic>>[];
  final neighborPoints = <LatLng>[];
  late final List<LatLng> points;
  int start = 0, end = 0;
  bool drawingNeighbor = false, reviewed = false, busy = false;
  String? message;
  String collectionSide = 'ambos';
  late final List<AlternativePickupPoint> alternativePoints;
  AlternativePickupPoint? chosenAlternative;
  @override
  void initState() {
    super.initState();
    alternativePoints = CourseAccessPlan.fromMap(widget.course).alternatives;
    points = (widget.course['pontos'] as List)
        .map(
          (v) => LatLng(
            (v['latitude'] as num).toDouble(),
            (v['longitude'] as num).toDouble(),
          ),
        )
        .toList();
  }

  @override
  void dispose() {
    street.dispose();
    email.dispose();
    super.dispose();
  }

  Map<String, dynamic> coordinate(LatLng p) => {
    'latitude': p.latitude,
    'longitude': p.longitude,
  };
  void select(LatLng p) {
    setState(() {
      reviewed = false;
      if (drawingNeighbor) {
        neighborPoints.add(p);
        return;
      }
      var nearest = start;
      var best = double.infinity;
      for (var i = start; i < points.length; i++) {
        final distance =
            math.pow(points[i].latitude - p.latitude, 2) +
            math.pow(points[i].longitude - p.longitude, 2);
        if (distance < best) {
          best = distance.toDouble();
          nearest = i;
        }
      }
      end = nearest;
    });
  }

  void importSections() {
    final proposed = <Map<String, dynamic>>[];
    var cursor = 0;
    for (final section
        in (widget.course['trechosSugeridos'] as List).whereType<Map>()) {
      final a = section['inicio'], b = section['fim'], name = section['nome'];
      if (a != cursor ||
          b is! int ||
          b <= cursor ||
          b >= points.length ||
          name is! String) {
        setState(
          () => message = 'Os trechos sugeridos precisam de revisão manual.',
        );
        return;
      }
      proposed.add({
        'id': 'passagem-${proposed.length + 1}',
        'ruaId': name.toLowerCase(),
        'pontos': points.sublist(cursor, b + 1).map(coordinate).toList(),
        'coletando': section['coleta'] != false,
        'ladoColeta': 'ambos',
      });
      cursor = b;
    }
    if (cursor != points.length - 1) return;
    setState(() {
      passes
        ..clear()
        ..addAll(proposed);
      start = end = cursor;
      reviewed = false;
      message =
          'Trechos preenchidos. Confira os nomes, sentidos e lados antes de aprovar.';
    });
  }

  void addStreet() {
    if (street.text.trim().isEmpty || end <= start) return;
    setState(() {
      passes.add({
        'id': 'passagem-${passes.length + 1}',
        'ruaId': street.text.trim().toLowerCase(),
        'pontos': points.sublist(start, end + 1).map(coordinate).toList(),
        'coletando': true,
        'ladoColeta': collectionSide,
      });
      start = end;
      reviewed = false;
      street.clear();
    });
  }

  void addNeighbor() {
    if (neighborPoints.length < 2 || street.text.trim().isEmpty) return;
    setState(() {
      neighbors.add({
        'id': street.text.trim().toLowerCase(),
        'pontos': neighborPoints.map(coordinate).toList(),
      });
      neighborPoints.clear();
      street.clear();
      drawingNeighbor = false;
      reviewed = false;
    });
  }

  void useAdjustedRoute() {
    final routeName =
        (widget.course['nome']?.toString().trim().toLowerCase() ?? '')
            .replaceAll('/', '-')
            .replaceAll(RegExp(r'\s+'), '-');
    setState(() {
      passes
        ..clear()
        ..add({
          'id': 'passagem-1',
          'ruaId': routeName.isEmpty
              ? 'percurso-${widget.courseId}'
              : routeName,
          'pontos': points.map(coordinate).toList(),
          'coletando': true,
          'ladoColeta': collectionSide,
        });
      neighbors.clear();
      neighborPoints.clear();
      drawingNeighbor = false;
      start = end = points.length - 1;
      reviewed = false;
      message =
          'Percurso preenchido pela geometria ajustada às ruas. Confira o desenho, o sentido e o lado atendido antes de aprovar.';
    });
  }

  List<String> get pendingApproval => [
    if (chosenAlternative != null && email.text.trim().isEmpty)
      'Informe o e-mail do morador para atribuir o ponto alternativo. Esta alteração não pode ser aplicada em lote.',
    if (start != points.length - 1)
      'Identifique o restante do percurso até o ponto final (${start + 1}/${points.length} pontos cobertos).',
    if (drawingNeighbor || neighborPoints.isNotEmpty)
      'Adicione a rua vizinha em desenho ou volte ao percurso.',
    if (!reviewed)
      'Marque a confirmação depois de conferir o percurso, o sentido e o lado atendido.',
  ];

  Future<void> save() async {
    if (busy) return;
    final pending = pendingApproval;
    if (pending.isNotEmpty) {
      setState(() => message = pending.join('\n'));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(pending.first)));
      return;
    }
    final confirmed = await confirmAdminAction(
      context,
      title: 'Ativar alertas reais',
      detail: chosenAlternative == null
          ? 'Associar o morador à escala ativa deste percurso e liberar somente a posição do caminhão designado. A revisão será válida por 30 dias.'
          : 'Substituir o ponto de coleta de ${email.text.trim()} por ${chosenAlternative!.name}, associar a esta escala e usar esse local nos alertas. Outras associações de um ponto diferente precisarão de nova revisão. A revisão será válida por 30 dias.',
    );
    if (!confirmed || !mounted) return;
    setState(() {
      busy = true;
      message = null;
    });
    Object? transactionError;
    try {
      final db = FirebaseFirestore.instance;
      final users = db.collection('usuarios');
      final found = email.text.trim().isEmpty
          ? await users.get()
          : await users
                .where('email', isEqualTo: email.text.trim().toLowerCase())
                .get();
      final residents = found.docs
          .where(
            (d) =>
                ['morador', 'cidadao'].contains(d.data()['tipo']) &&
                d.data()['ativo'] != false &&
                d.data()['arquivado'] != true,
          )
          .toList();
      if (residents.isEmpty) {
        throw StateError('Informe uma conta de morador cadastrada.');
      }
      final scales = await db
          .collection('escalas')
          .where('status', isEqualTo: 'Ativa')
          .get();
      final candidates = scales.docs
          .where(
            (d) => (d.data()['percursosIds'] as List? ?? []).contains(
              widget.courseId,
            ),
          )
          .toList();
      if (candidates.length != 1) {
        throw StateError('O percurso precisa de exatamente uma escala ativa.');
      }
      final scale = candidates.single;
      var approvedCount = 0;
      final now = DateTime.now();
      for (final resident in residents) {
        final stages = scale.data()['etapas'] as List;
        final stage = stages.singleWhere(
          (s) => s['percursoId'] == widget.courseId,
        );
        final routeId = stage['rotaId'] as String;
        final config = <String, dynamic>{
          'rotaId': routeId,
          'motoristaUid': scale.data()['motoristaUid'],
          'veiculoId': scale.data()['veiculoId'],
          'escalaId': scale.id,
          'publicId': routeId,
          'revisao': 'rev-${now.millisecondsSinceEpoch}',
          'habilitado': true,
          'catalogoAprovado': true,
          'somenteTeste': false,
          'validoDe': Timestamp.fromDate(now),
          'validoAte': Timestamp.fromDate(now.add(const Duration(days: 30))),
          'diasSemana': scale.data()['diasSemana'],
          'linhaNome':
              scale.data()['linhaId'] ??
              widget.course['nome'] ??
              'Linha de coleta',
          'passagens': passes,
          'ruasReferencia': [
            ...passes.map((p) => {'id': p['ruaId'], 'pontos': p['pontos']}),
            ...neighbors,
          ],
          'passagensPermitidas': {
            for (final p in passes) p['id'] as String: p['ruaId'],
          },
          'moradores': {resident.id: true},
          'cobertura': {
            'sudoeste': {
              'latitude': points.map((p) => p.latitude).reduce(math.min) - .001,
              'longitude':
                  points.map((p) => p.longitude).reduce(math.min) - .001,
            },
            'nordeste': {
              'latitude': points.map((p) => p.latitude).reduce(math.max) + .001,
              'longitude':
                  points.map((p) => p.longitude).reduce(math.max) + .001,
            },
          },
        };
        final link = OperationalCollectionLink.fromMap(config);
        final address = resident.data()['endereco'] as Map?;
        final originalPickup = address?['pontoColeta'] as Map?;
        chosenAlternative?.validate();
        final pickup = chosenAlternative?.toProfileMap() ?? originalPickup;
        if (pickup == null && email.text.trim().isEmpty) continue;
        if (pickup == null) {
          throw StateError(
            'O morador ainda precisa salvar seu ponto de coleta.',
          );
        }
        final point = TelemetryPoint(
          latitude: (pickup['latitude'] as num).toDouble(),
          longitude: (pickup['longitude'] as num).toDouble(),
          accuracy: 15,
          timestamp: now,
        );
        final matches = [
          for (final pass in link.matcher.passes)
            if (pass.serves(LatLng(point.latitude, point.longitude)))
              link.matcher.match(point, now, activePassId: pass.id),
        ].whereType<MatchedCollectionPosition>().toList();
        if (matches.isEmpty && email.text.trim().isEmpty) continue;
        if (matches.isEmpty) {
          throw StateError(
            'O ponto é ambíguo, está fora da rua ou precisa de ajuste. Confira a entrada do imóvel e as ruas vizinhas.',
          );
        }
        await db.runTransaction((tx) async {
          transactionError = null;
          try {
            final previousLink = await tx.get(
              db.collection('vinculos_acompanhamento').doc(routeId),
            );
            final approvedUsers =
                previousLink.data()?['moradores'] as Map? ?? {};
            config['moradores'] = {...approvedUsers, resident.id: true};
            final previousBinding = await tx.get(
              db.collection('vinculos_moradores').doc(resident.id),
            );
            final associations = Map<String, dynamic>.from(
              previousBinding.data()?['atendimentos'] as Map? ?? {},
            );
            final oldPoint = previousBinding.data()?['pontoColeta'];
            if (oldPoint is Map &&
                (oldPoint['latitude'] != point.latitude ||
                    oldPoint['longitude'] != point.longitude)) {
              associations.clear();
            }
            final oldConfig = previousBinding.data()?['configuracao'];
            if (associations.isEmpty &&
                oldPoint is Map &&
                oldPoint['latitude'] == point.latitude &&
                oldPoint['longitude'] == point.longitude &&
                oldConfig is Map &&
                oldConfig['rotaId'] is String) {
              associations[oldConfig['rotaId']] = {
                'configuracao': oldConfig,
                'passagensIds': [previousBinding.data()?['passagemId']],
              };
            }
            if (associations.length >= 16 &&
                !associations.containsKey(routeId)) {
              throw StateError(
                'O ponto já possui 16 linhas associadas. Revise as associações antigas.',
              );
            }
            final currentCourse = await tx.get(
              db.collection('percursos').doc(widget.courseId),
            );
            final currentScale = await tx.get(scale.reference);
            final currentResident = await tx.get(resident.reference);
            final driver = await tx.get(
              db.collection('usuarios').doc(scale.data()['motoristaUid']),
            );
            final vehicle = await tx.get(
              db.collection('veiculos').doc(scale.data()['veiculoId']),
            );
            final changed = <String>[
              if (!sameFirestoreValue(
                currentCourse.data()?['pontos'],
                widget.course['pontos'],
              ))
                'O desenho do percurso foi alterado. Abra a revisão novamente.',
              if (chosenAlternative != null &&
                  !sameFirestoreValue(
                    currentCourse.data()?['pontosAlternativos'],
                    widget.course['pontosAlternativos'],
                  ))
                'Os pontos alternativos mudaram. Abra a revisão novamente.',
              if (currentCourse.data()?['arquivado'] == true)
                'O percurso está arquivado.',
              for (final key in [
                'motoristaUid',
                'veiculoId',
                'status',
                'diasSemana',
                'etapas',
              ])
                if (!sameFirestoreValue(
                  currentScale.data()?[key],
                  scale.data()[key],
                ))
                  'A escala mudou ($key). Abra a revisão novamente.',
              if (!sameFirestoreValue(
                    currentResident
                        .data()?['endereco']?['pontoColeta']?['latitude'],
                    originalPickup?['latitude'],
                  ) ||
                  !sameFirestoreValue(
                    currentResident
                        .data()?['endereco']?['pontoColeta']?['longitude'],
                    originalPickup?['longitude'],
                  ))
                'O ponto do morador foi alterado. Abra a revisão novamente.',
              if (driver.data()?['ativo'] == false ||
                  driver.data()?['arquivado'] == true)
                'O motorista está inativo ou arquivado.',
              if (driver.data()?['escalaAtualId'] != scale.id)
                'O motorista não está vinculado a esta escala. Confira a atribuição na administração.',
              if (vehicle.data()?['ativo'] != true) 'O veículo está inativo.',
            ];
            if (changed.isNotEmpty) throw StateError(changed.join('\n'));
            if (chosenAlternative != null) {
              final currentAddress = Map<String, dynamic>.from(
                currentResident.data()?['endereco'] as Map? ?? {},
              );
              if (originalPickup != null &&
                  currentAddress['pontoColetaAnterior'] == null) {
                currentAddress['pontoColetaAnterior'] =
                    Map<String, dynamic>.from(originalPickup);
              }
              currentAddress['pontoColeta'] = pickup;
              tx.update(resident.reference, {'endereco': currentAddress});
              tx.set(db.collection('auditoria_administrativa').doc(), {
                'autorUid': FirebaseAuth.instance.currentUser!.uid,
                'cadastro': 'usuarios',
                'recursoId': resident.id,
                'acao': 'atribuir',
                'campos': [
                  'endereco.pontoColeta',
                  'endereco.pontoColetaAnterior',
                ],
                'criadoEm': FieldValue.serverTimestamp(),
              });
            }
            tx.set(
              db.collection('vinculos_acompanhamento').doc(routeId),
              config,
            );
            tx.set(db.collection('programacao_pontos').doc(routeId), {
              'linhaNome': config['linhaNome'],
              'revisao': config['revisao'],
              'diasSemana': config['diasSemana'],
              'validoAte': config['validoAte'],
            });
            final residentConfig = Map<String, dynamic>.from(config)
              ..remove('moradores');
            tx.set(db.collection('vinculos_moradores').doc(resident.id), {
              'moradorUid': resident.id,
              'aprovado': true,
              'configuracao': residentConfig,
              'passagemId': matches.first.passId,
              'atendimentos': {
                ...associations,
                routeId: {
                  'configuracao': residentConfig,
                  'passagensIds': matches.map((m) => m.passId).toList(),
                },
              },
              'pontoColeta': {
                'latitude': point.latitude,
                'longitude': point.longitude,
                'precisao': 15,
              },
              'atualizadoEm': FieldValue.serverTimestamp(),
            });
            tx.set(db.collection('auditoria_administrativa').doc(), {
              'autorUid': FirebaseAuth.instance.currentUser!.uid,
              'cadastro': 'percursos',
              'recursoId': widget.courseId,
              'acao': 'liberar',
              'campos': ['catalogoAprovado', 'revisao'],
              'criadoEm': FieldValue.serverTimestamp(),
            });
            tx.update(currentCourse.reference, {
              'liberadoOperacao': true,
              'somenteTeste': false,
              'revisadoEm': FieldValue.serverTimestamp(),
            });
          } catch (error) {
            transactionError = error;
            rethrow;
          }
        });
        approvedCount++;
      }
      if (approvedCount == 0) {
        throw StateError(
          'Nenhum ponto de coleta corresponde às ruas e lados revisados.',
        );
      }
      if (mounted) {
        setState(
          () => message =
              '$approvedCount associação(ões) aprovada(s). Os avisos funcionarão nos dias da escala, com GPS real e o app do morador aberto.',
        );
      }
    } catch (rawError) {
      final e = transactionError ?? rawError;
      if (mounted) {
        setState(
          () => message = e is StateError
              ? e.message.toString()
              : e is FirebaseException
              ? switch (e.code) {
                  'permission-denied' =>
                    'A gravação foi recusada pelas permissões administrativas (permission-denied). Confirme novamente sua senha e tente aprovar. Se persistir, informe este código.',
                  'unavailable' =>
                    'O Firebase está indisponível ou sem conexão (unavailable). Aguarde e tente novamente.',
                  _ =>
                    'Não foi possível ativar (${e.code}). Informe este código para verificarmos a operação.',
                }
              : 'Não foi possível ativar: ${browserErrorDetail(e) ?? e.runtimeType.toString()}. Informe esta mensagem para verificarmos a operação.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Revisar ruas e alertas reais')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if ((widget.course['trechosSugeridos'] as List? ?? []).isNotEmpty)
          OutlinedButton(
            onPressed: busy ? null : importSections,
            child: const Text(
              'Preencher trechos identificados automaticamente',
            ),
          ),
        if ((widget.course['ruasSugeridas'] as List? ?? []).isNotEmpty) ...[
          const Text(
            'Ruas sugeridas pelo cálculo: selecione um nome e confira o trecho no mapa antes de adicionar.',
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final suggestion
                  in (widget.course['ruasSugeridas'] as List)
                      .whereType<String>()
                      .toSet())
                ActionChip(
                  label: Text(suggestion),
                  onPressed: busy
                      ? null
                      : () => setState(() => street.text = suggestion),
                ),
            ],
          ),
        ],
        OutlinedButton.icon(
          onPressed: busy ? null : useAdjustedRoute,
          icon: const Icon(Icons.alt_route_rounded),
          label: const Text('Usar percurso ajustado às ruas'),
        ),
        const Text(
          'Use o percurso já ajustado às ruas ou identifique trechos específicos na ordem da coleta. Ruas vizinhas são opcionais e servem apenas para locais realmente ambíguos. Não confirme sem conferir o mapa.',
        ),
        SizedBox(
          height: 400,
          child: GoogleMap(
            initialCameraPosition: CameraPosition(
              target: points.first,
              zoom: 16,
            ),
            onTap: busy ? null : select,
            polylines: {
              Polyline(
                polylineId: const PolylineId('rota'),
                points: points,
                color: Colors.orange,
                width: 4,
              ),
              if (end > start)
                Polyline(
                  polylineId: const PolylineId('trecho'),
                  points: points.sublist(start, end + 1),
                  color: Colors.green,
                  width: 7,
                ),
              Polyline(
                polylineId: const PolylineId('vizinha'),
                points: neighborPoints,
                color: Colors.red,
                width: 4,
              ),
              for (var i = 0; i < neighbors.length; i++)
                Polyline(
                  polylineId: PolylineId('vizinha-$i'),
                  points: (neighbors[i]['pontos'] as List)
                      .map((p) => LatLng(p['latitude'], p['longitude']))
                      .toList(),
                  color: Colors.red,
                  width: 4,
                ),
            },
            markers: {
              Marker(
                markerId: const MarkerId('inicio'),
                position: points[start],
              ),
              Marker(markerId: const MarkerId('fim'), position: points[end]),
            },
          ),
        ),
        Text(
          '${passes.length} trechos identificados • ${neighbors.length} ruas vizinhas • ponto ${start + 1}/${points.length}',
        ),
        TextField(
          controller: street,
          enabled: !busy,
          decoration: const InputDecoration(labelText: 'Nome da rua no mapa'),
        ),
        DropdownButtonFormField<String>(
          initialValue: collectionSide,
          decoration: const InputDecoration(
            labelText: 'Lado atendido neste trecho, no sentido do percurso',
          ),
          items: const [
            DropdownMenuItem(value: 'ambos', child: Text('Ambos os lados')),
            DropdownMenuItem(
              value: 'direita',
              child: Text('Somente lado direito'),
            ),
            DropdownMenuItem(
              value: 'esquerda',
              child: Text('Somente lado esquerdo'),
            ),
          ],
          onChanged: busy
              ? null
              : (v) => setState(() {
                  collectionSide = v!;
                  reviewed = false;
                }),
        ),
        Wrap(
          spacing: 12,
          children: [
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                      drawingNeighbor = !drawingNeighbor;
                      neighborPoints.clear();
                      reviewed = false;
                    }),
              child: Text(
                drawingNeighbor ? 'Voltar ao percurso' : 'Desenhar rua vizinha',
              ),
            ),
            FilledButton(
              onPressed: busy
                  ? null
                  : drawingNeighbor
                  ? addNeighbor
                  : addStreet,
              child: Text(
                drawingNeighbor
                    ? 'Adicionar rua vizinha'
                    : 'Adicionar trecho da rua',
              ),
            ),
            TextButton(
              onPressed: busy || passes.isEmpty
                  ? null
                  : () => setState(() {
                      final removed = passes.removeLast();
                      start -= (removed['pontos'] as List).length - 1;
                      end = start;
                      reviewed = false;
                    }),
              child: const Text('Desfazer trecho'),
            ),
          ],
        ),
        if (start < points.length - 1 && !drawingNeighbor)
          TextButton.icon(
            onPressed: busy
                ? null
                : () => setState(() {
                    end = points.length - 1;
                    reviewed = false;
                  }),
            icon: const Icon(Icons.flag_outlined),
            label: const Text('Selecionar ponto final do percurso'),
          ),
        const Text(
          'Selecionar o ponto final apenas destaca o trecho restante. Confira as ruas e adicione cada trecho antes de aprovar.',
        ),
        for (final p in passes)
          DropdownButtonFormField<String>(
            initialValue: p['ladoColeta'] as String? ?? 'ambos',
            decoration: InputDecoration(labelText: '${p['id']}: ${p['ruaId']}'),
            items: const [
              DropdownMenuItem(
                value: 'ambos',
                child: Text('Coleta nos dois lados'),
              ),
              DropdownMenuItem(
                value: 'direita',
                child: Text('Coleta à direita'),
              ),
              DropdownMenuItem(
                value: 'esquerda',
                child: Text('Coleta à esquerda'),
              ),
            ],
            onChanged: busy
                ? null
                : (v) => setState(() {
                    p['ladoColeta'] = v ?? 'ambos';
                    reviewed = false;
                  }),
          ),
        if (alternativePoints.isNotEmpty)
          DropdownButtonFormField<String>(
            initialValue: 'salvo',
            decoration: const InputDecoration(
              labelText: 'Ponto que atenderá este morador',
            ),
            items: [
              const DropdownMenuItem(
                value: 'salvo',
                child: Text('Usar o ponto já salvo pelo morador'),
              ),
              for (final a in alternativePoints)
                DropdownMenuItem(value: a.id, child: Text(a.name)),
            ],
            onChanged: busy
                ? null
                : (id) => setState(() {
                    chosenAlternative = id == 'salvo'
                        ? null
                        : alternativePoints.singleWhere((a) => a.id == id);
                    reviewed = false;
                  }),
          ),
        if (chosenAlternative != null)
          Text(
            'Local de entrega: ${chosenAlternative!.instructions}. Informe um morador por vez.',
          ),
        TextField(
          controller: email,
          onChanged: (_) => setState(() {}),
          enabled: !busy,
          decoration: InputDecoration(
            labelText: chosenAlternative == null
                ? 'E-mail do morador (opcional)'
                : 'E-mail do morador (obrigatório)',
            helperText: chosenAlternative == null
                ? 'Em branco: associar automaticamente os pontos cadastrados atendidos por esta linha.'
                : 'Este ponto será atribuído somente ao morador informado, após confirmação por senha.',
          ),
        ),
        CheckboxListTile(
          value: reviewed,
          onChanged: busy ? null : (v) => setState(() => reviewed = v == true),
          title: const Text(
            'Conferi o desenho, o sentido do percurso e o lado atendido nesta cobertura.',
          ),
        ),
        if (pendingApproval.isNotEmpty) ...[
          const Text(
            'Para concluir a aprovação:',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          for (final item in pendingApproval) Text('• $item'),
          const SizedBox(height: 12),
        ],
        FilledButton(
          onPressed: busy ? null : save,
          child: const Text('Aprovar associação e alertas reais'),
        ),
        if (message != null) Text(message!),
      ],
    ),
  );
}
