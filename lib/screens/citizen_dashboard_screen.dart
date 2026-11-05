import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/app_colors.dart';
import '../utils/app_theme.dart';
import '../services/citizen_experience_store.dart';
import '../services/pickup_program_service.dart';
import '../widgets/citizen_pickup_program_card.dart';
import '../widgets/citizen_real_collection_card.dart';
import '../widgets/citizen_ui.dart';
import 'citizen_pickup_point_screen.dart';
import 'citizen_profile_screen.dart';
import 'citizen_notices_screen.dart';
import 'citizen_schedule_screen.dart';

class CitizenDashboardScreen extends StatefulWidget {
  const CitizenDashboardScreen({
    super.key,
    this.email,
    this.nome,
    this.program,
    this.store,
  });
  final String? email, nome;
  final Stream<List<Map<String, dynamic>>>? program;
  final CitizenExperienceStore? store;
  @override
  State<CitizenDashboardScreen> createState() => _CitizenDashboardScreenState();
}

class _CitizenDashboardScreenState extends State<CitizenDashboardScreen> {
  late final store = widget.store ?? CitizenExperienceStore.instance;
  final _programEvents =
      StreamController<List<Map<String, dynamic>>>.broadcast();
  late final Stream<List<Map<String, dynamic>>> program = _programEvents.stream;
  StreamSubscription<List<Map<String, dynamic>>>? programSubscription;
  final homeScroll = ScrollController();
  StreamSubscription<User?>? auth;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? profile;
  String? profileName;
  int tab = 0;
  @override
  void initState() {
    super.initState();
    try {
      programSubscription = (widget.program ?? PickupProgramService().watch())
          .listen(_programEvents.add, onError: _programEvents.addError);
    } catch (e, s) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_programEvents.isClosed) _programEvents.addError(e, s);
      });
    }
    try {
      auth = FirebaseAuth.instance.authStateChanges().listen((user) {
        profile?.cancel();
        unawaited(store.bind(user?.uid).catchError((_) {}));
        if (mounted) setState(() => profileName = null);
        if (user != null) {
          profile = FirebaseFirestore.instance
              .collection('usuarios')
              .doc(user.uid)
              .snapshots()
              .listen((s) {
                if (mounted &&
                    FirebaseAuth.instance.currentUser?.uid == user.uid) {
                  setState(() => profileName = s.data()?['nome'] as String?);
                }
              }, onError: (_) {});
        }
      });
    } catch (_) {
      unawaited(store.bind(null).catchError((_) {}));
    }
  }

  @override
  void dispose() {
    auth?.cancel();
    profile?.cancel();
    programSubscription?.cancel();
    _programEvents.close();
    homeScroll.dispose();
    super.dispose();
  }

  void current() {
    setState(() => tab = 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && homeScroll.hasClients) homeScroll.jumpTo(0);
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final args =
          ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      final name =
          profileName ?? widget.nome ?? args?['nome'] as String? ?? 'Morador';
      final dark =
          store.mode == ThemeMode.dark ||
          store.mode == ThemeMode.system &&
              MediaQuery.platformBrightnessOf(context) == Brightness.dark;
      var theme = AppTheme.build(
        citizen: true,
        brightness: dark ? Brightness.dark : Brightness.light,
      );
      if (store.highContrast) {
        theme = theme.copyWith(
          textTheme: theme.textTheme.apply(
            bodyColor: dark ? Colors.white : Colors.black,
            displayColor: dark ? Colors.white : Colors.black,
          ),
          cardTheme: theme.cardTheme.copyWith(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: dark ? Colors.white : Colors.black,
                width: 2,
              ),
            ),
          ),
          colorScheme: theme.colorScheme.copyWith(
            outline: dark ? Colors.white : AppColors.navy,
            onSurface: dark ? Colors.white : Colors.black,
          ),
          dividerTheme: const DividerThemeData(thickness: 2),
        );
      }
      return Theme(
        data: theme,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(
              MediaQuery.textScalerOf(context).scale(14) / 14 * store.fontScale,
            ),
          ),
          child: Builder(
            builder: (context) => Scaffold(
              appBar: AppBar(
                backgroundColor: theme.colorScheme.surface,
                foregroundColor: theme.colorScheme.onSurface,
                title: Row(
                  children: [
                    Image.asset(
                      'assets/images/IcoAplicativo.jpg',
                      width: 34,
                      height: 34,
                      semanticLabel: 'Rota Limpa',
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ROTA LIMPA',
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 1,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            const [
                              'Início',
                              'Programação',
                              'Avisos',
                              'Perfil',
                            ][tab],
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  if (tab != 2)
                    IconButton(
                      tooltip: 'Seus avisos',
                      onPressed: () => setState(() => tab = 2),
                      icon: Badge(
                        isLabelVisible: store.unread > 0,
                        label: Text('${store.unread}'),
                        child: const Icon(Icons.notifications_outlined),
                      ),
                    ),
                ],
              ),
              body: SafeArea(
                child: IndexedStack(
                  index: tab,
                  children: [
                    _home(context, name),
                    CitizenScheduleScreen(program: program, embedded: true),
                    CitizenNoticesScreen(store: store, onCurrent: current),
                    CitizenProfileScreen(
                      key: ValueKey(store.uid),
                      store: store,
                    ),
                  ],
                ),
              ),
              bottomNavigationBar: NavigationBar(
                selectedIndex: tab,
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                onDestinationSelected: (i) => setState(() => tab = i),
                destinations: [
                  const NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Início',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.calendar_month_outlined),
                    selectedIcon: Icon(Icons.calendar_month),
                    label: 'Programação',
                  ),
                  NavigationDestination(
                    icon: Badge(
                      isLabelVisible: store.unread > 0,
                      child: const Icon(Icons.notifications_none),
                    ),
                    selectedIcon: const Icon(Icons.notifications),
                    label: 'Avisos',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person),
                    label: 'Perfil',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
  Widget _home(BuildContext context, String name) => SingleChildScrollView(
    controller: homeScroll,
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'SUA COLETA, MAIS PERTO',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.2,
                color: AppColors.operationalGreenDark,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Olá, ${name.trim().split(' ').first}',
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'Confira o atendimento do seu ponto e saiba quando preparar seu lixo.',
            ),
            const SizedBox(height: 16),
            const CitizenRealCollectionCard(),
            const SizedBox(height: 16),
            CitizenPickupProgramCard(
              program: program,
              onDetails: () => setState(() => tab = 1),
            ),
            const SizedBox(height: 20),
            CitizenActionTile(
              icon: Icons.place_rounded,
              title: 'Meu ponto de coleta',
              subtitle: 'Confira onde deixar seus resíduos',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const CitizenPickupPointScreen(),
                ),
              ),
            ),
            const SizedBox(height: 24),
            const _WasteGuide(),
          ],
        ),
      ),
    ),
  );
}

class _WasteGuide extends StatelessWidget {
  const _WasteGuide();
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CitizenSectionHeading(
            icon: Icons.recycling_rounded,
            title: 'Pequenos cuidados, grande diferença',
            subtitle: 'Prepare seu descarte para uma coleta mais segura.',
          ),
          const SizedBox(height: 16),
          for (final tip in const [
            (
              Icons.inventory_2_outlined,
              'Proteja quem coleta',
              'Acondicione materiais cortantes em embalagem rígida, fechada e identificada.',
            ),
            (
              Icons.recycling_rounded,
              'Separe os recicláveis',
              'Reserve papéis, plásticos e metais limpos para a coleta seletiva.',
            ),
            (
              Icons.schedule_rounded,
              'Fique de olho nos avisos',
              'Deixe os sacos bem fechados no ponto indicado para a coleta.',
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(tip.$1, color: AppColors.operationalGreenDark, size: 23),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tip.$2,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          tip.$3,
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            height: 1.45,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
