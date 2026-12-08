import 'dart:math' as math;

import 'package:flutter/material.dart';

class AppTheme {
  static const Color primary = Color(0xFF202020);
  static const Color primaryLight = Color(0xFFE84060);
  static const Color accent = Color(0xFFE84060);
  static const Color background = Color(0xFFF8F6F2);
  static const Color cardBorder = Color(0xFF202020);
  static const Color ink = Color(0xFF202020);
  /// Texto secundário: cinza com contraste 6:1 sobre o fundo (antes era igual a [ink] e a
  /// tela não tinha hierarquia).
  static const Color mutedInk = Color(0xFF5C5C5C);

  /// Versão escura de [accent] para texto pequeno (o rosa puro não passa no contraste 4,5:1).
  static const Color accentText = Color(0xFFC2183A);

  static const Color pink = Color(0xFFD6C5E9);
  static const Color sky = Color(0xFF50C4C2);
  static const Color paper = Color(0xFFF8F6F2);
  static const Color rose = Color(0xFFD6C5E9);

  static const Color coral = Color(0xFFE84060);
  static const Color gold = Color(0xFFD6C5E9);

  static TextStyle display(double size, {Color color = primary}) => TextStyle(
        fontFamily: 'LilitaOne',
        fontWeight: FontWeight.w400,
        fontSize: size,
        height: 1.05,
        letterSpacing: -size * .025,
        color: color,
      );

  static ThemeData build() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: accent,
      primary: primary,
      secondary: accent,
      secondaryContainer: pink,
      onSecondaryContainer: ink,
      primaryContainer: sky,
      onPrimaryContainer: primary,
      surface: paper,
      onPrimary: paper,
      onSurface: ink,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      splashFactory: InkRipple.splashFactory,
      splashColor: primary.withValues(alpha: 0.08),
      highlightColor: primary.withValues(alpha: 0.05),
      hoverColor: primary.withValues(alpha: 0.04),
      focusColor: primary.withValues(alpha: 0.06),
      fontFamily: 'Atkinson',
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      dividerColor: cardBorder,
      textTheme: ThemeData.light().textTheme.apply(
            fontFamily: 'Atkinson',
            bodyColor: ink,
            displayColor: ink,
          ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: paper,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: primary, width: 2)),
        subHeaderForegroundColor: ink,
        headerBackgroundColor: primary,
        headerForegroundColor: paper,
        headerHeadlineStyle: const TextStyle(
            fontFamily: 'LilitaOne', fontSize: 28, fontWeight: FontWeight.w400),
        headerHelpStyle: const TextStyle(
            fontFamily: 'Atkinson', fontSize: 15, fontWeight: FontWeight.w700),
        weekdayStyle: const TextStyle(
            fontFamily: 'Atkinson',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: mutedInk),
        dayStyle: const TextStyle(
            fontFamily: 'Atkinson', fontSize: 17, fontWeight: FontWeight.w700),
        dayForegroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? mutedInk.withValues(alpha: .4)
                : ink),
        dayBackgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? coral : null),
        dayShape: WidgetStateProperty.resolveWith((states) =>
            RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(
                    color: states.contains(WidgetState.selected)
                        ? primary
                        : Colors.transparent,
                    width: 2))),
        todayForegroundColor: const WidgetStatePropertyAll(primary),
        todayBackgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? coral : Colors.transparent),
        todayBorder: const BorderSide(color: primary, width: 2),
        cancelButtonStyle: TextButton.styleFrom(
            foregroundColor: ink,
            textStyle: const TextStyle(
                fontFamily: 'Atkinson',
                fontWeight: FontWeight.w700,
                fontSize: 16)),
        confirmButtonStyle: TextButton.styleFrom(
            foregroundColor: ink,
            backgroundColor: sky,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            minimumSize: const Size(0, 40),
            elevation: 2,
            shadowColor: primary,
            side: const BorderSide(color: primary, width: 2),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            textStyle: const TextStyle(
                fontFamily: 'Atkinson',
                fontWeight: FontWeight.w700,
                fontSize: 16)).copyWith(backgroundBuilder: _cleanButtonBorder),
      ),
      tooltipTheme: const TooltipThemeData(
        waitDuration: Duration(milliseconds: 400),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 24,
          fontFamily: 'LilitaOne',
          fontWeight: FontWeight.w400,
          letterSpacing: -0.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: paper,
        elevation: 1,
        shadowColor: primary.withValues(alpha: .10),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: primary, width: 2),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: paper,
        selectedColor: primary.withValues(alpha: 0.14),
        side: const BorderSide(color: primary, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: const TextStyle(
          fontFamily: 'Atkinson',
          color: ink,
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: ink,
          side: const BorderSide(color: primary, width: 2),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          minimumSize: const Size(48, 48),
          animationDuration: const Duration(milliseconds: 160),
          textStyle: const TextStyle(
              fontFamily: 'Atkinson',
              fontWeight: FontWeight.w700,
              fontSize: 15),
        ).copyWith(backgroundBuilder: _cleanButtonBorder),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          backgroundColor: sky,
          side: const BorderSide(color: primary, width: 2),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(fontFamily: 'Atkinson', fontWeight: FontWeight.w700, fontSize: 14),
        ).copyWith(backgroundBuilder: _cleanButtonBorder),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: paper,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 1.6),
        ),
      ),
    );
  }

  static (IconData, Color) categoryStyle(String categoria) {
    final normalized = categoria.toLowerCase();
    if (normalized.contains('museu')) {
      return (Icons.museum_outlined, const Color(0xFFE84060));
    }
    if (normalized.contains('parque')) {
      return (Icons.park_outlined, const Color(0xFF202020));
    }
    if (normalized.contains('cafe')) {
      return (Icons.coffee_outlined, const Color(0xFFD6C5E9));
    }
    if (normalized.contains('restaurante') || normalized.contains('gastro')) {
      return (Icons.restaurant_outlined, const Color(0xFFE84060));
    }
    if (normalized.contains('teatro') || normalized.contains('cinema')) {
      return (Icons.theater_comedy_outlined, const Color(0xFFD6C5E9));
    }
    if (normalized.contains('biblioteca')) {
      return (Icons.menu_book_outlined, const Color(0xFF202020));
    }
    if (normalized.contains('feira')) {
      return (Icons.storefront_outlined, const Color(0xFF50C4C2));
    }
    if (normalized.contains('evento')) {
      return (Icons.celebration_outlined, const Color(0xFFD6C5E9));
    }
    return (Icons.account_balance_outlined, primary);
  }
}

