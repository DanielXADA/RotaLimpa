import 'package:flutter/material.dart';
import '../app/app_routes.dart';
import '../utils/app_colors.dart';

class CitizenWelcomeScreen extends StatefulWidget {
  const CitizenWelcomeScreen({super.key});
  @override
  State<CitizenWelcomeScreen> createState() => _WelcomeState();
}

class _WelcomeState extends State<CitizenWelcomeScreen> {
  int page = 0;
  static const steps = [
    (
      Icons.calendar_month_outlined,
      'Saiba os dias da sua coleta',
      'A programação reúne as linhas aprovadas para o ponto onde você deixa seu lixo.',
    ),
    (
      Icons.notifications_active_outlined,
      'Receba avisos de aproximação',
      'Saiba quando o caminhão iniciar o percurso e quando estiver perto do seu ponto.',
    ),
    (
      Icons.route_outlined,
      'Acompanhe quando estiver perto',
      'Abra o mapa quando o acompanhamento estiver disponível e prepare seu descarte no momento certo.',
    ),
  ];
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      'assets/images/IcoAplicativo.jpg',
                      width: 54,
                      height: 54,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Rota Limpa',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text('Sua coleta, mais perto de você.'),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 40),
              Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  children: [
                    Icon(
                      steps[page].$1,
                      size: 80,
                      color: AppColors.operationalGreenDark,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      steps[page].$2,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navy,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      steps[page].$3,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.5,
                        color: AppColors.navy,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < steps.length; i++)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Semantics(
                        label: 'Apresentação ${i + 1} de ${steps.length}',
                        selected: page == i,
                        child: IconButton(
                          tooltip: 'Ver apresentação ${i + 1}',
                          onPressed: () => setState(() => page = i),
                          icon: Icon(
                            page == i
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (page < steps.length - 1)
                TextButton.icon(
                  onPressed: () => setState(() => page++),
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('Próximo'),
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.register),
                icon: const Icon(Icons.person_add_outlined),
                label: const Text('Criar minha conta'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () =>
                    Navigator.pushReplacementNamed(context, AppRoutes.login),
                child: const Text('Já tenho conta • Entrar'),
              ),
              const SizedBox(height: 24),
              const Text(
                'Defina seu ponto de coleta para consultar os dias de atendimento. As permissões serão solicitadas quando forem necessárias.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class CitizenRegistrationCompleteScreen extends StatelessWidget {
  const CitizenRegistrationCompleteScreen({
    super.key,
    required this.name,
    required this.openPoint,
  });
  final String name;
  final VoidCallback openPoint;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              const CircleAvatar(
                radius: 45,
                backgroundColor: AppColors.mint,
                child: Icon(
                  Icons.check_circle_outline,
                  color: AppColors.operationalGreenDark,
                  size: 60,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Sua conta foi criada!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Text(
                'Tudo pronto, ${name.trim().split(' ').first}. Agora escolha onde você deixa seu lixo.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Icon(
                        Icons.place_outlined,
                        size: 40,
                        color: AppColors.operationalGreenDark,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Agora defina seu ponto de coleta',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Marque próximo à entrada do imóvel, junto à rua. A programação e os avisos dependem do atendimento aprovado para esse local.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: openPoint,
                icon: const Icon(Icons.add_location_alt_outlined),
                label: const Text('Definir ponto no mapa'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pushNamedAndRemoveUntil(
                  context,
                  AppRoutes.citizenDashboard,
                  (_) => false,
                  arguments: {'nome': name},
                ),
                child: const Text('Ir para a tela inicial'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
