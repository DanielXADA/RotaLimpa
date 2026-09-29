import 'package:coleta_gps/models/collection_route_model.dart';
import 'package:coleta_gps/screens/driver_map_screen.dart';
import 'package:coleta_gps/services/route_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeEmptyRouteService extends RouteService {
  @override
  Future<CollectionRouteModel?> buscarRotaPorEmail(
    String email, {
    bool criarRotaPadraoSeVazio = false,
  }) async {
    if (criarRotaPadraoSeVazio) {
      return rotaPadrao(email);
    }
    return null; // Simula ausência de rota atribuída
  }
}

void main() {
  testWidgets(
      'DriverMapScreen exibe Empty State profissional quando nenhuma rota está atribuída',
      (tester) async {
    final fakeService = FakeEmptyRouteService();

    await tester.pumpWidget(
      MaterialApp(
        home: DriverMapScreen(
          emailUsuario: 'novo.motorista@urbanalimpa.com',
          routeService: fakeService,
        ),
      ),
    );

    // Aguarda o FutureBuilder resolver
    await tester.pumpAndSettle();

    // Deve encontrar o Empty State
    expect(
      find.text('Nenhuma rota atribuída para o turno de hoje'),
      findsOneWidget,
    );
    expect(find.text('VERIFICAR NOVAS ROTAS'), findsOneWidget);
    expect(find.text('Carregar Rota de Demonstração'), findsOneWidget);
  });
}
