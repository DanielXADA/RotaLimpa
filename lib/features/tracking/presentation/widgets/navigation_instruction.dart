import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../models/route_guidance.dart';
import '../../../../utils/app_colors.dart';
import '../cubit/tracking_cubit.dart';
import '../cubit/tracking_state.dart';

class NavigationInstruction extends StatelessWidget {
  const NavigationInstruction({super.key});
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<TrackingCubit, TrackingState>(
    buildWhen: (a, b) =>
        a.posicaoAtual != b.posicaoAtual ||
        a.rotaDetalhada != b.rotaDetalhada ||
        a.status != b.status ||
        a.desvioDetectado != b.desvioDetectado,
    builder: (context, state) {
      final guidance = RouteGuidance.calculate(
        state.rotaDetalhada,
        state.posicaoAtual,
        deviated: state.desvioDetectado,
      );
      final active =
          state.status == TrackingStatus.tracking ||
          state.status == TrackingStatus.deviated;
      final title = !active
          ? state.status == TrackingStatus.completed
                ? 'Percurso encerrado'
                : state.status == TrackingStatus.initial
                ? 'Pronto para iniciar'
                : 'Orientação pausada'
          : switch (guidance.direction) {
              RouteDirection.left =>
                'Curva à esquerda em ${RouteGuidance.meters(guidance.distance)}',
              RouteDirection.right =>
                'Curva à direita em ${RouteGuidance.meters(guidance.distance)}',
              RouteDirection.end => 'Fim do percurso próximo',
              RouteDirection.straight => 'Continue pelo percurso',
              RouteDirection.unavailable => 'Confira sua posição no percurso',
            };
      final icon = switch (guidance.direction) {
        RouteDirection.left => Icons.turn_left,
        RouteDirection.right => Icons.turn_right,
        RouteDirection.end => Icons.flag_outlined,
        RouteDirection.straight => Icons.straight,
        RouteDirection.unavailable => Icons.location_searching,
      };
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.navy,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(
              active ? icon : Icons.pause_circle_outline,
              color: AppColors.primary,
              size: 32,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    active && guidance.direction != RouteDirection.unavailable
                        ? '${RouteGuidance.meters(guidance.remaining)} de percurso restante'
                        : 'Siga o percurso cadastrado',
                    style: const TextStyle(
                      color: Color(0xFFB9D0E9),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
