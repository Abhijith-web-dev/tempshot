import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Standardized subtle tactile feedback per Apple Human Interface Guidelines.
abstract final class MotionHaptics {
  static void selection() => HapticFeedback.selectionClick();
  static void light() => HapticFeedback.lightImpact();
  static void medium() => HapticFeedback.mediumImpact();
  static void heavy() => HapticFeedback.heavyImpact();
}

/// Apple HIG-inspired GPU-composited parallax slide + fade transition
/// honoring `MediaQuery.disableAnimationsOf(context)`.
class MotionPageRoute<T> extends PageRouteBuilder<T> {
  MotionPageRoute({required WidgetBuilder builder})
      : super(
          transitionDuration: const Duration(milliseconds: 320),
          reverseTransitionDuration: const Duration(milliseconds: 260),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            if (MediaQuery.disableAnimationsOf(context)) {
              return child;
            }
            const appleSpring = Cubic(0.22, 1.0, 0.36, 1.0);
            final primary = CurvedAnimation(
              parent: animation,
              curve: appleSpring,
              reverseCurve: Curves.easeInCubic,
            );
            final secondary = CurvedAnimation(
              parent: secondaryAnimation,
              curve: appleSpring,
            );
            return RepaintBoundary(
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: Offset.zero,
                  end: const Offset(-0.08, 0.0),
                ).animate(secondary),
                child: FadeTransition(
                  opacity: Tween<double>(begin: 0.72, end: 1.0).animate(primary),
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.14, 0.0),
                      end: Offset.zero,
                    ).animate(primary),
                    child: child,
                  ),
                ),
              ),
            );
          },
        );
}

/// Tactile press-bounce micro-interaction with optional HIG light haptic.
class SpringTap extends StatefulWidget {
  const SpringTap({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.96,
    this.enableHaptics = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final bool enableHaptics;

  @override
  State<SpringTap> createState() => _SpringTapState();
}

class _SpringTapState extends State<SpringTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null
          ? null
          : (_) {
              if (widget.enableHaptics) MotionHaptics.light();
              if (!reduceMotion) setState(() => _pressed = true);
            },
      onTapUp: widget.onTap == null || reduceMotion
          ? null
          : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null || reduceMotion
          ? null
          : () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: RepaintBoundary(
        child: AnimatedScale(
          scale: (!reduceMotion && _pressed) ? widget.pressedScale : 1.0,
          duration: reduceMotion
              ? Duration.zero
              : Duration(milliseconds: _pressed ? 95 : 220),
          curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Zero-saveLayer staggered FadeTransition + SlideTransition entrance animation.
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
  });

  final Widget child;
  final int index;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  Timer? _delayTimer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _opacity = curved;
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      return;
    }

    final delayMs = (widget.index * 36).clamp(0, 216);
    if (delayMs == 0) {
      _controller.forward();
    } else {
      _delayTimer = Timer(Duration(milliseconds: delayMs), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _opacity,
        child: SlideTransition(
          position: _slide,
          child: widget.child,
        ),
      ),
    );
  }
}
