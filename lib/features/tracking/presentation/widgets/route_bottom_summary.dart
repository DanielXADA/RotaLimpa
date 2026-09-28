import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../utils/app_colors.dart';
import '../cubit/tracking_cubit.dart';
import '../cubit/tracking_state.dart';

class _BottomSummaryData {
  final String bairro;
  final int percentual;
  final double progresso;
  final String tempoEstimado;
  final int validadosCount;
  final int totalPontos;
  final bool isFinalizando;

  const _BottomSummaryData({
    required this.bairro,
    required this.percentual,
    required this.progresso,
    required this.tempoEstimado,
    required this.validadosCount,
    required this.totalPontos,
    required this.isFinalizando,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _BottomSummaryData &&
          runtimeType == other.runtimeType &&
          bairro == other.bairro &&
          percentual == other.percentual &&
          progresso == other.progresso &&
          tempoEstimado == other.tempoEstimado &&
          validadosCount == other.validadosCount &&
          totalPontos == other.totalPontos &&
          isFinalizando == other.isFinalizando;

  @override
  int get hashCode => Object.hash(
        bairro,
        percentual,
        progresso,
        tempoEstimado,
        validadosCount,
        totalPontos,
        isFinalizando,
      );
}

class RouteBottomSummary extends StatelessWidget {
  const RouteBottomSummary({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 16,
      right: 16,
      bottom: 20,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .97),
          borderRadius: BorderRadius.circular(26),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2E000000),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: BlocSelector<TrackingCubit, TrackingState, _BottomSummaryData>(
          selector: (state) => _BottomSummaryData(
            bairro: state.bairro,
            percentual: state.percentualProgresso,
            progresso: state.progresso,
            tempoEstimado: state.tempoEstimado,
            validadosCount: state.pontosValidadosCount,
            totalPontos: state.pontosConcluidos.length,
            isFinalizando: state.isFinalizando,
          ),
          builder: (context, data) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Rota de hoje',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            data.bairro,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${data.percentual}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                LinearProgressIndicator(
                  value: data.progresso,
                  minHeight: 11,
                  borderRadius: BorderRadius.circular(20),
                  color: AppColors.primary,
                ),
                const SizedBox(height: 10),
                Text(
                  'Tempo base: ${data.tempoEstimado}  •  '
                  'Validados: ${data.validadosCount}/${data.totalPontos}',
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: data.isFinalizando
                        ? null
                        : () => context.read<TrackingCubit>().finalizarRota(),
                    icon: const Icon(Icons.flag),
                    label: Text(
                      data.isFinalizando
                          ? 'Finalizando...'
                          : 'Finalizar rota',
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
