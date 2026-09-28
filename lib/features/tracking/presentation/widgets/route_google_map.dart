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
        icon: BitmapDescriptor.defaultMarkerWithHue(
          BitmapDescriptor.hueGreen,
        ),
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
          color: const Color(0xFFDCE7DC),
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
      listenWhen: (previous, current) =>
          previous.cameraFollowTick != current.cameraFollowTick &&
          current.posicaoAtual != null,
      listener: (context, state) {
        final target = state.posicaoAtual;
        if (target != null && _mapController != null) {
          _mapController!.animateCamera(
            CameraUpdate.newLatLngZoom(target, 17),
          );
        }
      },
      child: BlocBuilder<TrackingCubit, TrackingState>(
        buildWhen: (previous, current) {
          return previous.posicaoAtual != current.posicaoAtual ||
              previous.rotaDetalhada != current.rotaDetalhada ||
              previous.ultimoIndiceValidado != current.ultimoIndiceValidado;
        },
        builder: (context, state) {
          final posicao = state.posicaoAtual ?? const LatLng(0, 0);

          return GoogleMap(
            key: const ValueKey('mapa-rota-principal'),
            initialCameraPosition: CameraPosition(
              target: posicao,
              zoom: 17,
            ),
            onMapCreated: (controller) {
              _mapController = controller;
            },
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            compassEnabled: false,
            markers: _criarMarcadores(state.posicaoAtual),
            polylines: _criarPolylines(
              state.rotaDetalhada,
              state.rotaValidada,
            ),
          );
        },
      ),
    );
  }
}
