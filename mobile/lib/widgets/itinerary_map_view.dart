import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../config.dart';
import '../models/itinerary.dart';
import '../models/place.dart';
import '../services/location_service.dart';
import '../services/navigation_service.dart';
import '../theme/app_theme.dart';
import 'top_notification.dart';

class ItineraryMapView extends StatefulWidget {
  const ItineraryMapView({
    super.key,
    required this.userLocation,
    required this.stops,
    this.initialSelectedIndex = 0,
    this.onTapStopDetails,
  });

  final LocationPoint userLocation;
  final List<ItineraryStop> stops;
  final int initialSelectedIndex;
  final ValueChanged<int>? onTapStopDetails;

  @override
  State<ItineraryMapView> createState() => _ItineraryMapViewState();
}

class _ItineraryMapViewState extends State<ItineraryMapView> {
  final MapController _mapController = MapController();
  late int _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = _clampIndex(widget.initialSelectedIndex);
  }

  @override
  void didUpdateWidget(covariant ItineraryMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSelectedIndex != oldWidget.initialSelectedIndex) {
      _selectedIndex = _clampIndex(widget.initialSelectedIndex);
      if (widget.stops.isNotEmpty) {
        final place = widget.stops[_selectedIndex].place;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _mapController.move(LatLng(place.latitude, place.longitude), 15.0);
          }
        });
      }
    } else if (_selectedIndex >= widget.stops.length) {
      _selectedIndex = _clampIndex(_selectedIndex);
    }
  }

  int _clampIndex(int index) {
    if (widget.stops.isEmpty) return 0;
    return index.clamp(0, widget.stops.length - 1);
  }

  LatLng _initialCenter() {
    if (widget.stops.isNotEmpty) {
      final place = widget.stops[_selectedIndex].place;
      return LatLng(place.latitude, place.longitude);
    }
    return LatLng(widget.userLocation.latitude, widget.userLocation.longitude);
  }

  void _selectStop(int index) {
    setState(() => _selectedIndex = index);
    final place = widget.stops[index].place;
    _mapController.move(LatLng(place.latitude, place.longitude), 15.0);
  }

  Future<void> _openNavigation(bool isWaze) async {
    if (widget.stops.isEmpty) return;
    final place = widget.stops[_selectedIndex].place;
    final opened = isWaze
        ? await NavigationService.openWaze(
            latitude: place.latitude,
            longitude: place.longitude,
          )
        : await NavigationService.openGoogleMaps(
            latitude: place.latitude,
            longitude: place.longitude,
            label: place.nome,
          );
    if (!opened && mounted) {
      showTopNotification(
        context,
        'Não foi possível abrir o ${isWaze ? "Waze" : "Google Maps"}.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final userLatLng =
        LatLng(widget.userLocation.latitude, widget.userLocation.longitude);
    final routePoints = <LatLng>[
      userLatLng,
      for (final stop in widget.stops)
        LatLng(stop.place.latitude, stop.place.longitude),
    ];

    final selectedStop =
        widget.stops.isNotEmpty ? widget.stops[_selectedIndex] : null;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _initialCenter(),
            initialZoom: 14.2,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: AppConfig.osmUserAgentPackageName,
            ),
            if (routePoints.length > 1)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: routePoints,
                    strokeWidth: 4.0,
                    color: AppTheme.primary.withValues(alpha: 0.78),
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                Marker(
                  point: userLatLng,
                  width: 40,
                  height: 40,
                  child: Tooltip(
                    message: 'Ponto de partida',
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.my_location,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
                for (var i = 0; i < widget.stops.length; i++)
                  Marker(
                    point: LatLng(
                      widget.stops[i].place.latitude,
                      widget.stops[i].place.longitude,
                    ),
                    width: i == _selectedIndex ? 46 : 36,
                    height: i == _selectedIndex ? 46 : 36,
                    child: GestureDetector(
                      onTap: () => _selectStop(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        decoration: BoxDecoration(
                          color: i == _selectedIndex
                              ? AppTheme.primary
                              : AppTheme.accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black38,
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        Positioned(
          top: 12,
          right: 12,
          child: FloatingActionButton.small(
            heroTag: 'center_user_map',
            backgroundColor: Colors.white,
            foregroundColor: AppTheme.primary,
            tooltip: 'Centralizar na partida',
            onPressed: () => _mapController.move(userLatLng, 14.5),
            child: const Icon(Icons.my_location),
          ),
        ),
        if (selectedStop != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: SafeArea(
              top: false,
              child: Card(
                elevation: 6,
                shadowColor: Colors.black26,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.stops.length > 1)
                        SizedBox(
                          height: 32,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: widget.stops.length,
                            separatorBuilder: (context, index) =>
                                const SizedBox(width: 6),
                            itemBuilder: (context, index) {
                              return ChoiceChip(
                                label: Text('Parada ${index + 1}'),
                                selected: index == _selectedIndex,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) => _selectStop(index),
                              );
                            },
                          ),
                        ),
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: widget.onTapStopDetails != null
                            ? () => widget.onTapStopDetails!(_selectedIndex)
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_selectedIndex + 1}. ${selectedStop.place.nome}',
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              selectedStop.place.endereco,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.mutedInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(
                            Icons.near_me_outlined,
                            size: 15,
                            color: AppTheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            LocationService.formatDistance(
                              LocationService.distanceKm(
                                widget.userLocation.latitude,
                                widget.userLocation.longitude,
                                selectedStop.place.latitude,
                                selectedStop.place.longitude,
                              ),
                            ),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                          const Spacer(),
                          OutlinedButton.icon(
                            onPressed: () => _openNavigation(false),
                            icon: const Icon(Icons.map_outlined, size: 15),
                            label: const Text('Maps'),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                          const SizedBox(width: 6),
                          FilledButton.tonalIcon(
                            onPressed: () => _openNavigation(true),
                            icon: const Icon(Icons.navigation, size: 15),
                            label: const Text('Waze'),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

