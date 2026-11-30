import 'package:flutter_test/flutter_test.dart';
import 'package:itinerarios_personalizados/main.dart';
import 'package:itinerarios_personalizados/models/place.dart';
import 'package:itinerarios_personalizados/services/location_service.dart';
import 'package:itinerarios_personalizados/services/mock_api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLocationService extends LocationService {
  _FakeLocationService(this.point);

  final LocationPoint point;

  @override
  Future<LocationResult> getCurrentLocation() async {
    return LocationResult(
      point: point,
      isFromGps: false,
      statusMessage: 'Localização de teste.',
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Home exibe nome.ai, menu do usuário da direita e aviso X de cima', (
    WidgetTester tester,
  ) async {
    final mockApi = MockItineraryApiService(simulatedDelay: Duration.zero);

    await tester.pumpWidget(
      ItinerariosApp(
        apiServiceOverride: mockApi,
        locationService: _FakeLocationService(
          const LocationPoint(latitude: -30.0308, longitude: -51.2300),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('nome.ai'), findsOneWidget);
    expect(find.text('Toque para falar'), findsOneWidget);

    // Abre o hover do usuário (direita -> esquerda)
    await tester.tap(find.byTooltip('Menu do usuário'));
    await tester.pumpAndSettle();

    expect(find.text('Perfil de usuário'), findsOneWidget);
    expect(find.text('Mapear meus gostos'), findsOneWidget);
    expect(find.text('Preferências'), findsOneWidget);
    expect(find.text('Notificações'), findsOneWidget);
    expect(find.text('Ajuda & Feedback'), findsOneWidget);
    expect(find.text('Política de Privacidade'), findsOneWidget);
    expect(find.text('Termos de serviço'), findsOneWidget);

    // Fecha o hover pelo X
    await tester.tap(find.byTooltip('Fechar menu'));
    await tester.pumpAndSettle();
    expect(find.text('Perfil de usuário'), findsNothing);

    // Entra na digitação e testa o X no topo com aviso de cima para baixo
    await tester.tap(find.text('Prefiro digitar'));
    await tester.pumpAndSettle();

    expect(find.text('nome.ai'), findsNothing);
    await tester.tap(find.byTooltip('Encerrar e voltar para a home'));
    await tester.pumpAndSettle();

    expect(find.text('Encerrar planejamento?'), findsOneWidget);
    await tester.tap(find.text('Voltar pra home'));
    await tester.pumpAndSettle();

    expect(find.text('nome.ai'), findsOneWidget);
    expect(find.text('Toque para falar'), findsOneWidget);
  });

  testWidgets('Fluxo completo: digitar -> wizard deslizável -> mapa -> resumo e troca', (
    WidgetTester tester,
  ) async {
    final mockApi = MockItineraryApiService(simulatedDelay: Duration.zero);

    await tester.pumpWidget(
      ItinerariosApp(
        apiServiceOverride: mockApi,
        locationService: _FakeLocationService(
          const LocationPoint(latitude: -30.0308, longitude: -51.2300),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Prefiro digitar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Arte e café tranquilo'));
    await tester.pumpAndSettle();

    expect(find.text('De onde você vai sair?'), findsOneWidget);
    expect(find.text('Meu GPS'), findsOneWidget);
    expect(find.text('Inserir ponto manualmente'), findsOneWidget);

    for (var step = 0; step < 4; step++) {
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Gerar itinerário'));
    await tester.pumpAndSettle();

    expect(find.text('Parada 1'), findsOneWidget);

    await tester.tap(find.text('Resumo'));
    await tester.pumpAndSettle();

    final replaceBtn = find.text('Trocar').first;
    await tester.ensureVisible(replaceBtn);
    await tester.pumpAndSettle();
    await tester.tap(replaceBtn);
    await tester.pumpAndSettle();

    expect(find.textContaining('Parada 1 trocada para'), findsOneWidget);
  });

  testWidgets('Me surpreenda leva ao wizard e alerta a pé saindo da PUCRS', (
    WidgetTester tester,
  ) async {
    final mockApi = MockItineraryApiService(simulatedDelay: Duration.zero);

    await tester.pumpWidget(
      ItinerariosApp(
        apiServiceOverride: mockApi,
        locationService: _FakeLocationService(
          const LocationPoint(latitude: -30.0609, longitude: -51.1737),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Me surpreenda'));
    await tester.pumpAndSettle();

    for (var step = 0; step < 4; step++) {
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Gerar itinerário'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Resumo'));
    await tester.pumpAndSettle();

    expect(find.text('Trajeto longo para ir a pé'), findsOneWidget);
    expect(find.text('Ônibus / Metrô'), findsOneWidget);
  });
}
