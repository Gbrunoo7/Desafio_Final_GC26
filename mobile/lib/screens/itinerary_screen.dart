import 'package:flutter/material.dart';

import '../config.dart';
import '../models/itinerary.dart';
import '../models/place.dart';
import '../services/api_service.dart';
import '../services/feedback_service.dart';
import '../services/location_service.dart';
import '../services/navigation_service.dart';
import '../widgets/itinerary_map_view.dart';
import '../widgets/stop_card.dart';
import '../widgets/stop_details_sheet.dart';
import '../widgets/summary_banner.dart';
import '../widgets/top_notification.dart';

enum _ItineraryViewMode { map, summary }

class ItineraryScreen extends StatefulWidget {
  const ItineraryScreen({
    super.key,
    required this.initialItinerary,
    required this.originalRequest,
    required this.userLocation,
    required this.apiService,
    required this.feedbackService,
    this.startingLabel,
  });

  final ItineraryResponse initialItinerary;
  final ItineraryRequest originalRequest;
  final LocationPoint userLocation;
  final ItineraryApiService apiService;
  final FeedbackService feedbackService;
  final String? startingLabel;

  @override
  State<ItineraryScreen> createState() => _ItineraryScreenState();
}

class _ItineraryScreenState extends State<ItineraryScreen> {
  late ItineraryResponse _itinerary;
  late ItineraryRequest _currentRequest;
  Set<String> _likedIds = {};
  Set<String> _rejectedIds = {};
  int? _replacingIndex;
  bool _recalculatingTransport = false;

  // Abre primeiro no Mapa (conforme fluxo definido)
  _ItineraryViewMode _viewMode = _ItineraryViewMode.map;
  int _selectedMapIndex = 0;

  @override
  void initState() {
    super.initState();
    _itinerary = widget.initialItinerary;
    _currentRequest = widget.originalRequest;
    _loadFeedback();
  }

  Future<void> _loadFeedback() async {
    final feedback = await widget.feedbackService.loadFeedback();
    if (!mounted) return;
    setState(() {
      _likedIds = feedback.liked;
      _rejectedIds = feedback.rejected;
    });
  }

  PlaceVote _voteFor(String placeId) {
    if (_likedIds.contains(placeId)) return PlaceVote.liked;
    if (_rejectedIds.contains(placeId)) return PlaceVote.rejected;
    return PlaceVote.none;
  }

  bool get _hasLongWalkingRoute {
    if (_currentRequest.transport != TransportMode.aPe) return false;
    if (_itinerary.totalDistanceKm > AppConfig.maxComfortableWalkTotalKm) {
      return true;
    }
    return _itinerary.stops.any(
      (stop) =>
          stop.distanceFromPreviousKm > AppConfig.maxComfortableWalkLegKm ||
          (stop.travelMinutes ?? 0) > AppConfig.maxComfortableWalkLegMinutes,
    );
  }

