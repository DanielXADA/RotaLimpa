import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../models/driver_schedule.dart';
import '../models/schedule_progress.dart';
import '../models/collection_route_model.dart';
import '../services/schedule_progress_service.dart';
import '../services/route_service.dart';
import '../services/driver_offer_service.dart';
import '../models/driver_offer.dart';
import '../features/tracking/presentation/widgets/app_drawer.dart';
import 'route_map_screen.dart';
import 'weekly_routes_screen.dart';
import '../services/truck_device_service.dart';
import 'truck_device_screen.dart';

/// Entrada do motorista: escala, caminhão e etapas de atendimento.
class DriverMapScreen extends StatefulWidget {
  final String? emailUsuario;
  final String? uidUsuario;
  final RouteService routeService;
  final DateTime Function()? agora;
  final ScheduleProgressService progressService;
  final DriverOfferService offerService;
  final bool requireDevice;
  final TruckDeviceService? truckDeviceService;
  DriverMapScreen({
    super.key,
    this.emailUsuario,
    this.uidUsuario,
    RouteService? routeService,
    this.agora,
    ScheduleProgressService? progressService,
    DriverOfferService? offerService,
    this.requireDevice = true,
    this.truckDeviceService,
  }) : routeService = routeService ?? RouteService(),
       progressService = progressService ?? ScheduleProgressService(),
       offerService = offerService ?? DriverOfferService();
  @override
  State<DriverMapScreen> createState() => _DriverMapScreenState();
}

class _DriverOverview {
  final List<DriverSchedule> escalas;
  final Map<String, StageProgress> progresso;
  final List<CollectionRouteModel> anteriores;
  final List<DriverOffer> ofertas;
  _DriverOverview(this.escalas, this.progresso, this.anteriores, this.ofertas);
}

class _DriverMapScreenState extends State<DriverMapScreen> {
  Future<_DriverOverview>? _escalas;
  String? claiming;
  TruckBinding? binding;
  bool truckBusy = false;
  TruckDeviceService get deviceService =>
      widget.truckDeviceService ?? TruckDeviceService();
  String get _email {
    final args = ModalRoute.of(context)?.settings.arguments;
    return widget.emailUsuario ??
        (args is Map ? args['email']?.toString() : null) ??
        FirebaseAuth.instance.currentUser?.email ??
        '';
  }

