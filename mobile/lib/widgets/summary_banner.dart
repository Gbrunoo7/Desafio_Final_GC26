import 'package:flutter/material.dart';

import '../models/itinerary.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';
import 'editorial_widgets.dart';

class SummaryBanner extends StatelessWidget {
  const SummaryBanner({
    super.key,
    required this.itinerary,
    this.startingLabel,
    this.date,
  });

  final ItineraryResponse itinerary;
  final String? startingLabel;
  final String? date;

  /// Custo numa linha só: "Gratuito", "R$ 30,00", "R$ 30,00 + 1 a confirmar" ou
  /// "A confirmar" (antes eram "Custo parcial: A confirmar" e "Há preços a confirmar").
  static String costLabel(ItineraryResponse itinerary) {
    final unknown = itinerary.costUnknownStops;
    if (itinerary.estimatedCost == 0) {
      return unknown > 0 ? 'A confirmar' : 'Gratuito';
    }
    final known =
        'R\$ ${itinerary.estimatedCost.toStringAsFixed(2).replaceAll('.', ',')}';
    return unknown > 0 ? '$known + $unknown a confirmar' : known;
  }

  static String durationLabel(int minutes) {
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (hours == 0) return '$rest min';
    return rest == 0 ? '$hours h' : '$hours h $rest min';
  }

  String _formatCost() => costLabel(itinerary);

  String _duration(int minutes) => durationLabel(minutes);

  void _showNotes(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .75,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Sobre as estimativas',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fechar detalhes',
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${_duration(itinerary.visitMinutes)} de visitas'
                  '${itinerary.travelMinutes != null ? ' e ${_duration(itinerary.travelMinutes!)} de deslocamento.' : '. Tempo de deslocamento não informado.'}',
                  style: const TextStyle(height: 1.5),
                ),
                if (itinerary.costUnknownStops > 0) ...[
                  const SizedBox(height: 12),
                  Text(
                    '${itinerary.costUnknownStops} parada(s) sem preço informado. '
                    'O custo exibido considera apenas os valores conhecidos.',
                    style: const TextStyle(height: 1.5),
                  ),
                ],
                for (final note in itinerary.notes) ...[
                  const SizedBox(height: 12),
                  Text(
                    note,
                    style: const TextStyle(
                      height: 1.5,
                      color: AppTheme.mutedInk,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? get _dateLabel {
    final value = date == null ? null : DateTime.tryParse(date!);
    if (value == null) return null;
    const months = [
      'JAN',
      'FEV',
      'MAR',
      'ABR',
      'MAI',
      'JUN',
      'JUL',
      'AGO',
      'SET',
      'OUT',
      'NOV',
      'DEZ',
    ];
    return '${value.day.toString().padLeft(2, '0')} ${months[value.month - 1]} ${value.year}';
  }

  @override
  Widget build(BuildContext context) {
    final weather = itinerary.weather;
    final metrics = <(String, String)>[
      (
        'Duração${itinerary.travelMinutes == null ? ' das visitas' : ' estimada'}',
        _duration(itinerary.estimatedMinutes),
      ),
      ('Percurso', LocationService.formatDistance(itinerary.totalDistanceKm)),
      (
        'Custo estimado',
        _formatCost(),
      ),
    ];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.paper,
        border: Border.all(color: AppTheme.primary, width: 1.5),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
              color: Color(0x33191919), blurRadius: 12, offset: Offset(3, 7)),
          BoxShadow(
              color: AppTheme.primary, blurRadius: 0, offset: Offset(4, 5)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            color: AppTheme.primary,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 10,
              runSpacing: 6,
              children: [
                const PrintLabel('Resumo do passeio', color: AppTheme.paper),
                if (_dateLabel != null)
                  PrintLabel(_dateLabel!, color: AppTheme.paper),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Um dia bem\naproveitado.', style: AppTheme.display(34)),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    PaperStamp(
                      '${itinerary.stops.length} PARADAS',
                      angle: 0,
                    ),
                    if (itinerary.transport != null)
                      PaperStamp(
                        itinerary.transport!.label,
                        color: AppTheme.sky,
                        angle: 0,
                      ),
                  ],
                ),
                if (startingLabel != null &&
                    startingLabel!.trim().isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const PrintLabel('Ponto de partida'),
                  const SizedBox(height: 6),
                  Text(
                    startingLabel!,
                    style: const TextStyle(
                      height: 1.4,
                      fontSize: 14,
                      color: AppTheme.ink,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Perforation(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked = constraints.maxWidth < 340 ||
                    MediaQuery.textScalerOf(context).scale(14) > 20;
                if (stacked) {
                  return Column(
                    children: [
                      for (final metric in metrics)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  metric.$1,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    height: 1.8,
                                    color: AppTheme.mutedInk,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  metric.$2,
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                      fontFamily: 'Atkinson',
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                      height: 1.2,
                                      color: AppTheme.primary),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final metric in metrics)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                metric.$1,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: AppTheme.mutedInk,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(metric.$2,
                                  style: const TextStyle(
                                      fontFamily: 'Atkinson',
                                      fontSize: 24,
                                      fontWeight: FontWeight.w700,
                                      height: 1.2,
                                      color: AppTheme.primary)),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const Perforation(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  !weather.available
                      ? Icons.cloud_off_outlined
                      : weather.isRainy
                          ? Icons.umbrella_outlined
                          : Icons.wb_sunny_outlined,
                  size: 20,
                  color: AppTheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    weather.summaryLabel,
                    style: const TextStyle(fontSize: 14, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _showNotes(context),
                child: const Text('Ver detalhes das estimativas'),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const CheckerStrip(height: 12),
        ],
      ),
    );
  }
}
