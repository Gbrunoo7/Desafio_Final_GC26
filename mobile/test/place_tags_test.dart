import 'package:flutter_test/flutter_test.dart';
import 'package:itinerarios_personalizados/models/place_tags.dart';

void main() {
  test('esconde metadados técnicos da limpeza e do OpenStreetMap', () {
    final tags = displayTags([
      'en_bairro=Cidade Baixa',
      'en_municipio=Porto Alegre',
      'en_estado=RS',
      'en_cep=90050-150',
      'ambiente_inferido=categoria',
      'custo_inferido=espaco_publico',
      'endereco=nao_informado_na_fonte',
      'duracao_media_referencia=espaco cultural',
      'phone=+55 51 0000-0000',
      'payment:visa=yes',
      'wheelchair=no',
      'source=survey',
      'tag=MOVIMENTO SOCIAL',
    ]);
    expect(tags, isEmpty);
  });

  test('mostra áreas culturais do Mapa da Cultura sem a chave', () {
    expect(
      displayTags([
        'area=Cultura dos Povos Originários',
        'area=Artesanato',
        'en_cep=90050-150',
      ]),
      ['Cultura dos Povos Originários', 'Artesanato'],
    );
  });

  test('traduz características úteis do OpenStreetMap', () {
    expect(
      displayTags([
        'cuisine=sausage;burger',
        'outdoor_seating=yes',
        'outdoor_seating=no',
        'internet_access=wlan',
        'diet:vegan=yes',
        'takeaway=yes',
        'cuisine=desconhecida',
      ]),
      ['Hambúrguer', 'Mesas ao ar livre', 'Wi-Fi', 'Opções veganas', 'Para viagem'],
    );
  });

  test('mantém tags simples e remove repetições', () {
    expect(
      displayTags(['arte', 'por_do_sol', 'arte', 'internet_access=yes', 'internet_access=wlan']),
      ['arte', 'por do sol', 'Wi-Fi'],
    );
  });

  test('não repete o que já aparece na seção de acessibilidade', () {
    expect(
      displayTags(
        ['Elevador', 'banheiro_adaptado', 'area=Teatro'],
        exclude: ['elevador', 'Banheiro adaptado'],
      ),
      ['Teatro'],
    );
  });
}