  Future<void> _recalculateWithTransport(TransportMode mode) async {
    if (_recalculatingTransport) return;
    setState(() => _recalculatingTransport = true);

    try {
      final updatedRequest = _currentRequest.copyWith(transport: mode);
      final updatedItinerary =
          await widget.apiService.createItinerary(updatedRequest);
      if (!mounted) return;
      setState(() {
        _currentRequest = updatedRequest;
        _itinerary = updatedItinerary;
      });
      showTopNotification(
        context,
        'Roteiro recalculado para ${mode.label}.',
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      showTopNotification(context, error.message);
    } catch (_) {
      if (!mounted) return;
      showTopNotification(
        context,
        'Não foi possível recalcular o roteiro agora.',
      );
    } finally {
      if (mounted) {
        setState(() => _recalculatingTransport = false);
      }
    }
  }

  Future<void> _handleVote(int index, String placeId, PlaceVote vote) async {
    final updated = await widget.feedbackService.setVote(placeId, vote);
    if (!mounted) return;
    setState(() {
      _likedIds = updated.liked;
      _rejectedIds = updated.rejected;
      _currentRequest = _currentRequest.copyWith(
        feedbackAprovados: _likedIds.toList(),
        feedbackRejeitados: _rejectedIds.toList(),
      );
    });

    final message = switch (vote) {
      PlaceVote.liked => 'Avaliação salva! Usaremos como referência positiva.',
      PlaceVote.rejected =>
        'Marcado como "Não gostei". Será evitado nos próximos roteiros.',
      PlaceVote.none => 'Avaliação removida.',
    };

    showTopNotification(
      context,
      message,
      actionLabel: vote == PlaceVote.rejected ? 'Trocar agora' : null,
      onAction: vote == PlaceVote.rejected
          ? () => _handleReplaceStop(index)
          : null,
    );
  }

  Future<void> _handleReplaceStop(int index) async {
    if (_replacingIndex != null) return;
    setState(() => _replacingIndex = index);

    try {
      final response = await widget.apiService.replaceStop(
        ReplaceStopRequest(
          originalRequest: _currentRequest,
          currentStops: _itinerary.stops,
          stopIndex: index,
          reason: 'Usuário solicitou troca rápida pelo app',
        ),
      );
      if (!mounted) return;
      final newPlaceName = response.stops[index].place.nome;
      setState(() {
        _itinerary = _itinerary.applyReplacement(response);
      });
      showTopNotification(
        context,
        'Parada ${index + 1} trocada para $newPlaceName.',
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      showTopNotification(context, error.message);
    } catch (_) {
      if (!mounted) return;
      showTopNotification(
        context,
        'Erro inesperado ao trocar a parada.',
      );
    } finally {
      if (mounted) {
        setState(() => _replacingIndex = null);
      }
    }
  }

  Future<void> _openNavigation(Place place, {required bool waze}) async {
    final ok = waze
        ? await NavigationService.openWaze(
            latitude: place.latitude,
            longitude: place.longitude,
          )
        : await NavigationService.openGoogleMaps(
            latitude: place.latitude,
            longitude: place.longitude,
            label: place.nome,
          );
    if (!ok && mounted) {
      showTopNotification(
        context,
        'Não foi possível abrir o ${waze ? "Waze" : "Google Maps"}.',
      );
    }
  }

  void _openDetailsSheet(int index) {
    final stop = _itinerary.stops[index];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => StopDetailsSheet(
        index: index,
        stop: stop,
        distanceFromUserKm: LocationService.distanceKm(
          widget.userLocation.latitude,
          widget.userLocation.longitude,
          stop.place.latitude,
          stop.place.longitude,
        ),
        onOpenMaps: () => _openNavigation(stop.place, waze: false),
        onOpenWaze: () => _openNavigation(stop.place, waze: true),
      ),
    );
  }

  void _focusStopOnMap(int index) {
    setState(() {
      _selectedMapIndex = index;
      _viewMode = _ItineraryViewMode.map;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Roteiro • ${_itinerary.stops.length} paradas'),
      ),
      body: Column(
        children: [
          // Alternância Mapa (1ª aba) | Resumo (2ª aba)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<_ItineraryViewMode>(
                segments: const [
                  ButtonSegment<_ItineraryViewMode>(
                    value: _ItineraryViewMode.map,
                    label: Text('Mapa'),
                    icon: Icon(Icons.map_outlined, size: 18),
                  ),
                  ButtonSegment<_ItineraryViewMode>(
                    value: _ItineraryViewMode.summary,
                    label: Text('Resumo'),
                    icon: Icon(Icons.view_agenda_outlined, size: 18),
                  ),
                ],
                selected: {_viewMode},
                onSelectionChanged: (selection) {
                  setState(() => _viewMode = selection.first);
                },
              ),
            ),
          ),
          Expanded(
            child: _viewMode == _ItineraryViewMode.map
                ? ItineraryMapView(
                    userLocation: widget.userLocation,
                    stops: _itinerary.stops,
                    initialSelectedIndex: _selectedMapIndex,
                    onTapStopDetails: _openDetailsSheet,
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                    children: [
                      SummaryBanner(
                        itinerary: _itinerary,
                        startingLabel: widget.startingLabel,
                      ),
                      if (_hasLongWalkingRoute) ...[
                        const SizedBox(height: 12),
                        _LongWalkAlertCard(
                          totalDistanceKm: _itinerary.totalDistanceKm,
                          travelMinutes: _itinerary.travelMinutes,
                          loading: _recalculatingTransport,
                          onSelectTransport: _recalculateWithTransport,
                        ),
                      ],
                      const SizedBox(height: 14),
                      for (var i = 0; i < _itinerary.stops.length; i++)
                        StopCard(
                          index: i,
                          isLast: i == _itinerary.stops.length - 1,
                          stop: _itinerary.stops[i],
                          distanceFromUserKm: LocationService.distanceKm(
                            widget.userLocation.latitude,
                            widget.userLocation.longitude,
                            _itinerary.stops[i].place.latitude,
                            _itinerary.stops[i].place.longitude,
                          ),
                          transport: _currentRequest.transport,
                          vote: _voteFor(_itinerary.stops[i].place.idOrigem),
                          isReplacing: _replacingIndex == i,
                          onTapDetails: () => _openDetailsSheet(i),
                          onReplace: () => _handleReplaceStop(i),
                          onVote: (vote) => _handleVote(
                            i,
                            _itinerary.stops[i].place.idOrigem,
                            vote,
                          ),
                          onOpenMaps: () => _openNavigation(
                            _itinerary.stops[i].place,
                            waze: false,
                          ),
                          onOpenWaze: () => _openNavigation(
                            _itinerary.stops[i].place,
                            waze: true,
                          ),
                          onViewOnMap: () => _focusStopOnMap(i),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _LongWalkAlertCard extends StatelessWidget {
  const _LongWalkAlertCard({
    required this.totalDistanceKm,
    required this.travelMinutes,
    required this.loading,
    required this.onSelectTransport,
  });

  final double totalDistanceKm;
  final int? travelMinutes;
  final bool loading;
  final ValueChanged<TransportMode> onSelectTransport;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF3CF7A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.directions_walk,
                color: Colors.amber.shade900,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Trajeto longo para ir a pé',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: Colors.amber.shade900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Este roteiro soma ${LocationService.formatDistance(totalDistanceKm)}'
            '${travelMinutes != null ? ' (~$travelMinutes min caminhando)' : ''}. '
            'Você pode recalcular com outro transporte ou inserir outro ponto de partida.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: Colors.amber.shade900,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton.tonalIcon(
                onPressed: loading
                    ? null
                    : () => onSelectTransport(TransportMode.transportePublico),
                icon: const Icon(Icons.directions_bus, size: 16),
                label: const Text('Ônibus / Metrô'),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed:
                    loading ? null : () => onSelectTransport(TransportMode.carro),
                icon: const Icon(Icons.directions_car, size: 16),
                label: const Text('Carro'),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
