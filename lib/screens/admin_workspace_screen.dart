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
const _titles = [
  'Painel operacional',
  'Escalas de coleta',
  'Percursos e testes',
  'Caminhões e aparelhos',
  'Motoristas',
  'Programação por ponto',
  'Central de alertas',
  'Meu perfil',
  'Configurações',
  'Terminais e linhas',
  'Lixeira',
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
  int page = 0;
  bool dark = false;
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
    search.dispose();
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
    });
    if (scaffold.currentState?.isDrawerOpen == true) {
      Navigator.of(context).pop();
    }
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
                if (wide) SizedBox(width: 266, child: sidebar()),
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
  Widget sidebar() {
    final user = auth.currentUser;
    final name = user?.displayName?.trim();
    return Material(
      color: _nav,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'assets/images/admin_urbana_logo.jpg',
                      height: 86,
                      width: 216,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Rota Limpa • Belém / PA',
                    style: TextStyle(color: Color(0xff94a3b8), fontSize: 12),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: Color(0xff065f46),
                  child: Icon(Icons.person_outline, color: Color(0xff6ee7b7)),
                ),
                title: Text(
                  name?.isNotEmpty == true ? name! : 'Administração',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: const Text(
                  'Gestão operacional',
                  style: TextStyle(color: Color(0xff6ee7b7), fontSize: 12),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: Divider(color: Color(0xff2b4052)),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final i in const [0, 9, 1, 2, 3, 4, 5, 6, 10, 7, 8])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        selected: page == i,
                        selectedTileColor: const Color(0xff064e3b),
                        selectedColor: const Color(0xff6ee7b7),
                        textColor: const Color(0xffcbd5e1),
                        iconColor: const Color(0xff94a3b8),
                        leading: Icon(_icons[i], size: 21),
                        title: Text(
                          _titles[i],
                          style: const TextStyle(fontSize: 13),
                        ),
                        trailing:
                            i == 6 && loaded && insights.attention.isNotEmpty
                            ? Badge(label: Text('${insights.attention.length}'))
                            : null,
                        onTap: () => select(i),
                      ),
                    ),
                ],
              ),
            ),
            ListTile(
              leading: Icon(
                platformStatus.installed
                    ? Icons.desktop_windows_outlined
                    : Icons.install_desktop_outlined,
                color: const Color(0xff94a3b8),
              ),
              title: Text(
                platformStatus.installed
                    ? 'Aplicativo instalado'
                    : 'Instalar no computador',
                style: const TextStyle(color: Color(0xffcbd5e1)),
              ),
              enabled: platformStatus.installable,
              onTap: platformStatus.installable ? installPlatform : null,
            ),
            ListTile(
              leading: Icon(
                dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                color: const Color(0xff94a3b8),
              ),
              title: const Text(
                'Alternar tema',
                style: TextStyle(color: Color(0xffcbd5e1)),
              ),
              onTap: () => setState(() => dark = !dark),
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: Color(0xfffca5a5)),
              title: const Text(
                'Sair da conta',
                style: TextStyle(color: Color(0xfffca5a5)),
              ),
              onTap: () => auth.signOut(),
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Widget header(BuildContext context) => Container(
    height: 76,
    padding: const EdgeInsets.symmetric(horizontal: 28),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border(
        bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
    ),
    child: Row(
      children: [
        Icon(_icons[page], color: _green),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            _titles[page],
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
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
        const SizedBox(width: 18),
        const Icon(Icons.lock_outline, size: 16, color: _green),
        const SizedBox(width: 6),
        const Text('Acesso administrativo', style: TextStyle(fontSize: 12)),
        const SizedBox(width: 20),
        Text(
          '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}',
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
    9 => const AdminTerminalScreen(),
    10 => const AdminManagementScreen(embedded: true),
    0 => overview(context),
    1 => const AdminOperationScreen(),
    2 => const AdminCourseScreen(),
    3 => catalog(context, false),
    4 => catalog(context, true),
    5 => const AdminPointProgramScreen(),
    6 => alerts(context),
    7 => profile(context),
    _ => settings(context),
  };
  Widget heading(String title, String subtitle, {Widget? action}) => Padding(
    padding: const EdgeInsets.only(bottom: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 5),
        Text(subtitle),
        if (action != null)
          Padding(padding: const EdgeInsets.only(top: 14), child: action),
      ],
    ),
  );
  Widget panel(
    BuildContext context,
    String title,
    Widget child, {
    Widget? action,
  }) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ?action,
            ],
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    ),
  );
  Widget metric(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
    String detail,
  ) => SizedBox(
    width: 232,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(title, style: const TextStyle(fontSize: 13)),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              value,
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(detail, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    ),
  );
  String count(String source, bool Function(AdminRecord) where) =>
      failures.contains(source)
      ? '—'
      : !records.containsKey(source)
      ? '…'
      : '${data(source).where(where).length}';
  Widget overview(BuildContext context) {
    final state = insights;
    final trucks = data(
      'veiculos_ativos',
    ).where((t) => state.position(t) != null).toList();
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
        Wrap(
          spacing: 16,
          runSpacing: 16,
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
        LayoutBuilder(
          builder: (context, size) {
            final map = panel(
              context,
              'Mapa operacional • Belém / PA',
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 360,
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
                              markers: trucks
                                  .map(
                                    (t) => Marker(
                                      markerId: MarkerId(t.id),
                                      position: state.position(t)!,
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
              'Frota cadastrada',
              Column(
                children: [
                  if (!records.containsKey('veiculos'))
                    const LinearProgressIndicator(),
                  if (records.containsKey('veiculos') &&
                      data('veiculos').isEmpty)
                    const Text('Nenhum veículo cadastrado.'),
                  for (final v in data('veiculos').take(8))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: _green.withValues(alpha: .12),
                        child: const Icon(
                          Icons.local_shipping_outlined,
                          color: _green,
                        ),
                      ),
                      title: Text(v.text('nome', v.id)),
                      subtitle: Text(
                        v.data['ativo'] == true
                            ? 'Cadastro ativo'
                            : 'Cadastro inativo',
                      ),
                      onTap: () => select(3),
                    ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => select(3),
                    child: const Text('Ver todos os veículos'),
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

  Widget catalog(BuildContext context, bool drivers) {
    final source = drivers ? 'usuarios' : 'veiculos';
    final all =
        data(
            source,
          ).where((r) => !drivers || r.data['tipo'] == 'motorista').toList()
          ..removeWhere((r) => r.data['arquivado'] == true)
          ..sort(
            (a, b) => a.text('nome', a.id).compareTo(b.text('nome', b.id)),
          );
    final query = search.text.trim().toLowerCase();
    final filtered = all
        .where(
          (r) => [
            r.text('nome', r.id),
            r.text('email', ''),
            r.text('placa', ''),
            r.text('modelo', ''),
          ].join(' ').toLowerCase().contains(query),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          drivers ? 'Motoristas e operadores' : 'Caminhões e aparelhos',
          drivers
              ? 'Contas cadastradas e suas atribuições de coleta'
              : 'Frota integrada às escalas e ao aplicativo do caminhão',
          action: drivers
              ? FilledButton.icon(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const AdminDriverForm(),
                  ),
                  icon: const Icon(Icons.person_add_outlined),
                  label: const Text('Cadastrar motorista'),
                )
              : FilledButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const TruckDevicesScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.link),
                  label: const Text('Gerenciar aparelhos'),
                ),
        ),
        TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: drivers
                ? 'Buscar nome ou e-mail'
                : 'Buscar nome, placa ou modelo',
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Limpar busca',
                    onPressed: () => setState(search.clear),
                    icon: const Icon(Icons.close),
                  ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '${filtered.length} de ${all.length} ${drivers ? 'motoristas' : 'veículos'}',
        ),
        const SizedBox(height: 14),
        Expanded(
          child: failures.contains(source)
              ? const Center(
                  child: Text('Não foi possível consultar o cadastro.'),
                )
              : !records.containsKey(source)
              ? const Center(child: CircularProgressIndicator())
              : filtered.isEmpty
              ? const Center(child: Text('Nenhum registro encontrado.'))
              : ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final r = filtered[index];
                    final assignments = insights.activeScales
                        .where(
                          (s) =>
                              s.data[drivers ? 'motoristaUid' : 'veiculoId'] ==
                              r.id,
                        )
                        .toList();
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: _green.withValues(alpha: .12),
                                child: Icon(
                                  drivers
                                      ? Icons.person_outline
                                      : Icons.local_shipping_outlined,
                                  color: _green,
                                ),
                              ),
                              title: Text(
                                r.text('nome', r.text('motorista', r.id)),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                drivers
                                    ? '${r.text('loginId', 'ID não configurado')} • ${r.text('emailContato', r.text('email'))}'
                                    : '${r.text('placa', 'Placa não informada')} • ${r.text('modelo', 'Modelo não informado')}',
                              ),
                            ),
                            const Divider(),
                            Text(
                              drivers
                                  ? 'Perfil: motorista'
                                  : 'Cadastro: ${r.data['ativo'] == true ? 'Ativo' : 'Inativo'}',
                            ),
                            const SizedBox(height: 8),
                            if (drivers &&
                                r.data['credencialEmAtualizacao'] == true)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 8),
                                child: Text(
                                  'Renovação de acesso pendente. Abra Credenciais e QR Code para continuar.',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF915000),
                                  ),
                                ),
                              ),
                            Text(
                              failures.contains('escalas')
                                  ? 'Não foi possível consultar as atribuições.'
                                  : assignments.isEmpty
                                  ? 'Sem escala ativa cadastrada.'
                                  : assignments
                                        .map(
                                          (s) =>
                                              '${s.text('motorista')} • ${s.text('turno')} • ${s.text('bairrosSequencia', 'Sequência não informada')}',
                                        )
                                        .join('\n'),
                            ),
                            const SizedBox(height: 12),
                            AdminTrashButton(
                              collection: source,
                              id: r.id,
                              name: r.text('nome', r.id),
                            ),
                            TextButton.icon(
                              onPressed: () => select(1),
                              icon: const Icon(Icons.calendar_month_outlined),
                              label: const Text(
                                'Gerenciar atribuição nas escalas',
                              ),
                            ),
                            if (drivers) ...[
                              OutlinedButton.icon(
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
                                  builder: (_) =>
                                      AdminDriverForm(id: r.id, data: r.data),
                                ),
                                icon: const Icon(Icons.edit_outlined),
                                label: const Text('Editar motorista'),
                              ),
                            ],
                            if (!drivers)
                              TextButton.icon(
                                onPressed: () => showDialog<void>(
                                  context: context,
                                  builder: (_) => AdminVehicleForm(vehicle: r),
                                ),
                                icon: const Icon(Icons.edit_outlined),
                                label: const Text('Editar detalhes do veículo'),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget alerts(BuildContext context) => ListView(
    children: [
      heading(
        'Central de alertas',
        'Conferências geradas a partir da operação cadastrada',
      ),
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
      if (!loaded)
        panel(
          context,
          'Consulta incompleta',
          const Text(
            'Aguarde os dados ou confira a conexão. Não é possível afirmar que não existem alertas.',
          ),
        )
      else if (insights.attention.isEmpty)
        panel(
          context,
          'Nenhuma pendência identificada',
          const Text(
            'Não foram detectados conflitos de escala ou avisos do GPS nos registros atuais.',
          ),
        )
      else
        ...insights.attention.map(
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
      FilledButton.icon(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const AdminManagementScreen(),
          ),
        ),
        icon: const Icon(Icons.admin_panel_settings_outlined),
        label: const Text('Abrir Lixeira'),
      ),
      const SizedBox(height: 18),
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
