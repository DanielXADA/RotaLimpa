import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../utils/app_colors.dart';

class CitizenMapScreen extends StatefulWidget {
  final Future<LatLng?> Function()? locationLoader;
  final Widget Function(GoogleMap)? mapBuilder;

  const CitizenMapScreen({super.key, this.locationLoader, this.mapBuilder});

  @override
  State<CitizenMapScreen> createState() => _CitizenMapScreenState();
}

class _CitizenMapScreenState extends State<CitizenMapScreen> {
  static const _belemCenter = LatLng(-1.4558, -48.4902);

  GoogleMapController? _controller;
  LatLng? _currentLocation;
  bool _loadingLocation = true;
  String? _locationMessage;

  @override
  void initState() {
    super.initState();
    _loadLocation();
  }

  Future<LatLng?> _defaultLocationLoader() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('GPS desligado');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError('Permissão de localização indisponível');
    }

    Position? position;
    try {
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {
      position = await Geolocator.getLastKnownPosition();
    }

    if (position == null) return null;
    return LatLng(position.latitude, position.longitude);
  }

  Future<void> _loadLocation() async {
    if (mounted) {
      setState(() {
        _loadingLocation = true;
        _locationMessage = null;
      });
    }

    try {
      final location =
          await (widget.locationLoader ?? _defaultLocationLoader)();
      if (!mounted) return;
      setState(() {
        _currentLocation = location;
        _loadingLocation = false;
        _locationMessage = location == null
            ? 'Não foi possível obter sua localização. O mapa foi aberto no centro de Belém.'
            : null;
      });
      if (location != null) {
        await _controller?.animateCamera(
          CameraUpdate.newLatLngZoom(location, 17),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _currentLocation = null;
        _loadingLocation = false;
        _locationMessage =
            'Ative o GPS e permita o acesso à localização para abrir o mapa onde você está.';
      });
    }
  }

  Future<void> _centerOnCurrentLocation() async {
    final location = _currentLocation;
    if (location == null) {
      await _loadLocation();
      return;
    }
    await _controller?.animateCamera(CameraUpdate.newLatLngZoom(location, 17));
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mapa de Belém')),
    body: _loadingLocation
        ? const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Localizando você…'),
              ],
            ),
          )
        : Stack(
            children: [
              Positioned.fill(child: _buildMap()),
              if (_locationMessage case final message?)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 24,
                  child: SafeArea(
                    top: false,
                    child: Material(
                      color: Colors.white,
                      elevation: 3,
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.location_off_outlined,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Text(message)),
                            TextButton(
                              onPressed: _loadLocation,
                              child: const Text('Tentar'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
    floatingActionButton: _loadingLocation
        ? null
        : FloatingActionButton.small(
            onPressed: _centerOnCurrentLocation,
            tooltip: 'Minha localização',
            child: const Icon(Icons.my_location),
          ),
  );

  Widget _buildMap() {
    final target = _currentLocation ?? _belemCenter;
    final map = GoogleMap(
      key: const ValueKey('mapa-cidadao-belem'),
      initialCameraPosition: CameraPosition(
        target: target,
        zoom: _currentLocation == null ? 13 : 17,
      ),
      minMaxZoomPreference: const MinMaxZoomPreference(3, 20),
      myLocationEnabled: _currentLocation != null,
      myLocationButtonEnabled: false,
      mapToolbarEnabled: false,
      tiltGesturesEnabled: false,
      zoomControlsEnabled: true,
      onMapCreated: (controller) {
        _controller = controller;
      },
    );
    return widget.mapBuilder?.call(map) ?? map;
  }
}
