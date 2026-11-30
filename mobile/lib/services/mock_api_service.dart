import '../models/itinerary.dart';
import '../models/place.dart';
import 'api_service.dart';
import 'location_service.dart';

/// Serviço simulado local para desenvolver e testar telas sem depender do backend.
/// Respeita o mesmo contrato de `docs/contrato-api-t3.md`, incluindo acessibilidade,
/// orçamento, feedback_rejeitados e troca stateless.
class MockItineraryApiService implements ItineraryApiService {
  MockItineraryApiService({this.simulatedDelay = const Duration(milliseconds: 350)});

  final Duration simulatedDelay;

  static final List<Place> _catalog = [
    const Place(
      idOrigem: 'mc_espaco_1045',
      fonte: 'mapa_cultura',
      tipo: 'local_fixo',
      nome: 'Museu de Arte do Rio Grande do Sul (MARGS)',
      categoria: 'museu',
      endereco: 'Praça da Alfândega, s/n - Centro Histórico, Porto Alegre',
      latitude: -30.0294,
      longitude: -51.2312,
      ativo: true,
      atualizadoEm: '2026-11-20T03:00:00-03:00',
      ambiente: 'fechado',
      custoTipo: 'gratis',
      valorEstimado: 0.0,
      duracaoMediaMin: 90,
      horarioFuncionamento: ScheduleInfo(
        status: 'estruturado',
        textoOriginal: 'Terça a domingo, das 10h às 19h.',
      ),
      acessibilidade: AccessibilityInfo(
        selo: 'confirmada',
        temRampa: 'sim',
        outrosItens: ['elevador', 'banheiro_adaptado'],
      ),
      descricao:
          'Museu público de artes visuais com exposições permanentes e temporárias.',
      linkOrigem: 'https://www.margs.rs.gov.br',
      tagsExtras: ['arte', 'historico', 'centro'],
    ),
    const Place(
      idOrigem: 'mc_espaco_ex_02',
      fonte: 'mapa_cultura',
      tipo: 'local_fixo',
      nome: 'Casa de Cultura Mario Quintana',
      categoria: 'centro_cultural',
      endereco: 'Rua dos Andradas, 736 - Centro Histórico, Porto Alegre',
      latitude: -30.0310,
      longitude: -51.2340,
      ativo: true,
      atualizadoEm: '2026-11-20T03:00:00-03:00',
      ambiente: 'fechado',
      custoTipo: 'gratis',
      valorEstimado: 0.0,
      duracaoMediaMin: 75,
      horarioFuncionamento: ScheduleInfo(
        status: 'estruturado',
        textoOriginal: 'Terça a domingo, das 10h às 19h.',
      ),
      acessibilidade: AccessibilityInfo(
        selo: 'confirmada',
        temRampa: 'sim',
        outrosItens: ['elevador'],
      ),
      descricao:
          'Centro cultural com salas de cinema, exposições, jardins e livraria.',
      tagsExtras: ['literatura', 'cinema', 'centro'],
    ),
    const Place(
      idOrigem: 'osm_node_ex_13',
      fonte: 'openstreetmap',
      tipo: 'local_fixo',
      nome: 'Café do Cofre (Farol Santander)',
      categoria: 'cafeteria',
      endereco: 'Rua Sete de Setembro, 1028 - Centro Histórico, Porto Alegre',
      latitude: -30.0289,
      longitude: -51.2305,
      ativo: true,
      atualizadoEm: '2026-11-20T03:00:00-03:00',
      ambiente: 'fechado',
      custoTipo: 'pago',
      valorEstimado: 35.0,
      duracaoMediaMin: 45,
      horarioFuncionamento: ScheduleInfo(
        status: 'estruturado',
        textoOriginal: 'Terça a domingo, das 10h às 19h.',
      ),
      acessibilidade: AccessibilityInfo(
        selo: 'confirmada',
        temRampa: 'sim',
        outrosItens: ['elevador', 'banheiro_adaptado'],
      ),
      descricao: 'Cafeteria histórica dentro do antigo cofre bancário.',
      tagsExtras: ['cafe', 'historico', 'centro'],
    ),
    const Place(
      idOrigem: 'osm_node_ex_14',
      fonte: 'openstreetmap',
      tipo: 'local_fixo',
      nome: 'Parque Farroupilha (Redenção)',
      categoria: 'parque',
      endereco: 'Av. João Pessoa, s/n - Farroupilha, Porto Alegre',
      latitude: -30.0369,
      longitude: -51.2155,
      ativo: true,
      atualizadoEm: '2026-11-20T03:00:00-03:00',
      ambiente: 'aberto',
      custoTipo: 'gratis',
      valorEstimado: 0.0,
      duracaoMediaMin: 60,
      horarioFuncionamento: ScheduleInfo(
        status: 'texto_livre',
        textoOriginal: 'Aberto 24 horas.',
      ),
      acessibilidade: AccessibilityInfo(
        selo: 'parcial',
        temRampa: 'sim',
        outrosItens: ['piso_nivelado'],
      ),
      descricao: 'Parque urbano arborizado com lago, recantos e feiras.',
      tagsExtras: ['natureza', 'ar_livre', 'caminhada'],
    ),
    const Place(
      idOrigem: 'mc_espaco_ex_03',
      fonte: 'mapa_cultura',
      tipo: 'local_fixo',
      nome: 'Usina do Gasômetro',
      categoria: 'centro_cultural',
      endereco: 'Av. Pres. João Goulart, 551 - Centro Histórico, Porto Alegre',
      latitude: -30.0345,
      longitude: -51.2420,
      ativo: true,
      atualizadoEm: '2026-11-20T03:00:00-03:00',
      ambiente: 'misto',
      custoTipo: 'gratis',
      valorEstimado: 0.0,
      duracaoMediaMin: 60,
      horarioFuncionamento: ScheduleInfo(
        status: 'estruturado',
        textoOriginal: 'Terça a domingo, das 10h às 19h.',
      ),
      acessibilidade: AccessibilityInfo(
        selo: 'parcial',
        temRampa: 'sim',
        outrosItens: [],
      ),
      descricao: 'Cartão-postal na Orla do Guaíba para cultura e pôr do sol.',
      tagsExtras: ['orla', 'por_do_sol', 'cultura'],
    ),
    const Place(
      idOrigem: 'osm_node_ex_15',
      fonte: 'openstreetmap',
      tipo: 'local_fixo',
      nome: 'Mercado Público de Porto Alegre',
      categoria: 'restaurante',
      endereco: 'Largo Glênio Peres, s/n - Centro Histórico, Porto Alegre',
      latitude: -30.0277,
      longitude: -51.2279,
      ativo: true,
      atualizadoEm: '2026-11-20T03:00:00-03:00',
      ambiente: 'fechado',
      custoTipo: 'nao_informado',
      valorEstimado: null,
      duracaoMediaMin: 60,
      horarioFuncionamento: ScheduleInfo(
        status: 'estruturado',
        textoOriginal: 'Segunda a sábado, das 7h30 às 19h.',
      ),
      acessibilidade: AccessibilityInfo(
        selo: 'confirmada',
        temRampa: 'sim',
        outrosItens: ['banheiro_adaptado'],
      ),
      descricao: 'Gastronomia típica gaúcha, cafés e bancas tradicionais.',
      tagsExtras: ['gastronomia', 'historico', 'centro'],
    ),
    const Place(
      idOrigem: 'mc_espaco_ex_04',
      fonte: 'mapa_cultura',
      tipo: 'local_fixo',
      nome: 'Fundação Iberê Camargo',
      categoria: 'museu',
      endereco: 'Av. Padre Cacique, 2000 - Cristal, Porto Alegre',
      latitude: -30.0777,
      longitude: -51.2458,
      ativo: true,
      atualizadoEm: '2026-11-20T03:00:00-03:00',
      ambiente: 'fechado',
      custoTipo: 'gratis',
      valorEstimado: 0.0,
      duracaoMediaMin: 90,
      horarioFuncionamento: ScheduleInfo(
        status: 'estruturado',
        textoOriginal: 'Quinta a domingo, das 14h às 18h.',
      ),
      acessibilidade: AccessibilityInfo(
        selo: 'confirmada',
        temRampa: 'sim',
        outrosItens: ['elevador', 'banheiro_adaptado'],
      ),
      descricao: 'Museu de arte moderna à beira do Guaíba com projeto de Álvaro Siza.',
      tagsExtras: ['arte', 'arquitetura', 'orla'],
    ),
  ];

