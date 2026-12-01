import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itinerarios_personalizados/main.dart';
import 'package:itinerarios_personalizados/models/place.dart';
import 'package:itinerarios_personalizados/services/location_service.dart';
import 'package:itinerarios_personalizados/services/mock_api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLocationService extends LocationService {
  _FakeLocationService(this.point, {Stream<LocationPoint>? stream})
      : _stream = stream;

  final LocationPoint point;
  final Stream<LocationPoint>? _stream;

  @override
  Future<LocationResult> getCurrentLocation() async {
    return LocationResult(
      point: point,
      isFromGps: false,
      statusMessage: 'Localização de teste.',
    );
  }

  @override
  Stream<LocationPoint> watchPosition() => _stream ?? const Stream.empty();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Home exibe nome.ai, menu do usuário com Meus roteiros e aviso X', (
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

    await tester.tap(find.byTooltip('Menu do usuário'));
    await tester.pumpAndSettle();

    expect(find.text('Perfil de usuário'), findsOneWidget);
    expect(find.text('Meus roteiros'), findsOneWidget);
    expect(find.text('Mapear meus gostos'), findsOneWidget);
    expect(find.text('Preferências'), findsOneWidget);
    expect(find.text('Notificações'), findsOneWidget);
    expect(find.text('Ajuda & Feedback'), findsOneWidget);
    expect(find.text('Política de Privacidade'), findsOneWidget);
    expect(find.text('Termos de serviço'), findsOneWidget);

    await tester.tap(find.byTooltip('Fechar menu'));
    await tester.pumpAndSettle();
    expect(find.text('Perfil de usuário'), findsNothing);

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

  testWidgets('Check-in automático por GPS, histórico Meus roteiros e troca', (
    WidgetTester tester,
  ) async {
    final mockApi = MockItineraryApiService(simulatedDelay: Duration.zero);
    final gpsController = StreamController<LocationPoint>.broadcast();
    addTearDown(gpsController.close);

    await tester.pumpWidget(
      ItinerariosApp(
        apiServiceOverride: mockApi,
        locationService: _FakeLocationService(
          const LocationPoint(latitude: -30.0308, longitude: -51.2300),
          stream: gpsController.stream,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Prefiro digitar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Arte e café tranquilo'));
    await tester.pumpAndSettle();

    for (var step = 0; step < 4; step++) {
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Gerar itinerário'));
    await tester.pumpAndSettle();

    // Começa em 0 de 4 visitadas no Mapa
    expect(find.textContaining('0 de 4 visitadas'), findsOneWidget);
    expect(find.text('Parada 1'), findsOneWidget);

    // Simula chegada automática via stream GPS na Casa de Cultura Mario Quintana (-30.0310, -51.2340)
    gpsController.add(const LocationPoint(latitude: -30.0310, longitude: -51.2340));
    await tester.pumpAndSettle();

    expect(find.textContaining('1 de 4 visitadas'), findsOneWidget);

    // Vai para a aba Resumo e testa troca rápida
    await tester.tap(find.text('Resumo'));
    await tester.pumpAndSettle();

    final replaceBtn = find.text('Trocar').first;
    await tester.ensureVisible(replaceBtn);
    await tester.pumpAndSettle();
    await tester.tap(replaceBtn);
    await tester.pumpAndSettle();

    expect(find.textContaining('Parada 1 trocada para'), findsOneWidget);

    // Aguarda notificação no topo recolher e fecha o roteiro pelo X direto para a Home
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Voltar ao menu principal'));
    await tester.pumpAndSettle();

    expect(find.text('nome.ai'), findsOneWidget);
    expect(find.textContaining('Meus roteiros (1)'), findsOneWidget);

    // O aviso só deve aparecer ao chegar em "Gerar itinerário" com um roteiro em andamento
    await tester.tap(find.text('Me surpreenda'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Você já tem um Itinerário em andamento, deseja substituir o atual?',
      ),
      findsNothing,
    );
    for (var step = 0; step < 4; step++) {
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Gerar itinerário'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Você já tem um Itinerário em andamento, deseja substituir o atual?',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Não'));
    await tester.pumpAndSettle();

    // Volta para a Home e abre Meus roteiros
    await tester.tap(find.byTooltip('Encerrar e voltar para a home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voltar pra home'));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Meus roteiros (1)'));
    await tester.pumpAndSettle();

    expect(find.text('Meus roteiros'), findsOneWidget);
    expect(find.byTooltip('Gostei'), findsWidgets);

    // Aplica Gostei em um local direto do histórico
    await tester.tap(find.byTooltip('Gostei').first);
    await tester.pump();
    expect(find.byIcon(Icons.thumb_up_rounded), findsOneWidget);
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
