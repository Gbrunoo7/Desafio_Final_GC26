import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itinerarios_personalizados/models/itinerary.dart';
import 'package:itinerarios_personalizados/theme/app_theme.dart';
import 'package:itinerarios_personalizados/widgets/summary_banner.dart';

ItineraryResponse fixture({
  int unknown = 0,
  double cost = 0,
  List<String> notes = const [],
}) =>
    ItineraryResponse(
      itineraryId: 'summary-test',
      selectionMethod: 'regras',
      weather: const WeatherInfo(available: false),
      stops: const [],
      estimatedCost: cost,
      costUnknownStops: unknown,
      visitMinutes: 90,
      travelMinutes: 30,
      estimatedMinutes: 120,
      totalDistanceKm: 3.2,
      transport: TransportMode.aPe,
      notes: notes,
    );

void main() {
  testWidgets('Preço desconhecido não é apresentado como gratuito', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: Scaffold(body: SummaryBanner(itinerary: fixture(unknown: 1))),
      ),
    );
    expect(find.text('A confirmar'), findsOneWidget);
    expect(find.text('Gratuito'), findsNothing);
    // Uma linha só para o custo (antes repetia "Há preços a confirmar.").
    expect(find.text('Há preços a confirmar.'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: Scaffold(body: SummaryBanner(itinerary: fixture())),
      ),
    );
    expect(find.text('Gratuito'), findsOneWidget);
  });

  test('Custo conhecido e preços a confirmar cabem numa linha', () {
    final partial = fixture(cost: 30, unknown: 1);
    expect(SummaryBanner.costLabel(partial), 'R\$ 30,00 + 1 a confirmar');
    expect(SummaryBanner.costLabel(fixture(unknown: 2)), 'A confirmar');
    expect(SummaryBanner.costLabel(fixture()), 'Gratuito');
    expect(SummaryBanner.durationLabel(170), '2 h 50 min');
  });

  testWidgets('Resumo permite texto ampliado em tela estreita', (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 720),
              textScaler: TextScaler.linear(2),
            ),
            child: SingleChildScrollView(
              child: SummaryBanner(
                itinerary: fixture(unknown: 1),
                startingLabel:
                    'Casa de Cultura Mario Quintana, Centro Histórico de Porto Alegre',
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('A confirmar'), findsOneWidget);
  });

  testWidgets('Lista longa de avisos pode ser rolada e fechada', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: SummaryBanner(
              itinerary: fixture(
                notes: List.generate(
                  30,
                  (i) => 'Observação $i sobre o passeio.',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ver detalhes das estimativas'));
    await tester.pumpAndSettle();
    expect(find.text('Sobre as estimativas'), findsOneWidget);
    await tester.ensureVisible(find.text('Observação 29 sobre o passeio.'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byTooltip('Fechar detalhes'));
    await tester.tap(find.byTooltip('Fechar detalhes'));
    await tester.pumpAndSettle();
    expect(find.text('Sobre as estimativas'), findsNothing);
  });
}
