import 'package:flutter/material.dart';
import 'package:tempshot/core/theme/app_theme.dart';

/// Signature BRIK Notched Deep-Teal Bento Card.
///
/// Renders dark `#062124` (or elevated `#0B2C30` in dark mode) rounded `28px`
/// bento slabs, or light `#F4F2EC` / `#FAF8F3` contrast cards with clean hairlines.
class BentoSlab extends StatelessWidget {
  const BentoSlab({
    super.key,
    required this.child,
    this.dark = true,
    this.padding = const EdgeInsets.all(20),
    this.radius = 28,
    this.color,
    this.borderColor,
  });

  final Widget child;
  final bool dark;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final fillColor = color ??
        (dark
            ? (isDarkTheme ? AppTheme.elevatedTeal : AppTheme.deepTeal)
            : (isDarkTheme ? const Color(0xFF0E3439) : AppTheme.surfaceLight));
    final stroke = borderColor ??
        (dark
            ? (isDarkTheme ? AppTheme.borderTeal : Colors.transparent)
            : (isDarkTheme ? AppTheme.borderTeal : AppTheme.borderHairline));

    return RepaintBoundary(
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(radius),
          border: stroke == Colors.transparent ? null : Border.all(color: stroke),
        ),
        child: child,
      ),
    );
  }
}

/// BRIK stacked two-slab bento seam with concave side notches (`4-6px` seam).
class BentoNotchDivider extends StatelessWidget {
  const BentoNotchDivider({
    super.key,
    this.notchColor,
  });

  final Color? notchColor;

  @override
  Widget build(BuildContext context) {
    final canvas = notchColor ?? Theme.of(context).scaffoldBackgroundColor;
    return SizedBox(
      height: 6,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: ColoredBox(color: canvas)),
          Positioned(
            left: -4,
            top: -5,
            child: Container(
              width: 14,
              height: 16,
              decoration: BoxDecoration(
                color: canvas,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          Positioned(
            right: -4,
            top: -5,
            child: Container(
              width: 14,
              height: 16,
              decoration: BoxDecoration(
                color: canvas,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Signature `#C7C3F4` lavender uppercase badge (`71 LEVEL` / `18 BUCKETS` / `SCAN`).
class LavenderPillBadge extends StatelessWidget {
  const LavenderPillBadge({
    super.key,
    required this.label,
    this.icon,
    this.dark = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
  });

  final String label;
  final IconData? icon;
  final bool dark;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final bg = dark ? AppTheme.deepTeal : AppTheme.lavender;
    final fg = dark ? AppTheme.warmBone : AppTheme.deepTeal;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12.5, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Animated vertical-bar progress meter (`79% [▮▮▮▮▮...]`) inspired by BRIK.
/// Uses staggered height/color easing on load & update with zero saveLayer cost.
class SegmentedMeter extends StatelessWidget {
  const SegmentedMeter({
    super.key,
    required this.progress,
    this.segments = 15,
    this.height = 24,
    this.activeColor = AppTheme.lavender,
    this.inactiveColor = const Color(0xFF143C40),
  });

  final double progress;
  final int segments;
  final double height;
  final Color activeColor;
  final Color inactiveColor;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    final activeCount = (clamped * segments).round().clamp(0, segments);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return RepaintBoundary(
      child: Row(
        children: List.generate(segments, (index) {
          final isActive = index < activeCount;
          final duration = reduceMotion
              ? Duration.zero
              : Duration(milliseconds: 180 + (index * 22));
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: index == segments - 1 ? 0 : 2.5),
              child: AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutCubic,
                height: isActive ? height : height * 0.88,
                decoration: BoxDecoration(
                  color: isActive ? activeColor : inactiveColor,
                  borderRadius: BorderRadius.circular(3.5),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Subtle curved finger-gesture trail with glowing lavender head dot (`BRIK` card 1)
/// used on swipe empty/intro cues for Design Spells motion clarity.
class GestureTrailGraphic extends StatelessWidget {
  const GestureTrailGraphic({
    super.key,
    this.size = 110,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size * 0.72,
        child: CustomPaint(
          painter: _GestureTrailPainter(),
        ),
      ),
    );
  }
}

class _GestureTrailPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.08, size.height * 0.78)
      ..cubicTo(
        size.width * 0.25,
        size.height * 0.22,
        size.width * 0.45,
        size.height * 0.95,
        size.width * 0.78,
        size.height * 0.36,
      )
      ..quadraticBezierTo(
        size.width * 0.88,
        size.height * 0.16,
        size.width * 0.94,
        size.height * 0.08,
      );

    final linePaint = Paint()
      ..color = AppTheme.warmBone.withValues(alpha: 0.38)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, linePaint);

    // Ghosted lavender trail circles culminating in crisp glowing dot
    const steps = 6;
    for (int i = 0; i < steps; i++) {
      final t = i / (steps - 1);
      final dx = size.width * (0.38 + t * 0.26);
      final dy = size.height * (0.52 - t * 0.14 + (t - 0.5) * (t - 0.5) * 0.2);
      final alpha = 0.14 + (t * 0.86);
      canvas.drawCircle(
        Offset(dx, dy),
        4.5 + t * 3.5,
        Paint()..color = AppTheme.lavender.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
