import 'package:flutter/material.dart';
import '../widgets/citizen_pickup_program_card.dart';

/// A mesma programação por ponto usada na página principal do morador.
class CitizenScheduleScreen extends StatelessWidget {
  const CitizenScheduleScreen({super.key, this.program, this.embedded = false});
  final Stream<List<Map<String, dynamic>>>? program;
  final bool embedded;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: embedded ? null : AppBar(title: const Text('Cronograma de Coleta')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Dias de coleta do seu ponto',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'A programação reúne as linhas aprovadas para o local onde você deixa seu lixo.',
        ),
        const SizedBox(height: 20),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: CitizenPickupProgramCard(program: program),
          ),
        ),
      ],
    ),
  );
}
