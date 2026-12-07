import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:itinerarios_personalizados/models/itinerary.dart';
import 'package:itinerarios_personalizados/models/place.dart';
import 'package:itinerarios_personalizados/services/api_service.dart';

void main() {
  test('Falha de rede do cliente HTTP vira mensagem para o usuário', () async {
    final client = MockClient(
      (_) async => throw http.ClientException('offline'),
    );
    addTearDown(client.close);
    final service = HttpItineraryApiService(
      baseUrl: 'http://localhost:8000',
      client: client,
    );
    const request = ItineraryRequest(
      location: LocationPoint(latitude: -30.03, longitude: -51.23),
      date: '2026-12-02',
    );
    await expectLater(
      service.createItinerary(request),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'mensagem',
          contains('Verifique a conexão'),
        ),
      ),
    );
  });
}