  @override
  Future<bool> checkHealth() async => true;

  @override
  Future<ItineraryResponse> createItinerary(ItineraryRequest request) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    final eligible = _filterCatalog(request, excludedIds: const {});
    if (eligible.isEmpty) {
      throw const ApiException(
        'Nenhum local elegível encontrado no modo simulado para esses filtros.',
        statusCode: 404,
      );
    }

    final selected = <Place>[];
    var remaining = request.budget;
    for (final place in eligible) {
      if (selected.length >= request.maxStops) break;
      final cost = place.valorEstimado ?? 0.0;
      if (cost <= remaining) {
        selected.add(place);
        remaining -= cost;
      }
    }

    if (selected.isEmpty) {
      throw const ApiException(
        'Nenhum local coube no orçamento informado.',
        statusCode: 404,
      );
    }

    final stops = _buildStops(
      selected,
      request.location,
      request.transport,
    );
    final summary = _summarize(stops, request.transport);

    return ItineraryResponse(
      itineraryId: 'mock-${DateTime.now().millisecondsSinceEpoch}',
      selectionMethod: 'regras',
      weather: WeatherInfo(
        available: true,
        date: request.date,
        weatherCode: 2,
        temperatureMax: 26.0,
        temperatureMin: 18.0,
        precipitationProbabilityMax: 15,
      ),
      stops: stops,
      estimatedCost: summary.estimatedCost,
      costUnknownStops: summary.costUnknownStops,
      visitMinutes: summary.visitMinutes,
      travelMinutes: summary.travelMinutes,
      estimatedMinutes: summary.estimatedMinutes,
      totalDistanceKm: summary.totalDistanceKm,
      transport: request.transport,
      notes: [
        ...summary.notes,
        'Modo simulado ativo: exibindo dados locais de Porto Alegre.',
      ],
    );
  }

  @override
  Future<ReplaceStopResponse> replaceStop(ReplaceStopRequest request) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    final excludedIds = <String>{
      for (final stop in request.currentStops) stop.place.idOrigem,
      for (final stop in request.currentStops)
        for (final extra in stop.sameVenue) extra.idOrigem,
    };

    final eligible = _filterCatalog(
      request.originalRequest,
      excludedIds: excludedIds,
    );

    if (eligible.isEmpty) {
      throw const ApiException(
        'Não há outra parada disponível no modo simulado para substituição.',
        statusCode: 404,
      );
    }

    final updatedPlaces =
        request.currentStops.map((s) => s.place).toList(growable: true);
    updatedPlaces[request.stopIndex] = eligible.first;

    final stops = _buildStops(
      updatedPlaces,
      request.originalRequest.location,
      request.originalRequest.transport,
    );
    final summary = _summarize(stops, request.originalRequest.transport);

    return ReplaceStopResponse(
      itineraryId: 'mock-replaced-${DateTime.now().millisecondsSinceEpoch}',
      stops: stops,
      replacedIndex: request.stopIndex,
      estimatedCost: summary.estimatedCost,
      costUnknownStops: summary.costUnknownStops,
      visitMinutes: summary.visitMinutes,
      travelMinutes: summary.travelMinutes,
      estimatedMinutes: summary.estimatedMinutes,
      totalDistanceKm: summary.totalDistanceKm,
      transport: request.originalRequest.transport,
      notes: summary.notes,
    );
  }

  List<Place> _filterCatalog(
    ItineraryRequest request, {
    required Set<String> excludedIds,
  }) {
    final rejected = request.feedbackRejeitados.toSet();
    final prefs = request.preferences.map((p) => p.toLowerCase()).toSet();

    final filtered = _catalog.where((place) {
      if (!place.ativo) return false;
      if (excludedIds.contains(place.idOrigem)) return false;
      if (rejected.contains(place.idOrigem)) return false;
      if (request.accessible) {
        if (place.acessibilidade.temRampa == 'nao') return false;
        if (place.acessibilidade.selo == 'nao_informada') return false;
      }
      if (place.valorEstimado != null && place.valorEstimado! > request.budget) {
        return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      final aMatch = prefs.isNotEmpty &&
          (prefs.contains(a.categoria.toLowerCase()) ||
              a.tagsExtras.any((t) => prefs.contains(t.toLowerCase())));
      final bMatch = prefs.isNotEmpty &&
          (prefs.contains(b.categoria.toLowerCase()) ||
              b.tagsExtras.any((t) => prefs.contains(t.toLowerCase())));
      if (aMatch != bMatch) return aMatch ? -1 : 1;
      final distA = LocationService.distanceKm(
        request.location.latitude,
        request.location.longitude,
        a.latitude,
        a.longitude,
      );
      final distB = LocationService.distanceKm(
        request.location.latitude,
        request.location.longitude,
        b.latitude,
        b.longitude,
      );
      return distA.compareTo(distB);
    });

    return filtered;
  }

  List<ItineraryStop> _buildStops(
    List<Place> places,
    LocationPoint origin,
    TransportMode? transport,
  ) {
    final stops = <ItineraryStop>[];
    var prevLat = origin.latitude;
    var prevLon = origin.longitude;

    for (final place in places) {
      final dist = LocationService.distanceKm(
        prevLat,
        prevLon,
        place.latitude,
        place.longitude,
      );
      final cost = place.valorEstimado ??
          (place.custoTipo == 'gratis' ? 0.0 : null);
      stops.add(
        ItineraryStop(
          place: place,
          justification: _buildJustification(place),
          estimatedCost: cost,
          visitMinutes: place.duracaoMediaMin,
          travelMinutes: _estimateTravelMinutes(dist, transport),
          distanceFromPreviousKm: double.parse(dist.toStringAsFixed(2)),
        ),
      );
      prevLat = place.latitude;
      prevLon = place.longitude;
    }
    return stops;
  }

  String _buildJustification(Place place) {
    final parts = <String>[
      'Ótima opção de ${place.categoriaLabel} em Porto Alegre.',
    ];
    if (place.custoTipo == 'gratis') {
      parts.add('Entrada gratuita.');
    } else if (place.valorEstimado == null) {
      parts.add('Preço não informado.');
    }
    return parts.join(' ');
  }

  int? _estimateTravelMinutes(double distanceKm, TransportMode? transport) {
    if (transport == null) return null;
    final speedKmh = switch (transport) {
      TransportMode.aPe => 4.5,
      TransportMode.bicicleta => 12.0,
      TransportMode.transportePublico => 15.0,
      TransportMode.carro => 22.0,
    };
    return ((distanceKm * 1.3 / speedKmh) * 60).round();
  }

  _Summary _summarize(List<ItineraryStop> stops, TransportMode? transport) {
    var knownCost = 0.0;
    var unknownCount = 0;
    var visit = 0;
    var travel = 0;
    var totalDistance = 0.0;

    for (final stop in stops) {
      if (stop.estimatedCost == null) {
        unknownCount++;
      } else {
        knownCost += stop.estimatedCost!;
      }
      visit += stop.visitMinutes;
      travel += stop.travelMinutes ?? 0;
      totalDistance += stop.distanceFromPreviousKm;
    }

    final notes = <String>[];
    if (unknownCount > 0) {
      notes.add(
        '$unknownCount parada(s) sem preço informado; o total soma apenas os custos conhecidos.',
      );
    }
    if (transport == null) {
      notes.add(
        'Tempo de deslocamento não calculado (selecione um meio de transporte).',
      );
    }

    final travelResult = transport == null ? null : travel;
    return _Summary(
      estimatedCost: double.parse(knownCost.toStringAsFixed(2)),
      costUnknownStops: unknownCount,
      visitMinutes: visit,
      travelMinutes: travelResult,
      estimatedMinutes: visit + (travelResult ?? 0),
      totalDistanceKm: double.parse(totalDistance.toStringAsFixed(2)),
      notes: notes,
    );
  }
}

class _Summary {
  const _Summary({
    required this.estimatedCost,
    required this.costUnknownStops,
    required this.visitMinutes,
    required this.travelMinutes,
    required this.estimatedMinutes,
    required this.totalDistanceKm,
    required this.notes,
  });

  final double estimatedCost;
  final int costUnknownStops;
  final int visitMinutes;
  final int? travelMinutes;
  final int estimatedMinutes;
  final double totalDistanceKm;
  final List<String> notes;
}

