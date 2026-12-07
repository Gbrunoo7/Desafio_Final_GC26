import 'tactile_button.dart';
import 'package:flutter/material.dart';

import '../models/itinerary.dart';
import '../services/feedback_service.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';

enum _StopAction { map, visited }

/// Uma parada do roteiro.
///
/// Antes da visita: o que importa para decidir e chegar (por que este lugar, tempo, custo)
/// e duas ações, "Como chegar" e "Trocar". Tocar no nome abre os detalhes.
/// Depois da visita: vira uma linha com "Gostou?", porque só aí dá para avaliar.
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
    this.onMarkVisited,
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
  final VoidCallback? onMarkVisited;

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

  @override
  Widget build(BuildContext context) {
    final longWalk = transport == TransportMode.aPe &&
        (stop.distanceFromPreviousKm > 2.5 || (stop.travelMinutes ?? 0) > 30);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 10, left: 4),
            child: Row(
              children: [
                Icon(
                  _transportIcon,
                  size: 16,
                  color: longWalk ? AppTheme.accentText : AppTheme.mutedInk,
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
                      color: longWalk ? AppTheme.accentText : AppTheme.mutedInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
          isVisited ? _buildVisited() : _buildPending(),
          if (isLast) const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _numberBadge({required bool strong}) {
    return Semantics(
      label: 'Parada ${index + 1}${isVisited ? ', visitada' : ''}',
      excludeSemantics: true,
      child: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isVisited
              ? AppTheme.primary
              : strong
                  ? AppTheme.accent
                  : AppTheme.pink,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppTheme.primary, width: 2),
        ),
        child: isVisited
            ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
            : Text(
                '${index + 1}'.padLeft(2, '0'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primary,
                ),
              ),
      ),
    );
  }

  Widget _buildVisited() {
    final place = stop.place;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: AppTheme.primary.withValues(alpha: .25), width: 2),
      ),
      child: Row(
        children: [
          _numberBadge(strong: false),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: onTapDetails,
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  place.nome,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.mutedInk,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          const Text(
            'Gostou?',
            style: TextStyle(fontSize: 14, color: AppTheme.mutedInk),
          ),
          _VoteButton(
            tooltip: 'Gostei',
            icon: Icons.thumb_up_outlined,
            selectedIcon: Icons.thumb_up_rounded,
            selected: vote == PlaceVote.liked,
            onPressed: isReplacing
                ? null
                : () => onVote(
                      vote == PlaceVote.liked
                          ? PlaceVote.none
                          : PlaceVote.liked,
                    ),
          ),
          _VoteButton(
            tooltip: 'Não gostei',
            icon: Icons.thumb_down_outlined,
            selectedIcon: Icons.thumb_down_rounded,
            selected: vote == PlaceVote.rejected,
            onPressed: isReplacing
                ? null
                : () => onVote(
                      vote == PlaceVote.rejected
                          ? PlaceVote.none
                          : PlaceVote.rejected,
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildPending() {
    final place = stop.place;
    final justification = stop.justification?.trim() ?? '';
    final accessibility = switch (place.acessibilidade.selo) {
      'confirmada' => 'Acessível',
      'parcial' => 'Acessibilidade parcial',
      _ => null,
    };
    final meta = [
      '${stop.visitMinutes} min',
      _cost,
      if (accessibility != null) accessibility,
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.primary, width: 2),
        boxShadow: isNextStop
            ? const [BoxShadow(color: AppTheme.primary, offset: Offset(0, 4))]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _numberBadge(strong: isNextStop),
              if (isNextStop) ...[
                const SizedBox(width: 10),
                const Text(
                  'PRÓXIMA PARADA',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .8,
                    color: AppTheme.accentText,
                  ),
                ),
              ],
              const Spacer(),
              PopupMenuButton<_StopAction>(
                tooltip: 'Mais opções da parada ${index + 1}',
                icon: const Icon(Icons.more_horiz, color: AppTheme.mutedInk),
                onSelected: (action) => switch (action) {
                  _StopAction.map => onViewOnMap(),
                  _StopAction.visited => onMarkVisited?.call(),
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: _StopAction.map,
                    child: Text('Ver no mapa'),
                  ),
                  if (onMarkVisited != null)
                    const PopupMenuItem(
                      value: _StopAction.visited,
                      child: Text('Já visitei'),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: onTapDetails,
            borderRadius: BorderRadius.circular(4),
            child: Semantics(
              button: true,
              hint: 'Abre os detalhes',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  place.nome,
                  style: AppTheme.display(26).copyWith(height: 1.1),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final tag in {
              place.categoriaLabel,
              place.ambienteLabel,
              ...place.tagsVisiveis.take(2),
            })
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.sky.withValues(alpha: .45),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  tag.isEmpty ? tag : tag[0].toUpperCase() + tag.substring(1),
                  style: const TextStyle(fontSize: 13, color: AppTheme.primary),
                ),
              ),
          ]),
          if (justification.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'POR QUE ESTE LUGAR',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: .8,
                      color: AppTheme.mutedInk,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    justification,
                    style: const TextStyle(fontSize: 15, height: 1.45),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            meta,
            style: const TextStyle(fontSize: 14, color: AppTheme.mutedInk),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TactileButton.icon(
                  onPressed: onNavigate,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.sky,
                    foregroundColor: AppTheme.primary,
                  ),
                  icon: const Icon(Icons.near_me_outlined, size: 18),
                  label: const Text('Como chegar'),
                ),
              ),
              const SizedBox(width: 10),
              TactileOutlinedButton.icon(
                onPressed: isReplacing ? null : onReplace,
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.primary,
                ),
                icon: isReplacing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.swap_horiz, size: 18),
                label: Text(isReplacing ? 'Trocando…' : 'Trocar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VoteButton extends StatelessWidget {
  const _VoteButton({
    required this.tooltip,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      isSelected: selected,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: selected ? AppTheme.sky : Colors.white,
        side: const BorderSide(color: AppTheme.primary, width: 2),
        minimumSize: const Size(44, 44),
      ),
      icon: Icon(icon, size: 18, color: AppTheme.primary),
      selectedIcon: Icon(selectedIcon, size: 18, color: AppTheme.primary),
    );
  }
}
