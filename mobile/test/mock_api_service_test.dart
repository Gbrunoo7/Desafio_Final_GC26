import 'package:flutter_test/flutter_test.dart';
import 'package:itinerarios_personalizados/models/itinerary.dart';
import 'package:itinerarios_personalizados/models/place.dart';
import 'package:itinerarios_personalizados/services/mock_api_service.dart';

void main() {
  final service = MockItineraryApiService(simulatedDelay: Duration.zero);

  test('MockItineraryApiService gera roteiro respeitando limite e rejeitados', () async {
    const request = ItineraryRequest(
      location: LocationPoint(latitude: -30.0346, longitude: -51.2177),
      date: '2026-11-30',
      maxStops: 3,
      budget: 100.0,
      accessible: true,
      feedbackRejeitados: ['mc_espaco_1045'],
      transport: TransportMode.aPe,
    );

    final response = await service.createItinerary(request);

    expect(response.stops.length, 3);
    expect(
      response.stops.any((s) => s.place.idOrigem == 'mc_espaco_1045'),
      isFalse,
    );
    expect(response.travelMinutes, isNotNull);
    expect(response.estimatedMinutes, greaterThanOrEqualTo(response.visitMinutes));
  });

  test('MockItineraryApiService troca apenas a parada solicitada (stateless)', () async {
    const request = ItineraryRequest(
      location: LocationPoint(latitude: -30.0346, longitude: -51.2177),
      date: '2026-11-30',
      maxStops: 3,
      budget: 100.0,
      transport: TransportMode.aPe,
    );

    final initial = await service.createItinerary(request);
    final originalFirstId = initial.stops[0].place.idOrigem;
    final originalSecondId = initial.stops[1].place.idOrigem;
    final originalThirdId = initial.stops[2].place.idOrigem;

    final replaced = await service.replaceStop(
      ReplaceStopRequest(
        originalRequest: request,
        currentStops: initial.stops,
        stopIndex: 0,
        reason: 'Quero outra opção',
      ),
    );

    expect(replaced.replacedIndex, 0);
    expect(replaced.stops[0].place.idOrigem, isNot(originalFirstId));
    expect(replaced.stops[1].place.idOrigem, originalSecondId);
    expect(replaced.stops[2].place.idOrigem, originalThirdId);
  });

  test('Trocas seguidas não voltam a um lugar já trocado na sessão', () async {
    const request = ItineraryRequest(
      location: LocationPoint(latitude: -30.0346, longitude: -51.2177),
      date: '2026-11-30',
      maxStops: 2,
      budget: 100.0,
      transport: TransportMode.aPe,
    );

    var stops = (await service.createItinerary(request)).stops;
    final seen = <String>{stops[0].place.idOrigem};
    final replacedInSession = <String>{};

    for (var round = 0; round < 2; round++) {
      replacedInSession.add(stops[0].place.idOrigem);
      final response = await service.replaceStop(
        ReplaceStopRequest(
          originalRequest: request.excluding(replacedInSession),
          currentStops: stops,
          stopIndex: 0,
        ),
      );
      stops = response.stops;
      final newId = stops[0].place.idOrigem;
      expect(seen.contains(newId), isFalse, reason: 'troca $round repetiu $newId');
      seen.add(newId);
    }
  });

  test('ItineraryRequest.excluding soma IDs sem duplicar nem perder rejeitados', () {
    const request = ItineraryRequest(
      location: LocationPoint(latitude: -30.0346, longitude: -51.2177),
      date: '2026-11-30',
      feedbackRejeitados: ['a'],
    );

    final result = request.excluding({'a', 'b'});

    expect(result.feedbackRejeitados..sort(), ['a', 'b']);
    expect(request.feedbackRejeitados, ['a']);
  });
}
