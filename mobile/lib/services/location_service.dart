import 'dart:math';

import 'package:geolocator/geolocator.dart';

import '../config.dart';
import '../models/place.dart';

class LocationResult {
  const LocationResult({
    required this.point,
    required this.isFromGps,
    required this.statusMessage,
  });

  final LocationPoint point;
  final bool isFromGps;
  final String statusMessage;
}

class LocationService {
  static const LocationPoint defaultPortoAlegre = LocationPoint(
    latitude: AppConfig.defaultLatitude,
    longitude: AppConfig.defaultLongitude,
  );

  Future<LocationResult> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationResult(
          point: defaultPortoAlegre,
          isFromGps: false,
          statusMessage: 'GPS desativado — usando Centro de Porto Alegre.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const LocationResult(
          point: defaultPortoAlegre,
          isFromGps: false,
          statusMessage:
              'Sem permissão de GPS — usando Centro de Porto Alegre.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );

      return LocationResult(
        point: LocationPoint(
          latitude: position.latitude,
          longitude: position.longitude,
        ),
        isFromGps: true,
        statusMessage: 'Localização atual obtida via GPS.',
      );
    } catch (_) {
      return const LocationResult(
        point: defaultPortoAlegre,
        isFromGps: false,
        statusMessage:
            'Não foi possível ler o GPS — usando Centro de Porto Alegre.',
      );
    }
  }

  /// Distância em linha reta (Haversine) em quilômetros.
  static double distanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusKm = 6371.0;
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final rLat1 = _toRadians(lat1);
    final rLat2 = _toRadians(lat2);

    final a = pow(sin(dLat / 2), 2) +
        cos(rLat1) * cos(rLat2) * pow(sin(dLon / 2), 2);
    return 2 * earthRadiusKm * asin(sqrt(a));
  }

  static String formatDistance(double km) {
    if (km < 1.0) {
      return '${(km * 1000).round()} m';
    }
    return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  static double _toRadians(double deg) => deg * pi / 180.0;
}

