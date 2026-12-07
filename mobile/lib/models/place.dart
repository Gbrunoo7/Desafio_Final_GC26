import 'place_tags.dart';

class LocationPoint {
  const LocationPoint({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;

  factory LocationPoint.fromJson(Map<String, dynamic> json) {
    return LocationPoint(
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
      };
}

class ScheduleInfo {
  const ScheduleInfo({
    required this.status,
    this.dias,
    this.textoOriginal,
  });

  final String status; // estruturado | texto_livre | nao_informado
  final Map<String, String?>? dias;
  final String? textoOriginal;

  factory ScheduleInfo.fromJson(Map<String, dynamic> json) {
    Map<String, String?>? parsedDias;
    final rawDias = json['dias'];
    if (rawDias is Map) {
      parsedDias = rawDias.map(
        (key, value) => MapEntry(key.toString(), value?.toString()),
      );
    }
    return ScheduleInfo(
      status: json['status']?.toString() ?? 'nao_informado',
      dias: parsedDias,
      textoOriginal: json['texto_original']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'status': status,
        'dias': dias,
        'texto_original': textoOriginal,
      };
}

class AccessibilityInfo {
  const AccessibilityInfo({
    required this.selo,
    required this.temRampa,
    this.outrosItens = const [],
  });

  final String selo; // confirmada | parcial | nao_informada
  final String temRampa; // sim | nao | nao_informado
  final List<String> outrosItens;

  factory AccessibilityInfo.fromJson(Map<String, dynamic> json) {
    final rawItems = json['outros_itens'];
    return AccessibilityInfo(
      selo: json['selo']?.toString() ?? 'nao_informada',
      temRampa: json['tem_rampa']?.toString() ?? 'nao_informado',
      outrosItens: rawItems is List
          ? rawItems.map((e) => e.toString()).toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
        'selo': selo,
        'tem_rampa': temRampa,
        'outros_itens': outrosItens,
      };
}

class Place {
  const Place({
    required this.idOrigem,
    required this.fonte,
    required this.tipo,
    required this.nome,
    required this.categoria,
    required this.endereco,
    required this.latitude,
    required this.longitude,
    required this.ativo,
    required this.atualizadoEm,
    required this.ambiente,
    required this.custoTipo,
    required this.duracaoMediaMin,
    required this.horarioFuncionamento,
    required this.acessibilidade,
    this.agendaEvento,
    this.valorEstimado,
    this.descricao,
    this.linkOrigem,
    this.tagsExtras = const [],
  });

  final String idOrigem;
  final String fonte;
  final String tipo; // local_fixo | evento
  final String nome;
  final String categoria;
  final String endereco;
  final double latitude;
  final double longitude;
  final bool ativo;
  final String atualizadoEm;
  final String ambiente; // aberto | fechado | misto
  final String custoTipo; // gratis | pago | nao_informado
  final int duracaoMediaMin;
  final Map<String, dynamic>? agendaEvento;
  final ScheduleInfo horarioFuncionamento;
  final AccessibilityInfo acessibilidade;
  final double? valorEstimado;
  final String? descricao;
  final String? linkOrigem;
  final List<String> tagsExtras;

  /// Tags para exibir: só as úteis ao passeio, em português (ver place_tags.dart).
  List<String> get tagsVisiveis =>
      displayTags(tagsExtras, exclude: acessibilidade.outrosItens);

  bool get isEvent => tipo == 'evento';

  String get categoriaLabel =>
      categoria.replaceAll('_', ' ').trim();

  String get ambienteLabel {
    switch (ambiente) {
      case 'aberto':
        return 'Ao ar livre';
      case 'fechado':
        return 'Ambiente fechado';
      case 'misto':
        return 'Ambiente misto';
      default:
        return ambiente;
    }
  }

  factory Place.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags_extras'];
    final rawAgenda = json['agenda_evento'];
    return Place(
      idOrigem: json['id_origem'].toString(),
      fonte: json['fonte'].toString(),
      tipo: json['tipo'].toString(),
      nome: json['nome'].toString(),
      categoria: json['categoria'].toString(),
      endereco: json['endereco'].toString(),
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      ativo: json['ativo'] as bool? ?? true,
      atualizadoEm: json['atualizado_em'].toString(),
      ambiente: json['ambiente'].toString(),
      custoTipo: json['custo_tipo'].toString(),
      duracaoMediaMin: (json['duracao_media_min'] as num).toInt(),
      agendaEvento:
          rawAgenda is Map ? Map<String, dynamic>.from(rawAgenda) : null,
      horarioFuncionamento: ScheduleInfo.fromJson(
        Map<String, dynamic>.from(json['horario_funcionamento'] as Map),
      ),
      acessibilidade: AccessibilityInfo.fromJson(
        Map<String, dynamic>.from(json['acessibilidade'] as Map),
      ),
      valorEstimado: (json['valor_estimado'] as num?)?.toDouble(),
      descricao: json['descricao']?.toString(),
      linkOrigem: json['link_origem']?.toString(),
      tagsExtras: rawTags is List
          ? rawTags.map((e) => e.toString()).toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
        'id_origem': idOrigem,
        'fonte': fonte,
        'tipo': tipo,
        'nome': nome,
        'categoria': categoria,
        'endereco': endereco,
        'latitude': latitude,
        'longitude': longitude,
        'ativo': ativo,
        'atualizado_em': atualizadoEm,
        'ambiente': ambiente,
        'custo_tipo': custoTipo,
        'duracao_media_min': duracaoMediaMin,
        'agenda_evento': agendaEvento,
        'horario_funcionamento': horarioFuncionamento.toJson(),
        'acessibilidade': acessibilidade.toJson(),
        'valor_estimado': valorEstimado,
        'descricao': descricao,
        'link_origem': linkOrigem,
        'tags_extras': tagsExtras,
      };
}

