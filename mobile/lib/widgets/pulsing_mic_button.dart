import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class PulsingMicButton extends StatefulWidget {
  const PulsingMicButton({
    super.key,
    required this.isListening,
    required this.onPressed,
    this.soundLevel = 0.0,
  });

  final bool isListening;
  final VoidCallback onPressed;
  final double soundLevel; // 0.0 a 1.0

  @override
  State<PulsingMicButton> createState() => _PulsingMicButtonState();
}

class _PulsingMicButtonState extends State<PulsingMicButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _pressed = false;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
    if (widget.isListening) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant PulsingMicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isListening && !oldWidget.isListening) {
      _controller.repeat(reverse: true);
    } else if (!widget.isListening && oldWidget.isListening) {
      _controller.stop();
      _controller.reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fillColor = widget.isListening ? AppTheme.primary : AppTheme.coral;
    final foregroundColor =
        widget.isListening ? AppTheme.paper : AppTheme.ink;
    final pulseRingColor =
        widget.isListening ? AppTheme.coral : AppTheme.sky;
    final label = widget.isListening
        ? 'Ouvindo...\ntoque p/ parar'
        : 'Toque para falar';
    final pressOffset = _pressed ? 4.0 : (_hovered ? 1.5 : 0.0);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final basePulse = widget.isListening ? _controller.value : 0.0;
        final voiceBoost =
            widget.isListening ? (widget.soundLevel * 26.0) : 0.0;
        final outerSize =
            (220 + (basePulse * 16) + voiceBoost).clamp(214.0, 248.0);
        final midSize =
            (204 + (basePulse * 10) + (voiceBoost * 0.5)).clamp(200.0, 232.0);

        return SizedBox(
          width: 248,
          height: 248,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ExcludeSemantics(
                child: Container(
                  width: outerSize,
                  height: outerSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: pulseRingColor.withValues(
                      alpha:
                          widget.isListening ? 0.22 - (basePulse * 0.08) : 0.16,
                    ),
                    border: Border.all(
                      color: AppTheme.primary.withValues(
                        alpha: widget.isListening ? 0.22 : 0.14,
                      ),
                      width: 1.2,
                    ),
                  ),
                ),
              ),
              ExcludeSemantics(
                child: Container(
                  width: midSize,
                  height: midSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (widget.isListening ? AppTheme.sky : AppTheme.pink)
                        .withValues(
                      alpha:
                          widget.isListening ? 0.30 - (basePulse * 0.08) : 0.35,
                    ),
                    border: Border.all(
                      color: AppTheme.primary.withValues(alpha: 0.25),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              child!,
            ],
          ),
        );
      },
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: Listener(
          onPointerDown: (_) => setState(() => _pressed = true),
          onPointerUp: (_) => setState(() => _pressed = false),
          onPointerCancel: (_) => setState(() => _pressed = false),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 110),
            curve: Curves.easeOut,
            transform: Matrix4.translationValues(0, pressOffset, 0),
            width: 188,
            height: 188,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: fillColor,
              border: Border.all(color: AppTheme.primary, width: 2.5),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primary,
                  offset: Offset(0, 6 - pressOffset),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: widget.onPressed,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        widget.isListening
                            ? Icons.stop_rounded
                            : Icons.mic_rounded,
                        color: foregroundColor,
                        size: 56,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Atkinson',
                          color: foregroundColor,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
