import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:itinerarios_personalizados/models/itinerary.dart';
import 'package:itinerarios_personalizados/models/place.dart';
import 'package:itinerarios_personalizados/services/feedback_service.dart';
import 'package:itinerarios_personalizados/services/location_service.dart';
import 'package:itinerarios_personalizados/services/mock_api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Place serializa e desserializa respeitando docs/contrato-dados.md', () {
    final json = <String, dynamic>{
      'id_origem': 'mc_espaco_1045',
      'fonte': 'mapa_cultura',
      'tipo': 'local_fixo',
      'nome': 'Museu de Arte do Rio Grande do Sul (MARGS)',
      'categoria': 'museu',
      'endereco': 'Praça da Alfândega, s/n - Centro Histórico, Porto Alegre',
      'latitude': -30.0294,
      'longitude': -51.2312,
      'ativo': true,
      'atualizado_em': '2026-11-20T03:00:00-03:00',
      'ambiente': 'fechado',
      'custo_tipo': 'gratis',
      'valor_estimado': 0.0,
      'duracao_media_min': 90,
      'agenda_evento': null,
      'horario_funcionamento': {
        'status': 'estruturado',
        'dias': {'seg': null, 'ter': '10:00-19:00'},
        'texto_original': 'Terça a domingo, das 10h às 19h.',
      },
      'acessibilidade': {
        'selo': 'confirmada',
        'tem_rampa': 'sim',
        'outros_itens': ['elevador', 'banheiro_adaptado'],
      },
      'descricao': 'Museu público de artes visuais.',
      'link_origem': 'https://www.margs.rs.gov.br',
      'tags_extras': ['arte', 'historico', 'centro'],
    };

    final place = Place.fromJson(json);
    expect(place.idOrigem, 'mc_espaco_1045');
    expect(place.acessibilidade.temRampa, 'sim');
    expect(place.tagsExtras, contains('arte'));

    final roundTrip = place.toJson();
    expect(roundTrip['id_origem'], 'mc_espaco_1045');
    expect(roundTrip['horario_funcionamento']['status'], 'estruturado');
    expect(roundTrip['acessibilidade']['selo'], 'confirmada');
  });

  test('ItineraryRequest gera JSON compatível com POST /itineraries', () {
    const request = ItineraryRequest(
      location: LocationPoint(latitude: -30.0346, longitude: -51.2177),
      date: '2026-11-28',
      preferences: ['museu', 'cafeteria'],
      budget: 80.0,
      accessible: true,
      maxStops: 4,
      text: 'Quero arte e café',
      feedbackRejeitados: ['osm_node_ex_16'],
      feedbackAprovados: ['osm_node_ex_13'],
      transport: TransportMode.aPe,
    );

    final json = request.toJson();
    expect(json['location']['latitude'], -30.0346);
    expect(json['accessible'], true);
    expect(json['max_stops'], 4);
    expect(json['transport'], 'a_pe');
    expect(json['feedback_rejeitados'], ['osm_node_ex_16']);
    expect(json['feedback_aprovados'], ['osm_node_ex_13']);
  });

  test('LocationService calcula e formata distância corretamente', () {
    final km = LocationService.distanceKm(-30.0294, -51.2312, -30.0310, -51.2340);
    expect(km, greaterThan(0.2));
    expect(km, lessThan(0.5));
    expect(LocationService.formatDistance(0.35), '350 m');
    expect(LocationService.formatDistance(2.46), '2,5 km');
  });

  test('FeedbackService migra formato legado sem recursão', () async {
    final mock = MockItineraryApiService(simulatedDelay: Duration.zero);
    const req = ItineraryRequest(
      location: LocationPoint(latitude: -30.0308, longitude: -51.2300),
      date: '2026-11-30',
      maxStops: 2,
    );
    final resp = await mock.createItinerary(req);
    final legacyPayload = jsonEncode({
      'itinerary': resp.toJson(),
      'request': req.toJson(),
      'user_location': req.location.toJson(),
      'starting_label': 'Meu GPS',
    });

    SharedPreferences.setMockInitialValues({
      'last_saved_itinerary_v1': legacyPayload,
    });

    final service = FeedbackService();
    final history = await service.loadItineraryHistory();

    expect(history.length, 1);
    expect(history.first.itinerary.stops.length, 2);
  });
}

