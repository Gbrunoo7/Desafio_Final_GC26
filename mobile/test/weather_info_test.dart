import 'package:flutter_test/flutter_test.dart';
import 'package:itinerarios_personalizados/models/itinerary.dart';

void main() {
  test('tempestade abaixo de 50% mostra o aviso quando o backend filtrou', () {
    final weather = WeatherInfo.fromJson({
      'available': true,
      'weather_code': 95,
      'precipitation_probability_max': 49,
      'outdoor_filtered': true,
    });
    expect(weather.isRainy, isTrue);
    expect(weather.isStorm, isTrue);
  });

  test('backend sem filtro não mostra aviso, mesmo com 60%', () {
    final weather = WeatherInfo.fromJson({
      'available': true,
      'weather_code': 61,
      'precipitation_probability_max': 60,
      'outdoor_filtered': false,
    });
    expect(weather.isRainy, isFalse);
  });

  test('resposta antiga sem o campo usa a regra dos 50%', () {
    expect(
      WeatherInfo.fromJson(
          {'available': true, 'precipitation_probability_max': 70}).isRainy,
      isTrue,
    );
    expect(
      WeatherInfo.fromJson(
          {'available': true, 'precipitation_probability_max': 20}).isRainy,
      isFalse,
    );
  });
}
