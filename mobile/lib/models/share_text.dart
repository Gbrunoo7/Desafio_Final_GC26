/// Texto do roteiro para compartilhar (WhatsApp ou área de transferência).
library;

import '../widgets/summary_banner.dart';
import 'itinerary.dart';

const appLink = 'https://gbrunoo7.github.io/Desafio_Final_GC26/';

const _weekdays = [
  'Segunda',
  'Terça',
  'Quarta',
  'Quinta',
  'Sexta',
  'Sábado',
  'Domingo',
];

String _dayLabel(String isoDate) {
  final day = DateTime.tryParse(isoDate);
  if (day == null) return '';
  final dd = day.day.toString().padLeft(2, '0');
  final mm = day.month.toString().padLeft(2, '0');
  return '${_weekdays[day.weekday - 1]}, $dd/$mm';
}

String _capitalize(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

String mapsLink(double latitude, double longitude) =>
    Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '$latitude,$longitude',
    }).toString();

String buildShareText(ItineraryResponse itinerary, {required String date}) {
  final header = [
    _dayLabel(date),
    SummaryBanner.durationLabel(itinerary.estimatedMinutes),
    SummaryBanner.costLabel(itinerary),
  ].where((part) => part.isNotEmpty).join(' · ');

  final lines = <String>['*Meu roteiro no PorAI*', header, ''];
  for (var i = 0; i < itinerary.stops.length; i++) {
    final place = itinerary.stops[i].place;
    lines.add(
        '${i + 1}. *${place.nome}* (${_capitalize(place.categoriaLabel)})');
    if (place.endereco.trim().isNotEmpty) {
      lines.add('   ${place.endereco.trim()}');
    }
    lines.add('   ${mapsLink(place.latitude, place.longitude)}');
  }
  lines
    ..add('')
    ..add('Monte o seu: $appLink');
  return lines.join('\n');
}
