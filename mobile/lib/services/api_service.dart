import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/itinerary.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

abstract class ItineraryApiService {
  Future<bool> checkHealth();
  Future<ItineraryResponse> createItinerary(ItineraryRequest request);
  Future<ReplaceStopResponse> replaceStop(ReplaceStopRequest request);
}

class HttpItineraryApiService implements ItineraryApiService {
  HttpItineraryApiService({
    required String baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
  })  : baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), ''),
        _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  final Duration timeout;

  @override
  Future<bool> checkHealth() async {
    try {
      final response = await _client
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<ItineraryResponse> createItinerary(ItineraryRequest request) async {
    final json = await _post('/itineraries', request.toJson());
    return ItineraryResponse.fromJson(json);
  }

  @override
  Future<ReplaceStopResponse> replaceStop(ReplaceStopRequest request) async {
    final json = await _post('/itineraries/stops/replace', request.toJson());
    return ReplaceStopResponse.fromJson(json);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl$path'),
            headers: const {
              'Content-Type': 'application/json; charset=utf-8',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(timeout);

      final decoded = _decodeJson(response.bodyBytes);

      if (response.statusCode == 200) {
        return decoded;
      }

      final detail = _extractDetail(decoded);
      if (response.statusCode == 404) {
        throw ApiException(
          detail ?? 'Nenhum local disponível para os filtros selecionados.',
          statusCode: 404,
        );
      }
      if (response.statusCode == 422) {
        throw ApiException(
          detail ?? 'Dados do pedido inválidos. Revise os filtros.',
          statusCode: 422,
        );
      }
      if (response.statusCode == 502) {
        throw ApiException(
          detail ?? 'Serviço de dados temporariamente indisponível.',
          statusCode: 502,
        );
      }
      throw ApiException(
        detail ?? 'Erro no servidor (${response.statusCode}).',
        statusCode: response.statusCode,
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        'Tempo esgotado ao conectar ao backend. Verifique se a API está no ar.',
      );
    } on SocketException {
      throw ApiException(
        'Não foi possível conectar em $baseUrl. Verifique a rede ou ative o modo simulado.',
      );
    } on http.ClientException {
      throw ApiException(
        'Falha na comunicação com $baseUrl. Verifique a conexão.',
      );
    }
  }

  Map<String, dynamic> _decodeJson(List<int> bodyBytes) {
    try {
      final text = utf8.decode(bodyBytes);
      final parsed = jsonDecode(text);
      if (parsed is Map<String, dynamic>) return parsed;
      return <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  String? _extractDetail(Map<String, dynamic> decoded) {
    final detail = decoded['detail'];
    if (detail is String && detail.isNotEmpty) return detail;
    return null;
  }
}

