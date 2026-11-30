import 'package:flutter/material.dart';

import '../models/place.dart';

class AccessibilityBadge extends StatelessWidget {
  const AccessibilityBadge({
    super.key,
    required this.accessibility,
    this.compact = false,
  });

  final AccessibilityInfo accessibility;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (accessibility.selo) {
      'confirmada' => (
          compact ? 'Acessível' : 'Acessibilidade confirmada',
          const Color(0xFF0E7C6B),
          Icons.accessible_forward,
        ),
      'parcial' => (
          compact ? 'Parcialmente acessível' : 'Acessibilidade parcial',
          const Color(0xFFB76E00),
          Icons.accessible,
        ),
      _ => (
          'Acessibilidade não informada',
          const Color(0xFF60727A),
          Icons.help_outline,
        ),
    };

    final rampLabel = switch (accessibility.temRampa) {
      'sim' => 'Rampa',
      'nao' => 'Sem rampa',
      _ => null,
    };

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        _Pill(
          icon: icon,
          label: label,
          color: color,
        ),
        if (rampLabel != null)
          _Pill(
            icon: accessibility.temRampa == 'sim'
                ? Icons.check_circle_outline
                : Icons.warning_amber_rounded,
            label: rampLabel,
            color: accessibility.temRampa == 'sim'
                ? const Color(0xFF1F7A3E)
                : const Color(0xFFC0392B),
          ),
        if (!compact)
          for (final item in accessibility.outrosItens)
            _Pill(
              icon: Icons.verified_outlined,
              label: item.replaceAll('_', ' '),
              color: const Color(0xFF4755B8),
            ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
