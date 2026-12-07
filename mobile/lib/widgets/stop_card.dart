import 'tactile_button.dart';
import 'package:flutter/material.dart';

import '../models/itinerary.dart';
import '../services/feedback_service.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';

enum _StopAction { map, like, reject }

class StopCard extends StatelessWidget {
  const StopCard({
    super.key,
    required this.index,
    required this.isLast,
    required this.stop,
    required this.distanceFromUserKm,
    required this.transport,
    required this.vote,
    required this.isReplacing,
    required this.onTapDetails,
    required this.onReplace,
    required this.onVote,
    required this.onNavigate,
    required this.onViewOnMap,
    this.isVisited = false,
    this.isNextStop = false,
  });

  final int index;
  final bool isLast;
  final ItineraryStop stop;
  final double distanceFromUserKm;
  final TransportMode? transport;
  final PlaceVote vote;
  final bool isReplacing;
  final bool isVisited;
  final bool isNextStop;
  final VoidCallback onTapDetails;
  final VoidCallback onReplace;
  final ValueChanged<PlaceVote> onVote;
  final VoidCallback onNavigate;
  final VoidCallback onViewOnMap;

  String get _cost {
    final cost = stop.estimatedCost;
    if (cost == null) return 'Preço a confirmar';
    if (cost == 0) return 'Gratuito';
    return 'R\$ ${cost.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  IconData get _transportIcon => switch (transport) {
        TransportMode.aPe => Icons.directions_walk,
        TransportMode.bicicleta => Icons.directions_bike,
        TransportMode.transportePublico => Icons.directions_bus_outlined,
        TransportMode.carro => Icons.directions_car_outlined,
        null => Icons.route_outlined,
      };

  void _selectAction(_StopAction action) {
    switch (action) {
      case _StopAction.map:
        onViewOnMap();
        break;
      case _StopAction.like:
        onVote(vote == PlaceVote.liked ? PlaceVote.none : PlaceVote.liked);
        break;
      case _StopAction.reject:
        onVote(
          vote == PlaceVote.rejected ? PlaceVote.none : PlaceVote.rejected,
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final place = stop.place;
    final longWalk = transport == TransportMode.aPe &&
        (stop.distanceFromPreviousKm > 2.5 || (stop.travelMinutes ?? 0) > 30);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 12, left: 42),
            child: Row(
              children: [
                Icon(
                  _transportIcon,
                  size: 16,
                  color: longWalk ? AppTheme.accent : AppTheme.mutedInk,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${stop.travelMinutes != null ? '${stop.travelMinutes} min · ' : ''}'
                    '${LocationService.formatDistance(stop.distanceFromPreviousKm)}'
                    '${index == 0 ? ' da saída' : ' da parada anterior'}',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: longWalk
                          ? AppTheme.accent
                          : AppTheme.mutedInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                label: 'Parada ${index + 1}${isVisited ? ', visitada' : ''}',
                child: Container(
                  width: 32,
                  height: 38,
                  margin: const EdgeInsets.only(top: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isNextStop || isVisited
                        ? AppTheme.primary
                        : AppTheme.pink,
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(
                      color: isNextStop || isVisited
                          ? AppTheme.primary
                          : AppTheme.cardBorder,
                    ),
                  ),
                  child: isVisited
                      ? const Icon(Icons.check, size: 17, color: Colors.white)
                      : Text(
                          '${index + 1}'.padLeft(2, '0'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color:
                                isNextStop ? Colors.white : AppTheme.mutedInk,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isVisited
                          ? 'Visitada'
                          : isNextStop
                              ? 'Próxima parada'
                              : place.categoriaLabel,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: isNextStop || isVisited
                            ? AppTheme.primary
                            : AppTheme.mutedInk,
                      ),
                    ),
                    const SizedBox(height: 5),
                    InkWell(
                      onTap: onTapDetails,
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(place.nome,
                            style: const TextStyle(
                                fontFamily: 'LilitaOne',
                                fontSize: 24,
                                height: 1.15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.primary)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final tag in {
                        place.categoriaLabel,
                        place.ambienteLabel,
                        ...place.tagsVisiveis.take(2)
                      })
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                              color: AppTheme.sky.withValues(alpha: .5),
                              borderRadius: BorderRadius.circular(6)),
                          child: Text(tag.replaceAll('_', ' '),
                              style: const TextStyle(
                                  fontSize: 12, color: AppTheme.primary)),
                        ),
                    ]),
                    if (stop.justification != null &&
                        stop.justification!.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        stop.justification!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Text(
                      '${stop.visitMinutes} min de visita · $_cost',
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.5,
                        color: AppTheme.mutedInk,
                      ),
                    ),
                    if (place.acessibilidade.selo == 'confirmada' ||
                        place.acessibilidade.selo == 'parcial') ...[
                      const SizedBox(height: 6),
                      Text(
                        place.acessibilidade.selo == 'confirmada'
                            ? 'Acessibilidade confirmada'
                            : 'Acessibilidade parcial',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                        isVisited
                            ? 'Como foi a visita?'
                            : 'O que achou deste lugar?',
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                    Wrap(spacing: 8, children: [
                      FilterChip(
                        label: const Text('Gostei'),
                        avatar: const Icon(Icons.thumb_up_outlined, size: 16),
                        selected: vote == PlaceVote.liked,
                        onSelected: isReplacing
                            ? null
                            : (selected) => onVote(
                                selected ? PlaceVote.liked : PlaceVote.none),
                      ),
                      FilterChip(
                        label: const Text('Não gostei'),
                        avatar: const Icon(Icons.thumb_down_outlined, size: 16),
                        selected: vote == PlaceVote.rejected,
                        onSelected: isReplacing
                            ? null
                            : (selected) => onVote(
                                selected ? PlaceVote.rejected : PlaceVote.none),
                      ),
                    ]),
                    if (vote != PlaceVote.none) ...[
                      const SizedBox(height: 6),
                      Text(
                        vote == PlaceVote.liked
                            ? 'Você gostou deste lugar'
                            : 'Você não gostou deste lugar',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.primary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TactileOutlinedButton.icon(
                          onPressed: onNavigate,
                          icon: const Icon(Icons.near_me_outlined, size: 16),
                          label: const Text('Como chegar'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.primary,
                          ),
                        ),
                        TextButton(
                          onPressed: onTapDetails,
                          child: const Text('Detalhes'),
                        ),
                        TextButton.icon(
                          onPressed: isReplacing ? null : onReplace,
                          icon: isReplacing
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.swap_horiz, size: 17),
                          label: Text(isReplacing ? 'Trocando…' : 'Trocar'),
                        ),
                        PopupMenuButton<_StopAction>(
                          tooltip: 'Mais opções da parada ${index + 1}',
                          icon: const Icon(
                            Icons.more_horiz,
                            color: AppTheme.mutedInk,
                          ),
                          onSelected: _selectAction,
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: _StopAction.map,
                              child: Text('Ver no mapa'),
                            ),
                            CheckedPopupMenuItem(
                              value: _StopAction.like,
                              checked: vote == PlaceVote.liked,
                              child: const Text('Gostei'),
                            ),
                            CheckedPopupMenuItem(
                              value: _StopAction.reject,
                              checked: vote == PlaceVote.rejected,
                              child: const Text('Não gostei'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (!isLast) const Divider(height: 1, indent: 42),
        ],
      ),
    );
  }
}
