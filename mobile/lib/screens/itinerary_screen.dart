import '../widgets/tactile_button.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../models/itinerary.dart';
import '../models/place.dart';
import '../models/share_text.dart';
import '../services/api_service.dart';
import '../services/feedback_service.dart';
import '../services/location_service.dart';
import '../services/navigation_service.dart';
import '../theme/app_theme.dart';
import '../widgets/itinerary_map_view.dart';
import '../widgets/stop_card.dart';
import '../widgets/stop_details_sheet.dart';
import '../widgets/summary_banner.dart';
import '../widgets/editorial_widgets.dart';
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
    this.locationService,
    this.startingLabel,
    this.savedId,
    this.createdAt,
    this.initialVisitedIds = const [],
    this.isMockMode = false,
  });

  final ItineraryResponse initialItinerary;
  final ItineraryRequest originalRequest;
  final LocationPoint userLocation;
  final ItineraryApiService apiService;
  final FeedbackService feedbackService;
  final LocationService? locationService;
  final String? startingLabel;
  final String? savedId;
  final DateTime? createdAt;
  final List<String> initialVisitedIds;
  final bool isMockMode;

  @override
  State<ItineraryScreen> createState() => _ItineraryScreenState();
}

class _ItineraryScreenState extends State<ItineraryScreen>
    with WidgetsBindingObserver {
  late final LocationService _locationService;
  late ItineraryResponse _itinerary;
  late ItineraryRequest _currentRequest;
  late LocationPoint _liveLocation;
  late String _savedId;
  late DateTime _createdAt;

  Set<String> _likedIds = {};
  Set<String> _rejectedIds = {};
  late Set<String> _visitedIds;
  StreamSubscription<LocationPoint>? _positionSub;

  int? _replacingIndex;

  // Lugares já trocados nesta sessão: não voltam em trocas seguintes (evita
  // alternar entre dois lugares), mas não são salvos como "Não gostei".
  final Set<String> _replacedIds = {};
  bool _recalculatingTransport = false;

  _ItineraryViewMode _viewMode = _ItineraryViewMode.map;
  int _selectedMapIndex = 0;
  final _summaryScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _locationService = widget.locationService ?? LocationService();
    _itinerary = widget.initialItinerary;
    _currentRequest = widget.originalRequest;
    _liveLocation = widget.userLocation;
    _savedId = widget.savedId ?? widget.initialItinerary.itineraryId;
    _createdAt = widget.createdAt ?? DateTime.now();
    _visitedIds = widget.initialVisitedIds.toSet();
    _selectedMapIndex = _firstPendingStopIndex() ?? 0;
    _loadFeedback();
    _startProximityTracking();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _positionSub?.cancel();
    _summaryScroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkCurrentGpsOnce();
    }
  }

  int? _firstPendingStopIndex() {
    for (var i = 0; i < _itinerary.stops.length; i++) {
      if (!_visitedIds.contains(_itinerary.stops[i].place.idOrigem)) {
        return i;
      }
    }
    return null;
  }

  int get _visitedCount {
    return _itinerary.stops
        .where((s) => _visitedIds.contains(s.place.idOrigem))
        .length;
  }

  void _startProximityTracking() {
    _positionSub = _locationService.watchPosition().listen(
          _handleLiveLocation,
          onError: (_) {},
        );
  }

  Future<void> _checkCurrentGpsOnce() async {
    final result = await _locationService.getCurrentLocation();
    if (!mounted || !result.isFromGps) return;
    _handleLiveLocation(result.point);
  }

  Future<void> _handleLiveLocation(LocationPoint point) async {
    if (!mounted) return;
    final newlyVisited = <ItineraryStop>[];

    for (final stop in _itinerary.stops) {
      if (_visitedIds.contains(stop.place.idOrigem)) continue;
      final distKm = LocationService.distanceKm(
        point.latitude,
        point.longitude,
        stop.place.latitude,
        stop.place.longitude,
      );
      if (distKm <= LocationService.arrivalRadiusKm) {
        newlyVisited.add(stop);
      }
    }

    if (newlyVisited.isEmpty) {
      setState(() => _liveLocation = point);
      return;
    }

    setState(() {
      _liveLocation = point;
      for (final stop in newlyVisited) {
        _visitedIds.add(stop.place.idOrigem);
      }
      final nextIndex = _firstPendingStopIndex();
      if (nextIndex != null) {
        _selectedMapIndex = nextIndex;
      }
    });

    await _persistProgress();
    if (!mounted) return;

    final arrivedName = newlyVisited.first.place.nome;
    final nextIdx = _firstPendingStopIndex();
    if (nextIdx != null) {
      final nextName = _itinerary.stops[nextIdx].place.nome;
      showTopNotification(
        context,
        'Você chegou em $arrivedName! Próxima: $nextName',
      );
    } else {
      showTopNotification(
        context,
        'Roteiro concluído! Avalie os locais visitados para melhorar as próximas sugestões.',
      );
    }
  }

  Future<void> _simulateNextArrival() async {
    final nextIdx = _firstPendingStopIndex();
    if (nextIdx == null) return;
    final target = _itinerary.stops[nextIdx].place;
    await _handleLiveLocation(
      LocationPoint(latitude: target.latitude, longitude: target.longitude),
    );
  }

  /// Marca a parada como visitada sem GPS (o raio automático é de ~80 m).
  Future<void> _markVisited(int index) async {
    final place = _itinerary.stops[index].place;
    setState(() {
      _visitedIds.add(place.idOrigem);
      final nextIndex = _firstPendingStopIndex();
      if (nextIndex != null) _selectedMapIndex = nextIndex;
    });
    await _persistProgress();
    if (!mounted) return;
    showTopNotification(
        context, 'Parada marcada como visitada. Gostou de ${place.nome}?');
  }

  Future<void> _persistProgress() async {
    await widget.feedbackService.saveItinerary(
      SavedItinerary(
        id: _savedId,
        createdAt: _createdAt,
        itinerary: _itinerary,
        request: _currentRequest,
        userLocation: _liveLocation,
        startingLabel: widget.startingLabel,
        visitedStopIds: _visitedIds.toList(),
      ),
    );
  }

  Future<void> _loadFeedback() async {
    final feedback = await widget.feedbackService.loadFeedback();
    if (!mounted) return;
    setState(() {
      _likedIds = feedback.liked;
      _rejectedIds = feedback.rejected;
      _currentRequest = _currentRequest.copyWith(
        feedbackAprovados: _likedIds.toList(),
        feedbackRejeitados: _rejectedIds.toList(),
      );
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
    if (_recalculatingTransport || _replacingIndex != null) return;
    setState(() => _recalculatingTransport = true);

    try {
      final updatedRequest = _currentRequest.copyWith(transport: mode);
      final updatedItinerary = await widget.apiService.createItinerary(
        updatedRequest,
      );
      if (!mounted) return;
      setState(() {
        _currentRequest = updatedRequest;
        _itinerary = updatedItinerary;
        _replacedIds.clear();
      });
      await _persistProgress();
      if (!mounted) return;
      showTopNotification(context, 'Roteiro recalculado para ${mode.label}.');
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
    late final ({Set<String> liked, Set<String> rejected}) updated;
    try {
      updated = await widget.feedbackService.setVote(placeId, vote);
    } catch (_) {
      if (mounted) {
        showTopNotification(
          context,
          'Não foi possível salvar. Tente avaliar novamente.',
        );
      }
      return;
    }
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
      onAction:
          vote == PlaceVote.rejected ? () => _handleReplaceStop(index) : null,
    );
  }

  Future<void> _handleReplaceStop(int index) async {
    if (_replacingIndex != null || _recalculatingTransport) return;
    final previous = _itinerary;
    final previousVisited = Set<String>.of(_visitedIds);
    final previousReplacedIds = Set<String>.of(_replacedIds);
    final replaced = _itinerary.stops[index];
    final replacedIds = {
      replaced.place.idOrigem,
      for (final place in replaced.sameVenue) place.idOrigem,
    };
    setState(() => _replacingIndex = index);

    try {
      final response = await widget.apiService.replaceStop(
        ReplaceStopRequest(
          originalRequest: _currentRequest.excluding({
            ..._replacedIds,
            ...replacedIds,
          }),
          currentStops: _itinerary.stops,
          stopIndex: index,
          reason: 'Usuário solicitou troca rápida pelo app',
        ),
      );
      if (!mounted) return;
      final newPlaceName = response.stops[index].place.nome;
      final nextItinerary = _itinerary.applyReplacement(response);
      setState(() {
        _itinerary = nextItinerary;
        _replacedIds.addAll(replacedIds);
        _visitedIds.remove(previous.stops[index].place.idOrigem);
      });
      await _persistProgress();
      if (!mounted) return;
      showTopNotification(
        context,
        'Parada ${index + 1} trocada para $newPlaceName.',
        actionLabel: 'Desfazer',
        duration: const Duration(seconds: 8),
        onAction: () async {
          if (!mounted ||
              _replacingIndex != null ||
              _recalculatingTransport ||
              !identical(_itinerary, nextItinerary)) {
            return;
          }
          setState(() {
            _itinerary = previous;
            _replacedIds
              ..clear()
              ..addAll(previousReplacedIds);
            final currentIds =
                previous.stops.map((s) => s.place.idOrigem).toSet();
            _visitedIds =
                {...previousVisited, ..._visitedIds}.intersection(currentIds);
          });
          await _persistProgress();
          if (mounted) {
            showTopNotification(
              context,
              'Troca desfeita. Parada anterior restaurada.',
            );
          }
        },
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      showTopNotification(context, error.message);
    } catch (_) {
      if (!mounted) return;
      showTopNotification(context, 'Erro inesperado ao trocar a parada.');
    } finally {
      if (mounted) {
        setState(() => _replacingIndex = null);
      }
    }
  }

  Future<void> _share() async {
    final text = buildShareText(_itinerary, date: _currentRequest.date);
    final ok = await NavigationService.shareOnWhatsApp(text);
    if (ok || !mounted) return;
    // Sem WhatsApp (ou bloqueado): o roteiro vai para a área de transferência.
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    showTopNotification(
      context,
      'Não deu para abrir o WhatsApp. Roteiro copiado para colar onde quiser.',
    );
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

  void _showNavigationChooser(Place place) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Como chegar em ${place.nome}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 12),
              TactileButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _openNavigation(place, waze: false);
                },
                icon: const Icon(Icons.map_outlined, size: 18),
                label: const Text('Abrir no Google Maps'),
              ),
              const SizedBox(height: 8),
              TactileOutlinedButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _openNavigation(place, waze: true);
                },
                icon: const Icon(Icons.navigation_outlined, size: 18),
                label: const Text('Abrir no Waze'),
              ),
            ],
          ),
        ),
      ),
    );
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
          _liveLocation.latitude,
          _liveLocation.longitude,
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

  Widget _buildMap(int? nextIdx) => ItineraryMapView(
        userLocation: _liveLocation,
        stops: _itinerary.stops,
        initialSelectedIndex: _selectedMapIndex,
        visitedIds: _visitedIds,
        nextStopIndex: nextIdx,
        voteFor: _voteFor,
        onVote: _handleVote,
        onTapStopDetails: _openDetailsSheet,
      );

  Widget _buildSummary(int? nextIdx) => ListView(
        key: const PageStorageKey('itinerary-summary'),
        controller: _summaryScroll,
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 32),
        children: [
          if (_hasLongWalkingRoute)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: _LongWalkAlertCard(
                totalDistanceKm: _itinerary.totalDistanceKm,
                travelMinutes: _itinerary.travelMinutes,
                loading: _recalculatingTransport,
                onSelectTransport: _recalculateWithTransport,
              ),
            ),
          if (_itinerary.stops.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Nenhuma parada neste roteiro. Volte e ajuste suas preferências.',
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < _itinerary.stops.length; i++)
                  StopCard(
                    key: ValueKey('stop-$i'),
                    index: i,
                    isLast: i == _itinerary.stops.length - 1,
                    stop: _itinerary.stops[i],
                    distanceFromUserKm: LocationService.distanceKm(
                      _liveLocation.latitude,
                      _liveLocation.longitude,
                      _itinerary.stops[i].place.latitude,
                      _itinerary.stops[i].place.longitude,
                    ),
                    transport: _currentRequest.transport,
                    vote: _voteFor(_itinerary.stops[i].place.idOrigem),
                    isVisited: _visitedIds.contains(
                      _itinerary.stops[i].place.idOrigem,
                    ),
                    isNextStop: nextIdx == i,
                    isReplacing: _replacingIndex == i,
                    onTapDetails: () => _openDetailsSheet(i),
                    onReplace: () => _handleReplaceStop(i),
                    onVote: (vote) => _handleVote(
                        i, _itinerary.stops[i].place.idOrigem, vote),
                    onNavigate: () =>
                        _showNavigationChooser(_itinerary.stops[i].place),
                    onViewOnMap: () => _focusStopOnMap(i),
                    onMarkVisited: () => _markVisited(i),
                  ),
              ],
            ),
          const SizedBox(height: 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SummaryBanner(
              itinerary: _itinerary,
              startingLabel: widget.startingLabel,
              date: _currentRequest.date,
            ),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final total = _itinerary.stops.length;
    final visited = _visitedCount;
    final nextIdx = _firstPendingStopIndex();
    final progress = total == 0 ? 0.0 : visited / total;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Voltar ao menu principal',
          onPressed: () =>
              Navigator.of(context).popUntil((route) => route.isFirst),
          icon: const Icon(Icons.close_rounded, size: 26),
        ),
        title: const Text('Seu roteiro'),
        actions: [
          IconButton(
            tooltip: 'Compartilhar no WhatsApp',
            onPressed: _share,
            icon: const Icon(Icons.share_outlined, size: 24),
          ),
        ],
      ),
      body: CityGrid(
          child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_itinerary.weather.isRainy) ...[
                  _RainBanner(
                    probability: _itinerary.weather.precipitationProbabilityMax,
                    storm: _itinerary.weather.isStorm,
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Flexible(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: nextIdx == null
                                  ? 'Roteiro concluído'
                                  : '$visited de $total',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            if (nextIdx != null)
                              const TextSpan(text: ' visitadas'),
                          ],
                        ),
                        style:
                            const TextStyle(fontSize: 14, color: AppTheme.ink),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${SummaryBanner.durationLabel(_itinerary.estimatedMinutes)} · '
                        '${SummaryBanner.costLabel(_itinerary)}',
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    // cardBorder tem a mesma cor de primary: a barra parecia sempre cheia.
                    backgroundColor: AppTheme.primary.withValues(alpha: .12),
                    color: nextIdx == null ? AppTheme.accent : AppTheme.primary,
                  ),
                ),
                if (widget.isMockMode && nextIdx != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _simulateNextArrival,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: const Text(
                        'Simular chegada',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<_ItineraryViewMode>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: AppTheme.primary,
                  selectedForegroundColor: Colors.white,
                  side: const BorderSide(color: AppTheme.cardBorder),
                ),
                segments: const [
                  ButtonSegment<_ItineraryViewMode>(
                    value: _ItineraryViewMode.map,
                    label: Text('Mapa'),
                    icon: Icon(Icons.map_outlined, size: 18),
                  ),
                  ButtonSegment<_ItineraryViewMode>(
                    value: _ItineraryViewMode.summary,
                    label: Text('Lista'),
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
                ? _buildMap(nextIdx)
                : _buildSummary(nextIdx),
          ),
        ],
      )),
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
        color: AppTheme.paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primary.withValues(alpha: .22)),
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
                    fontWeight: FontWeight.w600,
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
              TactileButton.tonalIcon(
                onPressed: loading
                    ? null
                    : () => onSelectTransport(TransportMode.transportePublico),
                icon: const Icon(Icons.directions_bus, size: 16),
                label: const Text('Ônibus / Metrô'),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
              TactileButton.tonalIcon(
                onPressed: loading
                    ? null
                    : () => onSelectTransport(TransportMode.carro),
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

class _RainBanner extends StatelessWidget {
  const _RainBanner({required this.probability, this.storm = false});

  final int? probability;
  final bool storm;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.pink,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.primary, width: 2),
        ),
        child: Row(
          children: [
            const Icon(Icons.umbrella_outlined,
                size: 22, color: AppTheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text:
                          '${storm ? 'Previsão de tempestade' : 'Previsão de chuva'}'
                          '${probability != null ? ' ($probability%)' : ''}. ',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const TextSpan(
                      text: 'Deixamos de fora os lugares ao ar livre.',
                    ),
                  ],
                ),
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.35,
                  color: AppTheme.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
