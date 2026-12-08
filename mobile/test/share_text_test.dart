import 'package:flutter_test/flutter_test.dart';
import 'package:itinerarios_personalizados/models/itinerary.dart';
import 'package:itinerarios_personalizados/models/place.dart';
import 'package:itinerarios_personalizados/models/share_text.dart';
import 'package:itinerarios_personalizados/services/mock_api_service.dart';

void main() {
  test('mensagem tem dia, paradas numeradas, link do mapa e do app', () async {
    final itinerary = await MockItineraryApiService(
      simulatedDelay: Duration.zero,
    ).createItinerary(
      const ItineraryRequest(
        location: LocationPoint(latitude: -30.0346, longitude: -51.2177),
        date: '2026-12-12',
        maxStops: 3,
        budget: 100.0,
        accessible: false,
      ),
    );
    final text = buildShareText(itinerary, date: '2026-12-12');

    expect(text, startsWith('*Meu roteiro no PorAI*\nSábado, 12/12 · '));
    expect(itinerary.stops, isNotEmpty);
    for (var i = 0; i < itinerary.stops.length; i++) {
      final place = itinerary.stops[i].place;
      expect(text, contains('${i + 1}. *${place.nome}*'));
      expect(text, contains(mapsLink(place.latitude, place.longitude)));
    }
    expect(text, endsWith('Monte o seu: $appLink'));
  });
}
