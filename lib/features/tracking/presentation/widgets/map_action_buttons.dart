import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/tracking_cubit.dart';
import '../cubit/tracking_state.dart';

/// Secondary controls are available only in the details sheet.
class MapActionButtons extends StatelessWidget {
  const MapActionButtons({super.key});
  @override
  Widget build(BuildContext context) =>
      BlocBuilder<TrackingCubit, TrackingState>(
        builder: (context, state) {
          final cubit = context.read<TrackingCubit>();
          final blocked =
              state.isFinalizando ||
              state.iniciando ||
              state.autorizacaoRevogada ||
              state.finalizacaoPendente ||
              state.status == TrackingStatus.completed;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 8,
              children: [
                if (state.isSimulando)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.gps_fixed),
                    label: const Text('Usar GPS do aparelho'),
                    onPressed: blocked
                        ? null
                        : () {
                            Navigator.pop(context);
                            cubit.iniciarRastreamento();
                          },
                  ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.science_outlined),
                  label: const Text('Simular percurso'),
                  onPressed:
                      blocked ||
                          (state.inicioRota != null && !state.isPercursoTeste)
                      ? null
                      : () {
                          Navigator.pop(context);
                          cubit.simularPercurso();
                        },
                ),
              ],
            ),
          );
        },
      );
}
