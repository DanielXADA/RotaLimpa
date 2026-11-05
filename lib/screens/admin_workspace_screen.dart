import '../widgets/admin_design.dart';
import '../widgets/admin_quick_navigation.dart';
import 'admin_operational_reports_screen.dart';
import '../models/admin_operational_report.dart';
import 'admin_fleet_plans_screen.dart';
import 'admin_terminal_screen.dart';
import 'admin_resident_diagnostic_screen.dart';
import '../utils/app_theme.dart';
import '../utils/app_colors.dart';
import '../core/platform/admin_platform_capabilities.dart';
import 'admin_management_screen.dart';
import '../widgets/admin_trash_button.dart';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/admin_insights.dart';
import 'admin_course_screen.dart';
import 'admin_operation_screen.dart';
import 'admin_point_program_screen.dart';
import 'admin_vehicle_form.dart';
import 'truck_device_screen.dart';
import 'admin_driver_form.dart';
import 'admin_driver_credentials_dialog.dart';
import '../widgets/admin_shift_settings.dart';

const _green = AppColors.primary, _nav = AppColors.navy;

class _ExpandedFleetMap extends StatefulWidget {
  const _ExpandedFleetMap({required this.firestore, this.mapBuilder});
  final FirebaseFirestore firestore;
  final Widget Function(Set<Marker>)? mapBuilder;
  @override
  State<_ExpandedFleetMap> createState() => _ExpandedFleetMapState();
}

class _ExpandedFleetMapState extends State<_ExpandedFleetMap> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> positions;
  Timer? timer;
  GoogleMapController? controller;
  @override
  void initState() {
    super.initState();
    positions = widget.firestore
        .collection('veiculos_ativos')
        .snapshots(includeMetadataChanges: true);
    timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: positions,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Center(
          child: Text('Não foi possível consultar as posições.'),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final insights = AdminInsights(
        vehicles: const [],
        scales: const [],
        tracking: const [],
        now: DateTime.now(),
      );
      final points = snapshot.data!.docs
          .map((d) => AdminRecord(d.id, d.data()))
          .where((r) => insights.position(r) != null)
          .toList();
      final markers = points
          .map(
            (r) => Marker(
              markerId: MarkerId(r.id),
              position: insights.position(r)!,
              infoWindow: InfoWindow(
                title: r.text('veiculoId', r.id),
                snippet: r.text('rotaId'),
              ),
            ),
          )
          .toSet();
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              '${points.length} posição(ões) recente(s) • todos os caminhões • ${snapshot.data!.metadata.isFromCache ? 'dados em cache; aguardando servidor' : 'atualização pelo servidor'}',
            ),
          ),
          Expanded(
            child:
                widget.mapBuilder?.call(markers) ??
                GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: points.isEmpty
                        ? const LatLng(-1.455755, -48.49018)
                        : insights.position(points.first)!,
                    zoom: 14,
                  ),
                  onMapCreated: (c) => controller = c,
                  markers: markers,
                  myLocationButtonEnabled: false,
                  mapToolbarEnabled: false,
                ),
          ),
        ],
      );
    },
  );
}

const _titles = [
  'Painel operacional',
  'Escalas de coleta',
  'Percursos',
  'Caminhões e aparelhos',
  'Motoristas',
  'Programação por ponto',
  'Central de alertas',
  'Meu perfil',
  'Configurações',
  'Terminais e linhas',
  'Lixeira',
  'Planejamento da frota',
  'Relatórios operacionais',
  'Respostas dos moradores',
];
const _icons = [
  Icons.dashboard_outlined,
  Icons.calendar_month_outlined,
  Icons.route_outlined,
  Icons.local_shipping_outlined,
  Icons.groups_outlined,
  Icons.event_note_outlined,
  Icons.notifications_none,
  Icons.person_outline,
  Icons.settings_outlined,
  Icons.hub_outlined,
  Icons.delete_outline,
  Icons.account_tree_outlined,
  Icons.analytics_outlined,
  Icons.forum_outlined,
];

class AdminWorkspaceScreen extends StatefulWidget {
  const AdminWorkspaceScreen({
    super.key,
    this.firestore,
    this.auth,
    this.mapBuilder,
    this.platformCapabilities,
  });
  final FirebaseFirestore? firestore;
  final FirebaseAuth? auth;
  final Widget Function(Set<Marker>)? mapBuilder;
  final AdminPlatformCapabilities? platformCapabilities;
  @override
  State<AdminWorkspaceScreen> createState() => _AdminWorkspaceScreenState();
}