Widget _cleanButtonBorder(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child,
) {
  if (states.contains(WidgetState.disabled)) {
    return child ?? const SizedBox.shrink();
  }
  return CustomPaint(
    painter: const InsetButtonBorderPainter(),
    child: child,
  );
}

class InsetButtonBorderPainter extends CustomPainter {
  const InsetButtonBorderPainter({
    this.inset = 5,
    this.cornerRadius = 12,
    this.halftoneStrength = .85,
    this.drawBorder = true,
  });

  final double inset;
  final double cornerRadius;
  final double halftoneStrength;
  final bool drawBorder;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 2 * inset + 2 || size.height <= 2 * inset + 2) {
      return;
    }
    final bounds = Offset.zero & size;
    final inner = bounds.deflate(inset);
    final radius = math.max(0.0, cornerRadius - inset);
    final path = Path()..addRRect(
      RRect.fromRectAndRadius(inner, Radius.circular(radius)),
    );
    final paint = Paint()
      ..color = AppTheme.primary.withValues(alpha: .30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.butt;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(
      bounds.deflate(2), Radius.circular(math.max(0.0, cornerRadius - 2)),
    ));
    final paperInk = Paint()
      ..color = AppTheme.primary.withValues(alpha: .055);
    const paperCell = 13.0;
    for (double y = 3; y < size.height - 3; y += paperCell) {
      for (double x = 3; x < size.width - 3; x += paperCell) {
        final col = (x / paperCell).floor();
        final row = (y / paperCell).floor();
        if ((col + row).isEven) {
          canvas.drawRect(
            Rect.fromLTWH(x, y, 3.2, 3.2),
            paperInk,
          );
        }
      }
    }
    final fibre = Paint()
      ..color = AppTheme.primary.withValues(alpha: .075)
      ..strokeWidth = .65
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 32; i++) {
      final x = (i * 37.0 + 11) % size.width;
      final y = (i * 19.0 + 7) % size.height;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + 3 + (i % 3), y + ((i % 3) - 1) * .45),
        fibre,
      );
    }
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(inner, Radius.circular(radius)));
    final dot = Paint()..style = PaintingStyle.fill;
    const step = 7.0;
    final fade = math.min(70.0, inner.width * .28);
    if (fade > 0 && halftoneStrength > 0) {
      int row = 0;
      for (double y = inner.top + 3.5; y < inner.bottom; y += step) {
        final shift = row.isOdd ? step / 2 : 0.0;
        for (double x = inner.left + 3.5 + shift; x < inner.right; x += step) {
          final distance = math.min(x - inner.left, inner.right - x);
          if (distance >= fade) continue;
          final density = math.pow(1 - distance / fade, 1.7).toDouble();
          final dotRadius = 2.35 * density;
          if (dotRadius < .25) continue;
          dot.color = AppTheme.primary.withValues(
            alpha: ((.12 + .26 * density) * halftoneStrength)
                .clamp(0.0, 1.0).toDouble(),
          );
          canvas.drawCircle(Offset(x, y), dotRadius, dot);
        }
        row++;
      }
    }
    canvas.restore();
    if (!drawBorder) {
      canvas.restore();
      return;
    }
    for (final metric in path.computeMetrics()) {
      final count = math.max(1, (metric.length / 8).round());
      final period = metric.length / count;
      for (int i = 0; i < count; i++) {
        final start = i * period;
        canvas.drawPath(metric.extractPath(start, start + period * .55), paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant InsetButtonBorderPainter oldDelegate) =>
      oldDelegate.inset != inset || oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.halftoneStrength != halftoneStrength ||
      oldDelegate.drawBorder != drawBorder;
}
