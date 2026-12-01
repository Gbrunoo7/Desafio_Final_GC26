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

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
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
    final activeColor =
        widget.isListening ? Colors.red.shade600 : AppTheme.primary;
    final label = widget.isListening
        ? 'Ouvindo...\ntoque p/ parar'
        : 'Toque para falar';

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final basePulse = widget.isListening ? _controller.value : 0.0;
        final voiceBoost =
            widget.isListening ? (widget.soundLevel * 28.0) : 0.0;
        return SizedBox(
          width: 248,
          height: 248,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: (202 + (basePulse * 20) + voiceBoost).clamp(190, 248),
                height: (202 + (basePulse * 20) + voiceBoost).clamp(190, 248),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: activeColor.withValues(
                    alpha: widget.isListening ? 0.14 - (basePulse * 0.06) : 0.07,
                  ),
                ),
              ),
              Container(
                width: (186 + (basePulse * 12) + (voiceBoost * 0.6))
                    .clamp(180, 226),
                height: (186 + (basePulse * 12) + (voiceBoost * 0.6))
                    .clamp(180, 226),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: activeColor.withValues(
                    alpha: widget.isListening ? 0.22 - (basePulse * 0.06) : 0.12,
                  ),
                ),
              ),
              child!,
            ],
          ),
        );
      },
      child: Material(
        color: activeColor,
        shape: const CircleBorder(),
        elevation: 8,
        shadowColor: activeColor.withValues(alpha: 0.35),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: widget.onPressed,
          child: SizedBox(
            width: 172,
            height: 172,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    widget.isListening
                        ? Icons.stop_rounded
                        : Icons.mic_none_rounded,
                    color: Colors.white,
                    size: 54,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14.5,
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
    );
  }
}
