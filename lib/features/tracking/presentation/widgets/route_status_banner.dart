import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../utils/app_colors.dart';
import '../cubit/tracking_cubit.dart';
import '../cubit/tracking_state.dart';

class _StatusBannerData {
  final bool foraDaRota;
  final bool calculandoRotaReal;

  const _StatusBannerData({
    required this.foraDaRota,
    required this.calculandoRotaReal,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _StatusBannerData &&
          runtimeType == other.runtimeType &&
          foraDaRota == other.foraDaRota &&
          calculandoRotaReal == other.calculandoRotaReal;

  @override
  int get hashCode => Object.hash(foraDaRota, calculandoRotaReal);
}

class RouteStatusBanner extends StatelessWidget {
  const RouteStatusBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 92,
      left: 16,
      right: 16,
      child: BlocSelector<TrackingCubit, TrackingState, _StatusBannerData>(
        selector: (state) => _StatusBannerData(
          foraDaRota: state.desvioDetectado,
          calculandoRotaReal: state.calculandoRotaReal,
        ),
        builder: (context, data) {
          final isDeviated = data.foraDaRota;
          final isCalculating = data.calculandoRotaReal;

          return Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: (isDeviated ? Colors.orange.shade100 : Colors.green.shade50)
                  .withValues(alpha: .96),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDeviated ? Colors.orange : AppColors.primary,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isDeviated
                      ? Icons.warning_amber_rounded
                      : isCalculating
                          ? Icons.sync
                          : Icons.check_circle,
                  color: isDeviated
                      ? Colors.orange.shade900
                      : AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isDeviated
                        ? 'Veículo fora da rota planejada'
                        : isCalculating
                            ? 'Calculando rota pelas ruas...'
                            : 'Veículo dentro da rota planejada',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isDeviated
                          ? Colors.orange.shade900
                          : AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
