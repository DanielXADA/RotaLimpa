import 'package:flutter/material.dart';
import '../app/app_routes.dart';
import '../features/tracking/presentation/widgets/app_drawer.dart';
import '../utils/app_colors.dart';
import '../widgets/citizen_pickup_program_card.dart';
import '../widgets/citizen_real_collection_card.dart';
import '../widgets/citizen_ui.dart';
import 'citizen_pickup_point_screen.dart';

class CitizenDashboardScreen extends StatefulWidget {
  const CitizenDashboardScreen({
    super.key,
    this.email,
    this.nome,
    this.program,
  });
  final String? email, nome;
  final Stream<List<Map<String, dynamic>>>? program;
  @override
  State<CitizenDashboardScreen> createState() => _CitizenDashboardScreenState();
}

class _CitizenDashboardScreenState extends State<CitizenDashboardScreen> {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  @override
  Widget build(BuildContext context) {
    final args =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final name = widget.nome ?? args?['nome'] as String? ?? 'Morador';
    return Scaffold(
      key: scaffoldKey,
      drawer: const AppDrawer(),
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Minha Coleta'),
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded),
          tooltip: 'Menu de navegação',
          onPressed: () => scaffoldKey.currentState?.openDrawer(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.navy, AppColors.navyLight],
                      ),
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.eco_rounded,
                              color: AppColors.secondary,
                              size: 21,
                            ),
                            SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                'ROTA LIMPA • BELÉM',
                                style: TextStyle(
                                  color: AppColors.secondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Olá, $name',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 27,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 9),
                        const Text(
                          'Sua coleta, mais perto de você.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 7),
                        const Text(
                          'Confira os dias de atendimento e acompanhe os avisos do seu ponto.',
                          style: TextStyle(
                            color: Color(0xFFD1E0EF),
                            fontSize: 14,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const CitizenRealCollectionCard(),
                  const SizedBox(height: 16),
                  CitizenPickupProgramCard(program: widget.program),
                  const SizedBox(height: 24),
                  const Text(
                    'Tudo à mão',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final actions = [
                        CitizenActionTile(
                          icon: Icons.place_rounded,
                          title: 'Meu ponto de coleta',
                          subtitle: 'Confira onde deixar seus resíduos',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const CitizenPickupPointScreen(),
                            ),
                          ),
                        ),
                        CitizenActionTile(
                          icon: Icons.calendar_month_rounded,
                          title: 'Meu cronograma',
                          subtitle: 'Veja os dias e as linhas do seu ponto',
                          onTap: () => Navigator.of(
                            context,
                          ).pushNamed(AppRoutes.citizenSchedule),
                        ),
                      ];
                      if (constraints.maxWidth < 480 ||
                          MediaQuery.textScalerOf(context).scale(14) > 19) {
                        return Column(
                          children: [
                            actions[0],
                            const SizedBox(height: 10),
                            actions[1],
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: actions[0]),
                          const SizedBox(width: 12),
                          Expanded(child: actions[1]),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  const _WasteGuide(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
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
