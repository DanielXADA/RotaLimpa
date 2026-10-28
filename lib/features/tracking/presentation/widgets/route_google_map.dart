import 'dart:ui' as ui;
import '../../../../models/route_guidance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../utils/app_colors.dart';
import '../cubit/tracking_cubit.dart';
import '../cubit/tracking_state.dart';

class RouteGoogleMap extends StatefulWidget {
  const RouteGoogleMap({super.key});

  @override
  State<RouteGoogleMap> createState() => _RouteGoogleMapState();
}

class _RouteGoogleMapState extends State<RouteGoogleMap> {
  GoogleMapController? _mapController;
  BitmapDescriptor? _vehicleIcon;
  bool _following = true, _programmatic = false;
  double _bearing = 0;
  @override
  void initState() {
    super.initState();
    _prepareIcon();
  }

  Future<void> _prepareIcon() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final arrow = Path()
      ..moveTo(48, 8)
      ..lineTo(78, 80)
      ..lineTo(48, 65)
      ..lineTo(18, 80)
      ..close();
    canvas.drawShadow(arrow, AppColors.navy, 6, true);
    canvas.drawPath(arrow, Paint()..color = AppColors.primary);
    canvas.drawPath(
      arrow,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(96, 96);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    image.dispose();
    if (mounted && bytes != null) {
      setState(
        () => _vehicleIcon = BitmapDescriptor.bytes(
          bytes.buffer.asUint8List(),
          width: 48,
          height: 48,
        ),
      );
    }
  }

  double _vehicleBearing(TrackingState state) {
    if (!state.isSimulando &&
        state.speed > 1 &&
        state.heading.isFinite &&
        state.heading >= 0) {
      _bearing = state.heading % 360;
    } else if (state.posicaoAnterior != null &&
        state.posicaoAtual != null &&
        RouteGuidance.distanceBetween(
              state.posicaoAnterior!,
              state.posicaoAtual!,
            ) >=
            3) {
      _bearing = RouteGuidance.bearing(
        state.posicaoAnterior!,
        state.posicaoAtual!,
      );
    }
    return _bearing;
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  Set<Marker> _criarMarcadores(LatLng? posicaoAtual) {
    if (posicaoAtual == null) return const {};

    return {
      Marker(
        markerId: const MarkerId('veiculo'),
        position: posicaoAtual,
        infoWindow: const InfoWindow(title: 'Veículo de coleta'),
        icon:
            _vehicleIcon ??
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        rotation: _bearing,
        flat: true,
        anchor: const Offset(.5, .5),
        zIndexInt: 3,
      ),
    };
  }

  Set<Polyline> _criarPolylines(
    List<LatLng> rotaDetalhada,
    List<LatLng> rotaValidada,
  ) {
    return {
      if (rotaDetalhada.isNotEmpty)
        Polyline(
          polylineId: const PolylineId('rota_planejada'),
          points: rotaDetalhada,
          color: AppColors.blueDark,
          width: 9,
          zIndex: 1,
          jointType: JointType.round,
        ),
      if (rotaValidada.length >= 2)
        Polyline(
          polylineId: const PolylineId('rota_validada'),
          points: rotaValidada,
          color: AppColors.primary,
          width: 10,
          zIndex: 2,
          jointType: JointType.round,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<TrackingCubit, TrackingState>(
      listenWhen: (previous, current) {
        final recenter =
            previous.cameraFollowTick != current.cameraFollowTick &&
            previous.posicaoAtual == current.posicaoAtual;
        if (recenter) {
          _following = true;
        }
        return current.posicaoAtual != null &&
            (recenter || previous.posicaoAtual != current.posicaoAtual);
      },
      listener: (context, state) async {
        final target = state.posicaoAtual;
        if (target != null && _mapController != null && _following) {
          _programmatic = true;
          try {
            await _mapController!.animateCamera(
              CameraUpdate.newCameraPosition(
                CameraPosition(
                  target: target,
                  zoom: 18,
                  tilt: 45,
                  bearing: _vehicleBearing(state),
                ),
              ),
            );
          } finally {
            _programmatic = false;
          }
        }
      },
      child: BlocBuilder<TrackingCubit, TrackingState>(
        buildWhen: (previous, current) {
          return previous.posicaoAtual != current.posicaoAtual ||
              previous.rotaDetalhada != current.rotaDetalhada ||
              previous.ultimoIndiceValidado != current.ultimoIndiceValidado;
        },
        builder: (context, state) {
          _vehicleBearing(state);
          final posicao = state.posicaoAtual ?? const LatLng(0, 0);

          return GoogleMap(
            key: const ValueKey('mapa-rota-principal'),
            style:
                '[{"featureType":"poi","stylers":[{"visibility":"off"}]},{"featureType":"transit","stylers":[{"visibility":"off"}]}]',
            buildingsEnabled: false,
            initialCameraPosition: CameraPosition(target: posicao, zoom: 17),
            onMapCreated: (controller) {
              _mapController = controller;
            },
            onCameraMoveStarted: () {
              if (!_programmatic) _following = false;
            },
            padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 110,
              bottom: MediaQuery.paddingOf(context).bottom + 150,
            ),
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            compassEnabled: false,
            markers: _criarMarcadores(state.posicaoAtual),
            polylines: _criarPolylines(state.rotaDetalhada, state.rotaValidada),
          );
        },
      ),
    );
  }
}
