/// Tags que fazem sentido para quem usa o app.
///
/// `tags_extras` (docs/contrato-dados.md) guarda tudo o que a limpeza achou útil, inclusive
/// metadados técnicos (CEP, município, "ambiente_inferido=categoria", telefone, formas de
/// pagamento, tags cruas do OpenStreetMap). Aqui só passa o que interessa ao passeio, em
/// português: tags simples (ex.: "arte"), áreas culturais do Mapa da Cultura e algumas
/// características do OpenStreetMap. O resto fica nos dados, mas não aparece na tela.
library;

const Map<String, String> _cuisineLabels = {
  'arab': 'Comida árabe',
  'barbecue': 'Churrasco',
  'brazilian': 'Comida brasileira',
  'buffet': 'Bufê',
  'burger': 'Hambúrguer',
  'chicken': 'Frango',
  'chinese': 'Comida chinesa',
  'coffee_shop': 'Café',
  'german': 'Comida alemã',
  'hot_dog': 'Cachorro-quente',
  'ice_cream': 'Sorvete',
  'indian': 'Comida indiana',
  'international': 'Comida internacional',
  'italian': 'Comida italiana',
  'japanese': 'Comida japonesa',
  'local': 'Comida local',
  'mexican': 'Comida mexicana',
  'middle_eastern': 'Comida do Oriente Médio',
  'pizza': 'Pizza',
  'regional': 'Comida regional',
  'sandwich': 'Sanduíches',
  'steak_house': 'Churrascaria',
  'sushi': 'Sushi',
  'uruguayan': 'Comida uruguaia',
  'vegetarian': 'Vegetariano',
  'vegan': 'Vegano',
};

/// Chave=valor do OpenStreetMap que vira um rótulo fixo.
const Map<String, String> _featureLabels = {
  'outdoor_seating=yes': 'Mesas ao ar livre',
  'internet_access=wlan': 'Wi-Fi',
  'internet_access=yes': 'Wi-Fi',
  'internet_access=wifi': 'Wi-Fi',
  'diet:vegan=yes': 'Opções veganas',
  'diet:vegan=only': 'Vegano',
  'diet:vegetarian=yes': 'Opções vegetarianas',
  'diet:vegetarian=only': 'Vegetariano',
  'takeaway=yes': 'Para viagem',
  'takeaway=only': 'Para viagem',
  'delivery=yes': 'Entrega',
  'air_conditioning=yes': 'Ar-condicionado',
  'payment:pix=yes': 'Aceita Pix',
};

/// Converte `tags_extras` em rótulos legíveis, sem repetição, na ordem original.
///
/// [exclude] tira o que a tela já mostra em outro lugar: a limpeza copia os itens de
/// acessibilidade para `tags_extras`, e eles já aparecem na seção de acessibilidade.
List<String> displayTags(
  Iterable<String> rawTags, {
  Iterable<String> exclude = const [],
}) {
  String normalize(String text) => text.replaceAll('_', ' ').trim().toLowerCase();
  final hidden = exclude.map(normalize).toSet();
  final labels = <String>[];
  void add(String label) {
    final clean = label.replaceAll('_', ' ').trim();
    if (clean.isEmpty || hidden.contains(normalize(clean))) return;
    if (!labels.contains(clean)) labels.add(clean);
  }

  for (final raw in rawTags) {
    final tag = raw.trim();
    final separator = tag.indexOf('=');
    if (separator < 0) {
      add(tag); // tag simples, já pensada para exibição (ex.: "arte", "por_do_sol")
      continue;
    }
    final key = tag.substring(0, separator).trim();
    final value = tag.substring(separator + 1).trim();
    if (key == 'area') {
      add(value); // área cultural do Mapa da Cultura, já em português
    } else if (key == 'cuisine') {
      for (final item in value.split(';')) {
        final label = _cuisineLabels[item.trim()];
        if (label != null) add(label);
      }
    } else {
      final label = _featureLabels['$key=$value'];
      if (label != null) add(label);
    }
  }
  return labels;
}
