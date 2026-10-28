import '../models/belem_boundary.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/course_access_plan.dart';

class AdminCourseAccessScreen extends StatefulWidget {
  const AdminCourseAccessScreen({
    super.key,
    required this.route,
    required this.initial,
  });
  final List<LatLng> route;
  final CourseAccessPlan initial;
  @override
  State<AdminCourseAccessScreen> createState() =>
      _AdminCourseAccessScreenState();
}

class _AdminCourseAccessScreenState extends State<AdminCourseAccessScreen> {
  late final List<BlockedCourseSection> blocked;
  late final List<AlternativePickupPoint> alternatives;
  final pending = <LatLng>[];
  final name = TextEditingController(), reason = TextEditingController();
  bool alternativeMode = false;
  String? error;
  @override
  void initState() {
    super.initState();
    blocked = List.of(widget.initial.blocked);
    alternatives = List.of(widget.initial.alternatives);
  }

  @override
  void dispose() {
    name.dispose();
    reason.dispose();
    super.dispose();
  }

  Future<void> addAlternative(LatLng p) async {
    try {
      final municipality = await BelemBoundary.load();
      if (!mounted) return;
      if (!municipality.contains(p)) {
        setState(
          () => error =
              'Escolha um ponto de entrega dentro do município de Belém.',
        );
        return;
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Não foi possível conferir o limite de Belém. Tente novamente.',
        );
      }
      return;
    }

    if (distanceToAccessLine(p, widget.route) > 25) {
      setState(
        () => error =
            'Marque um ponto junto à rua atendida pelo caminhão, a até 25 m do traçado.',
      );
      return;
    }
    final label = TextEditingController(), guide = TextEditingController();
    var checked = false;
    final result = await showDialog<AlternativePickupPoint>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Ponto de coleta alternativo'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: label,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Nome do ponto',
                    ),
                  ),
                  TextField(
                    controller: guide,
                    maxLength: 300,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Onde o morador deve colocar os resíduos',
                    ),
                  ),
                  CheckboxListTile(
                    value: checked,
                    onChanged: (v) => update(() => checked = v ?? false),
                    title: const Text(
                      'Conferi o acesso do caminhão e o caminho a pé até este ponto',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                AlternativePickupPoint(
                  id: 'ponto-${DateTime.now().microsecondsSinceEpoch}',
                  name: label.text.trim(),
                  instructions: guide.text.trim(),
                  position: p,
                  accessConfirmed: checked,
                ),
              ),
              child: const Text('Adicionar'),
            ),
          ],
        ),
      ),
    );
    label.dispose();
    guide.dispose();
    if (result == null || !mounted) return;
    try {
      result.validate();
      setState(() => alternatives.add(result));
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  void addBlocked() {
    try {
      final section = BlockedCourseSection(
        name.text.trim(),
        reason.text.trim(),
        pending,
      );
      setState(() {
        blocked.add(section);
        pending.clear();
        name.clear();
        reason.clear();
        error = null;
      });
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Acesso do caminhão e pontos alternativos'),
    ),
    body: Column(
      children: [
        Expanded(
          child: GoogleMap(
            initialCameraPosition: CameraPosition(
              target: widget.route.first,
              zoom: 16,
            ),
            onTap: (p) {
              if (alternativeMode) {
                addAlternative(p);
              } else {
                setState(() => pending.add(p));
              }
            },
            polylines: {
              Polyline(
                polylineId: const PolylineId('coleta'),
                points: widget.route,
                color: Colors.orange,
                width: 5,
              ),
              for (var i = 0; i < blocked.length; i++)
                Polyline(
                  polylineId: PolylineId('bloqueio-$i'),
                  points: blocked[i].points,
                  color: Colors.red,
                  width: 7,
                ),
              if (pending.isNotEmpty)
                Polyline(
                  polylineId: const PolylineId('rascunho'),
                  points: pending,
                  color: Colors.redAccent,
                  width: 5,
                ),
            },
            markers: {
              for (final a in alternatives)
                Marker(
                  markerId: MarkerId(a.id),
                  position: a.position,
                  icon: BitmapDescriptor.defaultMarkerWithHue(
                    BitmapDescriptor.hueAzure,
                  ),
                  infoWindow: InfoWindow(
                    title: a.name,
                    snippet: a.instructions,
                  ),
                ),
              for (var i = 0; i < pending.length; i++)
                Marker(markerId: MarkerId('marcacao-$i'), position: pending[i]),
            },
            mapToolbarEnabled: false,
          ),
        ),
        SizedBox(
          height: 340,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Perfil provisório: até 10,2 m de comprimento e 2,6 m de largura; referência de PBT de 25 t. Altura, peso real e diâmetro de giro pendentes. As marcações dependem de conferência local.',
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Trecho inacessível'),
                      selected: !alternativeMode,
                      onSelected: (_) =>
                          setState(() => alternativeMode = false),
                    ),
                    ChoiceChip(
                      label: const Text('Ponto alternativo'),
                      selected: alternativeMode,
                      onSelected: (_) => setState(() => alternativeMode = true),
                    ),
                  ],
                ),
                Text(
                  alternativeMode
                      ? 'Toque na rua acessível onde o caminhão coletará. Confira a área para os resíduos e o caminho a pé.'
                      : 'Marque o início, as curvas e o fim da parte que o caminhão não deve percorrer. Apenas essa parte será bloqueada.',
                ),
                if (!alternativeMode) ...[
                  TextField(
                    controller: name,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Rua / trecho',
                    ),
                  ),
                  TextField(
                    controller: reason,
                    maxLength: 300,
                    decoration: const InputDecoration(
                      labelText: 'Motivo: acesso estreito, falta de manobra...',
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton(
                        onPressed: addBlocked,
                        child: const Text('Adicionar bloqueio'),
                      ),
                      TextButton(
                        onPressed: pending.isEmpty
                            ? null
                            : () => setState(() => pending.removeLast()),
                        child: const Text('Desfazer ponto'),
                      ),
                    ],
                  ),
                ],
                for (var i = 0; i < blocked.length; i++)
                  ListTile(
                    title: Text(blocked[i].name),
                    subtitle: Text(blocked[i].reason),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => setState(() => blocked.removeAt(i)),
                    ),
                  ),
                for (var i = 0; i < alternatives.length; i++)
                  ListTile(
                    title: Text(alternatives[i].name),
                    subtitle: Text(alternatives[i].instructions),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => setState(() => alternatives.removeAt(i)),
                    ),
                  ),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                const Text(
                  'Estas marcações pertencem ao rascunho. O ponto será atribuído ao morador na revisão de alertas, com confirmação administrativa.',
                ),
                FilledButton(
                  onPressed: pending.isNotEmpty
                      ? null
                      : () => Navigator.pop(
                          context,
                          CourseAccessPlan(
                            blocked: List.of(blocked),
                            alternatives: List.of(alternatives),
                          ),
                        ),
                  child: const Text('Aplicar ao rascunho'),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
