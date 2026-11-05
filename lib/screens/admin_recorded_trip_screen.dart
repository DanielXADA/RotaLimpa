import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/admin_operational_report.dart';
import '../utils/app_colors.dart';

class RecordedTripPoint {
  const RecordedTripPoint(this.position, this.time);
  final LatLng position;
  final DateTime? time;
}

/// Preserves recorded order. Invalid samples create gaps instead of guessed paths.
List<RecordedTripPoint?> recordedTripPoints(Object? raw) {
  if (raw is! List) return const [];
  return raw.take(5000).map((p) {
    if (p is! Map) return null;
    final lat = p['latitude'], lng = p['longitude'];
    if (lat is! num ||
        lng is! num ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat.abs() > 90 ||
        lng.abs() > 180) {
      return null;
    }
    return RecordedTripPoint(
      LatLng(lat.toDouble(), lng.toDouble()),
      reportTimestamp(p['timestamp']),
    );
  }).toList();
}

class AdminRecordedTripScreen extends StatefulWidget {
  const AdminRecordedTripScreen({
    super.key,
    required this.points,
    required this.routeId,
    this.mapBuilder,
  });
  final List<RecordedTripPoint?> points;
  final String routeId;
  final Widget Function(Set<Marker>, Set<Polyline>)? mapBuilder;
  @override
  State<AdminRecordedTripScreen> createState() => _TripState();
}

class _TripState extends State<AdminRecordedTripScreen> {
  int index = 0;
  bool follow = true;
  GoogleMapController? controller;
  @override
  void initState() {
    super.initState();
    index = widget.points.indexWhere((p) => p != null);
    if (index < 0) index = 0;
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  void select(int i) {
    setState(() => index = i);
    final point = widget.points[i];
    if (follow && point != null) {
      controller?.animateCamera(CameraUpdate.newLatLng(point.position));
    }
  }

  @override
  Widget build(BuildContext context) {
    final valid = widget.points.whereType<RecordedTripPoint>().toList();
    if (valid.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Trajeto registrado')),
        body: const Center(
          child: Text('Este recibo não contém posições válidas.'),
        ),
      );
    }
    final current = widget.points[index];
    final lines = <Polyline>{};
    var segment = <LatLng>[];
    void finish() {
      if (segment.length > 1) {
        lines.add(
          Polyline(
            polylineId: PolylineId('segment-${lines.length}'),
            points: List.of(segment),
            color: AppColors.blueDark,
            width: 5,
          ),
        );
      }
      segment = [];
    }

    for (final point in widget.points.take(index + 1)) {
      if (point == null) {
        finish();
      } else {
        segment.add(point.position);
      }
    }
    finish();
    final markers = current == null
        ? <Marker>{}
        : {
            Marker(
              markerId: const MarkerId('recorded'),
              position: current.position,
              infoWindow: InfoWindow(title: reportDate(current.time)),
            ),
          };
    return Scaffold(
      appBar: AppBar(title: const Text('Trajeto registrado')),
      body: LayoutBuilder(
        builder: (context, bounds) {
          final controls = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.routeId,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Histórico, sem transmissão ao vivo. As linhas ligam amostras GPS; não confirmam ruas coletadas. Até 5.000 amostras do recibo são exibidas.',
              ),
              const SizedBox(height: 8),
              Text(
                'Amostra ${index + 1}/${widget.points.length} • ${current == null ? 'Posição inválida; intervalo sem traçado' : reportDate(current.time)}',
              ),
              if (widget.points.length > 1)
                Slider(
                  value: index.toDouble(),
                  max: (widget.points.length - 1).toDouble(),
                  label: 'Amostra ${index + 1}',
                  onChanged: (v) => select(v.round()),
                ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: index == 0 ? null : () => select(index - 1),
                    icon: const Icon(Icons.skip_previous),
                    label: const Text('Anterior'),
                  ),
                  OutlinedButton.icon(
                    onPressed: index >= widget.points.length - 1
                        ? null
                        : () => select(index + 1),
                    icon: const Icon(Icons.skip_next),
                    label: const Text('Próxima amostra'),
                  ),
                  FilterChip(
                    label: const Text('Centralizar amostra'),
                    selected: follow,
                    onSelected: (v) {
                      setState(() => follow = v);
                      if (v) select(index);
                    },
                  ),
                ],
              ),
            ],
          );
          final map =
              widget.mapBuilder?.call(markers, lines) ??
              GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: valid.first.position,
                  zoom: 16,
                ),
                markers: markers,
                polylines: lines,
                onMapCreated: (c) => controller = c,
                mapToolbarEnabled: false,
                myLocationButtonEnabled: false,
              );
          return Column(
            children: [
              Expanded(child: map),
              SizedBox(
                height: (bounds.maxHeight * .42).clamp(120.0, 310.0),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: controls,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
