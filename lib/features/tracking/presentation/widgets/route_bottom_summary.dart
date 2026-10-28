import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../utils/app_colors.dart';
import '../../../../widgets/truck_identity_text.dart';
import '../cubit/tracking_cubit.dart';
import '../cubit/tracking_state.dart';
import 'map_action_buttons.dart';

class _BottomSummaryData {
  final String bairro;
  final int percentual;
  final double progresso;
  final String tempoEstimado;
  final int validadosCount;
  final int totalPontos;
  final bool isFinalizando;
  final bool finalizacaoPendente;
  final bool isTeste;
  final bool podeFinalizar;
  final String? bloqueio;
  final TrackingStatus status;

  const _BottomSummaryData({
    required this.bairro,
    required this.percentual,
    required this.progresso,
    required this.tempoEstimado,
    required this.validadosCount,
    required this.totalPontos,
    required this.isFinalizando,
    required this.finalizacaoPendente,
    required this.isTeste,
    required this.podeFinalizar,
    this.bloqueio,
    required this.status,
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
          isFinalizando == other.isFinalizando &&
          finalizacaoPendente == other.finalizacaoPendente &&
          isTeste == other.isTeste &&
          podeFinalizar == other.podeFinalizar &&
          bloqueio == other.bloqueio &&
          status == other.status;

  @override
  int get hashCode => Object.hash(
    bairro,
    percentual,
    progresso,
    tempoEstimado,
    validadosCount,
    totalPontos,
    isFinalizando,
    finalizacaoPendente,
    isTeste,
    podeFinalizar,
    bloqueio,
    status,
  );
}

class RouteDetailsPanel extends StatelessWidget {
  const RouteDetailsPanel({super.key});
  Future<void> _handleAction(BuildContext context) async {
    final cubit = context.read<TrackingCubit>();
    final current = cubit.state;
    if (current.status == TrackingStatus.completed) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Preparar próxima coleta?'),
          content: const Text(
            'A coleta encerrada permanecerá no histórico. O progresso da próxima começará em zero e o GPS ficará parado até você iniciá-lo.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Preparar coleta'),
            ),
          ],
        ),
      );
      if (confirmed == true && context.mounted && !cubit.isClosed) {
        await cubit.prepararNovaColeta();
      }
      return;
    }
    if (!current.finalizacaoPendente &&
        !current.isPercursoTeste &&
        current.progresso < 1) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Encerrar coleta incompleta?'),
          content: Text(
            'Progresso: ${current.percentualProgresso}%. A coleta será registrada como parcialmente concluída.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Continuar coleta'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Encerrar parcialmente'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted || cubit.isClosed) return;
    }
    await cubit.finalizarRota();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .97),
          borderRadius: BorderRadius.circular(20),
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
            finalizacaoPendente: state.finalizacaoPendente,
            isTeste: state.isPercursoTeste,
            podeFinalizar:
                state.inicioRota != null &&
                state.status != TrackingStatus.completed,
            bloqueio: state.autorizacaoRevogada
                ? 'Escala indisponível • GPS parado'
                : state.iniciando
                ? 'Confirmando início da coleta…'
                : null,
            status: state.status,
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
                          Text(
                            data.bloqueio ??
                                (data.isTeste
                                    ? (const bool.fromEnvironment(
                                            'ROTALIMPA_GPS_TEST',
                                          )
                                          ? 'Teste de GPS • sem coleta real'
                                          : 'Teste • sem registro de coleta')
                                    : (data.finalizacaoPendente
                                          ? 'Encerramento salvo'
                                          : data.status ==
                                                TrackingStatus.completed
                                          ? 'Coleta encerrada'
                                          : data.status == TrackingStatus.paused
                                          ? 'GPS pausado'
                                          : data.status ==
                                                TrackingStatus.tracking
                                          ? 'Coleta com GPS'
                                          : 'Rota de hoje')),
                            style: const TextStyle(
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
                        color: AppColors.blue.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${data.percentual}%',
                        style: const TextStyle(
                          color: AppColors.blueDark,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                LinearProgressIndicator(
                  value: data.progresso,
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(20),
                  color: AppColors.primary,
                ),
                const SizedBox(height: 10),
                Text(
                  'Tempo base: ${data.tempoEstimado}  •  '
                  'Validados: ${data.validadosCount}/${data.totalPontos}',
                ),
                const SizedBox(height: 14),
                BlocBuilder<TrackingCubit, TrackingState>(
                  buildWhen: (before, after) =>
                      before.sessaoRecuperada != after.sessaoRecuperada ||
                      before.status != after.status ||
                      before.finalizacaoPendente != after.finalizacaoPendente,
                  builder: (context, state) => state.finalizacaoPendente
                      ? const Padding(
                          padding: EdgeInsets.only(bottom: 10),
                          child: Text(
                            'Pedido salvo no aparelho. Aguardando confirmação.',
                          ),
                        )
                      : state.sessaoRecuperada &&
                            state.status != TrackingStatus.completed
                      ? const Padding(
                          padding: EdgeInsets.only(bottom: 10),
                          child: Text(
                            'Coleta recuperada. Toque em retomar GPS para continuar.',
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                const _SyncStatus(),
                if (data.status == TrackingStatus.paused &&
                    data.bloqueio == null &&
                    !data.isFinalizando &&
                    !data.finalizacaoPendente)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => context
                            .read<TrackingCubit>()
                            .alternarRastreamento(),
                        icon: const Icon(Icons.play_arrow),
                        label: Text(
                          data.isTeste ? 'Retomar teste' : 'Retomar GPS',
                        ),
                      ),
                    ),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed:
                        data.isFinalizando ||
                            data.bloqueio != null ||
                            (!data.podeFinalizar &&
                                data.status != TrackingStatus.completed)
                        ? null
                        : () => _handleAction(context),
                    icon: const Icon(Icons.flag),
                    label: Text(
                      data.isFinalizando
                          ? 'Finalizando...'
                          : data.status == TrackingStatus.completed
                          ? 'Preparar próxima coleta'
                          : data.isTeste
                          ? 'Encerrar teste'
                          : data.finalizacaoPendente
                          ? 'Reenviar encerramento'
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

/// The driving viewport keeps only progress, playback and recenter controls.
class RouteBottomSummary extends StatelessWidget {
  const RouteBottomSummary({super.key});

  void _details(BuildContext context) {
    final cubit = context.read<TrackingCubit>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => BlocProvider.value(
        value: cubit,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: .7,
          minChildSize: .4,
          maxChildSize: .95,
          builder: (context, controller) => ListView(
            controller: controller,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Detalhes do percurso',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fechar detalhes',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              BlocBuilder<TrackingCubit, TrackingState>(
                builder: (context, state) => Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(state.motorista),
                      TruckIdentityText(fallback: state.veiculo),
                      Text('Turno: ${state.turno}'),
                    ],
                  ),
                ),
              ),
              const RouteDetailsPanel(),
              const MapActionButtons(),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Positioned(
    left: 12,
    right: 12,
    bottom: 0,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Material(
              elevation: 5,
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                child: BlocBuilder<TrackingCubit, TrackingState>(
                  buildWhen: (a, b) =>
                      a.status != b.status ||
                      a.progresso != b.progresso ||
                      a.bairro != b.bairro ||
                      a.isPercursoTeste != b.isPercursoTeste ||
                      a.isFinalizando != b.isFinalizando ||
                      a.iniciando != b.iniciando ||
                      a.autorizacaoRevogada != b.autorizacaoRevogada ||
                      a.finalizacaoPendente != b.finalizacaoPendente ||
                      a.inicioRota != b.inicioRota ||
                      a.syncErrorMessage != b.syncErrorMessage ||
                      a.pingsOfflinePendentes != b.pingsOfflinePendentes,
                  builder: (context, state) {
                    final cubit = context.read<TrackingCubit>();
                    final active =
                        state.status == TrackingStatus.tracking ||
                        state.status == TrackingStatus.deviated;
                    final blocked =
                        state.isFinalizando ||
                        state.iniciando ||
                        state.autorizacaoRevogada ||
                        state.finalizacaoPendente ||
                        state.status == TrackingStatus.completed;
                    final warning = state.autorizacaoRevogada
                        ? 'Escala indisponível • GPS parado'
                        : state.finalizacaoPendente
                        ? 'Encerramento pendente • abra os detalhes'
                        : state.iniciando
                        ? 'Confirmando início…'
                        : state.pingsOfflinePendentes > 0
                        ? '${state.pingsOfflinePendentes} posições salvas • envio pendente'
                        : state.syncErrorMessage != null
                        ? 'Falha de sincronização • abra os detalhes'
                        : null;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InkWell(
                          onTap: () => _details(context),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                if (state.isPercursoTeste)
                                  const Padding(
                                    padding: EdgeInsets.only(right: 6),
                                    child: Text(
                                      'TESTE',
                                      style: TextStyle(
                                        color: AppColors.primary,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                Expanded(
                                  child: Text(
                                    state.bairro,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.navy,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${state.percentualProgresso}%',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        LinearProgressIndicator(
                          value: state.progresso,
                          minHeight: 3,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        if (warning != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              warning,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.navy,
                              ),
                            ),
                          ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: blocked
                                    ? null
                                    : () => cubit.alternarRastreamento(),
                                icon: Icon(
                                  active ? Icons.pause : Icons.play_arrow,
                                ),
                                label: Text(
                                  state.iniciando
                                      ? 'Aguarde…'
                                      : state.status == TrackingStatus.completed
                                      ? 'Encerrado'
                                      : state.isFinalizando
                                      ? 'Encerrando…'
                                      : active
                                      ? 'Pausar'
                                      : state.inicioRota == null
                                      ? 'Iniciar'
                                      : 'Retomar',
                                ),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 48),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.outlined(
                              tooltip: 'Centralizar no veículo',
                              onPressed: cubit.centralizarNoVeiculo,
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              icon: const Icon(Icons.my_location),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              tooltip: 'Detalhes do percurso',
                              onPressed: () => _details(context),
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              icon: const Icon(Icons.more_horiz),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _SyncStatus extends StatelessWidget {
  const _SyncStatus();
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<TrackingCubit, TrackingState>(
    buildWhen: (a, b) =>
        a.pingsOfflinePendentes != b.pingsOfflinePendentes ||
        a.isSyncing != b.isSyncing ||
        a.syncErrorMessage != b.syncErrorMessage,
    builder: (context, state) {
      if (state.isPercursoTeste ||
          (state.pingsOfflinePendentes == 0 &&
              state.syncErrorMessage == null)) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(
          state.syncErrorMessage ??
              (state.isSyncing
                  ? 'Enviando ${state.pingsOfflinePendentes} posições salvas...'
                  : '${state.pingsOfflinePendentes} posições salvas • aguardando envio'),
          style: TextStyle(
            fontSize: 13,
            color: state.syncErrorMessage == null
                ? AppColors.textDark
                : Colors.orange.shade900,
          ),
        ),
      );
    },
  );
}
