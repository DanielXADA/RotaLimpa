import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/belem_boundary.dart';
import '../widgets/citizen_ui.dart';
import '../models/citizen_pickup_point.dart';

class CitizenPickupPointScreen extends StatefulWidget {
  const CitizenPickupPointScreen({super.key});
  @override
  State<CitizenPickupPointScreen> createState() =>
      _CitizenPickupPointScreenState();
}

class _CitizenPickupPointScreenState extends State<CitizenPickupPointScreen> {
  BelemBoundary? boundary;
  GoogleMapController? controller;
  LatLng? point;
  bool loading = true, busy = false, confirmed = false, saved = false;
  String address = '', message = '', alternativeNotice = '';
  String? ownerUid;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      message = '';
    });
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) throw StateError('Sessão encerrada');
      final area = await BelemBoundary.load();
      final profile = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(uid)
          .get();
      final data = profile.data()?['endereco'];
      final stored = data is Map
          ? CitizenPickupPoint.fromMap(data['pontoColeta'])
          : null;
      if (!mounted) return;
      setState(() {
        ownerUid = uid;
        boundary = area;
        point = stored != null && area.contains(stored.position)
            ? stored.position
            : null;
        final pickupData = data is Map ? data['pontoColeta'] : null;
        alternativeNotice =
            pickupData is Map &&
                pickupData['tipo'] == 'compartilhado' &&
                pickupData['origem'] == 'administracao_ponto_compartilhado'
            ? 'Ponto de entrega: ${pickupData['nome']}. ${pickupData['orientacao']} A programação e os avisos consideram esse local. Alterar o ponto exige uma nova revisão do atendimento.'
            : '';
        saved = point != null;
        confirmed = false;
        address = data is Map
            ? [
                data['logradouro'],
                data['bairro'],
                data['cep'],
              ].where((v) => v is String && v.trim().isNotEmpty).join(' • ')
            : '';
        loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          message = 'Não foi possível carregar seu endereço. Tente novamente.';
        });
      }
    }
  }

  void select(LatLng value) {
    if (busy) return;
    if (boundary?.contains(value) != true) {
      setState(() {
        message =
            'Escolha um ponto dentro do município de Belém, incluindo distritos e ilhas.';
      });
      return;
    }
    setState(() {
      point = value;
      alternativeNotice = '';
      confirmed = false;
      saved = false;
      message = '';
    });
  }

  Future<void> locate() async {
    setState(() {
      busy = true;
      message = '';
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('GPS desligado');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError('Permissão indisponível');
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      if (!p.accuracy.isFinite || p.accuracy <= 0 || p.accuracy > 30) {
        throw StateError('GPS impreciso');
      }
      final target = LatLng(p.latitude, p.longitude);
      if (boundary?.contains(target) != true) throw StateError('Fora de Belém');
      setState(() {
        point = target;
        confirmed = false;
        saved = false;
        message =
            'O GPS é uma referência. Ajuste o marcador até o local onde você coloca o lixo.';
      });
      await controller?.animateCamera(CameraUpdate.newLatLngZoom(target, 19));
    } catch (_) {
      if (mounted) {
        setState(() {
          message =
              'Não foi possível usar uma posição GPS precisa em Belém. Você pode escolher o ponto diretamente no mapa.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  Future<void> save() async {
    final selected = point;
    final uid = ownerUid;
    if (busy ||
        !confirmed ||
        selected == null ||
        uid == null ||
        boundary?.contains(selected) != true) {
      return;
    }
    setState(() {
      busy = true;
      message = '';
    });
    try {
      if (FirebaseAuth.instance.currentUser?.uid != uid) {
        throw StateError('Sessão alterada');
      }
      await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(uid)
          .update({
            'endereco.pontoColeta': {
              ...CitizenPickupPoint(selected).toMap(),
              'atualizadoEm': FieldValue.serverTimestamp(),
            },
          })
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      setState(() {
        saved = true;
        confirmed = false;
        message =
            'Ponto salvo. A cobertura e os avisos dependem de um percurso de coleta confirmado para esta rua.';
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          message =
              'Não foi possível confirmar o salvamento. Confira a conexão e tente novamente.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Meu ponto de coleta')),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : boundary == null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(message),
                TextButton(
                  onPressed: load,
                  child: const Text('Tentar novamente'),
                ),
              ],
            ),
          )
        : SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  saved
                      ? 'Seu ponto de coleta está salvo'
                      : 'Onde você coloca o lixo para a coleta?',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                if (address.isNotEmpty) Text('Endereço cadastrado: $address'),
                if (alternativeNotice.isNotEmpty) Text(alternativeNotice),
                const SizedBox(height: 16),
                const CitizenCollectionStatus(
                  title: 'Marque onde você deixa seu lixo',
                  message:
                      'Junto à calçada: marque a entrada do imóvel. Em vilas ou alamedas: siga o ponto compartilhado aprovado. Confira o lado correto da rua.',
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 350,
                  child: GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: point ?? const LatLng(-1.4558, -48.4902),
                      zoom: point == null ? 13 : 19,
                    ),
                    cameraTargetBounds: CameraTargetBounds(boundary!.bounds),
                    minMaxZoomPreference: const MinMaxZoomPreference(8, 21),
                    mapToolbarEnabled: false,
                    myLocationButtonEnabled: false,
                    onMapCreated: (value) => controller = value,
                    onTap: busy ? null : select,
                    markers: point == null
                        ? {}
                        : {
                            Marker(
                              markerId: const MarkerId('ponto-coleta'),
                              position: point!,
                              draggable: !busy,
                              onDragEnd: select,
                              infoWindow: const InfoWindow(
                                title: 'Meu ponto de coleta',
                              ),
                            ),
                          },
                  ),
                ),
                const SizedBox(height: 8),
                if (point != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CitizenSectionHeading(
                            icon: Icons.place_outlined,
                            title: 'É aqui que você deixa seu lixo?',
                          ),
                          const SizedBox(height: 10),
                          Text(
                            address.isEmpty
                                ? 'Confira o marcador no mapa.'
                                : address,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'O endereço ajuda a localizar o imóvel. O marcador indica seu ponto de coleta.',
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'Toque na rua para colocar o marcador. Arraste-o para ajustar. O CEP identifica o endereço, mas não define o ponto exato.',
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: busy ? null : locate,
                  icon: const Icon(Icons.my_location),
                  label: const Text('Usar minha localização como referência'),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: confirmed,
                  onChanged: busy || point == null || saved
                      ? null
                      : (value) => setState(() {
                          confirmed = value ?? false;
                        }),
                  title: const Text(
                    'Conferi o marcador: este é o local onde coloco o lixo para a coleta.',
                  ),
                ),
                if (message.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(message),
                  ),
                FilledButton.icon(
                  onPressed: busy || !confirmed || saved ? null : save,
                  icon: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check),
                  label: const Text('Salvar meu ponto'),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Seu ponto não muda quando você sai de casa. Para alterá-lo, volte aqui e ajuste o marcador. A programação e os avisos dependem das linhas aprovadas para esse ponto.',
                ),
              ],
            ),
          ),
  );
}
