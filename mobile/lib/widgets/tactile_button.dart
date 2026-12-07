import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

class TactileSurface extends StatefulWidget {
  const TactileSurface({super.key, required this.child, this.enabled = true});
  final Widget child;
  final bool enabled;
  @override
  State<TactileSurface> createState() => _TactileSurfaceState();
}

class _TactileSurfaceState extends State<TactileSurface> {
  bool _hovered = false, _pressed = false, _focused = false;
  void _press(bool value) {
    if (mounted) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final offset = !widget.enabled
        ? 0.0
        : _pressed
            ? 4.0
            : _hovered
                ? 1.5
                : 0.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Focus(
        canRequestFocus: false,
        onFocusChange: (value) => setState(() {
          _focused = value;
          if (!value) _pressed = false;
        }),
        onKeyEvent: (_, event) {
          if (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.space) {
            _press(event is KeyDownEvent || event is KeyRepeatEvent);
          }
          return KeyEventResult.ignored;
        },
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() {
            _hovered = false;
            _pressed = false;
          }),
          child: Listener(
            onPointerDown: widget.enabled ? (_) => _press(true) : null,
            onPointerUp: (_) => _press(false),
            onPointerCancel: (_) => _press(false),
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 110),
              curve: Curves.easeOut,
              transform: Matrix4.translationValues(0, offset, 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  if (widget.enabled)
                    BoxShadow(
                        color: AppTheme.primary, offset: Offset(0, 5 - offset)),
                  if (_focused)
                    const BoxShadow(color: AppTheme.accent, spreadRadius: 3),
                ],
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

class TactileButton extends StatelessWidget {
  const TactileButton(
      {super.key, required this.onPressed, required Widget child, this.style})
      : child = child,
        icon = null;
  const TactileButton.icon(
      {super.key,
      required this.onPressed,
      required this.icon,
      required Widget label,
      this.style})
      : child = label;
  const TactileButton.tonalIcon(
      {super.key,
      required this.onPressed,
      required this.icon,
      required Widget label,
      this.style})
      : child = label;
  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final ButtonStyle? style;
  @override
  Widget build(BuildContext context) => TactileSurface(
      enabled: onPressed != null,
      child: icon == null
          ? FilledButton(onPressed: onPressed, style: style, child: child)
          : FilledButton.icon(
              onPressed: onPressed, style: style, icon: icon!, label: child));
}

class TactileOutlinedButton extends StatelessWidget {
  const TactileOutlinedButton(
      {super.key, required this.onPressed, required Widget child, this.style})
      : child = child,
        icon = null;
  const TactileOutlinedButton.icon(
      {super.key,
      required this.onPressed,
      required this.icon,
      required Widget label,
      this.style})
      : child = label;
  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final ButtonStyle? style;
  @override
  Widget build(BuildContext context) => TactileSurface(
      enabled: onPressed != null,
      child: icon == null
          ? OutlinedButton(onPressed: onPressed, style: style, child: child)
          : OutlinedButton.icon(
              onPressed: onPressed, style: style, icon: icon!, label: child));
}