  String? get _uid =>
      widget.uidUsuario ??
      (widget.emailUsuario != null
          ? null
          : FirebaseAuth.instance.currentUser?.uid);
  DateTime get _hoje => widget.agora?.call() ?? DateTime.now();
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _escalas ??= _carregar();
  }

  Future<_DriverOverview> _carregar() async {
    final email = _email;
    final uid = _uid;
    final dia = _hoje;
    if (email.trim().isEmpty) {
      throw StateError('Entre na sua conta para consultar a escala.');
    }
    if (widget.requireDevice) {
      binding = await deviceService.current();
      if (binding != null) {
        final lock = await deviceService.db
            .doc('caminhoes_operacao/${binding!.truckId}')
            .get();
        truckBusy =
            lock.exists &&
            lock.data()?['status'] != 'concluido' &&
            lock.data()?['motoristaUid'] != uid;
      }
    }
    final rotas = await widget.routeService.listarRotasDoMotorista(email);
    final progresso = await widget.progressService.carregar(rotas, uid, dia);
    final schedules = DriverSchedule.paraDia(rotas, email, dia, uid: uid);
    var offers = const <DriverOffer>[];
    if (schedules.isEmpty &&
        !progresso.values.any(
          (p) =>
              p.status == StageProgressStatus.previousPending ||
              [
                StageProgressStatus.paused,
                StageProgressStatus.waitingConfirmation,
                StageProgressStatus.needsReview,
              ].contains(p.status),
        )) {
      try {
        offers = await widget.offerService.listAvailable();
      } catch (_) {
        // A escala já atribuída e as pendências locais continuam úteis mesmo
        // quando o serviço de reivindicação estiver temporariamente indisponível.
      }
    }
    return _DriverOverview(
      schedules,
      progresso,
      rotas
          .where(
            (r) =>
                progresso[r.id]?.status == StageProgressStatus.previousPending,
          )
          .toList(),
      offers,
    );
  }

  Future<void> _claim(DriverOffer offer) async {
    if (claiming != null) return;
    if (widget.requireDevice && (binding == null || truckBusy)) return;
    setState(() => claiming = offer.id);
    try {
      await widget.offerService.claim(offer.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${offer.lineName} atribuída à sua conta.')),
      );
      _atualizar();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => claiming = null);
    }
  }

  Future<void> _abrirEtapa(CollectionRouteModel rota) async {
    if (widget.requireDevice && (binding == null || truckBusy)) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RouteMapScreen(rotaInicialModel: rota)),
    );
    if (mounted) _atualizar();
  }

  List<Widget> _pendencias(_DriverOverview overview) => [
    if (overview.anteriores.isNotEmpty) ...[
      const SizedBox(height: 16),
      const Text(
        'Coletas anteriores pendentes',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      for (final rota in overview.anteriores)
        ListTile(
          leading: const Icon(Icons.history),
          title: Text(rota.bairro),
          subtitle: const Text(
            'Abra para revisar ou encerrar a coleta anterior',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _abrirEtapa(rota),
        ),
    ],
  ];
  Widget _resumo(DriverSchedule escala, _DriverOverview overview) {
    final summary = ScheduleProgress(
      escala.etapas.map(
        (r) =>
            overview.progresso[r.id] ??
            const StageProgress(StageProgressStatus.unavailable),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(
          summary.descricao,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        if (!summary.indisponivel) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: summary.fracaoEncerradas,
            minHeight: 6,
          ),
        ],
        if (summary.parciais > 0)
          Text(
            summary.parciais == 1
                ? '1 atendimento encerrado parcialmente'
                : '${summary.parciais} atendimentos encerrados parcialmente',
          ),
        const SizedBox(height: 4),
        const Text('Dados deste aparelho', style: TextStyle(fontSize: 12)),
      ],
    );
  }

  void _atualizar() => setState(() => _escalas = _carregar());
  void _semana() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => WeeklyRoutesScreen(
        routeService: widget.routeService,
        emailAtual: () => _email,
        uidAtual: () => _uid,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    drawer: const AppDrawer(),
    appBar: AppBar(
      title: const Text('Minha escala'),
      actions: [
        IconButton(
          onPressed: _atualizar,
          tooltip: 'Atualizar escala',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<_DriverOverview>(
      future: _escalas,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Não foi possível carregar sua escala. Confira a conexão ou peça à central para revisar o cadastro.',
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _atualizar,
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            ),
          );
        }
        final overview = snapshot.data ?? _DriverOverview([], {}, [], []);
        if (widget.requireDevice && (binding == null || truckBusy)) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    truckBusy
                        ? Icons.lock_outline
                        : Icons.local_shipping_outlined,
                    size: 56,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    truckBusy
                        ? '${binding!.name} está em operação'
                        : 'Identifique este caminhão',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    truckBusy
                        ? 'Outro motorista tem uma coleta em andamento ou pausada neste caminhão. A central precisa conferir o encerramento.'
                        : 'Este aparelho ficará vinculado ao caminhão, mesmo quando o motorista sair da conta.',
                    textAlign: TextAlign.center,
                  ),
                  if (!truckBusy)
                    FilledButton.icon(
                      onPressed: () async {
                        await showTruckPairing(context, deviceService);
                        if (mounted) _atualizar();
                      },
                      icon: const Icon(Icons.link),
                      label: const Text('Identificar este caminhão'),
                    ),
                  TextButton(
                    onPressed: _atualizar,
                    child: const Text('Conferir vínculo e atualizar'),
                  ),
                ],
              ),
            ),
          );
        }
        final escalas = overview.escalas;
        if (escalas.isEmpty) {
          return SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (binding != null)
                    Text(
                      'Caminhão: ${binding!.name}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ..._pendencias(overview),
                  Icon(
                    overview.ofertas.isEmpty
                        ? Icons.event_available
                        : Icons.route_outlined,
                    size: 56,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    overview.ofertas.isEmpty
                        ? 'Nenhuma escala atribuída para hoje'
                        : 'Escalas disponíveis para seu turno',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    overview.ofertas.isEmpty
                        ? 'As escalas aparecem uma hora antes do turno e permanecem disponíveis até serem reivindicadas.'
                        : 'Confirme uma escala para receber seus percursos. Somente a primeira confirmação será aceita.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  for (final offer in overview.ofertas)
                    Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.route_outlined),
                        ),
                        title: Text(offer.lineName),
                        subtitle: Text(
                          '${offer.shift} • ${offer.start}–${offer.end}\n${offer.stages} percurso(s)${offer.neighborhoods.isEmpty ? '' : ' • ${offer.neighborhoods.join(' → ')}'}',
                        ),
                        isThreeLine: true,
                        trailing: FilledButton(
                          onPressed: claiming == null
                              ? () => _claim(offer)
                              : null,
                          child: Text(
                            claiming == offer.id
                                ? 'Confirmando…'
                                : 'Reivindicar',
                          ),
                        ),
                      ),
                    ),
                  ElevatedButton(
                    onPressed: _semana,
                    child: const Text('Ver escala da semana'),
                  ),
                  TextButton(
                    onPressed: _atualizar,
                    child: const Text('Atualizar escala'),
                  ),
                ],
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (binding != null)
              ListTile(
                leading: const Icon(Icons.local_shipping),
                title: Text(binding!.name),
                subtitle: const Text('Aparelho fixo identificado'),
              ),
            Text(
              '${escalas.first.data.day.toString().padLeft(2, '0')}/${escalas.first.data.month.toString().padLeft(2, '0')}/${escalas.first.data.year}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            for (final escala in escalas)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        escala.veiculo.startsWith('EXEC-')
                            ? 'Execução ${escala.veiculo.substring(5)}'
                            : escala.veiculo,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text('Motorista: ${escala.motorista}'),
                      Text('Turno: ${escala.turno}'),
                      _resumo(escala, overview),
                      const SizedBox(height: 12),
                      Text(
                        escala.ordemConfirmada
                            ? 'Ordem de atendimento'
                            : 'Atendimento cadastrado',
                      ),
                      for (var i = 0; i < escala.etapas.length; i++)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(child: Text('${i + 1}')),
                          title: Text(escala.etapas[i].bairro),
                          subtitle: Text(
                            '${overview.progresso[escala.etapas[i].id]?.descricao ?? 'Progresso indisponível'}\n${escala.etapas[i].horarioVariavel ? 'Chegada conforme os atendimentos anteriores' : 'Horário de chegada não definido'}',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _abrirEtapa(escala.etapas[i]),
                        ),
                    ],
                  ),
                ),
              ),
            ..._pendencias(overview),
            TextButton(
              onPressed: _semana,
              child: const Text('Ver escala da semana'),
            ),
          ],
        );
      },
    ),
  );
}
