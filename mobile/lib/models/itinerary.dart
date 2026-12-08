import 'place.dart';

enum TransportMode {
  aPe('a_pe', 'A pé'),
  bicicleta('bicicleta', 'Bicicleta'),
  transportePublico('transporte_publico', 'Ônibus / Metrô'),
  carro('carro', 'Carro');

  const TransportMode(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static TransportMode? fromApiValue(String? value) {
    if (value == null) return null;
    for (final mode in TransportMode.values) {
      if (mode.apiValue == value) return mode;
    }
    return null;
  }
}

class ItineraryRequest {
  const ItineraryRequest({
    required this.location,
    required this.date,
    this.preferences = const [],
    this.budget = 100.0,
    this.accessible = false,
    this.maxStops = 5,
    this.text,
    this.feedbackRejeitados = const [],
    this.feedbackAprovados = const [],
    this.transport,
  });

  final LocationPoint location;
  final String date; // YYYY-MM-DD
  final List<String> preferences;
  final double budget;
  final bool accessible;
  final int maxStops;
  final String? text;
  final List<String> feedbackRejeitados;
  final List<String> feedbackAprovados;
  final TransportMode? transport;

  /// Cópia que também evita [ids] (ex.: paradas já trocadas na sessão), sem duplicar.
  ItineraryRequest excluding(Iterable<String> ids) => copyWith(
        feedbackRejeitados: {...feedbackRejeitados, ...ids}.toList(),
      );

  ItineraryRequest copyWith({
    LocationPoint? location,
    String? date,
    List<String>? preferences,
    double? budget,
    bool? accessible,
    int? maxStops,
    String? text,
    List<String>? feedbackRejeitados,
    List<String>? feedbackAprovados,
    TransportMode? transport,
  }) {
    return ItineraryRequest(
      location: location ?? this.location,
      date: date ?? this.date,
      preferences: preferences ?? this.preferences,
      budget: budget ?? this.budget,
      accessible: accessible ?? this.accessible,
      maxStops: maxStops ?? this.maxStops,
      text: text ?? this.text,
      feedbackRejeitados: feedbackRejeitados ?? this.feedbackRejeitados,
      feedbackAprovados: feedbackAprovados ?? this.feedbackAprovados,
      transport: transport ?? this.transport,
    );
  }

  Map<String, dynamic> toJson() => {
        'location': location.toJson(),
        'date': date,
        'preferences': preferences,
        'budget': budget,
        'accessible': accessible,
        'max_stops': maxStops,
        'text': (text != null && text!.trim().isNotEmpty) ? text!.trim() : null,
        'feedback_rejeitados': feedbackRejeitados,
        'feedback_aprovados': feedbackAprovados,
        'transport': transport?.apiValue,
      };

  factory ItineraryRequest.fromJson(Map<String, dynamic> json) {
    final rawPrefs = json['preferences'];
    final rawRej = json['feedback_rejeitados'];
    final rawApr = json['feedback_aprovados'];
    return ItineraryRequest(
      location: LocationPoint.fromJson(
        Map<String, dynamic>.from(json['location'] as Map),
      ),
      date: json['date'].toString(),
      preferences: rawPrefs is List
          ? rawPrefs.map((e) => e.toString()).toList()
          : const [],
      budget: (json['budget'] as num?)?.toDouble() ?? 100.0,
      accessible: json['accessible'] as bool? ?? false,
      maxStops: (json['max_stops'] as num?)?.toInt() ?? 5,
      text: json['text']?.toString(),
      feedbackRejeitados:
          rawRej is List ? rawRej.map((e) => e.toString()).toList() : const [],
      feedbackAprovados:
          rawApr is List ? rawApr.map((e) => e.toString()).toList() : const [],
      transport: TransportMode.fromApiValue(json['transport']?.toString()),
    );
  }
}

class WeatherInfo {
  const WeatherInfo({
    required this.available,
    this.date,
    this.weatherCode,
    this.temperatureMax,
    this.temperatureMin,
    this.precipitationProbabilityMax,
    this.outdoorFiltered,
  });

  final bool available;
  final String? date;
  final int? weatherCode;
  final double? temperatureMax;
  final double? temperatureMin;
  final int? precipitationProbabilityMax;

  /// O backend tirou os lugares ao ar livre por chuva ou tempestade. Nulo em respostas antigas.
  final bool? outdoorFiltered;

  bool get isStorm =>
      weatherCode != null && weatherCode! >= 95 && weatherCode! <= 99;

