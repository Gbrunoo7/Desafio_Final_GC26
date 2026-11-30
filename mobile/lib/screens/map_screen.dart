import 'package:flutter/material.dart';

import '../models/itinerary.dart';
import '../models/place.dart';
import '../widgets/itinerary_map_view.dart';

class MapScreen extends StatelessWidget {
  const MapScreen({
    super.key,
    required this.userLocation,
    required this.stops,
    this.initialSelectedIndex = 0,
  });

  final LocationPoint userLocation;
  final List<ItineraryStop> stops;
  final int initialSelectedIndex;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mapa do Roteiro'),
      ),
      body: ItineraryMapView(
        userLocation: userLocation,
        stops: stops,
        initialSelectedIndex: initialSelectedIndex,
      ),
    );
  }
}
