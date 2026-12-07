import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';


class PaperGrainPainter extends CustomPainter {
  const PaperGrainPainter({
    this.color = AppTheme.primary,
    this.opacity = .075,
    this.checker = true,
  });

  final Color color;
  final double opacity;
  final bool checker;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    if (checker) {
      const cell = 18.0;
      final squares = Paint()
        ..color = color.withValues(alpha: opacity * .48);
      for (double y = 0; y < size.height; y += cell) {
        for (double x = 0; x < size.width; x += cell) {
          final col = (x / cell).floor();
          final row = (y / cell).floor();
          if ((col + row).isEven) {
            canvas.drawRect(
              Rect.fromLTWH(x, y, cell - 1, cell - 1),
              squares,
            );
          }
        }
      }
    }

    final fibre = Paint()
      ..color = color.withValues(alpha: opacity)
      ..strokeWidth = .7
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 150; i++) {
      final x = (i * 73.0 + 19) % size.width;
      final y = (i * 127.0 + 31) % size.height;
      final length = 2.0 + (i % 5) * .8;
      canvas.drawLine(
        Offset(x, y),
        Offset(x + length, y + ((i % 3) - 1) * .55),
        fibre,
      );
      if (i % 4 == 0) {
        canvas.drawCircle(Offset(x + 5, y + 2), .75, fibre);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PaperGrainPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.opacity != opacity ||
      oldDelegate.checker != checker;
}

class CheckerStrip extends StatelessWidget {
  const CheckerStrip({
    super.key,
    this.color = AppTheme.primary,
    this.height = 16,
  });
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(painter: _CheckerPainter(color)),
        ),
      );
}

class _CheckerPainter extends CustomPainter {
  const _CheckerPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final cell = size.height / 2;
    if (cell <= 0) { canvas.restore(); return; }
    final paint = Paint()..color = color.withValues(alpha: .22);
    for (var row = 0; row < 2; row++) {
      for (var col = 0; col < (size.width / cell).ceil(); col++) {
        if ((row + col).isEven) {
          canvas.drawRect(
            Rect.fromLTWH(col * cell, row * cell, cell, cell),
            paint,
          );
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CheckerPainter old) => color != old.color;
}

class PrintLabel extends StatelessWidget {
  const PrintLabel(this.text, {super.key, this.color = AppTheme.primary});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.3,
          color: color,
        ),
      );
}

class PaperStamp extends StatelessWidget {
  const PaperStamp(
    this.text, {
    super.key,
    this.color = AppTheme.pink,
    this.angle = 0,
  });
  final String text;
  final Color color;
  final double angle;
  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: angle,
        child: CustomPaint(
          foregroundPainter: const PaperGrainPainter(opacity: .11),
          child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: AppTheme.primary, width: 1.5),
            borderRadius: BorderRadius.circular(4),
            boxShadow: const [BoxShadow(color: AppTheme.primary, offset: Offset(2, 3))],
          ),
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
            ),
          ),
        ),
        ),
      );
}

class Perforation extends StatelessWidget {
  const Perforation({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: 20,
          width: double.infinity,
          child: CustomPaint(painter: _PerforationPainter()),
        ),
      );
}

class _PerforationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final paint = Paint()
      ..color = AppTheme.primary.withValues(alpha: .4)
      ..strokeWidth = 1;
    for (double x = 14; x < size.width - 14; x += 9) {
      canvas.drawLine(
        Offset(x, 10),
        Offset(math.min(x + 4, size.width - 14), 10),
        paint,
      );
    }
    final holes = Paint()..color = AppTheme.background;
    canvas.drawCircle(Offset(0, 10), 9, holes);
    canvas.drawCircle(Offset(size.width, 10), 9, holes);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PerforationPainter old) => false;
}

