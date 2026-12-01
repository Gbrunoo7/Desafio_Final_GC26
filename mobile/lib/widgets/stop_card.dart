import 'package:flutter/material.dart';

import '../models/itinerary.dart';
import '../services/feedback_service.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';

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

  String _costLabel() {
    if (stop.estimatedCost == null) return 'Preço n/i';
    if (stop.estimatedCost == 0) return 'Grátis';
    return 'R\$ ${stop.estimatedCost!.toStringAsFixed(0)}';
  }

  String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }

  IconData _transportIcon() {
    return switch (transport) {
      TransportMode.aPe => Icons.directions_walk,
      TransportMode.bicicleta => Icons.directions_bike,
      TransportMode.transportePublico => Icons.directions_bus,
      TransportMode.carro => Icons.directions_car,
      null => Icons.straighten,
    };
  }

  bool get _isLongWalkLeg {
    if (transport != TransportMode.aPe) return false;
    return stop.distanceFromPreviousKm > 2.5 || (stop.travelMinutes ?? 0) > 30;
  }

  String? _compactAccessibilityLabel() {
    final acc = stop.place.acessibilidade;
    if (acc.selo == 'confirmada') {
      return acc.temRampa == 'sim' ? 'Acessível • Rampa' : 'Acessível';
    }
    if (acc.selo == 'parcial') {
      return acc.temRampa == 'sim' ? 'Parcial • Rampa' : 'Acessib. parcial';
    }
    if (acc.temRampa == 'sim') return 'Com rampa';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final place = stop.place;
    final (_, catColor) = AppTheme.categoryStyle(place.categoria);
    final accLabel = _compactAccessibilityLabel();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Indicador leve de deslocamento antes da parada
        Padding(
          padding: const EdgeInsets.only(left: 13, bottom: 4, top: 2),
          child: Row(
            children: [
              Container(
                width: 2,
                height: 18,
                color: _isLongWalkLeg
                    ? Colors.amber.shade700
                    : AppTheme.cardBorder,
              ),
              const SizedBox(width: 12),
              Icon(
                _transportIcon(),
                size: 13,
                color: _isLongWalkLeg
                    ? Colors.amber.shade900
                    : AppTheme.mutedInk,
              ),
              const SizedBox(width: 4),
              Text(
                stop.travelMinutes != null
                    ? '${stop.travelMinutes} min • ${LocationService.formatDistance(stop.distanceFromPreviousKm)}'
                    : LocationService.formatDistance(
                        stop.distanceFromPreviousKm,
                      ),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _isLongWalkLeg
                      ? Colors.amber.shade900
                      : AppTheme.mutedInk,
                ),
              ),
            ],
          ),
        ),
        // Timeline + Card limpo
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 28,
                child: Column(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: isVisited ? const Color(0xFF1F7A3E) : catColor,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: isVisited
                          ? const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 15,
                            )
                          : Text(
                              '${index + 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                    ),
                    if (!isLast)
                      Expanded(
                        child: Container(
                          width: 2,
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          color: AppTheme.cardBorder,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onTapDetails,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (isVisited || isNextStop)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 3),
                                        child: Text(
                                          isVisited
                                              ? 'Visitada ✓'
                                              : 'Próxima parada',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: isVisited
                                                ? const Color(0xFF1F7A3E)
                                                : AppTheme.primary,
                                          ),
                                        ),
                                      ),
                                    Text(
                                      place.nome,
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.ink,
                                        height: 1.2,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${_capitalize(place.categoriaLabel)} • ${stop.visitMinutes} min • ${_costLabel()}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.mutedInk,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Ver no mapa',
                                visualDensity: VisualDensity.compact,
                                onPressed: onViewOnMap,
                                icon: const Icon(
                                  Icons.pin_drop_outlined,
                                  size: 19,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ],
                          ),
                          if (stop.justification != null &&
                              stop.justification!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              stop.justification!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                height: 1.35,
                                color: AppTheme.mutedInk,
                              ),
                            ),
                          ],
                          if (stop.sameVenue.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'No mesmo local: ${stop.sameVenue.map((p) => p.nome).join(', ')}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                                color: AppTheme.mutedInk,
                              ),
                            ),
                          ],
                          if (accLabel != null || place.tagsExtras.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (accLabel != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0E7C6B)
                                          .withValues(alpha: 0.10),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      accLabel,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0E7C6B),
                                      ),
                                    ),
                                  ),
                                for (final tag in place.tagsExtras.take(2))
                                  Text(
                                    '#${tag.replaceAll('_', ' ')}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.mutedInk,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                onPressed: onNavigate,
                                icon: const Icon(
                                  Icons.near_me_outlined,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Ir',
                                  style: TextStyle(fontSize: 12.5),
                                ),
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              TextButton.icon(
                                onPressed: isReplacing ? null : onReplace,
                                icon: isReplacing
                                    ? const SizedBox(
                                        width: 13,
                                        height: 13,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.swap_horiz, size: 16),
                                label: const Text(
                                  'Trocar',
                                  style: TextStyle(fontSize: 12.5),
                                ),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppTheme.primary,
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: 'Gostei',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => onVote(
                                  vote == PlaceVote.liked
                                      ? PlaceVote.none
                                      : PlaceVote.liked,
                                ),
                                icon: Icon(
                                  vote == PlaceVote.liked
                                      ? Icons.thumb_up_rounded
                                      : Icons.thumb_up_outlined,
                                  size: 18,
                                  color: vote == PlaceVote.liked
                                      ? const Color(0xFF1F7A3E)
                                      : AppTheme.mutedInk,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Não gostei',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => onVote(
                                  vote == PlaceVote.rejected
                                      ? PlaceVote.none
                                      : PlaceVote.rejected,
                                ),
                                icon: Icon(
                                  vote == PlaceVote.rejected
                                      ? Icons.thumb_down_rounded
                                      : Icons.thumb_down_outlined,
                                  size: 18,
                                  color: vote == PlaceVote.rejected
                                      ? const Color(0xFFC0392B)
                                      : AppTheme.mutedInk,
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
          ),
        ),
      ],
    );
  }
}
