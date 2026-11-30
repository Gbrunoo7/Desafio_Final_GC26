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
      return '$base + ${itinerary.costUnknownStops} s/ preço';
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

  @override
  Widget build(BuildContext context) {
    final weather = itinerary.weather;

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.primary, AppTheme.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  weather.available
                      ? (weather.isRainy ? Icons.umbrella : Icons.wb_sunny)
                      : Icons.cloud_off,
                  size: 18,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      weather.summaryLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    if (startingLabel != null)
                      Text(
                        'Saída: $startingLabel${itinerary.transport != null ? ' • ${itinerary.transport!.label}' : ''}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  itinerary.selectionMethod == 'ia' ? 'IA' : 'Regras',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _Metric(
                    label: 'Custo',
                    value: _formatCost(),
                  ),
                ),
                _Divider(),
                Expanded(
                  child: _Metric(
                    label: itinerary.travelMinutes != null
                        ? 'Total est.'
                        : 'Visitas',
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
          ),
          if (itinerary.notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final note in itinerary.notes)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 14,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        note,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.90),
                          fontSize: 11.5,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: Colors.white.withValues(alpha: 0.22),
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
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