class FestivalArtwork extends StatelessWidget {
  const FestivalArtwork({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  left: 22,
                  right: 12,
                  top: 22,
                  bottom: 18,
                  child: Transform.rotate(
                    angle: .035,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppTheme.pink,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: const [
                          BoxShadow(
                              color: AppTheme.primary,
                              blurRadius: 0,
                              offset: Offset(6, 7))
                        ],
                        border: Border.all(color: AppTheme.primary, width: 2),
                      ),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.all(Radius.circular(22)),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: const PaperGrainPainter(opacity: .12),
                              ),
                            ),
                            const Positioned.fill(
                              child: CustomPaint(painter: _MascotPosterPainter()),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(top: 12, right: 16, child: PosterSparkle(size: constraints.maxWidth * .15, color: AppTheme.paper)),
                Positioned(bottom: 48, left: 9, child: PosterSparkle(size: constraints.maxWidth * .12, color: AppTheme.sky)),
                Positioned.fill(
                  top: 28,
                  bottom: 24,
                  child: Image.asset(
                    'assets/art/mapa-passeio-vibrante.png',
                    fit: BoxFit.contain,
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  child: SizedBox(
                    width: constraints.maxWidth * .25,
                    height: constraints.maxWidth * .25,
                    child: CustomPaint(
                      painter: _BurstPainter(),
                      child: Center(
                        child: Text(
                          'ATÉ 5\nPARADAS',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontSize: constraints.maxWidth * .034,
                            fontWeight: FontWeight.w900,
                            height: 1.25,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: constraints.maxWidth * .30,
                  right: 0,
                  child: Transform.rotate(
                    angle: .12,
                    child: PosterSparkle(size: constraints.maxWidth * .095, color: AppTheme.sky),
                  ),
                ),
                const Positioned(
                  bottom: 0,
                  right: 0,
                  child: PaperStamp(
                    'a cidade está te esperando',
                    color: AppTheme.sky,
                    angle: -.055,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

void _paintDotBlock(Canvas canvas, Rect area, Color color,
    {int count = 8, double opacity = .38}) {
  if (area.isEmpty || count < 2) return;
  final stepX = area.width / count;
  final stepY = area.height / count;
  final radius = math.min(stepX, stepY) * .24;
  final paint = Paint()..color = color.withValues(alpha: opacity);
  canvas.save();
  canvas.clipRect(area);
  for (int row = 0; row < count; row++) {
    for (int col = 0; col < count; col++) {
      canvas.drawCircle(
        Offset(area.left + (col + .5) * stepX,
            area.top + (row + .5) * stepY),
        radius,
        paint,
      );
    }
  }
  canvas.restore();
}

class _MascotPosterPainter extends CustomPainter {
  const _MascotPosterPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final bounds = Offset.zero & size;
    canvas.save();
    canvas.clipRect(bounds);
    final center = Offset(size.width * .51, size.height * .48);
    final reach = size.longestSide * 1.6;
    const rays = 16;
    final rayPaint = Paint()..color = AppTheme.paper.withValues(alpha: .17);
    for (int i = 0; i < rays; i++) {
      final angle = i * 2 * math.pi / rays - math.pi / 2;
      final end = angle + math.pi / rays;
      final a = center + Offset(math.cos(angle), math.sin(angle)) * reach;
      final b = center + Offset(math.cos(end), math.sin(end)) * reach;
      final ray = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..close();
      canvas.drawPath(ray, rayPaint);
    }
    final block = size.shortestSide * .38;
    _paintDotBlock(canvas,
        Rect.fromLTWH(size.width - block - 8, size.height - block - 8,
            block, block),
        AppTheme.primary, count: 18, opacity: .25);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MascotPosterPainter oldDelegate) => false;
}

class PosterDotPatch extends StatelessWidget {
  const PosterDotPatch({super.key, this.size = 32,
    this.color = AppTheme.primary, this.opacity = .46});
  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: SizedBox.square(dimension: size,
        child: CustomPaint(painter: _DotPatchPainter(color, opacity))),
    ),
  );
}

class _DotPatchPainter extends CustomPainter {
  const _DotPatchPainter(this.color, this.opacity);
  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    _paintDotBlock(canvas, Offset.zero & size, color,
        count: 6, opacity: opacity);
  }

  @override
  bool shouldRepaint(covariant _DotPatchPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.opacity != opacity;
}

class _BurstPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final path = Path();
    for (var i = 0; i < 32; i++) {
      final angle = i * math.pi / 16 - math.pi / 2;
      final radius = size.shortestSide * (i.isEven ? .49 : .41);
      final p =
          center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = AppTheme.paper);
    canvas.drawPath(
      path,
      Paint()
        ..color = AppTheme.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_BurstPainter old) => false;
}

class CityGrid extends StatelessWidget {
  const CityGrid({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _CityGridPainter(),
        child: child,
      );
}

class _CityGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paper = Paint()..color = AppTheme.primary.withValues(alpha: .045);
    final lines = Paint()
      ..color = AppTheme.primary.withValues(alpha: .055)
      ..strokeWidth = .7;
    const cell = 30.0;
    for (double y = 0; y < size.height; y += cell) {
      for (double x = 0; x < size.width; x += cell) {
        final col = (x / cell).floor();
        final row = (y / cell).floor();
        if ((col + row).isEven) {
          canvas.drawRect(Rect.fromLTWH(x, y, cell, cell), paper);
        }
      }
    }
    for (double x = 0; x < size.width; x += cell) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), lines);
    }
    for (double y = 0; y < size.height; y += cell) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), lines);
    }
    final grain = Paint()..color = AppTheme.primary.withValues(alpha: .055);
    for (int i = 0; i < 240; i++) {
      final x = (i * 97.0 + 17) % size.width;
      final y = (i * 61.0 + 43) % size.height;
      canvas.drawCircle(Offset(x, y), i % 5 == 0 ? 1.1 : .65, grain);
    }
  }

  @override
  bool shouldRepaint(_CityGridPainter old) => false;
}