class _AdminWorkspaceScreenState extends State<AdminWorkspaceScreen> {
  FirebaseFirestore get db => widget.firestore ?? FirebaseFirestore.instance;
  FirebaseAuth get auth => widget.auth ?? FirebaseAuth.instance;
  final records = <String, List<AdminRecord>>{};
  final failures = <String>{}, cached = <String>{};
  final subscriptions =
      <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
  final search = TextEditingController();
  final fleetSearch = TextEditingController();
  String fleetFilter = 'Todas';
  bool urgentAlertsOnly = false;
  int page = 0;
  bool dark = false, collapsed = false;
  String? selectedDriver, selectedVehicle, activeTruck;
  String catalogFilter = 'Todos';
  GoogleMapController? operationMap;
  DateTime now = DateTime.now();
  Timer? timer;
  Timer? platformTimer;
  late final AdminPlatformCapabilities platform;
  late AdminPlatformStatus platformStatus;
  final scaffold = GlobalKey<ScaffoldState>();
  static const sources = [
    'veiculos',
    'escalas',
    'percursos',
    'usuarios',
    'veiculos_ativos',
  ];
  @override
  void initState() {
    super.initState();
    platform = widget.platformCapabilities ?? createAdminPlatformCapabilities();
    platformStatus = platform.readStatus();
    for (final collection in sources) {
      final Query<Map<String, dynamic>> query = collection == 'usuarios'
          ? db.collection(collection).where('tipo', isEqualTo: 'motorista')
          : db.collection(collection);
      subscriptions.add(
        query
            .snapshots(includeMetadataChanges: true)
            .listen(
              (snapshot) {
                if (!mounted) return;
                setState(() {
                  now = DateTime.now();
                  records[collection] = snapshot.docs
                      .map((d) => AdminRecord(d.id, d.data()))
                      .toList();
                  failures.remove(collection);
                  if (snapshot.metadata.isFromCache) {
                    cached.add(collection);
                  } else {
                    cached.remove(collection);
                  }
                });
              },
              onError: (Object error) {
                if (mounted) setState(() => failures.add(collection));
              },
            ),
      );
    }
    timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() => now = DateTime.now());
    });
    platformTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => refreshPlatformStatus(),
    );
  }

  void refreshPlatformStatus() {
    final next = platform.readStatus();
    if (next == platformStatus || !mounted) return;
    final connectionRestored = !platformStatus.online && next.online;
    setState(() => platformStatus = next);
    if (connectionRestored) {
      unawaited(db.enableNetwork().catchError((_) {}));
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Conexão restabelecida. Sincronizando os dados…'),
        ),
      );
    }
  }

  Future<void> installPlatform() async {
    final installed = await platform.install();
    if (!mounted) return;
    refreshPlatformStatus();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          installed
              ? 'Rota Limpa instalado. O atalho foi adicionado ao computador.'
              : 'A instalação não foi concluída.',
        ),
      ),
    );
  }

  @override
  void dispose() {
    for (final s in subscriptions) {
      s.cancel();
    }
    timer?.cancel();
    platformTimer?.cancel();
    operationMap?.dispose();
    search.dispose();
    fleetSearch.dispose();
    super.dispose();
  }

  List<AdminRecord> data(String collection) => (records[collection] ?? [])
      .where((r) => r.data['arquivado'] != true)
      .toList();
  AdminInsights get insights => AdminInsights(
    vehicles: data('veiculos'),
    scales: data('escalas'),
    tracking: data('veiculos_ativos'),
    now: now,
  );
  bool get loaded => sources.every(records.containsKey) && failures.isEmpty;
  void select(int value) {
    setState(() {
      page = value;
      search.clear();
      catalogFilter = 'Todos';
    });
    if (scaffold.currentState?.isDrawerOpen == true) {
      Navigator.of(context).pop();
    }
  }

  Future<void> quickNavigate() async {
    final destination = await showAdminQuickNavigation(
      context,
      titles: _titles,
      icons: _icons,
    );
    if (mounted && destination != null) select(destination);
  }

  ThemeData get style => AppTheme.build(
    brightness: dark ? Brightness.dark : Brightness.light,
    administrative: true,
  );

  @override
  Widget build(BuildContext context) => Theme(
    data: style,
    child: Builder(
      builder: (context) => LayoutBuilder(
        builder: (context, size) {
          final wide = size.maxWidth >= 1000;
          return Scaffold(
            key: scaffold,
            drawer: wide ? null : Drawer(width: 276, child: sidebar()),
            appBar: wide
                ? null
                : AppBar(
                    title: Text(
                      _titles[page],
                      style: const TextStyle(fontSize: 18),
                    ),
                    actions: [
                      IconButton(
                        tooltip: 'Buscar telas',
                        onPressed: quickNavigate,
                        icon: const Icon(Icons.search),
                      ),
                      if (platformStatus.installable)
                        IconButton(
                          tooltip: 'Instalar no computador',
                          onPressed: installPlatform,
                          icon: const Icon(Icons.install_desktop_outlined),
                        ),
                      IconButton(
                        tooltip: 'Alternar tema',
                        onPressed: () => setState(() => dark = !dark),
                        icon: Icon(
                          dark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                        ),
                      ),
                    ],
                  ),
            body: Row(
              children: [
                if (wide)
                  SizedBox(
                    width: collapsed ? 76 : 254,
                    child: sidebar(compact: collapsed),
                  ),
                Expanded(
                  child: Column(
                    children: [
                      if (wide) header(context),
                      if (!platformStatus.online)
                        MaterialBanner(
                          leading: const Icon(Icons.cloud_off_outlined),
                          content: const Text(
                            'Sem internet. Você pode consultar dados já carregados; alterações devem aguardar a conexão voltar.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: refreshPlatformStatus,
                              child: const Text('Verificar'),
                            ),
                          ],
                        ),
                      if (platformStatus.updateAvailable)
                        MaterialBanner(
                          leading: const Icon(Icons.system_update_outlined),
                          content: const Text(
                            'Uma atualização da plataforma está pronta.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: platform.reload,
                              child: const Text('Atualizar agora'),
                            ),
                          ],
                        ),
                      if (failures.isNotEmpty)
                        MaterialBanner(
                          content: const Text(
                            'Algumas consultas falharam. Confira a conexão e as permissões; os indicadores podem estar incompletos.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => select(8),
                              child: const Text('Ver situação'),
                            ),
                          ],
                        ),
                      if (failures.isEmpty && cached.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            'Exibindo dados armazenados no aparelho. A confirmação com o servidor está pendente.',
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.all(wide ? 28 : 16),
                          child: body(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
  Widget sidebar({bool compact = false}) {
    const groups = <String, List<int>>{
      'Operação': [0, 1, 12],
      'Planejamento': [9, 2, 11],
      'Cadastros': [4, 3],
      'Atendimento': [5, 6, 13],
      'Administração': [10, 8],
    };
    Widget item(int i) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Tooltip(
        message: compact ? _titles[i] : '',
        child: ListTile(
          contentPadding: EdgeInsets.symmetric(horizontal: compact ? 14 : 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          selected: page == i,
          selectedTileColor: _green,
          selectedColor: _nav,
          textColor: const Color(0xFFD5E3F6),
          iconColor: const Color(0xFF94AFD2),
          leading: Icon(_icons[i], size: 20),
          title: compact
              ? null
              : Text(_titles[i], style: const TextStyle(fontSize: 13)),
          trailing:
              !compact && i == 6 && loaded && insights.attention.isNotEmpty
              ? Badge(label: Text('${insights.attention.length}'))
              : null,
          onTap: () => select(i),
        ),
      ),
    );
    return Material(
      color: _nav,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 12 : 20,
                24,
                compact ? 12 : 20,
                20,
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _green,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.local_shipping_rounded,
                      color: _nav,
                    ),
                  ),
                  if (!compact) ...[
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ROTA LIMPA',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'BELÉM • GESTÃO',
                            style: TextStyle(
                              color: Color(0xFF94AFD2),
                              fontSize: 10,
                              letterSpacing: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: [
                  for (final group in groups.entries) ...[
                    if (!compact)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
                        child: Text(
                          group.key.toUpperCase(),
                          style: const TextStyle(
                            color: Color(0xFF94AFD2),
                            fontSize: 10,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    else
                      const SizedBox(height: 12),
                    for (final i in group.value) item(i),
                  ],
                ],
              ),
            ),
            const Divider(color: Color(0xFF27446B), height: 1),
            Padding(
              padding: const EdgeInsets.all(8),
              child: compact
                  ? IconButton(
                      tooltip: 'Meu perfil',
                      onPressed: () => select(7),
                      icon: const Icon(
                        Icons.person_outline,
                        color: Colors.white,
                      ),
                    )
                  : ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                      ),
                      leading: const CircleAvatar(
                        radius: 17,
                        backgroundColor: Color(0xFF1E3A5F),
                        child: Icon(
                          Icons.person_outline,
                          color: Colors.white,
                          size: 19,
                        ),
                      ),
                      title: Text(
                        auth.currentUser?.displayName?.trim().isNotEmpty == true
                            ? auth.currentUser!.displayName!
                            : 'Administração',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                      ),
                      subtitle: const Text(
                        'Meu perfil e acesso',
                        style: TextStyle(
                          color: Color(0xFF94AFD2),
                          fontSize: 11,
                        ),
                      ),
                      onTap: () => select(7),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget header(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 76),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border(
        bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
    ),
    child: Row(
      children: [
        IconButton(
          tooltip: collapsed ? 'Expandir navegação' : 'Recolher navegação',
          onPressed: () => setState(() => collapsed = !collapsed),
          icon: Icon(collapsed ? Icons.menu_open : Icons.menu),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'GESTÃO DA COLETA • BELÉM / PA',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 1,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _titles[page],
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Buscar telas',
          onPressed: quickNavigate,
          icon: const Icon(Icons.search),
        ),
        _connectionChip(context),
        if (platformStatus.installable) ...[
          const SizedBox(width: 12),
          OutlinedButton.icon(
            onPressed: installPlatform,
            icon: const Icon(Icons.install_desktop_outlined, size: 17),
            label: const Text('Instalar'),
          ),
        ],
        const SizedBox(width: 12),
        IconButton(
          tooltip: 'Central de alertas',
          onPressed: () => select(6),
          icon: Badge(
            isLabelVisible: loaded && insights.attention.isNotEmpty,
            child: const Icon(Icons.notifications_none),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          '${reportDate(now)} • Belém',
          style: const TextStyle(fontSize: 12),
        ),
      ],
    ),
  );
  Widget _connectionChip(BuildContext context) => Tooltip(
    message: platformStatus.online
        ? 'Conectado ao serviço'
        : 'Sem conexão com o serviço',
    child: Chip(
      avatar: Icon(
        platformStatus.online ? Icons.cloud_done_outlined : Icons.cloud_off,
        size: 16,
        color: platformStatus.online ? _green : Colors.orange.shade800,
      ),
      label: Text(platformStatus.online ? 'Online' : 'Sem internet'),
      visualDensity: VisualDensity.compact,
    ),
  );
  Widget body(BuildContext context) => switch (page) {
    12 => AdminOperationalReportsScreen(
      key: const ValueKey('reports'),
      kind: AdminReportKind.executions,
      firestore: db,
    ),
    13 => AdminOperationalReportsScreen(
      key: const ValueKey('feedback'),
      kind: AdminReportKind.feedback,
      firestore: db,
    ),
    11 => const AdminFleetPlansScreen(embedded: true),
    9 => const AdminTerminalScreen(),
    10 => const AdminManagementScreen(embedded: true),
    0 => overview(context),
    1 => AdminOperationScreen(firestore: db),
    2 => AdminCourseScreen(firestore: db),
    3 => catalog(context, false),
    4 => catalog(context, true),
    5 => const AdminPointProgramScreen(),
    6 => alerts(context),
    7 => profile(context),
    _ => settings(context),
  };
  Widget heading(String title, String subtitle, {Widget? action}) =>
      AdminPageHeader(
        title: title,
        subtitle: subtitle,
        actions: action == null ? const [] : [action],
      );
  Widget panel(
    BuildContext context,
    String title,
    Widget child, {
    Widget? action,
  }) => AdminSurface(title: title, action: action, child: child);
  Widget metric(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
    String detail,
  ) => AdminMetric(
    label: title,
    value: value,
    detail: detail,
    icon: icon,
    color: color,
  );
  String count(String source, bool Function(AdminRecord) where) =>
      failures.contains(source)
      ? '—'
      : !records.containsKey(source)
      ? '…'
      : '${data(source).where(where).length}';
  Widget overview(BuildContext context) {
    final state = insights;
    final observed = operationalFleet(
      tracking: data('veiculos_ativos'),
      vehicles: data('veiculos'),
      insights: state,
      query: fleetSearch.text,
      filter: fleetFilter,
    );
    final trucks = observed.where((t) => state.position(t) != null).toList();
    return ListView(
      children: [
        heading(
          'Painel operacional',
          'Belém do Pará • operação e programação da coleta',
          action: OutlinedButton.icon(
            onPressed: () => select(2),
            icon: const Icon(Icons.edit_location_alt_outlined),
            label: const Text('Desenhar percurso'),
          ),
        ),
        AdminMetricGrid(
          children: [
            metric(
              context,
              'Veículos ativos',
              count('veiculos', (v) => v.data['ativo'] == true),
              Icons.local_shipping_outlined,
              _green,
              'Disponíveis no cadastro da frota',
            ),
            metric(
              context,
              'Escalas ativas',
              count('escalas', (s) => s.data['status'] == 'Ativa'),
              Icons.calendar_month_outlined,
              const Color(0xff2563eb),
              'Atribuições vigentes dos motoristas',
            ),
            metric(
              context,
              'Percursos liberados',
              count(
                'percursos',
                (s) =>
                    s.data['liberadoOperacao'] == true &&
                    s.data['arquivado'] != true,
              ),
              Icons.event_available_outlined,
              _green,
              'Revisados para uso na operação',
            ),
            metric(
              context,
              'Alertas para conferir',
              loaded ? '${state.attention.length}' : '—',
              Icons.notification_important_outlined,
              const Color(0xffd97706),
              'Inconsistências e situação do GPS',
            ),
          ],
        ),
        const SizedBox(height: 24),
        AdminSurface(
          title: 'Localizar na operação',
          child: Column(
            children: [
              TextField(
                controller: fleetSearch,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  labelText: 'Buscar caminhão, placa ou percurso',
                  suffixIcon: IconButton(
                    tooltip: 'Limpar busca',
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(fleetSearch.clear),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final filter in [
                      'Todas',
                      'Posição recente',
                      'Sem posição recente',
                      'Desvios',
                      'Pausadas',
                    ])
                      ChoiceChip(
                        label: Text(filter),
                        selected: fleetFilter == filter,
                        onSelected: (_) => setState(() => fleetFilter = filter),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, size) {
            final map = panel(
              context,
              'Mapa operacional • Belém / PA',
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 480,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: widget.mapBuilder != null
                          ? widget.mapBuilder!(
                              trucks
                                  .map(
                                    (t) => Marker(
                                      markerId: MarkerId(t.id),
                                      position: state.position(t)!,
                                    ),
                                  )
                                  .toSet(),
                            )
                          : GoogleMap(
                              initialCameraPosition: const CameraPosition(
                                target: LatLng(-1.455755, -48.49018),
                                zoom: 12,
                              ),
                              onMapCreated: (controller) =>
                                  operationMap = controller,
                              markers: trucks
                                  .map(
                                    (t) => Marker(
                                      markerId: MarkerId(t.id),
                                      position: state.position(t)!,
                                      onTap: () =>
                                          setState(() => activeTruck = t.id),
                                      infoWindow: InfoWindow(
                                        title: t.text('veiculoId', t.id),
                                        snippet: t.text('status'),
                                      ),
                                      icon:
                                          BitmapDescriptor.defaultMarkerWithHue(
                                            t.data['status'] == 'desvio'
                                                ? BitmapDescriptor.hueOrange
                                                : BitmapDescriptor.hueGreen,
                                          ),
                                    ),
                                  )
                                  .toSet(),
                              myLocationButtonEnabled: false,
                              zoomControlsEnabled: true,
                              mapToolbarEnabled: false,
                            ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: trucks.isEmpty
                            ? null
                            : () => fitFleet(trucks),
                        icon: const Icon(Icons.fit_screen),
                        label: const Text('Enquadrar caminhões'),
                      ),
                      OutlinedButton.icon(
                        onPressed: expandFleetMap,
                        icon: const Icon(Icons.fullscreen),
                        label: const Text('Ampliar mapa'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    failures.contains('veiculos_ativos')
                        ? 'Não foi possível consultar as posições.'
                        : trucks.isEmpty
                        ? 'Nenhum caminhão com posição recente disponível. O mapa não usa veículos fictícios.'
                        : '${trucks.length} caminhão(ões) com posição recente. Posições acima de 60 segundos são retiradas do mapa.',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            );
            final fleet = panel(
              context,
              'Execuções monitoradas • ${observed.length}',
              Column(
                children: [
                  if (!records.containsKey('veiculos_ativos'))
                    const LinearProgressIndicator(),
                  if (observed.isEmpty)
                    const AdminEmptyState(
                      title: 'Nenhuma execução disponível',
                      detail:
                          'Confira os filtros. Os caminhões aparecem quando o aplicativo transmite a operação.',
                      icon: Icons.local_shipping_outlined,
                    ),
                  SizedBox(
                    height: observed.isEmpty ? 0 : 420,
                    child: ListView.builder(
                      itemCount: observed.length,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _truckSummary(context, observed[index]),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => select(1),
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: const Text('Ver escalas de coleta'),
                  ),
                ],
              ),
            );
            return size.maxWidth >= 900
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 2, child: map),
                      const SizedBox(width: 20),
                      Expanded(child: fleet),
                    ],
                  )
                : Column(children: [map, const SizedBox(height: 16), fleet]);
          },
        ),
        const SizedBox(height: 24),
        if (loaded && state.attention.isNotEmpty) ...[
          panel(
            context,
            'Ações e pendências da operação',
            Column(
              children: [
                for (final item in state.attention.take(3))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      item.urgent ? Icons.error_outline : Icons.info_outline,
                      color: item.urgent ? AppColors.error : AppColors.blueDark,
                    ),
                    title: Text(item.title),
                    subtitle: Text(item.detail),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => select(item.page),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
        panel(
          context,
          'Organize a próxima coleta',
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                onPressed: () => select(1),
                icon: const Icon(Icons.calendar_month),
                label: const Text('Gerenciar escalas'),
              ),
              OutlinedButton.icon(
                onPressed: () => select(5),
                icon: const Icon(Icons.event_note),
                label: const Text('Conferir programação por ponto'),
              ),
              OutlinedButton.icon(
                onPressed: () => select(6),
                icon: const Icon(Icons.notifications_none),
                label: const Text('Conferir alertas'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _truckSummary(BuildContext context, AdminRecord truck) {
    final fresh = insights.fresh(truck);
    final located = insights.position(truck) != null;
    final status = truck.text('status', 'Em acompanhamento');
    final vehicles = data(
      'veiculos',
    ).where((v) => v.id == truck.data['veiculoId']);
    final name = vehicles.isEmpty
        ? truck.text('veiculoId', truck.id)
        : vehicles.first.text('nome', truck.id);
    final color = !located || status == 'desvio'
        ? AppColors.error
        : AppColors.operationalGreenDark;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        setState(() => activeTruck = truck.id);
        final point = insights.position(truck);
        if (point != null) {
          operationMap?.animateCamera(CameraUpdate.newLatLngZoom(point, 16));
        }
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: activeTruck == truck.id
              ? _green.withValues(alpha: .09)
              : Theme.of(context).colorScheme.surface,
          border: Border.all(color: color.withValues(alpha: .3)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.local_shipping_outlined, size: 20, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AdminStatusBadge(
              !fresh
                  ? 'Sem atualização recente'
                  : !located
                  ? 'Posição indisponível'
                  : status == 'pausado'
                  ? 'Pausada'
                  : status == 'desvio'
                  ? 'Desvio informado'
                  : 'Posição recente',
              color: color,
            ),
            const SizedBox(height: 8),
            Text(
              'Percurso: ${truck.text('rotaId')}',
              style: const TextStyle(fontSize: 12),
            ),
            Text(
              'Última posição: ${truck.text('ultimaAtualizacao')}',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  void fitFleet(List<AdminRecord> trucks) {
    final points = trucks.map(insights.position).whereType<LatLng>().toList();
    if (points.isEmpty) return;
    if (points.length == 1) {
      operationMap?.animateCamera(CameraUpdate.newLatLngZoom(points.first, 16));
      return;
    }
    final lat = points.map((p) => p.latitude).toList()..sort();
    final lng = points.map((p) => p.longitude).toList()..sort();
    operationMap?.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(lat.first - .001, lng.first - .001),
          northeast: LatLng(lat.last + .001, lng.last + .001),
        ),
        48,
      ),
    );
  }

  Future<void> expandFleetMap() => showDialog<void>(
    context: context,
    builder: (_) => Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mapa operacional ampliado'),
          leading: CloseButton(onPressed: () => Navigator.of(context).pop()),
        ),
        body: _ExpandedFleetMap(firestore: db, mapBuilder: widget.mapBuilder),
      ),
    ),
  );

  Widget catalog(BuildContext context, bool drivers) {
    final source = drivers ? 'usuarios' : 'veiculos';
    final all =
        data(
            source,
          ).where((r) => !drivers || r.data['tipo'] == 'motorista').toList()
          ..sort(
            (a, b) => a.text('nome', a.id).compareTo(b.text('nome', b.id)),
          );
    final query = adminSearchText(search.text);
    List<AdminRecord> assignments(AdminRecord r) => insights.activeScales
        .where((s) => s.data[drivers ? 'motoristaUid' : 'veiculoId'] == r.id)
        .toList();
    final filtered = all
        .where(
          (r) => adminSearchText(
            [
              r.text('nome', r.id),
              r.text('loginId', ''),
              r.text('emailContato', ''),
              r.text('email', ''),
              r.text('placa', ''),
              r.text('modelo', ''),
              r.text('terminalId', ''),
            ].join(' '),
          ).contains(query),
        )
        .where(
          (r) =>
              catalogFilter == 'Todos' ||
              (catalogFilter == 'Com escala'
                  ? assignments(r).isNotEmpty
                  : drivers
                  ? r.data['credencialEmAtualizacao'] == true
                  : r.data['ativo'] != true),
        )
        .toList();
    final selectedId = drivers ? selectedDriver : selectedVehicle;
    final matches = filtered.where((r) => r.id == selectedId);
    final selected = matches.isNotEmpty ? matches.first : filtered.firstOrNull;
    final body = failures.contains(source)
        ? const AdminEmptyState(
            title: 'Não foi possível consultar o cadastro.',
            detail: 'Confira a conexão e a sessão administrativa.',
            icon: Icons.cloud_off_outlined,
          )
        : !records.containsKey(source)
        ? const Center(child: CircularProgressIndicator())
        : filtered.isEmpty
        ? const AdminEmptyState(
            title: 'Nenhum registro encontrado.',
            detail: 'Ajuste a busca ou cadastre um novo registro.',
          )
        : LayoutBuilder(
            builder: (context, size) {
              final wide = size.maxWidth >= 1000;
              void choose(AdminRecord record) {
                setState(() {
                  if (drivers) {
                    selectedDriver = record.id;
                  } else {
                    selectedVehicle = record.id;
                  }
                });
                if (!wide) {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    showDragHandle: true,
                    builder: (_) => SafeArea(
                      child: SizedBox(
                        height: MediaQuery.sizeOf(context).height * .8,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: _catalogDetail(
                            context,
                            record,
                            drivers,
                            assignments(record),
                          ),
                        ),
                      ),
                    ),
                  );
                }
              }

              if (size.maxWidth < 650) {
                return ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, index) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final r = filtered[index];
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(16),
                        title: Text(
                          r.text('nome', r.id),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '${r.text(drivers ? 'loginId' : 'placa', 'Não informado')} • ${assignments(r).isNotEmpty ? 'Com escala ativa' : 'Sem escala ativa'}',
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => choose(r),
                      ),
                    );
                  },
                );
              }
              final list = SingleChildScrollView(
                child: AdminSurface(
                  padding: EdgeInsets.zero,
                  child: LayoutBuilder(
                    builder: (context, tableSize) {
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: tableSize.maxWidth,
                          ),
                          child: DataTable(
                            showCheckboxColumn: false,
                            columns: [
                              DataColumn(
                                label: Text(drivers ? 'MOTORISTA' : 'CAMINHÃO'),
                              ),
                              DataColumn(
                                label: Text(drivers ? 'ID GPS RL' : 'PLACA'),
                              ),
                              const DataColumn(label: Text('ATRIBUIÇÃO')),
                              const DataColumn(label: Text('SITUAÇÃO')),
                            ],
                            rows: [
                              for (final r in filtered)
                                DataRow(
                                  selected: selected?.id == r.id,
                                  color: WidgetStateProperty.resolveWith(
                                    (states) =>
                                        states.contains(WidgetState.selected)
                                        ? _green.withValues(alpha: .1)
                                        : null,
                                  ),
                                  onSelectChanged: (_) => choose(r),
                                  cells: [
                                    DataCell(
                                      SizedBox(
                                        width: 165,
                                        child: Text(
                                          r.text('nome', r.id),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      SizedBox(
                                        width: 120,
                                        child: Text(
                                          r.text(
                                            drivers ? 'loginId' : 'placa',
                                            'Não informado',
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        failures.contains('escalas')
                                            ? 'A conferir'
                                            : assignments(r).isNotEmpty
                                            ? '${assignments(r).length} escala(s)'
                                            : 'Sem escala',
                                      ),
                                    ),
                                    DataCell(
                                      AdminStatusBadge(
                                        drivers
                                            ? r.data['credencialEmAtualizacao'] ==
                                                      true
                                                  ? 'Acesso pendente'
                                                  : 'Cadastrado'
                                            : r.data['ativo'] == true
                                            ? 'Ativo'
                                            : 'Inativo',
                                        color:
                                            r.data['credencialEmAtualizacao'] ==
                                                true
                                            ? AppColors.error
                                            : AppColors.operationalGreenDark,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              );
              return wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: list),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 340,
                          child: SingleChildScrollView(
                            child: AdminSurface(
                              child: _catalogDetail(
                                context,
                                selected!,
                                drivers,
                                assignments(selected),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : list;
            },
          );
    return LayoutBuilder(
      builder: (context, bounds) {
        final sections = <Widget>[
          heading(
            drivers ? 'Motoristas e credenciais' : 'Caminhões e aparelhos',
            drivers
                ? 'Cadastros, atribuições e acesso protegido ao GPS RL.'
                : 'Identificação da frota e vínculo dos aparelhos fixos.',
            action: FilledButton.icon(
              onPressed: drivers
                  ? () => showDialog<void>(
                      context: context,
                      builder: (_) => const AdminDriverForm(),
                    )
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const TruckDevicesScreen(),
                      ),
                    ),
              icon: Icon(drivers ? Icons.person_add_outlined : Icons.link),
              label: Text(
                drivers ? 'Cadastrar motorista' : 'Gerenciar aparelhos',
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AdminStatusBadge(
                '${all.length} ${drivers ? 'motoristas' : 'caminhões'}',
                icon: drivers
                    ? Icons.groups_outlined
                    : Icons.local_shipping_outlined,
              ),
              AdminStatusBadge(
                '${all.where((r) => assignments(r).isNotEmpty).length} com escala ativa',
                color: AppColors.operationalGreenDark,
              ),
            ],
          ),
          const SizedBox(height: 16),
          AdminSurface(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(
              builder: (context, size) => Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: size.maxWidth >= 700
                        ? size.maxWidth - 240
                        : size.maxWidth,
                    child: TextField(
                      controller: search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: drivers
                            ? 'Buscar nome, ID, terminal ou e-mail'
                            : 'Buscar caminhão, placa, terminal ou modelo',
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Limpar busca',
                                onPressed: () => setState(search.clear),
                                icon: const Icon(Icons.close),
                              ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 215,
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('catalog:$drivers:$catalogFilter'),
                      isExpanded: true,
                      initialValue: catalogFilter,
                      decoration: const InputDecoration(labelText: 'Situação'),
                      items:
                          [
                                'Todos',
                                'Com escala',
                                drivers ? 'Acesso pendente' : 'Inativos',
                              ]
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(
                                    s,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                      onChanged: (v) => setState(() => catalogFilter = v!),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '${filtered.length} de ${all.length} ${drivers ? 'motoristas' : 'veículos'}',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
        ];
        if (bounds.maxWidth < 700 ||
            bounds.maxHeight < 650 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.3) {
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...sections,
                SizedBox(
                  height: bounds.maxHeight.clamp(340.0, 800.0),
                  child: body,
                ),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...sections,
            Expanded(child: body),
          ],
        );
      },
    );
  }

  Widget _catalogDetail(
    BuildContext context,
    AdminRecord r,
    bool drivers,
    List<AdminRecord> assignments,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          CircleAvatar(
            backgroundColor: _green.withValues(alpha: .12),
            child: Icon(
              drivers ? Icons.person_outline : Icons.local_shipping_outlined,
              color: AppColors.operationalGreenDark,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              drivers ? 'Dados do motorista' : 'Dados do caminhão',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      Text(
        r.text('nome', r.id),
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
      ),
      const SizedBox(height: 12),
      SelectableText(
        drivers
            ? 'ID GPS RL: ${r.text('loginId', 'Não configurado')}'
            : 'Placa: ${r.text('placa', 'Não informada')}',
      ),
      const SizedBox(height: 8),
      Text(
        drivers
            ? r.text('emailContato', r.text('email'))
            : 'Modelo: ${r.text('modelo', 'Não informado')}',
      ),
      const SizedBox(height: 8),
      Text('Terminal: ${r.text('terminalId')}'),
      const Divider(height: 32),
      const Text(
        'ATRIBUIÇÃO',
        style: TextStyle(
          fontSize: 11,
          letterSpacing: 1,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 10),
      Text(
        failures.contains('escalas')
            ? 'Não foi possível consultar as atribuições.'
            : assignments.isEmpty
            ? 'Sem escala ativa cadastrada.'
            : assignments
                  .map(
                    (s) =>
                        '${s.text('turno')} • ${s.text('linhaNome', s.text('bairrosSequencia', 'Percursos da escala'))}',
                  )
                  .join('\n'),
      ),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: () => select(1),
        icon: const Icon(Icons.calendar_month_outlined),
        label: const Text('Gerenciar atribuição nas escalas'),
      ),
      if (drivers) ...[
        const SizedBox(height: 16),
        const AdminNotice(
          'ID, senha e QR Code ficam em uma área protegida. Confirme seu acesso para consultar ou imprimir a credencial.',
          icon: Icons.lock_outline,
        ),
        if (r.data['credencialEmAtualizacao'] == true)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: AdminNotice(
              'Renovação de acesso pendente. Abra Credenciais e QR Code para continuar.',
              color: AppColors.error,
            ),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => openDriverCredentials(
            context,
            uid: r.id,
            name: r.text('nome', 'Motorista'),
            loginId: r.data['loginId'] as String?,
          ),
          icon: const Icon(Icons.badge_outlined),
          label: const Text('Credenciais e QR Code'),
        ),
        TextButton.icon(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => AdminDriverForm(id: r.id, data: r.data),
          ),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Editar motorista'),
        ),
      ] else ...[
        TextButton.icon(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => AdminVehicleForm(vehicle: r),
          ),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Editar detalhes do veículo'),
        ),
        TextButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const TruckDevicesScreen()),
          ),
          icon: const Icon(Icons.devices_outlined),
          label: const Text('Conferir aparelho fixo'),
        ),
      ],
      const Divider(height: 28),
      AdminTrashButton(
        collection: drivers ? 'usuarios' : 'veiculos',
        id: r.id,
        name: r.text('nome', r.id),
      ),
    ],
  );

  Widget alerts(BuildContext context) => ListView(
    children: [
      heading(
        'Central de alertas',
        'Conferências geradas a partir da operação cadastrada',
      ),
      AdminMetricGrid(
        children: [
          AdminMetric(
            label: 'Conferências',
            value: loaded ? '${insights.attention.length}' : '—',
            detail: 'Pendências nos registros disponíveis',
            icon: Icons.fact_check_outlined,
          ),
          AdminMetric(
            label: 'Prioridade de revisão',
            value: loaded
                ? '${insights.attention.where((a) => a.urgent).length}'
                : '—',
            detail: 'Conflitos e desvios a conferir',
            icon: Icons.priority_high,
            color: AppColors.error,
          ),
        ],
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilterChip(
            label: const Text('Somente prioridade de revisão'),
            selected: urgentAlertsOnly,
            onSelected: (value) => setState(() => urgentAlertsOnly = value),
          ),
          OutlinedButton.icon(
            onPressed: () => select(13),
            icon: const Icon(Icons.forum_outlined),
            label: const Text('Ver respostas dos moradores'),
          ),
        ],
      ),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const AdminResidentDiagnosticScreen(),
            ),
          ),
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('Diagnosticar atendimento do morador'),
        ),
      ),
      AdminSurface(
        title: 'Ciclo de acompanhamento do morador',
        child: LayoutBuilder(
          builder: (context, size) => Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final stage in [
                (
                  Icons.flag_outlined,
                  '1. Percurso iniciado',
                  'O caminhão iniciou o atendimento da linha aprovada para o ponto.',
                ),
                (
                  Icons.location_on_outlined,
                  '2. Acompanhamento',
                  'A aproximação válida permite abrir a posição no mapa.',
                ),
                (
                  Icons.recycling_outlined,
                  '3. Preparar descarte',
                  'O caminhão está próximo de passar pelo ponto atendido.',
                ),
                (
                  Icons.task_alt_outlined,
                  '4. Passagem e feedback',
                  'O acompanhamento termina e o morador pode responder sobre a coleta.',
                ),
              ])
                SizedBox(
                  width: size.maxWidth >= 1000
                      ? (size.maxWidth - 36) / 4
                      : size.maxWidth >= 550
                      ? (size.maxWidth - 12) / 2
                      : size.maxWidth,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.blueDark.withValues(alpha: .06),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(stage.$1, color: AppColors.operationalGreenDark),
                        const SizedBox(height: 12),
                        Text(
                          stage.$2,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          stage.$3,
                          style: const TextStyle(fontSize: 13, height: 1.45),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      const AdminNotice(
        'Esta central confere os registros da operação. Não há confirmação de entrega ou leitura no celular a partir destes indicadores. Use o diagnóstico para conferir o atendimento do morador.',
        icon: Icons.fact_check_outlined,
      ),
      const SizedBox(height: 20),
      if (!loaded)
        panel(
          context,
          'Consulta incompleta',
          const Text(
            'Aguarde os dados ou confira a conexão. Não é possível afirmar que não existem alertas.',
          ),
        )
      else if (insights.attention
          .where((a) => !urgentAlertsOnly || a.urgent)
          .isEmpty)
        panel(
          context,
          urgentAlertsOnly
              ? 'Nenhuma prioridade de revisão neste filtro'
              : 'Nenhuma pendência identificada',
          Text(
            urgentAlertsOnly
                ? 'Desative o filtro para consultar as demais conferências.'
                : 'Não foram detectados conflitos de escala ou avisos do GPS nos registros atuais.',
          ),
        )
      else
        ...insights.attention
            .where((a) => !urgentAlertsOnly || a.urgent)
            .map(
              (a) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(18),
                    leading: Icon(
                      a.urgent ? Icons.error_outline : Icons.info_outline,
                      color: a.urgent
                          ? const Color(0xffdc2626)
                          : const Color(0xffd97706),
                    ),
                    title: Text(a.title),
                    subtitle: Text(a.detail),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => select(a.page),
                  ),
                ),
              ),
            ),
      const SizedBox(height: 18),
      const Text(
        'Os alertas deste painel não mudam escalas automaticamente e não são as notificações de proximidade do cidadão.',
      ),
    ],
  );
  Widget profile(BuildContext context) {
    final user = auth.currentUser;
    final matches = data('usuarios').where((r) => r.id == user?.uid);
    final display = matches.isNotEmpty
        ? matches.first.text('nome', user?.displayName ?? 'Administração')
        : user?.displayName ?? 'Administração';
    return ListView(
      children: [
        heading(
          'Meu perfil',
          'Conta conectada à administração da Urbana Inteligente',
        ),
        panel(
          context,
          display,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.mail_outline),
                title: const Text('E-mail'),
                subtitle: Text(user?.email ?? 'Não informado'),
              ),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.verified_user_outlined),
                title: Text('Permissão administrativa'),
                subtitle: Text('Confirmada pela autenticação do Firebase'),
              ),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.location_city_outlined),
                title: Text('Área de atendimento'),
                subtitle: Text(
                  'Município de Belém, incluindo distritos e ilhas',
                ),
              ),
              TextButton.icon(
                onPressed: () => auth.signOut(),
                icon: const Icon(Icons.logout),
                label: const Text('Sair da conta'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget settings(BuildContext context) => ListView(
    children: [
      heading(
        'Configurações da plataforma',
        'Preferências e situação das integrações',
      ),
      panel(
        context,
        'Aplicativo no computador',
        Column(
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                platformStatus.installed
                    ? Icons.check_circle_outline
                    : Icons.install_desktop_outlined,
                color: _green,
              ),
              title: Text(
                platformStatus.installed
                    ? 'Rota Limpa está instalado'
                    : platformStatus.installable
                    ? 'Instale a plataforma neste computador'
                    : 'Abra o menu do navegador para instalar',
              ),
              subtitle: Text(
                platformStatus.installed
                    ? 'Abre em janela própria e recebe atualizações automaticamente.'
                    : 'Cria um atalho no menu Iniciar e abre sem as barras do navegador.',
              ),
              trailing: platformStatus.installable
                  ? FilledButton.icon(
                      onPressed: installPlatform,
                      icon: const Icon(Icons.download_outlined),
                      label: const Text('Instalar'),
                    )
                  : null,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                platformStatus.online
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_off_outlined,
                color: platformStatus.online ? _green : Colors.orange,
              ),
              title: Text(
                platformStatus.online
                    ? 'Conectado e sincronizando'
                    : 'Trabalhando com dados já carregados',
              ),
              subtitle: const Text(
                'A plataforma retoma a sincronização automaticamente quando a internet volta.',
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      panel(
        context,
        'Aparência',
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Tema escuro'),
          subtitle: const Text(
            'Preferência aplicada nesta sessão administrativa',
          ),
          value: dark,
          onChanged: (value) => setState(() => dark = value),
        ),
      ),
      const SizedBox(height: 18),
      panel(
        context,
        'Turnos e reivindicação de escalas',
        const AdminShiftSettings(),
      ),
      const SizedBox(height: 18),
      panel(
        context,
        'Integração com os aplicativos',
        const Column(
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.local_shipping_outlined),
              title: Text('Aplicativo interno do caminhão'),
              subtitle: Text(
                'Recebe os percursos na ordem definida pela escala administrativa.',
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.phone_android_outlined),
              title: Text('Aplicativo do cidadão'),
              subtitle: Text(
                'Consulta os cronogramas publicados e tem teste controlado de proximidade com o aplicativo aberto.',
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.lock_outline),
              title: Text('Acesso e segurança'),
              subtitle: Text(
                'Firebase e permissões atuais preservados. Login por CPF permanece pendente de ativação.',
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      panel(
        context,
        'Situação das consultas',
        Column(
          children: [
            for (final source in sources)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  failures.contains(source)
                      ? Icons.error_outline
                      : !records.containsKey(source)
                      ? Icons.hourglass_empty
                      : cached.contains(source)
                      ? Icons.cloud_off_outlined
                      : Icons.cloud_done_outlined,
                  color: failures.contains(source) ? Colors.red : _green,
                ),
                title: Text(switch (source) {
                  'veiculos' => 'Veículos',
                  'escalas' => 'Escalas',
                  'percursos' => 'Percursos',
                  'usuarios' => 'Motoristas',
                  'cronogramas_publicos' => 'Cronogramas',
                  _ => 'Posições dos caminhões',
                }),
                subtitle: Text(
                  failures.contains(source)
                      ? 'Falha na consulta'
                      : !records.containsKey(source)
                      ? 'Carregando'
                      : cached.contains(source)
                      ? 'Dados em cache; aguardando servidor'
                      : 'Dados recebidos do servidor',
                ),
              ),
          ],
        ),
      ),
    ],
  );
}