  String get summaryLabel {
    if (!available) return 'Previsão indisponível';
    final parts = <String>[];
    if (temperatureMin != null && temperatureMax != null) {
      parts.add(
        '${temperatureMin!.round()}°–${temperatureMax!.round()}°C',
      );
    }
    if (precipitationProbabilityMax != null) {
      parts.add('Chuva $precipitationProbabilityMax%');
    }
    return parts.isEmpty ? 'Clima disponível' : parts.join(' • ');
  }

  /// Segue o backend quando ele informa; senão, a regra antiga (chuva a partir de 50%).
  bool get isRainy =>
      outdoorFiltered ?? (precipitationProbabilityMax ?? 0) >= 50;

  factory WeatherInfo.fromJson(Map<String, dynamic> json) {
    return WeatherInfo(
      available: json['available'] as bool? ?? false,
      date: json['date']?.toString(),
      weatherCode: (json['weather_code'] as num?)?.toInt(),
      temperatureMax: (json['temperature_max'] as num?)?.toDouble(),
      temperatureMin: (json['temperature_min'] as num?)?.toDouble(),
      precipitationProbabilityMax:
          (json['precipitation_probability_max'] as num?)?.toInt(),
      outdoorFiltered: json['outdoor_filtered'] as bool?,
    );
  }

  Map<String, dynamic> toJson() => {
        'available': available,
        'date': date,
        'weather_code': weatherCode,
        'temperature_max': temperatureMax,
        'temperature_min': temperatureMin,
        'precipitation_probability_max': precipitationProbabilityMax,
        if (outdoorFiltered != null) 'outdoor_filtered': outdoorFiltered,
      };
}

class ItineraryStop {
  const ItineraryStop({
    required this.place,
    this.sameVenue = const [],
    this.justification,
    this.estimatedCost,
    required this.visitMinutes,
    this.travelMinutes,
    required this.distanceFromPreviousKm,
  });

  final Place place;
  final List<Place> sameVenue;
  final String? justification;
  final double? estimatedCost;
  final int visitMinutes;
  final int? travelMinutes;
  final double distanceFromPreviousKm;

