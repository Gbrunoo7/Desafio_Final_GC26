import 'package:flutter_test/flutter_test.dart';
import 'package:itinerarios_personalizados/models/itinerary.dart';
import 'package:itinerarios_personalizados/models/request_parser.dart';

void main() {
  // Quinta-feira.
  final now = DateTime(2026, 12, 10, 15);

  test('pedido sem restrições não preenche nada', () {
    final parsed = parseRequestText('Quero um museu e um café', now: now);
    expect(parsed.accessible, isFalse);
    expect(parsed.budgetCap, isNull);
    expect(parsed.transport, isNull);
    expect(parsed.maxStops, isNull);
    expect(parsed.date, isNull);
  });

  test('acessibilidade igual ao backend, inclusive as negações', () {
    expect(
        parseRequestText('Sou cadeirante, quero cultura').accessible, isTrue);
    expect(parseRequestText('lugar acessível').accessible, isTrue);
    expect(
      parseRequestText('não precisa ser acessível').accessible,
      isFalse,
    );
    expect(parseRequestText('preço acessível').accessible, isFalse);
  });

  test('orçamento: gratuito, valor em reais e o maior valor citado', () {
    expect(parseRequestText('passear sem gastar nada').budgetCap, 0);
    expect(parseRequestText('sem gastar muito').budgetCap, isNull);
    expect(parseRequestText('até R\$ 80').budgetCap, 80);
    expect(parseRequestText('entre 30 e 50 reais').budgetCap, 50);
  });

  test('transporte, paradas e data', () {
    final parsed = parseRequestText(
      'Amanhã, três lugares de bike',
      now: now,
    );
    expect(parsed.transport, TransportMode.bicicleta);
    expect(parsed.maxStops, 3);
    expect(parsed.date, DateTime(2026, 12, 11));

    expect(parseRequestText('2 paradas a pé').transport, TransportMode.aPe);
    expect(parseRequestText('2 paradas a pé').maxStops, 2);
    expect(parseRequestText('vou de ônibus').transport,
        TransportMode.transportePublico);
    expect(parseRequestText('sábado', now: now).date, DateTime(2026, 12, 12));
    expect(parseRequestText('quinta', now: now).date, DateTime(2026, 12, 10));
    expect(parseRequestText('no fim de semana', now: now).date,
        DateTime(2026, 12, 12));
  });

  test('"a pessoa" não é "a pé"', () {
    expect(parseRequestText('levar a pessoa amada').transport, isNull);
  });
}
