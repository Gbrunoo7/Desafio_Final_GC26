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

  testWidgets('Ações continuam disponíveis no resumo simplificado', (
    tester,
  ) async {
    var navigated = false;
    var replaced = false;
    var openedDetails = false;
    var openedMap = false;
    var vote = PlaceVote.none;
    await tester.pumpWidget(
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
              onTapDetails: () => openedDetails = true,
              onReplace: () => replaced = true,
              onVote: (value) => vote = value,
              onNavigate: () => navigated = true,
              onViewOnMap: () => openedMap = true,
            ),
          ),
        ),
      ),
    );
    final visibleLike = find.widgetWithText(FilterChip, 'Gostei');
    await tester.ensureVisible(visibleLike);
    await tester.tap(visibleLike);
    expect(vote, PlaceVote.liked);
    await tester.tap(find.widgetWithText(FilterChip, 'Não gostei'));
    expect(vote, PlaceVote.rejected);
    await tester.ensureVisible(find.text('Como chegar'));
    await tester.tap(find.text('Como chegar'));
    await tester.tap(find.text('Detalhes'));
    await tester.tap(find.text('Trocar'));
    expect(navigated && replaced && openedDetails, isTrue);
    await tester.tap(find.byTooltip('Mais opções da parada 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.ancestor(
      of: find.text('Gostei'),
      matching:
          find.byWidgetPredicate((widget) => widget is CheckedPopupMenuItem),
    ));
    await tester.pumpAndSettle();
    expect(vote, PlaceVote.liked);
    await tester.tap(find.byTooltip('Mais opções da parada 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver no mapa'));
    await tester.pumpAndSettle();
    expect(openedMap, isTrue);
  });
}