class DiscoveryCard extends StatefulWidget {
  const DiscoveryCard({
    super.key,
    required this.label,
    required this.caption,
    required this.color,
    required this.onTap,
    this.stretch = false,
    this.compact = false,
    this.selected = false,
  });
  final String label, caption;
  final Color color;
  final VoidCallback onTap;
  final bool stretch;
  final bool compact;
  final bool selected;
  @override
  State<DiscoveryCard> createState() => _DiscoveryCardState();
}

class _DiscoveryCardState extends State<DiscoveryCard> {
  bool hovered = false;
  @override
  Widget build(BuildContext context) {
    final isCafe = widget.label == 'Café & cultura';
    final isPark = widget.label == 'Ao ar livre';
    final tag = isCafe ? 'CULTURA' : isPark ? 'NATUREZA' : 'GRÁTIS';
    return MouseRegion(
      onEnter: (_) => setState(() => hovered = true),
      onExit: (_) => setState(() => hovered = false),
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 160),
        transform: Matrix4.translationValues(0, hovered ? -3 : 0, 0),
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppTheme.primary,
            width: widget.selected ? 2.6 : 2,
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary,
              offset: widget.selected ? const Offset(3, 4) : const Offset(4, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              child: CustomPaint(
                painter: const PaperGrainPainter(opacity: .13),
                foregroundPainter: const InsetButtonBorderPainter(
                  inset: 5,
                  cornerRadius: 10,
                  halftoneStrength: 1.0,
                ),
                child: widget.compact
                    ? _buildCompactBody(tag)
                    : _buildFullBody(tag),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactBody(String tag) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      color: AppTheme.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          color: AppTheme.paper,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                    if (widget.selected) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.paper,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppTheme.primary, width: 1.4),
                        ),
                        child: const Text(
                          'Selecionado',
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(widget.label, style: AppTheme.display(22)),
                const SizedBox(height: 3),
                Text(
                  widget.caption,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: AppTheme.ink,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: ExcludeSemantics(
                  child: Image.asset(
                    widget.label == 'Café & cultura'
                        ? 'assets/art/cultura.png'
                        : widget.label == 'Ao ar livre'
                            ? 'assets/art/natureza.png'
                            : 'assets/art/gratis.png',
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: widget.selected ? AppTheme.primary : AppTheme.paper,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.primary, width: 1.5),
                ),
                child: Icon(
                  widget.selected
                      ? Icons.check_rounded
                      : Icons.arrow_outward_rounded,
                  size: 16,
                  color: widget.selected ? AppTheme.paper : AppTheme.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFullBody(String tag) {
    return Padding(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              color: AppTheme.primary,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                tag,
                style: const TextStyle(
                  color: AppTheme.paper,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          LocalIllustration(kind: widget.label),
          const SizedBox(height: 18),
          Text(widget.label, style: AppTheme.display(25)),
          const SizedBox(height: 7),
          Text(
            widget.caption,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 16),
          if (widget.stretch) const Spacer(),
          Row(children: [
            const Expanded(
              child: Text(
                'EXPLORAR',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.6,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppTheme.paper,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.primary, width: 1.5),
              ),
              child: const Icon(Icons.arrow_outward_rounded, size: 18),
            ),
          ]),
        ],
      ),
    );
  }
}


class LocalIllustration extends StatelessWidget {
  const LocalIllustration({super.key, required this.kind});
  final String kind;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: 144,
          width: double.infinity,
          child: Image.asset(
            kind == 'Café & cultura' ? 'assets/art/cultura.png' :
            kind == 'Ao ar livre' ? 'assets/art/natureza.png' :
            'assets/art/gratis.png',
            fit: BoxFit.contain,
          ),
        ),
      );
}

class PosterEdition extends StatelessWidget {
  const PosterEdition({super.key});
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 7, runSpacing: 5, crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Container(color: AppTheme.primary, padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), child: const Text('GUIA DE ROLÊS', style: TextStyle(color: AppTheme.paper, fontSize: 10, letterSpacing: 1.5, fontWeight: FontWeight.w700))),
      const PosterSparkle(size: 24, color: AppTheme.coral),
      const PaperStamp('feito para você', color: AppTheme.sky, angle: -.035),
    ],
  );
}

