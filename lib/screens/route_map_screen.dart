import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../app/app_routes.dart';
import '../core/services/background_location_service.dart';
import '../features/tracking/data/repositories/tracking_repository.dart';
import '../features/tracking/presentation/cubit/tracking_cubit.dart';
import '../features/tracking/presentation/cubit/tracking_state.dart';
import '../features/tracking/presentation/widgets/widgets.dart';
import '../models/collection_route_model.dart';
import '../utils/app_colors.dart';

/// Tela principal do mapa de coleta ("Rota Limpa").
///
/// Atua como Scaffold de orquestração reativa, desacoplada de regras de negócio,
/// telemetria e cálculos geoespaciais, gerenciados pelo [TrackingCubit].
class RouteMapScreen extends StatelessWidget {
  final Map<String, String>? rotaInicial;
  final CollectionRouteModel? rotaInicialModel;
  final bool modoPrincipal;

  const RouteMapScreen({
    super.key,
    this.rotaInicial,
    this.rotaInicialModel,
    this.modoPrincipal = false,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => TrackingCubit(
        repository: TrackingRepository(),
        locationService: BackgroundLocationService(),
      )..inicializarRota(
          rotaModel: rotaInicialModel,
          rotaInicial: rotaInicial,
        ),
      child: const _RouteMapView(),
    );
  }
}

class _RouteMapView extends StatefulWidget {
  const _RouteMapView();

  @override
  State<_RouteMapView> createState() => _RouteMapViewState();
}

class _RouteMapViewState extends State<_RouteMapView> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TrackingCubit, TrackingState>(
      listenWhen: (previous, current) =>
          previous.status != current.status ||
          (current.errorMessage != null &&
              previous.errorMessage != current.errorMessage),
      listener: (context, state) {
        // Redireciona para o relatório ao finalizar a operação
        if (state.status == TrackingStatus.completed) {
          Navigator.of(context).pushNamed(
            AppRoutes.routeReport,
            arguments: {
              'bairro': state.bairro,
              'tempoEstimado': state.tempoEstimado,
              'tempoReal': state.tempoReal,
              'progresso': state.progresso,
              'pontosPercorridos': state.pontosGpsRegistrados,
              'status': state.progresso >= 1.0
                  ? 'Concluída'
                  : 'Parcialmente concluída',
            },
          );
        }

        // Exibe alertas de erro na interface
        if (state.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: Colors.red.shade800,
            ),
          );
        }
      },
      buildWhen: (previous, current) =>
          previous.status != current.status &&
          (previous.status == TrackingStatus.loading ||
              current.status == TrackingStatus.loading ||
              previous.posicaoAtual == null ||
              current.posicaoAtual == null),
      builder: (context, state) {
        // Estado de Carregamento inicial do GPS / Trajeto
        if (state.status == TrackingStatus.loading) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                color: AppColors.primary,
              ),
            ),
          );
        }

        // Estado de Erro caso a posição inicial seja inalcançável
        if (state.status == TrackingStatus.error &&
            state.posicaoAtual == null) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.location_off,
                      size: 64,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      state.errorMessage ??
                          'Não foi possível obter a localização do dispositivo.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () => context
                          .read<TrackingCubit>()
                          .inicializarRota(),
                      child: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // Scaffold Principal e Composição dos Widgets Isolados
        return Scaffold(
          key: _scaffoldKey,
          drawer: const AppDrawer(),
          body: Stack(
            children: [
              // 1. Google Maps isolado
              const RouteGoogleMap(),

              // 2. Card Superior com dados do Motorista e Acesso ao Menu
              DriverHeaderCard(
                onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
              ),

              // 3. Banner Informativo de Desvio / Cálculo de Rota
              const RouteStatusBanner(),

              // 4. Botões Flutuantes de Ações do Mapa (Centralizar, GPS, Simulação)
              const MapActionButtons(),

              // 5. Painel Inferior de Resumo, Progresso e Finalização da Rota
              const RouteBottomSummary(),
            ],
          ),
        );
      },
    );
  }
}
