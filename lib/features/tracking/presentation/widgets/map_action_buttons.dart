import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../utils/app_colors.dart';
import '../cubit/tracking_cubit.dart';
import '../cubit/tracking_state.dart';

class _ActionButtonsData {
  final bool isTracking;
  final bool isSimulando;

  const _ActionButtonsData({
    required this.isTracking,
    required this.isSimulando,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _ActionButtonsData &&
          runtimeType == other.runtimeType &&
          isTracking == other.isTracking &&
          isSimulando == other.isSimulando;

  @override
  int get hashCode => Object.hash(isTracking, isSimulando);
}

class MapActionButtons extends StatelessWidget {
  const MapActionButtons({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: 16,
      bottom: 240,
      child: Column(
        children: [
          _BotaoFlutuante(
            icon: Icons.my_location,
            tooltip: 'Centralizar no veículo',
            onTap: () => context.read<TrackingCubit>().centralizarNoVeiculo(),
          ),
          const SizedBox(height: 12),
          BlocSelector<TrackingCubit, TrackingState, _ActionButtonsData>(
            selector: (state) => _ActionButtonsData(
              isTracking: state.status == TrackingStatus.tracking,
              isSimulando: state.isSimulando,
            ),
            builder: (context, data) {
              final icon = data.isTracking && !data.isSimulando
                  ? Icons.pause
                  : Icons.play_arrow;
              final tooltip = data.isTracking && !data.isSimulando
                  ? 'Pausar rastreamento'
                  : 'Iniciar rastreamento';

              return _BotaoFlutuante(
                icon: icon,
                tooltip: tooltip,
                onTap: () =>
                    context.read<TrackingCubit>().alternarRastreamento(),
              );
            },
          ),
          const SizedBox(height: 12),
          _BotaoFlutuante(
            icon: Icons.route,
            tooltip: 'Simular percurso',
            onTap: () => context.read<TrackingCubit>().simularPercurso(),
          ),
        ],
      ),
    );
  }
}

class _BotaoFlutuante extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _BotaoFlutuante({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 6,
      child: IconButton(
        icon: Icon(
          icon,
          color: AppColors.primary,
        ),
        tooltip: tooltip,
        onPressed: onTap,
      ),
    );
  }
}
