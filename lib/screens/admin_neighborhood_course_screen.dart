import '../widgets/admin_design.dart';
import '../models/course_access_plan.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../services/neighborhood_course_service.dart';
import '../models/map_test_course.dart';
import 'admin_map_course_screen.dart';
import 'admin_confirmation_dialog.dart';
import 'admin_fleet_plans_screen.dart';
import '../models/fleet_plan_draft.dart';
import '../services/fleet_plan_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminNeighborhoodCourseScreen extends StatefulWidget {
  const AdminNeighborhoodCourseScreen({super.key});
  @override
  State<AdminNeighborhoodCourseScreen> createState() =>
      _AdminNeighborhoodCourseScreenState();
}

class _AdminNeighborhoodCourseScreenState
    extends State<AdminNeighborhoodCourseScreen> {
  final names = TextEditingController();
  var service = NeighborhoodCourseService();
  String mapHost = 'overpass-api.de';
  GoogleMapController? map;
  NeighborhoodNetwork? network, fullNetwork;
  bool mainRoadsOnly = true, blockingMode = false;
  final blockedKeys = <String>{};
  final blockedReasons = <String, String>{};
  NeighborhoodNetwork? selectNetwork() {
    final base = fullNetwork;
    return (mainRoadsOnly ? base?.prioritizeMainRoads() : base)?.excluding(
      blockedKeys,
    );
  }

  CourseAccessPlan blockedPlan() {
    final roads = <String, CollectionRoadArc>{
      for (final a in fullNetwork!.arcs) a.key: a,
    };
    return CourseAccessPlan(
      blocked: blockedKeys.map((key) {
        final a = roads[key]!;
        return BlockedCourseSection(a.name, blockedReasons[key]!, [a.a, a.b]);
      }).toList(),
    );
  }

  Future<void> blockAt(LatLng point) async {
    final candidates =
        <String, CollectionRoadArc>{
          for (final a in fullNetwork!.arcs) a.key: a,
        }.values.toList()..sort(
          (a, b) => distanceToAccessLine(point, [
            a.a,
            a.b,
          ]).compareTo(distanceToAccessLine(point, [b.a, b.b])),
        );
    if (candidates.isEmpty ||
        distanceToAccessLine(point, [candidates.first.a, candidates.first.b]) >
            30) {
      setState(
        () => error = 'Toque junto ao trecho de rua que deseja bloquear.',
      );
      return;
    }
    final a = candidates.first;
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Bloquear ${a.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Este segmento será retirado da coleta e das conexões. Marque os demais segmentos se toda a rua estiver inacessível.',
            ),
            TextField(
              controller: reason,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'Motivo do bloqueio',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Bloquear segmento'),
          ),
        ],
      ),
    );
    final text = reason.text.trim();
    reason.dispose();
    if (confirmed != true || !mounted) return;
    if (text.isEmpty) {
      setState(() => error = 'Informe o motivo do bloqueio.');
      return;
    }
    setState(() {
      blockedKeys.add(a.key);
      blockedReasons[a.key] = text;
      network = selectNetwork();
      proposal = null;
      fleet = null;
      drafts = const [];
      error = null;
    });
  }

  NeighborhoodFleetProposal? fleet;
  int vehicleCount = 1;
  FleetPlanningObjective fleetObjective =
      FleetPlanningObjective.balanceJourneys;
  static const fleetColors = [
    Colors.green,
    Colors.blue,
    Colors.orange,
    Colors.pink,
    Colors.teal,
    Colors.indigo,
  ];
  NeighborhoodProposal? proposal;
  List<MapTestCourse> drafts = const [];
  LatLng? start, end;
  bool busy = false, choosingEnd = false, consent = false;
  String? error;
  Object? savedProposal;
  Future<void> saveFleet() async {
    var allowed = false;
    await run(() async {
      try {
        await FleetPlanService().checkAccess();
        allowed = true;
      } on FirebaseException catch (e) {
        throw FormatException(
          e.code == 'permission-denied'
              ? 'O salvamento completo aguarda a publicação das regras de planos da frota. Sua proposta permanece nesta tela.'
              : 'Não foi possível verificar o salvamento (${e.code}). Confira a conexão.',
        );
      }
    });
    if (!allowed || !mounted) return;
    final current = fleet ?? proposal;
    final title = TextEditingController(
      text: network!.outlines.map((o) => o.name).join(' / '),
    );
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Salvar plano da frota'),
        content: TextField(
          controller: title,
          maxLength: 100,
          decoration: const InputDecoration(labelText: 'Nome do plano'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    final name = title.text;
    title.dispose();
    if (accepted != true || !mounted) return;
    await run(() async {
      final snapshot = FleetPlanDraft.fromProposal(
        fleet ?? NeighborhoodFleetProposal(network!, [proposal!]),
        name: name,
        accessPlan: blockedPlan(),
      );
      final confirmed = await confirmAdminAction(
        context,
        title: 'Confirmar salvamento do plano',
        detail:
            'Salvar ${snapshot.stages.length} etapas como rascunho. Nenhuma escala ou atribuição será ativada.',
      );
      if (!confirmed || !mounted) return;
      try {
        await FleetPlanService().save(snapshot);
      } on FirebaseException catch (e) {
        throw FormatException(
          e.code == 'permission-denied'
              ? 'Salvamento não autorizado. Confira a publicação das regras de planos da frota e confirme novamente com sua senha.'
              : 'Não foi possível salvar o plano (${e.code}). A proposta permanece nesta tela.',
        );
      }
      if (!mounted) return;
      setState(() => savedProposal = current);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Plano completo salvo como rascunho.')),
      );
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const AdminFleetPlansScreen()));
    });
  }

  @override
  void dispose() {
    names.dispose();
    service.close();
    map?.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is FormatException
              ? e.message
              : 'Não foi possível consultar ou gerar a proposta. Tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> load() => run(() async {
    final n = await service.load(
      names.text
          .split(RegExp('[,;\\n]'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList(),
    );
    if (!mounted) return;
    setState(() {
      fullNetwork = n;
      blockedKeys.clear();
      blockedReasons.clear();
      network = selectNetwork();
      proposal = null;
      fleet = null;
      drafts = const [];
      start = end = null;
    });
    final points = n.outlines.expand((o) => o.rings.expand((r) => r)).toList();
    var south = 90.0, north = -90.0, west = 180.0, east = -180.0;
    for (final p in points) {
      if (p.latitude < south) south = p.latitude;
      if (p.latitude > north) north = p.latitude;
      if (p.longitude < west) west = p.longitude;
      if (p.longitude > east) east = p.longitude;
    }
    await map?.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(south, west),
          northeast: LatLng(north, east),
        ),
        40,
      ),
    );
  });
  Future<void> generate() => run(() async {
    final n = network!;
    final area = n.outlines.map((o) => o.name).join('/');
    if (vehicleCount == 1) {
      final p = await service.generate(
        n,
        n.closestNode(start!),
        n.closestNode(end ?? start!),
      );
      if (!mounted) return;
      setState(() {
        fleet = null;
        proposal = p;
        drafts = p.complete
            ? p.drafts(area, accessPlan: blockedPlan())
            : const [];
      });
    } else {
      final result = await service.generateFleet(
        n,
        n.closestNode(start!),
        n.closestNode(end ?? start!),
        vehicleCount,
        objective: fleetObjective,
      );
      final prepared = <MapTestCourse>[];
      for (var i = 0; i < result.routes.length; i++) {
        prepared.addAll(
          result.routes[i].drafts(
            'Veículo ${i + 1} • $area',
            accessPlan: blockedPlan(),
          ),
        );
      }
      if (!mounted) return;
      setState(() {
        fleet = result;
        proposal = null;
        drafts = prepared;
      });
    }
  });

  @override
  Widget build(BuildContext context) {
    final n = network, p = proposal;
    final missing = p?.uncovered ?? <String>{};
    final roadSegments = <String, CollectionRoadArc>{
      if (n != null)
        for (final a in n.arcs)
          if (a.requiredCollection) a.key: a,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Gerar percurso por bairros')),
      body: AdminMapWorkspace(
        children: [
          Expanded(
            child: GoogleMap(
              initialCameraPosition: const CameraPosition(
                target: LatLng(-1.45575, -48.49018),
                zoom: 13,
              ),
              onMapCreated: (c) => map = c,
              onTap: busy || n == null
                  ? null
                  : (pos) async {
                      if (blockingMode) {
                        await blockAt(pos);
                        return;
                      }
                      try {
                        final node = n.closestNode(pos),
                            snapped = n.nodes[n.closestNode(pos)]!;
                        if (!n.nodes.containsKey(node)) return;
                        setState(() {
                          if (choosingEnd) {
                            end = snapped;
                          } else {
                            start = snapped;
                          }
                          proposal = null;
                          fleet = null;
                          drafts = const [];
                          error = null;
                        });
                      } on FormatException catch (e) {
                        setState(() => error = e.message);
                      }
                    },
              polygons: {
                if (n != null)
                  for (var i = 0; i < n.outlines.length; i++)
                    for (var j = 0; j < n.outlines[i].rings.length; j++)
                      Polygon(
                        polygonId: PolygonId('bairro-$i-$j'),
                        points: n.outlines[i].rings[j],
                        holes: n.outlines[i].holes,
                        strokeWidth: 2,
                        strokeColor: Colors.blue,
                        fillColor: Colors.blue.withValues(alpha: .06),
                      ),
              },
              polylines: {
                if (fullNetwork != null)
                  for (final a in <String, CollectionRoadArc>{
                    for (final arc in fullNetwork!.arcs) arc.key: arc,
                  }.values)
                    if (blockedKeys.contains(a.key))
                      Polyline(
                        polylineId: PolylineId('bloqueado-${a.key}'),
                        points: [a.a, a.b],
                        color: Colors.red,
                        width: 8,
                      ),
                for (final a in roadSegments.values)
                  Polyline(
                    polylineId: PolylineId('rua-${a.key}'),
                    points: [a.a, a.b],
                    width: 3,
                    color: missing.contains(a.key)
                        ? Colors.red
                        : Colors.blueGrey,
                  ),
                if (p != null)
                  for (var i = 0; i < p.steps.length; i++)
                    Polyline(
                      polylineId: PolylineId('passagem-$i'),
                      points: [p.steps[i].arc.a, p.steps[i].arc.b],
                      width: p.steps[i].collecting ? 5 : 3,
                      color: p.steps[i].collecting
                          ? Colors.orange
                          : Colors.purple,
                    ),
                if (fleet != null)
                  for (var truck = 0; truck < fleet!.routes.length; truck++)
                    for (var i = 0; i < fleet!.routes[truck].steps.length; i++)
                      Polyline(
                        polylineId: PolylineId('frota-$truck-$i'),
                        points: [
                          fleet!.routes[truck].steps[i].arc.a,
                          fleet!.routes[truck].steps[i].arc.b,
                        ],
                        width: fleet!.routes[truck].steps[i].collecting ? 6 : 2,
                        color: fleet!.routes[truck].steps[i].collecting
                            ? fleetColors[truck]
                            : Colors.purple.withValues(alpha: .45),
                      ),
              },
              markers: {
                if (start != null)
                  Marker(
                    markerId: const MarkerId('inicio'),
                    position: start!,
                    icon: BitmapDescriptor.defaultMarkerWithHue(
                      BitmapDescriptor.hueGreen,
                    ),
                    infoWindow: const InfoWindow(
                      title: 'Início na malha de ruas',
                    ),
                  ),
                if (end != null)
                  Marker(
                    markerId: const MarkerId('fim'),
                    position: end!,
                    infoWindow: const InfoWindow(title: 'Fim'),
                  ),
              },
              mapToolbarEnabled: false,
            ),
          ),
          SizedBox(
            height: 330,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'PROPOSTA PARA REVISÃO',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  TextField(
                    controller: names,
                    enabled: !busy,
                    decoration: const InputDecoration(
                      labelText: 'Bairros de Belém, separados por vírgula',
                      hintText: 'Cremação, Terra Firme, Curió-Utinga',
                    ),
                  ),
                  SwitchListTile(
                    value: mainRoadsOnly,
                    onChanged: busy
                        ? null
                        : (value) => setState(() {
                            mainRoadsOnly = value;
                            network = selectNetwork();
                            proposal = null;
                            fleet = null;
                            drafts = const [];
                          }),
                    title: const Text('Priorizar ruas, travessas e avenidas'),
                    subtitle: const Text(
                      'Passagens, becos e vias de serviço ficam fora da coleta. Podem aparecer como conexões necessárias. Ruas sem saída continuam incluídas.',
                    ),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: mapHost,
                    decoration: const InputDecoration(
                      labelText: 'Fonte de ruas',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'overpass-api.de',
                        child: Text('Overpass — fonte principal'),
                      ),
                      DropdownMenuItem(
                        value: 'overpass.private.coffee',
                        child: Text('Overpass — Private.coffee'),
                      ),
                    ],
                    onChanged: busy
                        ? null
                        : (value) {
                            if (value == null || value == mapHost) return;
                            service.close();
                            setState(() {
                              mapHost = value;
                              service = NeighborhoodCourseService(host: value);
                              consent = false;
                              error = null;
                            });
                          },
                  ),
                  CheckboxListTile(
                    value: consent,
                    onChanged: busy
                        ? null
                        : (v) => setState(() => consent = v ?? false),
                    title: const Text(
                      'Consultar limites e ruas no OpenStreetMap',
                    ),
                    subtitle: Text(
                      'Envia os nomes dos bairros e a área da consulta a $mapHost. Nenhum dado das contas é enviado.',
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: busy || !consent ? null : load,
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Carregar ruas dos bairros'),
                  ),
                  if (n != null) ...[
                    Text(
                      'Bairros carregados: ${n.outlines.map((o) => o.name).join(', ')}',
                    ),
                    if (service.mapUpdatedAt != null)
                      Text(
                        'Data da base consultada: ${service.mapUpdatedAt!.toIso8601String().split('T').first}. Confira mudanças locais antes da liberação.',
                      ),
                    Text(
                      '${n.requiredKeys.length} trechos de coleta neste modo. Confira os limites em azul. A cobertura não inclui as vias listadas como fora da coleta.',
                    ),
                    SwitchListTile(
                      value: blockingMode,
                      onChanged: busy
                          ? null
                          : (v) => setState(() => blockingMode = v),
                      title: const Text('Marcar trecho inacessível'),
                      subtitle: const Text(
                        'Toque no segmento para retirar também das conexões.',
                      ),
                    ),
                    if (blockedKeys.isNotEmpty) ...[
                      Text(
                        '${blockedKeys.length} segmentos bloqueados nesta proposta.',
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                final last = blockedKeys.last;
                                blockedKeys.remove(last);
                                blockedReasons.remove(last);
                                network = selectNetwork();
                                proposal = null;
                                fleet = null;
                                drafts = const [];
                              }),
                        child: const Text('Desfazer último bloqueio'),
                      ),
                    ],
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Marcar início'),
                          selected: !choosingEnd,
                          onSelected: busy
                              ? null
                              : (_) => setState(() => choosingEnd = false),
                        ),
                        ChoiceChip(
                          label: const Text('Marcar fim'),
                          selected: choosingEnd,
                          onSelected: busy
                              ? null
                              : (_) => setState(() => choosingEnd = true),
                        ),
                      ],
                    ),
                    const Text(
                      'Toque na rua de início e, se desejar, na rua de término. Sem fim definido, o percurso volta ao início. O acesso do terminal até essa rua precisa de revisão.',
                    ),
                    DropdownButtonFormField<int>(
                      initialValue: vehicleCount,
                      decoration: const InputDecoration(
                        labelText: 'Caminhões para esta proposta',
                      ),
                      items: [
                        for (var i = 1; i <= 6; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text('$i caminhão(ões)'),
                          ),
                      ],
                      onChanged: busy
                          ? null
                          : (value) => setState(() {
                              vehicleCount = value ?? 1;
                              proposal = null;
                              fleet = null;
                              drafts = const [];
                            }),
                    ),
                    if (vehicleCount > 1)
                      DropdownButtonFormField<FleetPlanningObjective>(
                        initialValue: fleetObjective,
                        decoration: const InputDecoration(
                          labelText: 'Prioridade da distribuição',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: FleetPlanningObjective.balanceJourneys,
                            child: Text('Equilibrar percursos entre caminhões'),
                          ),
                          DropdownMenuItem(
                            value: FleetPlanningObjective.reduceFleetDistance,
                            child: Text('Reduzir distância total da frota'),
                          ),
                        ],
                        onChanged: busy
                            ? null
                            : (value) => setState(() {
                                fleetObjective =
                                    value ??
                                    FleetPlanningObjective.balanceJourneys;
                                proposal = null;
                                fleet = null;
                                drafts = const [];
                              }),
                      ),
                    const Text(
                      'Compara três estratégias com coleta, deslocamento e retorno. Os veículos numerados serão atribuídos após a revisão.',
                    ),
                    FilledButton(
                      onPressed: busy || start == null ? null : generate,
                      child: const Text('Gerar proposta de cobertura'),
                    ),
                    if (n.deferredRoads.isNotEmpty)
                      ExpansionTile(
                        title: Text(
                          '${n.deferredRoads.length} vias fora da coleta neste modo',
                        ),
                        children: [
                          for (final road in n.deferredRoads)
                            ListTile(title: Text(road)),
                        ],
                      ),
                    if (n.deadEndRoads.isNotEmpty)
                      ExpansionTile(
                        title: Text(
                          '${n.deadEndRoads.length} ruas com possível trecho sem saída',
                        ),
                        subtitle: const Text(
                          'Continuam na coleta. Confira retorno, espaço de manobra e atendimento.',
                        ),
                        children: [
                          for (final road in n.deadEndRoads)
                            ListTile(title: Text(road)),
                        ],
                      ),
                    if (n.exclusions.isNotEmpty)
                      ExpansionTile(
                        title: Text(
                          '${n.exclusions.length} vias com acesso pendente',
                        ),
                        children: [
                          for (final x in n.exclusions)
                            ListTile(title: Text(x)),
                        ],
                      ),
                  ],
                  if (busy) const LinearProgressIndicator(),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  if (p != null) ...[
                    Text(
                      '${p.network.requiredKeys.length - p.uncovered.length}/${p.network.requiredKeys.length} trechos cobertos • ${(p.meters / 1000).toStringAsFixed(1)} km • ${p.repetitions} repetições de trechos',
                    ),
                    Text(
                      '${(p.transferMeters / 1000).toStringAsFixed(1)} km de deslocamento. Laranja: coleta; roxo: deslocamento; vermelho: sem cobertura.',
                    ),
                    if (!p.complete)
                      const Text(
                        'Proposta incompleta. Há ruas sem conexão permitida ou o fim não foi alcançado. Não pode ser enviada ao editor.',
                      ),
                  ],
                  if (fleet != null) ...[
                    Text(
                      '${fleet!.alternativesCompared} estratégias comparadas • escolhida: ${fleet!.strategy}',
                    ),
                    Text(
                      fleet!.objective == FleetPlanningObjective.balanceJourneys
                          ? 'Prioridade: reduzir o maior percurso individual; desempate pela distância total.'
                          : 'Prioridade: reduzir a distância total; desempate pelo maior percurso individual.',
                    ),
                    Text(
                      'Maior percurso individual: ${(fleet!.longestMeters / 1000).toStringAsFixed(1)} km. Divisão inicial: ${(fleet!.baselineLongestMeters! / 1000).toStringAsFixed(1)} km.',
                    ),
                    Text(
                      'Distância total da divisão inicial: ${(fleet!.baselineMeters! / 1000).toStringAsFixed(1)} km.',
                    ),
                    Text(
                      '${fleet!.routes.length} caminhões • cobertura completa • nenhuma coleta duplicada',
                    ),
                    Text(
                      '${(fleet!.meters / 1000).toStringAsFixed(1)} km totais da frota • ${(fleet!.transferMeters / 1000).toStringAsFixed(1)} km de deslocamento. Compare antes de escolher a quantidade de caminhões.',
                    ),
                    const Text(
                      'Uma cor por caminhão. Roxo: deslocamento, podendo atravessar ruas atendidas por outro caminhão.',
                    ),
                    for (var i = 0; i < fleet!.routes.length; i++)
                      ListTile(
                        leading: Icon(
                          Icons.local_shipping,
                          color: fleetColors[i],
                        ),
                        title: Text(
                          'Veículo ${i + 1} • ${fleet!.routes[i].network.requiredKeys.length} trechos',
                        ),
                        subtitle: Text(
                          '${((fleet!.routes[i].meters - fleet!.routes[i].transferMeters) / 1000).toStringAsFixed(1)} km de coleta • ${(fleet!.routes[i].transferMeters / 1000).toStringAsFixed(1)} km de deslocamento',
                        ),
                      ),
                    const Text(
                      'Confira os acessos e o equilíbrio de trabalho. Ainda não considera tempo de coleta, capacidade de carga ou descarregamento. Alterar um percurso pode mudar a distribuição e exige nova conferência.',
                    ),
                  ],
                  if (drafts.isNotEmpty)
                    FilledButton.icon(
                      onPressed:
                          busy || identical(savedProposal, fleet ?? proposal)
                          ? null
                          : saveFleet,
                      icon: const Icon(Icons.save),
                      label: Text(
                        identical(savedProposal, fleet ?? proposal)
                            ? 'Plano salvo'
                            : 'Salvar plano completo da frota',
                      ),
                    ),
                  if (drafts.isNotEmpty)
                    Text(
                      '${drafts.length} etapa(s), preservando todo o traçado. Revise e salve cada etapa no editor. A proposta não publica escalas automaticamente.',
                    ),
                  for (var i = 0; i < drafts.length; i++)
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              AdminMapCourseScreen(course: drafts[i]),
                        ),
                      ),
                      child: Text(
                        '${drafts[i].name} • ${(drafts[i].length / 1000).toStringAsFixed(1)} km',
                      ),
                    ),
                  const SizedBox(height: 8),
                  const Text(
                    'OpenStreetMap © contribuidores. A cobertura considera os trechos disponíveis no mapa, não confirma todas as ruas existentes. Esta versão reduz deslocamentos pela distância; não garante o menor tempo global. Conversões, lados de coleta, acesso do caminhão e vias pendentes devem ser conferidos antes da liberação.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
