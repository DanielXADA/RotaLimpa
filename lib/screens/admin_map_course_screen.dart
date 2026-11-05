import '../widgets/admin_design.dart';
import '../widgets/admin_course_summary.dart';
import '../models/course_access_plan.dart';
import 'admin_course_access_screen.dart';
import '../services/road_course_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/map_test_course.dart';
import '../services/proximity_test_service.dart';

class AdminMapCourseScreen extends StatefulWidget {
  const AdminMapCourseScreen({super.key, this.courseId, this.course});
  final String? courseId;
  final MapTestCourse? course;
  @override
  State<AdminMapCourseScreen> createState() => _AdminMapCourseScreenState();
}

class _AdminMapCourseScreenState extends State<AdminMapCourseScreen>
    with WidgetsBindingObserver {
  final name = TextEditingController(),
      email = TextEditingController(),
      coordinates = TextEditingController();
  final service = ProximityTestService();
  final roads = RoadCourseService();
  List<LatLng>? beforeRoads;
  List<String> suggestedStreetNames = const [];
  List<Map<String, dynamic>> suggestedSections = const [];
  CourseAccessPlan accessPlan = const CourseAccessPlan();
  bool snapRoads = false;
  final stops = <LatLng>[];
  int? roadStreet;
  final streets = <List<LatLng>>[[]];
  int selected = 0;
  bool reviewed = false, busy = false, running = false;
  String? savedId, testId, error;
  String session = '';
  double distance = 0;
  Timer? timer;
  GoogleMapController? controller;
  MapTestCourse? savedCourse;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final initial = widget.course;
    if (initial != null) {
      name.text = initial.name;
      accessPlan = initial.accessPlan;
      suggestedStreetNames = initial.suggestedStreetNames;
      suggestedSections = initial.suggestedSections;
      streets[0].addAll(initial.points);
      streets.addAll(initial.neighbors.map((s) => s.toList()));
      reviewed = initial.reviewed;
      savedId = widget.courseId;
      savedCourse = initial;
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    roads.close();
    controller?.dispose();
    name.dispose();
    email.dispose();
    coordinates.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Web perde foco ao clicar no celular/emulador ao lado; segue visível.
    final shouldPause = kIsWeb
        ? state == AppLifecycleState.hidden ||
              state == AppLifecycleState.paused ||
              state == AppLifecycleState.detached
        : state != AppLifecycleState.resumed;
    if (shouldPause && running) {
      pause();
    }
  }

  Future<void> task(Future<void> Function() action) async {
    if (busy) return;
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
              : e is StateError
              ? e.message.toString()
              : 'Não foi possível concluir. Confira a conexão e as permissões.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() => task(() async {
    final course = MapTestCourse(
      name: name.text,
      accessPlan: accessPlan,
      suggestedStreetNames: suggestedStreetNames,
      suggestedSections: suggestedSections,
      points: streets.first,
      neighbors: streets.skip(1).toList(),
      reviewed: reviewed,
    );
    final id = await service.saveCourse(course);
    if (mounted) {
      setState(() {
        savedId = id;
        savedCourse = course;
      });
    }
  });
  Future<void> prepare() => task(() async {
    final id = await service.prepare(savedId!, savedCourse!, email.text);
    if (mounted) {
      setState(() {
        testId = id;
        session = id;
        distance = 0;
      });
    }
  });
  Future<void> tick() async {
    if (busy || !running || testId == null) return;
    await task(() async {
      final course = savedCourse!;
      final next = (distance + 30).clamp(0.0, course.length);
      final done = next >= course.length;
      await service.update(
        testId!,
        course,
        next,
        done ? 'concluido' : 'coletando',
        session,
      );
      if (mounted) {
        setState(() {
          distance = next;
          running = !done;
        });
      }
      if (done) timer?.cancel();
    });
    // Network failure stops the simulator; never silently skips updates.
    if (error != null && mounted) {
      timer?.cancel();
      setState(() => running = false);
    }
  }

  Future<void> start() => task(() async {
    await service.update(testId!, savedCourse!, distance, 'coletando', session);
    if (!mounted) return;
    setState(() => running = true);
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 4), (_) => tick());
  });
  Future<void> pause() async {
    timer?.cancel();
    if (mounted) setState(() => running = false);
    if (testId != null) {
      await task(
        () =>
            service.update(testId!, savedCourse!, distance, 'pausado', session),
      );
    }
  }

  Future<void> restart() => task(() async {
    timer?.cancel();
    final newSession = '${testId}_${DateTime.now().millisecondsSinceEpoch}';
    await service.update(testId!, savedCourse!, 0, 'pausado', newSession);
    if (mounted) {
      setState(() {
        session = newSession;
        distance = 0;
        running = false;
      });
    }
  });
  Future<void> suggestRoads() async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Calcular pelas ruas?'),
        content: Text(
          'Serão enviados ${streets[selected].length} pontos de passagem ao serviço público OSRM. A ordem será mantida. Confira as ruas e o sentido antes de salvar; a sugestão não verifica medidas do caminhão.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Calcular'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    await task(() async {
      final index = selected;
      final original = List<LatLng>.of(streets[index]);
      final calculated = await roads.calculate(original);
      if (!mounted) return;
      setState(() {
        beforeRoads = original;
        roadStreet = index;
        streets[index] = calculated;
        if (index == 0) {
          suggestedStreetNames = roads.suggestedStreetNames;
          suggestedSections = roads.suggestedSections;
        }
        reviewed = false;
      });
    });
  }

  Future<void> addSnappedPoint(LatLng point) => task(() async {
    final next = [...stops, point];
    if (next.length > 25) {
      throw StateError('Limite de 25 pontos de passagem. Salve esta etapa.');
    }
    if (next.length == 1) {
      setState(() {
        stops.add(point);
        streets[0] = [point];
        reviewed = false;
      });
      return;
    }
    final calculated = await roads.calculate(next);
    if (!mounted) return;
    setState(() {
      stops
        ..clear()
        ..addAll(next);
      streets[0] = calculated;
      suggestedStreetNames = roads.suggestedStreetNames;
      suggestedSections = roads.suggestedSections;
      reviewed = false;
    });
  });

  Future<void> undoSnappedPoint() => task(() async {
    if (stops.isEmpty) return;
    final next = stops.sublist(0, stops.length - 1);
    final calculated = next.length >= 2 ? await roads.calculate(next) : next;
    if (!mounted) return;
    setState(() {
      stops
        ..clear()
        ..addAll(next);
      streets[0] = List.of(calculated);
      suggestedStreetNames = next.length >= 2
          ? roads.suggestedStreetNames
          : const [];
      suggestedSections = next.length >= 2 ? roads.suggestedSections : const [];
      reviewed = false;
    });
  });

  Future<void> focusCoordinates() async {
    try {
      final pair = coordinates.text
          .split(RegExp(r'[,;\s]+'))
          .where((s) => s.isNotEmpty)
          .toList();
      if (pair.length != 2) throw const FormatException();
      final lat = double.parse(pair[0]), lng = double.parse(pair[1]);
      if (!lat.isFinite || !lng.isFinite || lat.abs() > 90 || lng.abs() > 180) {
        throw const FormatException();
      }
      await controller?.animateCamera(
        CameraUpdate.newLatLngZoom(LatLng(lat, lng), 18),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Informe latitude e longitude separadas por vírgula, com ponto decimal.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final immutable = savedId != null;
    final route = streets.first;
    final initial = route.isNotEmpty
        ? route.first
        : const LatLng(-1.4557549, -48.4901799);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          immutable ? 'Percurso salvo • teste' : 'Desenhar percurso no mapa',
        ),
      ),
      body: AdminMapWorkspace(
        children: [
          if (!immutable)
            SwitchListTile(
              title: const Text('Ajustar às ruas a cada ponto'),
              subtitle: const Text(
                'Envia os pontos ao OSRM para recalcular o caminho. Confira o resultado.',
              ),
              value: snapRoads,
              onChanged: busy
                  ? null
                  : (value) {
                      if (value && streets[0].length > 25) {
                        setState(
                          () => error =
                              'Use esta opção em um novo percurso com até 25 pontos marcados.',
                        );
                        return;
                      }
                      setState(() {
                        snapRoads = value;
                        stops
                          ..clear()
                          ..addAll(streets[0]);
                      });
                    },
            ),
          Expanded(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(target: initial, zoom: 16),
              onMapCreated: (c) => controller = c,
              onTap: immutable || busy
                  ? null
                  : (point) {
                      if (snapRoads && selected == 0) {
                        unawaited(addSnappedPoint(point));
                        return;
                      }
                      setState(() {
                        streets[selected].add(point);
                        if (selected == 0) {
                          suggestedStreetNames = const [];
                          suggestedSections = const [];
                        }
                        reviewed = false;
                      });
                    },
              polylines: {
                for (var i = 0; i < streets.length; i++)
                  Polyline(
                    polylineId: PolylineId('rua-$i'),
                    points: List.of(streets[i]),
                    color: i == 0 ? Colors.orange : Colors.blueGrey,
                    width: i == 0 ? 6 : 4,
                  ),
              },
              markers: {
                if (!immutable && route.length <= 25)
                  for (var i = 0; i < route.length; i++)
                    Marker(
                      markerId: MarkerId('ponto-$i'),
                      position: route[i],
                      draggable: !busy && !snapRoads,
                      icon: BitmapDescriptor.defaultMarkerWithHue(
                        i == 0
                            ? BitmapDescriptor.hueGreen
                            : BitmapDescriptor.hueOrange,
                      ),
                      infoWindow: InfoWindow(
                        title: 'Ponto ${i + 1}',
                        snippet: 'Arraste para ajustar',
                      ),
                      onDragEnd: (p) => setState(() {
                        streets[0][i] = p;
                        suggestedStreetNames = const [];
                        suggestedSections = const [];
                        reviewed = false;
                      }),
                    ),
                if (route.isNotEmpty && (immutable || route.length > 25))
                  Marker(
                    markerId: const MarkerId('inicio'),
                    position: route.first,
                    infoWindow: const InfoWindow(title: 'Início do percurso'),
                  ),
                if (route.length > 1 && (immutable || route.length > 25))
                  Marker(
                    markerId: const MarkerId('fim'),
                    position: route.last,
                    infoWindow: const InfoWindow(title: 'Fim do percurso'),
                  ),
                if (testId != null)
                  Marker(
                    markerId: const MarkerId('caminhao-simulado'),
                    position: savedCourse!.positionAt(distance),
                    icon: BitmapDescriptor.defaultMarkerWithHue(
                      BitmapDescriptor.hueAzure,
                    ),
                    infoWindow: const InfoWindow(title: 'Caminhão simulado'),
                  ),
              },
              myLocationEnabled: false,
              myLocationButtonEnabled: false,
              mapToolbarEnabled: false,
            ),
          ),
          SizedBox(
            height: 290,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AdminCourseSummary(
                    points: route,
                    reviewed: reviewed,
                    saved: immutable,
                    streets: suggestedStreetNames,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'TESTE CONTROLADO • sem caminhão real',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Text(
                    'Marque início, pontos de passagem e fim na ordem da coleta. Arraste os marcadores para ajustar ou use Calcular pelas ruas. Confira o traçado sugerido antes de salvar.',
                  ),
                  if (route.length >= 2)
                    OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () async {
                              if (immutable) {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => AdminMapCourseScreen(
                                      course: savedCourse,
                                    ),
                                  ),
                                );
                                return;
                              }
                              final plan = await Navigator.of(context)
                                  .push<CourseAccessPlan>(
                                    MaterialPageRoute(
                                      builder: (_) => AdminCourseAccessScreen(
                                        route: List.of(route),
                                        initial: accessPlan,
                                      ),
                                    ),
                                  );
                              if (plan != null && mounted) {
                                setState(() {
                                  accessPlan = plan;
                                  reviewed = false;
                                });
                              }
                            },
                      icon: const Icon(Icons.add_location_alt_outlined),
                      label: Text(
                        immutable
                            ? 'Criar cópia para ajustar acesso'
                            : 'Trechos inacessíveis e pontos alternativos',
                      ),
                    ),
                  if (accessPlan.blocked.isNotEmpty ||
                      accessPlan.alternatives.isNotEmpty)
                    Text(
                      '${accessPlan.blocked.length} bloqueios • ${accessPlan.alternatives.length} pontos alternativos. Confira o traçado antes de salvar.',
                    ),
                  if (!immutable) ...[
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: 'Bairro / nome do percurso',
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: coordinates,
                            decoration: const InputDecoration(
                              labelText: 'Centralizar em latitude, longitude',
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: busy ? null : focusCoordinates,
                          child: const Text('Ir'),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (var i = 0; i < streets.length; i++)
                          ChoiceChip(
                            label: Text(
                              i == 0 ? 'Percurso de coleta' : 'Rua vizinha $i',
                            ),
                            selected: selected == i,
                            onSelected: busy
                                ? null
                                : (_) => setState(() => selected = i),
                          ),
                        TextButton(
                          onPressed: busy || streets.length >= 13
                              ? null
                              : () => setState(() {
                                  streets.add([]);
                                  selected = streets.length - 1;
                                  reviewed = false;
                                }),
                          child: const Text('Adicionar rua vizinha'),
                        ),
                        FilledButton.icon(
                          onPressed:
                              busy ||
                                  streets[selected].length < 2 ||
                                  streets[selected].length > 25
                              ? null
                              : suggestRoads,
                          icon: const Icon(Icons.alt_route),
                          label: const Text('Calcular pelas ruas'),
                        ),
                        if (beforeRoads != null && roadStreet == selected)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                    streets[selected] = List.of(beforeRoads!);
                                    if (selected == 0) {
                                      suggestedStreetNames = const [];
                                      suggestedSections = const [];
                                    }
                                    beforeRoads = null;
                                    reviewed = false;
                                  }),
                            child: const Text('Desfazer cálculo'),
                          ),
                        TextButton(
                          onPressed: busy || streets[selected].isEmpty
                              ? null
                              : snapRoads && selected == 0
                              ? undoSnappedPoint
                              : () => setState(() {
                                  streets[selected].removeLast();
                                  if (selected == 0) {
                                    suggestedStreetNames = const [];
                                    suggestedSections = const [];
                                  }
                                  reviewed = false;
                                }),
                          child: const Text('Desfazer ponto'),
                        ),
                        if (selected > 0)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(() {
                                    beforeRoads = null;
                                    roadStreet = null;
                                    streets.removeAt(selected);
                                    selected = 0;
                                    reviewed = false;
                                  }),
                            child: const Text('Remover rua vizinha'),
                          ),
                      ],
                    ),
                    Text(
                      '${route.length} pontos no percurso. Ruas vizinhas: ${streets.length - 1}.',
                    ),
                    CheckboxListTile(
                      value: reviewed,
                      onChanged: (v) => setState(() => reviewed = v ?? false),
                      title: const Text(
                        'Conferi o percurso e desenhei todas as ruas vizinhas que podem se confundir com o GPS.',
                      ),
                    ),
                    FilledButton(
                      onPressed: busy ? null : save,
                      child: const Text('Salvar percurso'),
                    ),
                  ] else ...[
                    Text(
                      'Salvo: ${savedCourse!.name} • ${savedCourse!.length.round()} m. Pode ser selecionado nas escalas, após revisão operacional.',
                    ),
                    if (!savedCourse!.reviewed)
                      const Text(
                        'Conferência pendente: revise o percurso e as ruas vizinhas antes de gerar o código. O e-mail não libera esta etapa.',
                      ),
                    if (testId == null) ...[
                      OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                savedId = null;
                                savedCourse = null;
                                reviewed = false;
                                selected = 0;
                                beforeRoads = null;
                                roadStreet = null;
                                error = null;
                              }),
                        icon: const Icon(Icons.edit_location_alt_outlined),
                        label: const Text(
                          'Revisar percurso e salvar nova versão',
                        ),
                      ),
                      TextField(
                        controller: email,
                        decoration: InputDecoration(
                          labelText:
                              'E-mail do morador que participará do teste',
                          helperText: savedCourse!.reviewed
                              ? 'Percurso conferido. Informe a conta do morador para gerar o código.'
                              : 'Primeiro use Revisar percurso e conclua a conferência.',
                        ),
                      ),
                      FilledButton(
                        onPressed: busy || !savedCourse!.reviewed
                            ? null
                            : prepare,
                        child: const Text('Preparar teste para este morador'),
                      ),
                    ] else ...[
                      SelectableText('Código do teste: $testId'),
                      TextButton(
                        onPressed: () =>
                            Clipboard.setData(ClipboardData(text: testId!)),
                        child: const Text('Copiar código'),
                      ),
                      Text(
                        '${distance.round()} / ${savedCourse!.length.round()} m • ${running ? 'Simulando' : 'Parado'}',
                      ),
                      const Text(
                        'Conecte o APK do morador com este código e aguarde GPS preciso. Depois inicie a simulação. O teste transmite uma posição a cada 4 segundos.',
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilledButton(
                            onPressed:
                                busy ||
                                    running ||
                                    distance >= savedCourse!.length
                                ? null
                                : start,
                            child: const Text('Iniciar simulação'),
                          ),
                          TextButton(
                            onPressed: busy || !running ? null : pause,
                            child: const Text('Pausar'),
                          ),
                          TextButton(
                            onPressed: busy || running ? null : restart,
                            child: const Text('Reiniciar teste'),
                          ),
                        ],
                      ),
                    ],
                  ],
                  if (error != null)
                    Text(error!, style: const TextStyle(color: Colors.red)),
                  if (busy) const LinearProgressIndicator(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
