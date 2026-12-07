import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itinerarios_personalizados/models/itinerary.dart';
import 'package:itinerarios_personalizados/models/place.dart';
import 'package:itinerarios_personalizados/services/feedback_service.dart';
import 'package:itinerarios_personalizados/services/mock_api_service.dart';
import 'package:itinerarios_personalizados/widgets/stop_card.dart';

void main() {
  late ItineraryStop stop;
  setUpAll(() async {
    final result = await MockItineraryApiService(simulatedDelay: Duration.zero)
        .createItinerary(
      const ItineraryRequest(
        location: LocationPoint(latitude: -30.03, longitude: -51.23),
        date: '2026-12-02',
        maxStops: 1,
      ),
    );
    stop = result.stops.first;
  });

  Widget card({
    required bool visited,
    PlaceVote vote = PlaceVote.none,
    VoidCallback? onTapDetails,
    VoidCallback? onReplace,
    ValueChanged<PlaceVote>? onVote,
    VoidCallback? onNavigate,
    VoidCallback? onViewOnMap,
    VoidCallback? onMarkVisited,
  }) =>
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StopCard(
              index: 0,
              isLast: true,
              stop: stop,
              distanceFromUserKm: 1,
              transport: TransportMode.aPe,
              vote: vote,
              isReplacing: false,
              isVisited: visited,
              isNextStop: !visited,
              onTapDetails: onTapDetails ?? () {},
              onReplace: onReplace ?? () {},
              onVote: onVote ?? (_) {},
              onNavigate: onNavigate ?? () {},
              onViewOnMap: onViewOnMap ?? () {},
              onMarkVisited: onMarkVisited,
            ),
          ),
        ),
      );

  testWidgets('Antes da visita: Como chegar, Trocar, detalhes e menu', (
    tester,
  ) async {
    var navigated = false;
    var replaced = false;
    var openedDetails = false;
    var openedMap = false;
    var markedVisited = false;
    await tester.pumpWidget(card(
      visited: false,
      onTapDetails: () => openedDetails = true,
      onReplace: () => replaced = true,
      onNavigate: () => navigated = true,
      onViewOnMap: () => openedMap = true,
      onMarkVisited: () => markedVisited = true,
    ));

    expect(find.text('PRÓXIMA PARADA'), findsOneWidget);
    // Avaliar só depois da visita.
    expect(find.byTooltip('Gostei'), findsNothing);

    await tester.ensureVisible(find.text('Como chegar'));
    await tester.tap(find.text('Como chegar'));
    await tester.tap(find.text('Trocar'));
    await tester.ensureVisible(find.text(stop.place.nome));
    await tester.tap(find.text(stop.place.nome));
    expect(navigated && replaced && openedDetails, isTrue);

    await tester.tap(find.byTooltip('Mais opções da parada 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver no mapa'));
    await tester.pumpAndSettle();
    expect(openedMap, isTrue);

    await tester.tap(find.byTooltip('Mais opções da parada 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Já visitei'));
    await tester.pumpAndSettle();
    expect(markedVisited, isTrue);
  });

  testWidgets('A justificativa da IA aparece inteira', (tester) async {
    await tester.pumpWidget(card(visited: false));
    final justification = stop.justification;
    if (justification != null && justification.trim().isNotEmpty) {
      final text = tester.widget<Text>(find.text(justification.trim()));
      expect(text.maxLines, isNull);
      expect(find.text('POR QUE ESTE LUGAR'), findsOneWidget);
    }
  });

  testWidgets('Depois da visita: linha com Gostou?', (tester) async {
    var vote = PlaceVote.none;
    await tester.pumpWidget(card(visited: true, onVote: (v) => vote = v));

    expect(find.text('Como chegar'), findsNothing);
    expect(find.text('Gostou?'), findsOneWidget);
    await tester.tap(find.byTooltip('Gostei'));
    expect(vote, PlaceVote.liked);
    await tester.tap(find.byTooltip('Não gostei'));
    expect(vote, PlaceVote.rejected);
  });
}
