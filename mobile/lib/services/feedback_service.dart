import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';

enum PlaceVote { none, liked, rejected }

class FeedbackService {
  static const _likedKey = 'feedback_aprovados';
  static const _rejectedKey = 'feedback_rejeitados';
  static const _apiUrlKey = 'custom_api_base_url';
  static const _useMockKey = 'use_mock_api';

  Future<Set<String>> getLikedIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_likedKey) ?? const []).toSet();
  }

  Future<Set<String>> getRejectedIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_rejectedKey) ?? const []).toSet();
  }

  Future<({Set<String> liked, Set<String> rejected})> loadFeedback() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      liked: (prefs.getStringList(_likedKey) ?? const []).toSet(),
      rejected: (prefs.getStringList(_rejectedKey) ?? const []).toSet(),
    );
  }

  Future<({Set<String> liked, Set<String> rejected})> setVote(
    String placeId,
    PlaceVote vote,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final liked = (prefs.getStringList(_likedKey) ?? const []).toSet();
    final rejected = (prefs.getStringList(_rejectedKey) ?? const []).toSet();

    liked.remove(placeId);
    rejected.remove(placeId);

    if (vote == PlaceVote.liked) {
      liked.add(placeId);
    } else if (vote == PlaceVote.rejected) {
      rejected.add(placeId);
    }

    await prefs.setStringList(_likedKey, liked.toList());
    await prefs.setStringList(_rejectedKey, rejected.toList());
    return (liked: liked, rejected: rejected);
  }

  Future<void> clearFeedback() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_likedKey);
    await prefs.remove(_rejectedKey);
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
}