  factory ItineraryStop.fromJson(Map<String, dynamic> json) {
    final rawSameVenue = json['same_venue'];
    return ItineraryStop(
      place: Place.fromJson(Map<String, dynamic>.from(json['place'] as Map)),
      sameVenue: rawSameVenue is List
          ? rawSameVenue
              .map((e) => Place.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList()
          : const [],
      justification: json['justification']?.toString(),
      estimatedCost: (json['estimated_cost'] as num?)?.toDouble(),
      visitMinutes: (json['visit_minutes'] as num?)?.toInt() ?? 0,
      travelMinutes: (json['travel_minutes'] as num?)?.toInt(),
      distanceFromPreviousKm:
          (json['distance_from_previous_km'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() => {
        'place': place.toJson(),
        'same_venue': sameVenue.map((p) => p.toJson()).toList(),
        'justification': justification,
        'estimated_cost': estimatedCost,
        'visit_minutes': visitMinutes,
        'travel_minutes': travelMinutes,
        'distance_from_previous_km': distanceFromPreviousKm,
      };
}

class ItineraryResponse {
  const ItineraryResponse({
    required this.itineraryId,
    required this.selectionMethod,
    required this.weather,
    required this.stops,
    required this.estimatedCost,
    required this.costUnknownStops,
    required this.visitMinutes,
    required this.travelMinutes,
    required this.estimatedMinutes,
    required this.totalDistanceKm,
    required this.transport,
    required this.notes,
  });

  final String itineraryId;
  final String selectionMethod; // ia | regras
  final WeatherInfo weather;
  final List<ItineraryStop> stops;
  final double estimatedCost;
  final int costUnknownStops;
  final int visitMinutes;
  final int? travelMinutes;
  final int estimatedMinutes;
  final double totalDistanceKm;
  final TransportMode? transport;
  final List<String> notes;

  ItineraryResponse applyReplacement(ReplaceStopResponse replacement) {
    return ItineraryResponse(
      itineraryId: replacement.itineraryId,
      selectionMethod: selectionMethod,
      weather: weather,
      stops: replacement.stops,
      estimatedCost: replacement.estimatedCost,
      costUnknownStops: replacement.costUnknownStops,
      visitMinutes: replacement.visitMinutes,
      travelMinutes: replacement.travelMinutes,
      estimatedMinutes: replacement.estimatedMinutes,
      totalDistanceKm: replacement.totalDistanceKm,
      transport: replacement.transport,
      notes: replacement.notes,
    );
  }

  factory ItineraryResponse.fromJson(Map<String, dynamic> json) {
    final rawStops = json['stops'] as List? ?? const [];
    final rawNotes = json['notes'] as List? ?? const [];
    final rawWeather = json['weather'];
    return ItineraryResponse(
      itineraryId: json['itinerary_id']?.toString() ?? '',
      selectionMethod: json['selection_method']?.toString() ?? 'regras',
      weather: rawWeather is Map
          ? WeatherInfo.fromJson(Map<String, dynamic>.from(rawWeather))
          : const WeatherInfo(available: false),
      stops: rawStops
          .map(
            (e) => ItineraryStop.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
      estimatedCost: (json['estimated_cost'] as num?)?.toDouble() ?? 0.0,
      costUnknownStops: (json['cost_unknown_stops'] as num?)?.toInt() ?? 0,
      visitMinutes: (json['visit_minutes'] as num?)?.toInt() ?? 0,
      travelMinutes: (json['travel_minutes'] as num?)?.toInt(),
      estimatedMinutes: (json['estimated_minutes'] as num?)?.toInt() ?? 0,
      totalDistanceKm: (json['total_distance_km'] as num?)?.toDouble() ?? 0.0,
      transport: TransportMode.fromApiValue(json['transport']?.toString()),
      notes: rawNotes.map((e) => e.toString()).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'itinerary_id': itineraryId,
        'selection_method': selectionMethod,
        'weather': weather.toJson(),
        'stops': stops.map((s) => s.toJson()).toList(),
        'estimated_cost': estimatedCost,
        'cost_unknown_stops': costUnknownStops,
        'visit_minutes': visitMinutes,
        'travel_minutes': travelMinutes,
        'estimated_minutes': estimatedMinutes,
        'total_distance_km': totalDistanceKm,
        'transport': transport?.apiValue,
        'notes': notes,
      };
}

class ReplaceStopRequest {
  const ReplaceStopRequest({
    required this.originalRequest,
    required this.currentStops,
    required this.stopIndex,
    this.reason,
  });

  final ItineraryRequest originalRequest;
  final List<ItineraryStop> currentStops;
  final int stopIndex;
  final String? reason;

  Map<String, dynamic> toJson() => {
        'original_request': originalRequest.toJson(),
        'current_stops': currentStops.map((s) => s.toJson()).toList(),
        'candidates': const [],
        'stop_index': stopIndex,
        'reason': reason,
      };
}

class ReplaceStopResponse {
  const ReplaceStopResponse({
    required this.itineraryId,
    required this.stops,
    required this.replacedIndex,
    required this.estimatedCost,
    required this.costUnknownStops,
    required this.visitMinutes,
    required this.travelMinutes,
    required this.estimatedMinutes,
    required this.totalDistanceKm,
    required this.transport,
    required this.notes,
  });

  final String itineraryId;
  final List<ItineraryStop> stops;
  final int replacedIndex;
  final double estimatedCost;
  final int costUnknownStops;
  final int visitMinutes;
  final int? travelMinutes;
  final int estimatedMinutes;
  final double totalDistanceKm;
  final TransportMode? transport;
  final List<String> notes;

  factory ReplaceStopResponse.fromJson(Map<String, dynamic> json) {
    final rawStops = json['stops'] as List? ?? const [];
    final rawNotes = json['notes'] as List? ?? const [];
    return ReplaceStopResponse(
      itineraryId: json['itinerary_id']?.toString() ?? '',
      stops: rawStops
          .map(
            (e) => ItineraryStop.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
      replacedIndex: (json['replaced_index'] as num?)?.toInt() ?? 0,
      estimatedCost: (json['estimated_cost'] as num?)?.toDouble() ?? 0.0,
      costUnknownStops: (json['cost_unknown_stops'] as num?)?.toInt() ?? 0,
      visitMinutes: (json['visit_minutes'] as num?)?.toInt() ?? 0,
      travelMinutes: (json['travel_minutes'] as num?)?.toInt(),
      estimatedMinutes: (json['estimated_minutes'] as num?)?.toInt() ?? 0,
      totalDistanceKm: (json['total_distance_km'] as num?)?.toDouble() ?? 0.0,
      transport: TransportMode.fromApiValue(json['transport']?.toString()),
      notes: rawNotes.map((e) => e.toString()).toList(),
    );
  }
}
