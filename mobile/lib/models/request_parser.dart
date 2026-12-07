/// Lê do texto livre o que dá para pré-preencher na tela de confirmação.
///
/// Espelha as regras do backend (`backend/app/services/itinerary.py`:
/// `text_requires_accessibility` e `text_budget_cap`) para o app mostrar, antes de gerar,
/// o mesmo que a API vai aplicar. O backend continua sendo a fonte da verdade: ele aplica as
/// restrições do texto mesmo que o usuário mude os chips (só restringe, nunca afrouxa).
library;

import 'itinerary.dart';

class ParsedRequest {
  const ParsedRequest({
    this.accessible = false,
    this.budgetCap,
    this.transport,
    this.maxStops,
    this.date,
  });

  /// O texto pede acessibilidade física ("sou cadeirante", "lugar acessível").
  final bool accessible;

  /// Teto de gasto citado ("sem gastar" = 0, "até R$ 80" = 80). Nulo se não citar.
  final double? budgetCap;
  final TransportMode? transport;
  final int? maxStops;
  final DateTime? date;
}

const _accessibilityTerms = [
  'cadeirante',
  'cadeira de rodas',
  'mobilidade reduzida',
  'acessivel',
  'acessiveis',
  'acessibilidade',
  'rampa',
  'deficiencia',
  'deficiente',
  'pcd',
  'muleta',
  'muletas',
  'andador',
];
const _accessibilityBlockers = {
  'nao',
  'dispenso',
  'preco',
  'precos',
  'valor',
  'valores',
  'custo',
};

final _freePatterns = [
  RegExp(r'\bsem gastar(?: nada| dinheiro)?\b(?! muito| tanto| demais| mais)'),
  RegExp(
    r'\bnao (?:quero|posso|vou) gastar(?: nada| dinheiro)?\b(?! muito| tanto| demais| mais)',
  ),
  RegExp(
    r'\b(?:tudo|so|somente|apenas) (?:de graca|gratis|gratuito|coisas? gratuitas?|lugares? gratuitos?)',
  ),
  RegExp(r'\bzero reais\b'),
];
const _number =
    r'(?<![\d.,])(\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?|\d+(?:[.,]\d{1,2})?)';
final _moneyPatterns = [
  RegExp(r'r\$\s*' + _number),
  RegExp(_number + r'\s*(?:reais|real|contos?|pilas?)\b'),
];

const _transportTerms = <TransportMode, List<String>>{
  TransportMode.aPe: ['a pe', 'caminhando', 'andando', 'caminhada'],
  TransportMode.bicicleta: ['bicicleta', 'bike', 'pedalando', 'de bici'],
  TransportMode.transportePublico: [
    'onibus',
    'metro',
    'trem',
    'transporte publico',
    'lotacao',
  ],
  TransportMode.carro: ['carro', 'uber', 'taxi', 'de aplicativo'],
};

const _numberWords = {
  'um': 1,
  'uma': 1,
  'dois': 2,
  'duas': 2,
  'tres': 3,
  'quatro': 4,
  'cinco': 5,
};

const _weekdays = {
  'segunda': DateTime.monday,
  'terca': DateTime.tuesday,
  'quarta': DateTime.wednesday,
  'quinta': DateTime.thursday,
  'sexta': DateTime.friday,
  'sabado': DateTime.saturday,
  'domingo': DateTime.sunday,
};

String normalizeText(String text) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  final lower = text.toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    final index = from.indexOf(char);
    buffer.write(index >= 0 ? to[index] : char);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

double _parseMoney(String raw) {
  if (RegExp(r'^\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?$').hasMatch(raw)) {
    raw = raw.replaceAll('.', '');
  }
  return double.parse(raw.replaceAll(',', '.'));
}

bool textRequiresAccessibility(String normalized) {
  final words = normalized
      .replaceAll(',', ' ')
      .replaceAll('.', ' ')
      .split(' ')
      .where((w) => w.isNotEmpty)
      .toList();
  final joined = words.join(' ');
  for (final term in _accessibilityTerms) {
    for (final match
        in RegExp('\\b${RegExp.escape(term)}\\b').allMatches(joined)) {
      final before = joined.substring(0, match.start).split(' ').where(
            (w) => w.isNotEmpty,
          );
      final window = before.skip(before.length > 3 ? before.length - 3 : 0);
      if (!window.any(_accessibilityBlockers.contains)) return true;
    }
  }
  return false;
}

double? textBudgetCap(String normalized) {
  if (_freePatterns.any((p) => p.hasMatch(normalized))) return 0;
  final values = [
    for (final pattern in _moneyPatterns)
      for (final match in pattern.allMatches(normalized))
        _parseMoney(match.group(1)!),
  ];
  if (values.isEmpty) return null;
  return values.reduce((a, b) => a > b ? a : b);
}

TransportMode? _transport(String normalized) {
  for (final entry in _transportTerms.entries) {
    for (final term in entry.value) {
      if (RegExp('\\b${RegExp.escape(term)}\\b').hasMatch(normalized)) {
        return entry.key;
      }
    }
  }
  return null;
}

int? _stops(String normalized) {
  final match = RegExp(
    r'\b(\d|um|uma|dois|duas|tres|quatro|cinco)\s+(?:paradas?|lugares|locais|pontos|lugar)\b',
  ).firstMatch(normalized);
  if (match == null) return null;
  final raw = match.group(1)!;
  final value = int.tryParse(raw) ?? _numberWords[raw];
  if (value == null) return null;
  return value.clamp(1, 5);
}

DateTime? _date(String normalized, DateTime today) {
  final day = DateTime(today.year, today.month, today.day);
  if (RegExp(r'\b(?:depois de amanha)\b').hasMatch(normalized)) {
    return day.add(const Duration(days: 2));
  }
  if (RegExp(r'\bamanha\b').hasMatch(normalized)) {
    return day.add(const Duration(days: 1));
  }
  if (RegExp(r'\bhoje\b').hasMatch(normalized)) return day;
  if (RegExp(r'\bfim de semana\b|\bfinal de semana\b').hasMatch(normalized)) {
    return _next(day, DateTime.saturday);
  }
  for (final entry in _weekdays.entries) {
    if (RegExp('\\b${entry.key}(?:-feira)?\\b').hasMatch(normalized)) {
      return _next(day, entry.value);
    }
  }
  return null;
}

DateTime _next(DateTime day, int weekday) {
  final diff = (weekday - day.weekday) % 7;
  return day.add(Duration(days: diff));
}

ParsedRequest parseRequestText(String? text, {DateTime? now}) {
  if (text == null || text.trim().isEmpty) return const ParsedRequest();
  final normalized = normalizeText(text);
  return ParsedRequest(
    accessible: textRequiresAccessibility(normalized),
    budgetCap: textBudgetCap(normalized),
    transport: _transport(normalized),
    maxStops: _stops(normalized),
    date: _date(normalized, now ?? DateTime.now()),
  );
}
