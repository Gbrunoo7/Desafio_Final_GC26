import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/feedback_service.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';
import '../widgets/top_notification.dart';
import 'itinerary_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.apiService,
    required this.feedbackService,
    required this.locationService,
    required this.isMockMode,
  });

  final ItineraryApiService apiService;
  final FeedbackService feedbackService;
  final LocationService locationService;
  final bool isMockMode;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<SavedItinerary> _history = [];
  Set<String> _likedIds = {};
  Set<String> _rejectedIds = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final history = await widget.feedbackService.loadItineraryHistory();
    final feedback = await widget.feedbackService.loadFeedback();
    if (!mounted) return;
    setState(() {
      _history = history;
      _likedIds = feedback.liked;
      _rejectedIds = feedback.rejected;
      _loading = false;
    });
  }

  PlaceVote _voteFor(String placeId) {
    if (_likedIds.contains(placeId)) return PlaceVote.liked;
    if (_rejectedIds.contains(placeId)) return PlaceVote.rejected;
    return PlaceVote.none;
  }

  Future<void> _setVote(String placeId, PlaceVote vote) async {
    final updated = await widget.feedbackService.setVote(placeId, vote);
    if (!mounted) return;
    setState(() {
      _likedIds = updated.liked;
      _rejectedIds = updated.rejected;
    });
    final message = switch (vote) {
      PlaceVote.liked => 'Curtida salva! Usaremos nos próximos roteiros.',
      PlaceVote.rejected =>
        'Marcado como "Não gostei". Este local será evitado.',
      PlaceVote.none => 'Avaliação removida.',
    };
    showTopNotification(context, message);
  }

  Future<void> _openItinerary(SavedItinerary item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ItineraryScreen(
          initialItinerary: item.itinerary,
          originalRequest: item.request,
          userLocation: item.userLocation,
          apiService: widget.apiService,
          feedbackService: widget.feedbackService,
          locationService: widget.locationService,
          startingLabel: item.startingLabel,
          savedId: item.id,
          createdAt: item.createdAt,
          initialVisitedIds: item.visitedStopIds,
          isMockMode: widget.isMockMode,
        ),
      ),
    );
    await _loadData();
  }

  Future<void> _deleteItem(SavedItinerary item) async {
    await widget.feedbackService.deleteItinerary(item.id);
    if (!mounted) return;
    setState(() {
      _history.removeWhere((e) => e.id == item.id);
    });
    showTopNotification(context, 'Roteiro removido do histórico.');
  }

  String _formatDateTime(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$d/$m • $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Meus roteiros'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _history.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.route_outlined,
                          size: 54,
                          color: AppTheme.mutedInk.withValues(alpha: 0.45),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Nenhum roteiro salvo ainda',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Os passeios que você gerar ficam salvos aqui no aparelho para acompanhar e avaliar depois.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: AppTheme.mutedInk,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  itemCount: _history.length,
                  itemBuilder: (context, index) {
                    final item = _history[index];
                    final visitedSet = item.visitedStopIds.toSet();
                    final total = item.itinerary.stops.length;
                    final visited = item.visitedCount;
                    final statusLabel = item.isCompleted
                        ? 'Concluído ✓'
                        : (visited > 0
                            ? '$visited de $total visitadas'
                            : '$total paradas');

                    return Card(
                      margin: const EdgeInsets.only(bottom: 14),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.displayTitle,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${_formatDateTime(item.createdAt)} • ${item.request.date}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.mutedInk,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: item.isCompleted
                                        ? const Color(0xFF1F7A3E)
                                            .withValues(alpha: 0.12)
                                        : AppTheme.primary
                                            .withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: item.isCompleted
                                          ? const Color(0xFF1F7A3E)
                                          : AppTheme.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 18, color: AppTheme.cardBorder),
                            // Lista compacta das paradas com avaliação rápida Gostei / Não gostei
                            for (final stop in item.itinerary.stops)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 3),
                                child: Row(
                                  children: [
                                    Icon(
                                      visitedSet.contains(stop.place.idOrigem)
                                          ? Icons.check_circle_rounded
                                          : Icons.radio_button_unchecked,
                                      size: 16,
                                      color: visitedSet
                                              .contains(stop.place.idOrigem)
                                          ? const Color(0xFF1F7A3E)
                                          : AppTheme.mutedInk,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        stop.place.nome,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.ink,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Gostei',
                                      visualDensity: VisualDensity.compact,
                                      constraints: const BoxConstraints(
                                        minWidth: 34,
                                        minHeight: 34,
                                      ),
                                      padding: EdgeInsets.zero,
                                      onPressed: () {
                                        final current =
                                            _voteFor(stop.place.idOrigem);
                                        _setVote(
                                          stop.place.idOrigem,
                                          current == PlaceVote.liked
                                              ? PlaceVote.none
                                              : PlaceVote.liked,
                                        );
                                      },
                                      icon: Icon(
                                        _voteFor(stop.place.idOrigem) ==
                                                PlaceVote.liked
                                            ? Icons.thumb_up_rounded
                                            : Icons.thumb_up_outlined,
                                        size: 17,
                                        color: _voteFor(stop.place.idOrigem) ==
                                                PlaceVote.liked
                                            ? const Color(0xFF1F7A3E)
                                            : AppTheme.mutedInk,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Não gostei',
                                      visualDensity: VisualDensity.compact,
                                      constraints: const BoxConstraints(
                                        minWidth: 34,
                                        minHeight: 34,
                                      ),
                                      padding: EdgeInsets.zero,
                                      onPressed: () {
                                        final current =
                                            _voteFor(stop.place.idOrigem);
                                        _setVote(
                                          stop.place.idOrigem,
                                          current == PlaceVote.rejected
                                              ? PlaceVote.none
                                              : PlaceVote.rejected,
                                        );
                                      },
                                      icon: Icon(
                                        _voteFor(stop.place.idOrigem) ==
                                                PlaceVote.rejected
                                            ? Icons.thumb_down_rounded
                                            : Icons.thumb_down_outlined,
                                        size: 17,
                                        color: _voteFor(stop.place.idOrigem) ==
                                                PlaceVote.rejected
                                            ? const Color(0xFFC0392B)
                                            : AppTheme.mutedInk,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                IconButton(
                                  tooltip: 'Remover do histórico',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => _deleteItem(item),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 19,
                                    color: AppTheme.mutedInk,
                                  ),
                                ),
                                const Spacer(),
                                FilledButton.tonalIcon(
                                  onPressed: () => _openItinerary(item),
                                  icon: const Icon(
                                    Icons.map_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    item.isCompleted
                                        ? 'Ver roteiro'
                                        : 'Acompanhar',
                                  ),
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

