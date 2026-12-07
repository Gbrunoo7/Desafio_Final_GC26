import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models/itinerary.dart';
import '../models/place.dart';

enum PlaceVote { none, liked, rejected }

class SavedItinerary {
  const SavedItinerary({
    required this.id,
    required this.createdAt,
    required this.itinerary,
    required this.request,
    required this.userLocation,
    this.startingLabel,
    this.visitedStopIds = const [],
  });

  final String id;
  final DateTime createdAt;
  final ItineraryResponse itinerary;
  final ItineraryRequest request;
  final LocationPoint userLocation;
  final String? startingLabel;
  final List<String> visitedStopIds;

  int get visitedCount {
    final visitedSet = visitedStopIds.toSet();
    return itinerary.stops
        .where((s) => visitedSet.contains(s.place.idOrigem))
        .length;
  }

  bool get isCompleted =>
      itinerary.stops.isNotEmpty && visitedCount >= itinerary.stops.length;

  String get displayTitle {
    final text = request.text?.trim();
    if (text != null && text.isNotEmpty) return text;
    return 'Roteiro personalizado';
  }

  SavedItinerary copyWith({
    ItineraryResponse? itinerary,
    ItineraryRequest? request,
    LocationPoint? userLocation,
    String? startingLabel,
    List<String>? visitedStopIds,
  }) {
    return SavedItinerary(
      id: id,
      createdAt: createdAt,
      itinerary: itinerary ?? this.itinerary,
      request: request ?? this.request,
      userLocation: userLocation ?? this.userLocation,
      startingLabel: startingLabel ?? this.startingLabel,
      visitedStopIds: visitedStopIds ?? this.visitedStopIds,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'created_at': createdAt.toIso8601String(),
        'itinerary': itinerary.toJson(),
        'request': request.toJson(),
        'user_location': userLocation.toJson(),
        'starting_label': startingLabel,
        'visited_stop_ids': visitedStopIds,
      };

  factory SavedItinerary.fromJson(Map<String, dynamic> json) {
    final itinerary = ItineraryResponse.fromJson(
      Map<String, dynamic>.from(json['itinerary'] as Map),
    );
    final rawVisited = json['visited_stop_ids'];
    final rawDate = json['created_at']?.toString();
    return SavedItinerary(
      id: json['id']?.toString() ?? itinerary.itineraryId,
      createdAt: (rawDate != null ? DateTime.tryParse(rawDate) : null) ??
          DateTime.now(),
      itinerary: itinerary,
      request: ItineraryRequest.fromJson(
        Map<String, dynamic>.from(json['request'] as Map),
      ),
      userLocation: LocationPoint.fromJson(
        Map<String, dynamic>.from(json['user_location'] as Map),
      ),
      startingLabel: json['starting_label']?.toString(),
      visitedStopIds: rawVisited is List
          ? rawVisited.map((e) => e.toString()).toList()
          : const [],
    );
  }
}

class FeedbackService {
  static const _likedKey = 'feedback_aprovados';
  static const _rejectedKey = 'feedback_rejeitados';
  static const _apiUrlKey = 'custom_api_base_url';
  static const _useMockKey = 'use_mock_api';
  static const _legacyLastItineraryKey = 'last_saved_itinerary_v1';
  static const _historyKey = 'saved_itineraries_history_v1';
  static const int _maxHistoryItems = 15;

  static const _votesKey = 'place_votes_v2';
  static Future<void> _voteQueue = Future.value();

  Future<Set<String>> getLikedIds() async => (await loadFeedback()).liked;
  Future<Set<String>> getRejectedIds() async => (await loadFeedback()).rejected;

  Future<({Set<String> liked, Set<String> rejected})> loadFeedback() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_votesKey);
    if (raw != null) {
      try {
        final data = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        return (
          liked: data.entries
              .where((e) => e.value == 'liked')
              .map((e) => e.key)
              .toSet(),
          rejected: data.entries
              .where((e) => e.value == 'rejected')
              .map((e) => e.key)
              .toSet(),
        );
      } catch (_) {
      }
    }
    final rejected = (prefs.getStringList(_rejectedKey) ?? const []).toSet();
    return (
      liked: (prefs.getStringList(_likedKey) ?? const [])
          .toSet()
          .difference(rejected),
      rejected: rejected,
    );
  }

  Future<({Set<String> liked, Set<String> rejected})> setVote(
    String placeId,
    PlaceVote vote,
  ) {
    final result = _voteQueue.then((_) async {
      final current = await loadFeedback();
      final liked = current.liked..remove(placeId);
      final rejected = current.rejected..remove(placeId);
      if (vote == PlaceVote.liked) liked.add(placeId);
      if (vote == PlaceVote.rejected) rejected.add(placeId);
      final prefs = await SharedPreferences.getInstance();
      final ok = await prefs.setString(
          _votesKey,
          jsonEncode({
            for (final id in liked) id: 'liked',
            for (final id in rejected) id: 'rejected',
          }));
      if (!ok) throw StateError('Não foi possível salvar a avaliação.');
      return (liked: liked, rejected: rejected);
    });
    _voteQueue =
        result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  Future<void> clearFeedback() {
    final result = _voteQueue.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_votesKey, '{}')) {
        throw StateError('Não foi possível limpar as avaliações.');
      }
      await prefs.remove(_likedKey);
      await prefs.remove(_rejectedKey);
    });
    _voteQueue =
        result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  Future<String> getApiBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_apiUrlKey) ?? AppConfig.defaultApiBaseUrl;
  }

  Future<void> setApiBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(_apiUrlKey);
    } else {
      await prefs.setString(_apiUrlKey, trimmed);
    }
  }

  Future<bool> getUseMock() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_useMockKey) ?? AppConfig.defaultUseMock;
  }

  Future<void> setUseMock(bool useMock) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_useMockKey, useMock);
  }

  Future<List<SavedItinerary>> loadItineraryHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawList = prefs.getString(_historyKey);
      if (rawList != null && rawList.isNotEmpty) {
        final decoded = jsonDecode(rawList);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) => SavedItinerary.fromJson(Map<String, dynamic>.from(e)))
              .where((item) => item.itinerary.stops.isNotEmpty)
              .toList();
        }
      }

      final legacyRaw = prefs.getString(_legacyLastItineraryKey);
      if (legacyRaw != null && legacyRaw.isNotEmpty) {
        await prefs.remove(_legacyLastItineraryKey);
        final decoded = jsonDecode(legacyRaw);
        if (decoded is Map<String, dynamic>) {
          final parsed = SavedItinerary.fromJson(decoded);
          if (parsed.itinerary.stops.isNotEmpty) {
            await prefs.setString(
              _historyKey,
              jsonEncode([parsed.toJson()]),
            );
            return [parsed];
          }
        }
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveItinerary(SavedItinerary saved) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = await loadItineraryHistory();
      final updated = <SavedItinerary>[
        saved,
        for (final item in existing)
          if (item.id != saved.id) item,
      ];
      final trimmed = updated.take(_maxHistoryItems).toList();
      await prefs.setString(
        _historyKey,
        jsonEncode(trimmed.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
    }
  }

  Future<void> deleteItinerary(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = await loadItineraryHistory();
      final filtered = existing.where((item) => item.id != id).toList();
      await prefs.setString(
        _historyKey,
        jsonEncode(filtered.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
    }
  }

  Future<SavedItinerary?> loadLastItinerary() async {
    final history = await loadItineraryHistory();
    return history.isEmpty ? null : history.first;
  }
}
