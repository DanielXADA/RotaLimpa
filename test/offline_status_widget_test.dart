import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_cubit.dart';

import 'package:coleta_gps/features/tracking/presentation/widgets/route_bottom_summary.dart';
import 'tracking_simulation_test.dart' show RecordingRepository, FakeLocation;

class StatusCubit extends TrackingCubit {
  StatusCubit(FakeLocation location)
    : super(repository: RecordingRepository(), locationService: location);
  int preparations = 0;
  @override
  Future<void> prepararNovaColeta() async {
    preparations++;
  }

  void setCompleted() => emit(state.copyWith(status: TrackingStatus.completed));
  int finalizations = 0;
  @override
  Future<void> finalizarRota({bool automatico = false}) async {
    finalizations++;
  }

  void setPartial() =>
      emit(state.copyWith(inicioRota: DateTime(2026, 10, 3), progresso: .25));
  void setFinalizationPending() => emit(
    state.copyWith(
      inicioRota: DateTime(2026, 10, 3),
      finalizacaoPendente: true,
    ),
  );
  void setPending(int count, {String? error}) => emit(
    state.copyWith(
      pingsOfflinePendentes: count,
      syncErrorMessage: error,
      clearSyncError: error == null,
    ),
  );
}

void main() {
  Future<void> openDetails(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Detalhes do percurso'));
    await tester.pumpAndSettle();
  }

  Future<void> tapAction(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
  }

  testWidgets('próxima coleta aparece após encerramento e exige confirmação', (
    tester,
  ) async {
    final location = FakeLocation();
    final cubit = StatusCubit(location)..setCompleted();
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<TrackingCubit>.value(
          value: cubit,
          child: const Scaffold(body: Stack(children: [RouteBottomSummary()])),
        ),
      ),
    );
    await openDetails(tester);
    expect(find.text('Coleta encerrada'), findsOneWidget);
    await tapAction(tester, 'Preparar próxima coleta');
    await tester.pumpAndSettle();
    expect(find.text('Preparar próxima coleta?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(cubit.preparations, 0);
    await tapAction(tester, 'Preparar próxima coleta');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preparar coleta'));
    await tester.pumpAndSettle();
    expect(cubit.preparations, 1);
    await cubit.close();
    await location.controller.close();
  });
  testWidgets('coleta parcial exige confirmação e permite cancelar', (
    tester,
  ) async {
    final location = FakeLocation();
    final cubit = StatusCubit(location)..setPartial();
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<TrackingCubit>.value(
          value: cubit,
          child: const Scaffold(body: Stack(children: [RouteBottomSummary()])),
        ),
      ),
    );
    await openDetails(tester);
    await tapAction(tester, 'Finalizar rota');
    await tester.pumpAndSettle();
    expect(find.text('Encerrar coleta incompleta?'), findsOneWidget);
    expect(cubit.finalizations, 0);
    await tester.tap(find.text('Continuar coleta'));
    await tester.pumpAndSettle();
    expect(cubit.finalizations, 0);
    await tapAction(tester, 'Finalizar rota');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Encerrar parcialmente'));
    await tester.pumpAndSettle();
    expect(cubit.finalizations, 1);
    await cubit.close();
    await location.controller.close();
  });
  testWidgets(
    'encerramento pendente mostra reenvio e bloqueia GPS e simulação',
    (tester) async {
      final location = FakeLocation();
      final cubit = StatusCubit(location)..setFinalizationPending();
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<TrackingCubit>.value(
            value: cubit,
            child: const Scaffold(
              body: Stack(children: [RouteBottomSummary()]),
            ),
          ),
        ),
      );
      expect(
        find.text('Encerramento pendente • abra os detalhes'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Retomar'))
            .onPressed,
        isNull,
      );
      await openDetails(tester);
      expect(find.text('Encerramento salvo'), findsOneWidget);
      expect(find.text('Reenviar encerramento'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Simular percurso'), 150);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Simular percurso'),
            )
            .onPressed,
        isNull,
      );
      await cubit.close();
      await location.controller.close();
    },
  );
  testWidgets('mostra posições salvas e remove aviso depois da confirmação', (
    tester,
  ) async {
    final location = FakeLocation();
    final cubit = StatusCubit(location)..setPending(3);
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<TrackingCubit>.value(
          value: cubit,
          child: const Scaffold(body: Stack(children: [RouteBottomSummary()])),
        ),
      ),
    );
    expect(find.text('3 posições salvas • envio pendente'), findsOneWidget);
    cubit.setPending(0);
    await tester.pump();
    expect(find.textContaining('posições salvas'), findsNothing);
    await cubit.close();
    await location.controller.close();
  });
  testWidgets(
    'negação de acesso aparece sem indicar que os registros foram perdidos',
    (tester) async {
      final location = FakeLocation();
      final cubit = StatusCubit(location)
        ..setPending(2, error: 'Envio bloqueado. Posições preservadas.');
      await tester.pumpWidget(
        MaterialApp(
          home: BlocProvider<TrackingCubit>.value(
            value: cubit,
            child: const Scaffold(
              body: Stack(children: [RouteBottomSummary()]),
            ),
          ),
        ),
      );
      expect(find.text('2 posições salvas • envio pendente'), findsOneWidget);
      await openDetails(tester);
      expect(
        find.text('Envio bloqueado. Posições preservadas.'),
        findsOneWidget,
      );
      await cubit.close();
      await location.controller.close();
    },
  );
}
