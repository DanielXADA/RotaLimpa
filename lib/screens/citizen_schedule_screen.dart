import 'package:flutter/material.dart';
import '../widgets/citizen_pickup_program_card.dart';

/// A mesma programação por ponto usada na página principal do morador.
class CitizenScheduleScreen extends StatelessWidget {
  const CitizenScheduleScreen({super.key, this.program});
  final Stream<List<Map<String, dynamic>>>? program;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Cronograma de Coleta')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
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
