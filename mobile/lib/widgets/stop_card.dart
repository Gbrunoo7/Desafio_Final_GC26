import 'package:flutter/material.dart';

import '../models/itinerary.dart';
import '../services/feedback_service.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';
import 'accessibility_badge.dart';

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
    required this.onOpenMaps,
    required this.onOpenWaze,
    required this.onViewOnMap,
  });

  final int index;
  final bool isLast;
  final ItineraryStop stop;
  final double distanceFromUserKm;
  final TransportMode? transport;
  final PlaceVote vote;
  final bool isReplacing;
  final VoidCallback onTapDetails;
  final VoidCallback onReplace;
  final ValueChanged<PlaceVote> onVote;
  final VoidCallback onOpenMaps;
  final VoidCallback onOpenWaze;
  final VoidCallback onViewOnMap;

  String _costLabel() {
    if (stop.estimatedCost == null) return 'Preço n/i';
    if (stop.estimatedCost == 0) return 'Grátis';
    return 'R\$ ${stop.estimatedCost!.toStringAsFixed(0)}';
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

  @override
  Widget build(BuildContext context) {
    final place = stop.place;
    final (catIcon, catColor) = AppTheme.categoryStyle(place.categoria);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Indicador do trecho de deslocamento antes desta parada
        Padding(
          padding: const EdgeInsets.only(left: 14, bottom: 6, top: 2),
          child: Row(
            children: [
              Container(
                width: 2,
                height: 22,
                color: _isLongWalkLeg
                    ? Colors.amber.shade700
                    : AppTheme.cardBorder,
              ),
              const SizedBox(width: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: _isLongWalkLeg
                      ? Colors.amber.shade50
                      : Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: _isLongWalkLeg
                        ? Colors.amber.shade400
                        : AppTheme.cardBorder,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _transportIcon(),
                      size: 13,
                      color: _isLongWalkLeg
                          ? Colors.amber.shade900
                          : AppTheme.mutedInk,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      stop.travelMinutes != null
                          ? '${index == 0 ? "Saída → " : ""}${stop.travelMinutes} min • ${LocationService.formatDistance(stop.distanceFromPreviousKm)}'
                          : '${index == 0 ? "A " : "+"}${LocationService.formatDistance(stop.distanceFromPreviousKm)}',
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
            ],
          ),
        ),
        // Linha da timeline + Card
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Trilho lateral numerado
              SizedBox(
                width: 30,
                child: Column(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: catColor,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: catColor.withValues(alpha: 0.28),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${index + 1}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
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
              // Card da parada
              Expanded(
                child: Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onTapDetails,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: catColor.withValues(alpha: 0.11),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(catIcon, color: catColor, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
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
                                      '${place.categoriaLabel.toUpperCase()} • ${place.ambienteLabel}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: catColor,
                                        letterSpacing: 0.3,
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
                                  size: 20,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ],
                          ),
                          if (stop.justification != null &&
                              stop.justification!.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.background,
                                borderRadius: BorderRadius.circular(10),
                                border: Border(
                                  left: BorderSide(
                                    color: catColor.withValues(alpha: 0.7),
                                    width: 3,
                                  ),
                                ),
                              ),
                              child: Text(
                                stop.justification!,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.35,
                                  color: AppTheme.ink,
                                ),
                              ),
                            ),
                          ],
                          if (stop.sameVenue.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(
                                  Icons.layers_outlined,
                                  size: 14,
                                  color: AppTheme.mutedInk,
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    'No mesmo local: ${stop.sameVenue.map((p) => p.nome).join(', ')}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                      color: AppTheme.mutedInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              _MetaItem(
                                icon: Icons.schedule_outlined,
                                text: '${stop.visitMinutes} min',
                              ),
                              _MetaItem(
                                icon: Icons.payments_outlined,
                                text: _costLabel(),
                              ),
                              _MetaItem(
                                icon: Icons.near_me_outlined,
                                text: LocationService.formatDistance(
                                  distanceFromUserKm,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          AccessibilityBadge(
                            accessibility: place.acessibilidade,
                            compact: true,
                          ),
                          if (place.tagsExtras.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: place.tagsExtras.take(4).map((tag) {
                                return Text(
                                  '#${tag.replaceAll('_', ' ')}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppTheme.mutedInk,
                                    fontWeight: FontWeight.w500,
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                          const Divider(height: 20, color: AppTheme.cardBorder),
                          Row(
                            children: [
                              Expanded(
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _SmallActionButton(
                                      icon: Icons.map_outlined,
                                      label: 'Maps',
                                      onPressed: onOpenMaps,
                                    ),
                                    _SmallActionButton(
                                      icon: Icons.navigation_outlined,
                                      label: 'Waze',
                                      onPressed: onOpenWaze,
                                    ),
                                    FilledButton.tonalIcon(
                                      onPressed: isReplacing ? null : onReplace,
                                      icon: isReplacing
                                          ? const SizedBox(
                                              width: 13,
                                              height: 13,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.swap_horiz,
                                              size: 16,
                                            ),
                                      label: const Text('Trocar'),
                                      style: FilledButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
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
                                  size: 19,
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
                                  size: 19,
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

class _MetaItem extends StatelessWidget {
  const _MetaItem({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppTheme.mutedInk),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.mutedInk,
          ),
        ),
      ],
    );
  }
}

class _SmallActionButton extends StatelessWidget {
  const _SmallActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 15),
      label: Text(label, style: const TextStyle(fontSize: 12.5)),
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
    );
  }
}
