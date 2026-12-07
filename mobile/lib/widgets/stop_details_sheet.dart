import 'tactile_button.dart';
import 'package:flutter/material.dart';

import '../models/itinerary.dart';
import '../services/location_service.dart';
import '../services/navigation_service.dart';
import '../theme/app_theme.dart';
import 'accessibility_badge.dart';

class StopDetailsSheet extends StatelessWidget {
  const StopDetailsSheet({
    super.key,
    required this.index,
    required this.stop,
    required this.distanceFromUserKm,
    required this.onOpenMaps,
    required this.onOpenWaze,
  });

  final int index;
  final ItineraryStop stop;
  final double distanceFromUserKm;
  final VoidCallback onOpenMaps;
  final VoidCallback onOpenWaze;

  static const _dayLabels = {
    'seg': 'Seg',
    'ter': 'Ter',
    'qua': 'Qua',
    'qui': 'Qui',
    'sex': 'Sex',
    'sab': 'Sáb',
    'dom': 'Dom',
  };

  @override
  Widget build(BuildContext context) {
    final place = stop.place;
    final (catIcon, catColor) = AppTheme.categoryStyle(place.categoria);
    final schedule = place.horarioFuncionamento;

    return DraggableScrollableSheet(
      initialChildSize: 0.62,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: catColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(catIcon, color: catColor, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Parada ${index + 1} • ${place.categoriaLabel.toUpperCase()}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: catColor,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(place.nome, style: AppTheme.display(26)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (place.descricao != null &&
                place.descricao!.trim().isNotEmpty) ...[
              Text(
                place.descricao!,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (stop.justification != null &&
                stop.justification!.trim().isNotEmpty) ...[
              const Text(
                'Por que esta parada',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Text(
                stop.justification!,
                style: const TextStyle(height: 1.5, color: AppTheme.mutedInk),
              ),
              const SizedBox(height: 16),
            ],
            if (stop.sameVenue.isNotEmpty) ...[
              Text(
                'No mesmo local: ${stop.sameVenue.map((p) => p.nome).join(', ')}',
                style: const TextStyle(height: 1.5, color: AppTheme.mutedInk),
              ),
              const SizedBox(height: 16),
            ],
            _DetailRow(
              icon: Icons.place_outlined,
              title: 'Endereço',
              value: place.endereco,
            ),
            _DetailRow(
              icon: Icons.near_me_outlined,
              title: 'Distância',
              value:
                  '${LocationService.formatDistance(distanceFromUserKm)} da sua posição • ${place.ambienteLabel}',
            ),
            _DetailRow(
              icon: Icons.schedule_outlined,
              title: 'Duração sugerida',
              value: '${stop.visitMinutes} minutos de visita',
            ),
            if (schedule.textoOriginal != null &&
                schedule.textoOriginal!.trim().isNotEmpty)
              _DetailRow(
                icon: Icons.access_time,
                title: 'Horário de funcionamento',
                value: schedule.textoOriginal!,
              )
            else if (schedule.dias != null && schedule.dias!.isNotEmpty)
              _DetailRow(
                icon: Icons.access_time,
                title: 'Horários',
                value: schedule.dias!.entries
                    .map(
                      (e) =>
                          '${_dayLabels[e.key] ?? e.key}: ${e.value ?? "Fechado"}',
                    )
                    .join(' • '),
              ),
            const SizedBox(height: 12),
            const Text(
              'Acessibilidade',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 8),
            AccessibilityBadge(accessibility: place.acessibilidade),
            if (place.tagsExtras.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'Tags',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: place.tagsExtras
                    .map(
                      (tag) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.background,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppTheme.cardBorder),
                        ),
                        child: Text(
                          '#${tag.replaceAll('_', ' ')}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.mutedInk,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: TactileButton.icon(
                    onPressed: onOpenMaps,
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text('Google Maps'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TactileOutlinedButton.icon(
                    onPressed: onOpenWaze,
                    icon: const Icon(Icons.navigation_outlined, size: 18),
                    label: const Text('Waze'),
                  ),
                ),
              ],
            ),
            if (place.linkOrigem != null &&
                place.linkOrigem!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () =>
                    NavigationService.openExternalLink(place.linkOrigem!),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('Abrir página oficial do local'),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppTheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.mutedInk,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: const TextStyle(fontSize: 13.5, color: AppTheme.ink),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
