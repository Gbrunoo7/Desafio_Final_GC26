import 'package:flutter/material.dart';

import '../models/itinerary.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';

class SummaryBanner extends StatelessWidget {
  const SummaryBanner({
    super.key,
    required this.itinerary,
    this.startingLabel,
  });

  final ItineraryResponse itinerary;
  final String? startingLabel;

  String _formatCost() {
    final base = itinerary.estimatedCost == 0 && itinerary.costUnknownStops == 0
        ? 'Gratuito'
        : 'R\$ ${itinerary.estimatedCost.toStringAsFixed(0)}';
    if (itinerary.costUnknownStops > 0) {
      return '$base*';
    }
    return base;
  }

  String _formatDuration(int minutes) {
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    if (hours == 0) return '${mins}min';
    if (mins == 0) return '${hours}h';
    return '${hours}h ${mins}min';
  }

  void _showNotesSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Detalhes das estimativas',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 12),
            if (startingLabel != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Saída: $startingLabel${itinerary.transport != null ? ' • ${itinerary.transport!.label}' : ''}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.ink,
                  ),
                ),
              ),
            for (final note in itinerary.notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.info_outline,
                        size: 16,
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        note,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.4,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final weather = itinerary.weather;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Linha 1: 3 métricas essenciais
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    label: itinerary.costUnknownStops > 0
                        ? 'Custo (*parcial)'
                        : 'Custo',
                    value: _formatCost(),
                  ),
                ),
                _Divider(),
                Expanded(
                  child: _Metric(
                    label: itinerary.travelMinutes != null ? 'Tempo' : 'Visitas',
                    value: _formatDuration(itinerary.estimatedMinutes),
                  ),
                ),
                _Divider(),
                Expanded(
                  child: _Metric(
                    label: 'Percurso',
                    value: LocationService.formatDistance(
                      itinerary.totalDistanceKm,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 18, color: AppTheme.cardBorder),
            // Linha 2: Clima resumido + ícone discreto para avisos (notes)
            Row(
              children: [
                Icon(
                  weather.available
                      ? (weather.isRainy ? Icons.umbrella : Icons.wb_sunny_outlined)
                      : Icons.cloud_off_outlined,
                  size: 16,
                  color: AppTheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    weather.summaryLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.mutedInk,
                    ),
                  ),
                ),
                if (itinerary.notes.isNotEmpty)
                  IconButton(
                    tooltip: 'Ver avisos das estimativas',
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: () => _showNotesSheet(context),
                    icon: const Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: AppTheme.mutedInk,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: AppTheme.cardBorder,
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppTheme.mutedInk,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppTheme.ink,
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