Path _posterStar(Offset center, double r, {int points = 4, double inner = .22}) {
  final path = Path();
  for (int i = 0; i < points * 2; i++) {
    final a = i * math.pi / points - math.pi / 2;
    final d = i.isEven ? r : r * inner;
    final p = center + Offset(math.cos(a) * d, math.sin(a) * d);
    if (i == 0) { path.moveTo(p.dx, p.dy); }
    else { path.lineTo(p.dx, p.dy); }
  }
  return path..close();
}

class PosterSparkle extends StatelessWidget {
  const PosterSparkle({super.key, this.size = 34, this.color = AppTheme.coral});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(dimension: size, child: CustomPaint(painter: _SparklePainter(color))),
  );
}

class _SparklePainter extends CustomPainter {
  const _SparklePainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final star = _posterStar(center, size.shortestSide * .42);
    canvas.drawPath(star.shift(const Offset(2, 2)), Paint()..color = AppTheme.primary);
    canvas.drawPath(star, Paint()..color = color);
    canvas.drawPath(star, Paint()..color = AppTheme.primary..style = PaintingStyle.stroke..strokeWidth = 1.3..strokeJoin = StrokeJoin.round);
  }
  @override
  bool shouldRepaint(covariant _SparklePainter old) => old.color != color;
}

class PosterHeadline extends StatelessWidget {
  const PosterHeadline({super.key, required this.wide, this.fontSize});
  final bool wide;
  final double? fontSize;
  @override
  Widget build(BuildContext context) {
    final size = fontSize ?? (wide ? 60.0 : 40.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Seu próximo', style: AppTheme.display(size)),
      Text('rolê começa', style: AppTheme.display(size, color: AppTheme.accent).copyWith(
        shadows: const [Shadow(color: AppTheme.sky, offset: Offset(2.5, 2.5))],
      )),
      Wrap(spacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('aqui.', style: AppTheme.display(size)),
        Transform.rotate(angle: .16, child: PosterSparkle(size: size * .80, color: AppTheme.coral)),
        PosterSparkle(size: size * .39, color: AppTheme.sky),
        PosterDotPatch(size: size * .53),
      ]),
      const SizedBox(height: 5),
    ]);
  }
}

class PosterRibbon extends StatelessWidget {
  const PosterRibbon({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      foregroundPainter: const PaperGrainPainter(opacity: .12, checker: false),
      child: Container(
      decoration: BoxDecoration(color: AppTheme.primary, border: Border.all(color: AppTheme.primary, width: 2), boxShadow: const [BoxShadow(color: AppTheme.coral, offset: Offset(3, 4))]),
      child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 16, runSpacing: 5, children: [
            _RibbonWord('EXPLORE'), PosterSparkle(size: 20, color: AppTheme.coral),
            _RibbonWord('DESCUBRA'), PosterSparkle(size: 20, color: AppTheme.sky),
            _RibbonWord('VIVA A CIDADE'),
          ]),
      ),
      ),
    ),
  );
}

class _RibbonWord extends StatelessWidget {
  const _RibbonWord(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(text, style: const TextStyle(fontFamily: 'Atkinson', color: AppTheme.paper, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.5));
}

class PosterSectionMark extends StatelessWidget {
  const PosterSectionMark({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(children: [
      const PosterSparkle(size: 29, color: AppTheme.coral),
      const SizedBox(width: 6),
      const PosterSparkle(size: 18, color: AppTheme.sky),
      const SizedBox(width: 8),
      const PosterDotPatch(size: 24),
      const SizedBox(width: 12),
      const Expanded(child: CheckerStrip(height: 10)),
    ]),
  );
}

class PosterColophon extends StatelessWidget {
  const PosterColophon({super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: const PaperGrainPainter(opacity: .10),
    child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(color: AppTheme.paper, border: Border.all(color: AppTheme.primary, width: 1.5)),
    child: Wrap(spacing: 18, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Text('A cidade é sua.', style: AppTheme.display(24)),
      const PosterSparkle(size: 26, color: AppTheme.coral),
      const PosterDotPatch(size: 28),
      const ExcludeSemantics(child: SizedBox(width: 92, height: 25, child: CustomPaint(painter: _BarcodePainter()))),
    ]),
    ),
  );
}

class _BarcodePainter extends CustomPainter {
  const _BarcodePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AppTheme.primary;
    double x = 0;
    for (int i = 0; x < size.width; i++) {
      final w = (i % 3 == 0 ? 3.0 : 1.3);
      canvas.drawRect(Rect.fromLTWH(x, 0, math.min(w, size.width - x), size.height), paint);
      x += w + (i % 4 == 0 ? 2.5 : 1.4);
    }
  }
  @override
  bool shouldRepaint(covariant _BarcodePainter oldDelegate) => false;
}
