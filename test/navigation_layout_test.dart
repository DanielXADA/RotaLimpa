import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_cubit.dart';
import 'package:coleta_gps/features/tracking/presentation/cubit/tracking_state.dart';
import 'package:coleta_gps/features/tracking/presentation/widgets/route_status_banner.dart';
import 'package:coleta_gps/features/tracking/presentation/widgets/route_bottom_summary.dart';
import '../tool/session_validation_fixture.dart';
import 'package:coleta_gps/utils/app_theme.dart';

class PreviewCubit extends TrackingCubit {
  PreviewCubit(TrackingState initial)
    : super(
        repository: SessionFixtureRepository(),
        locationService: SessionFixtureGps(),
      ) {
    emit(initial);
  }
  int toggles = 0;
  @override
  Future<void> alternarRastreamento() async => toggles++;
}

void main() {
  const initial = TrackingState(
    status: TrackingStatus.tracking,
    bairro: 'Canudos/São Brás',
    motorista: 'Eduardo Castro',
    veiculo: 'Veículo 01',
    turno: 'Noite',
    progresso: .12,
    rotaDetalhada: [LatLng(-1.45, -48.5), LatLng(-1.45, -48.49)],
    posicaoAtual: LatLng(-1.45, -48.498),
    pontosConcluidos: [false, false],
  );
  Future<PreviewCubit> mount(
    WidgetTester tester, {
    Size size = const Size(360, 740),
    double scale = 1,
    TrackingState state = initial,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final cubit = PreviewCubit(state);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build().copyWith(
          textTheme: AppTheme.build().textTheme.apply(
            fontFamily: 'PreviewFont',
          ),
        ),
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(scale),
          ),
          child: BlocProvider<TrackingCubit>.value(
            value: cubit,
            child: Scaffold(
              body: RepaintBoundary(
                key: const ValueKey('preview'),
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: ColoredBox(color: Color(0xffe9f0f2)),
                    ),
                    RouteStatusBanner(onOpenDrawer: () {}),
                    const RouteBottomSummary(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return cubit;
  }

  testWidgets(
    'mapa tem espaço livre e ações de encerramento ficam nos detalhes',
    (tester) async {
      final font = File('C:/Windows/Fonts/segoeui.ttf');
      if (font.existsSync()) {
        await tester.runAsync(() async {
          await (FontLoader('PreviewFont')..addFont(
                Future.value(ByteData.sublistView(font.readAsBytesSync())),
              ))
              .load();
          final icons = File(
            'D:/Desenvolvimento/ferramentas/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
          );
          if (icons.existsSync()) {
            await (FontLoader('MaterialIcons')..addFont(
                  Future.value(ByteData.sublistView(icons.readAsBytesSync())),
                ))
                .load();
          }
        });
      }
      final cubit = await mount(tester);
      final top = tester.getRect(find.byType(RouteStatusBanner));
      final bottom = tester.getRect(find.byType(RouteBottomSummary));
      expect(bottom.top - top.bottom, greaterThan(400));
      expect(find.text('Eduardo Castro'), findsNothing);
      expect(find.text('Finalizar rota'), findsNothing);
      expect(find.text('Veículo dentro da rota planejada'), findsNothing);
      await tester.tap(find.text('Pausar'));
      await tester.pumpAndSettle();
      expect(cubit.toggles, 1);
      if (Platform.environment['NAVIGATION_PREVIEW'] == '1') {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('preview')),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'build/navigation-layout-preview.png',
          ).writeAsBytes(png!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.tap(find.byTooltip('Detalhes do percurso'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Eduardo Castro'), findsOneWidget);
      expect(find.text('Finalizar rota'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Fechar detalhes'));
      await tester.pumpAndSettle();
    },
  );
  testWidgets('tela pequena com fonte ampliada mantém controles e alertas', (
    tester,
  ) async {
    final cubit = await mount(
      tester,
      size: const Size(320, 640),
      scale: 1.5,
      state: initial.copyWith(autorizacaoRevogada: true, desvioDetectado: true),
    );
    expect(find.text('Escala indisponível • GPS parado'), findsOneWidget);
    expect(find.textContaining('Fora do percurso'), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Pausar'),
    );
    expect(button.onPressed, isNull);
    expect(cubit.toggles, 0);
    expect(tester.takeException(), isNull);
  });
  testWidgets('paisagem não sobrepõe os painéis', (tester) async {
    await mount(tester, size: const Size(740, 360));
    expect(
      tester.getRect(find.byType(RouteBottomSummary)).top,
      greaterThan(tester.getRect(find.byType(RouteStatusBanner)).bottom),
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'encerramento não oferece retomar e segue acessível nos detalhes',
    (tester) async {
      await mount(
        tester,
        state: initial.copyWith(status: TrackingStatus.completed),
      );
      expect(find.text('Percurso encerrado'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Encerrado'),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.byTooltip('Detalhes do percurso'));
      await tester.pumpAndSettle();
      expect(find.text('Preparar próxima coleta'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Fechar detalhes'));
      await tester.pumpAndSettle();
    },
  );
}
