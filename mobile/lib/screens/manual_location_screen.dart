import '../widgets/tactile_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../config.dart';
import '../models/place.dart';
import '../theme/app_theme.dart';

class ManualPointResult {
  const ManualPointResult({
    required this.point,
    required this.label,
  });

  final LocationPoint point;
  final String label;
}

class ManualLocationScreen extends StatefulWidget {
  const ManualLocationScreen({
    super.key,
    required this.initialPoint,
  });

  final LocationPoint initialPoint;

  @override
  State<ManualLocationScreen> createState() => _ManualLocationScreenState();
}

class _ManualLocationScreenState extends State<ManualLocationScreen> {
  final MapController _mapController = MapController();

  late LatLng _selectedLatLng;
  String _selectedLabel = 'Ponto selecionado no mapa';

  @override
  void initState() {
    super.initState();
    _selectedLatLng = LatLng(
      widget.initialPoint.latitude,
      widget.initialPoint.longitude,
    );
  }

  void _onMapTap(TapPosition tapPosition, LatLng point) {
    setState(() {
      _selectedLatLng = point;
      _selectedLabel =
          'Ponto manual (${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)})';
    });
  }

  void _confirm() {
    Navigator.of(context).pop(
      ManualPointResult(
        point: LocationPoint(
          latitude: _selectedLatLng.latitude,
          longitude: _selectedLatLng.longitude,
        ),
        label: _selectedLabel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Escolher ponto de partida'),
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _selectedLatLng,
              initialZoom: 14.2,
              onTap: _onMapTap,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: AppConfig.osmUserAgentPackageName,
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _selectedLatLng,
                    width: 48,
                    height: 48,
                    child: const Icon(
                      Icons.location_on,
                      size: 44,
                      color: AppTheme.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 16,
            child: SafeArea(
              top: false,
              child: Card(
                elevation: 6,
                shadowColor: Colors.black26,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.touch_app_outlined,
                            size: 18,
                            color: AppTheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _selectedLabel,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Toque em qualquer ponto do mapa para definir a saída.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TactileButton.icon(
                        onPressed: _confirm,
                        icon: const Icon(Icons.check),
                        label: const Text('Confirmar ponto de partida'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
