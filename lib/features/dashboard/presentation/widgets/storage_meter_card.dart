import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/motion_kit.dart';

/// Stacked hero card inspired by Screen 1's floating stacked preview card
/// with dark frosted CTA pill and circular white action arrow.
class StorageMeterCard extends StatelessWidget {
  const StorageMeterCard({
    super.key,
    required this.reclaimedBytes,
    required this.sweptCount,
    required this.expiredCount,
    required this.onReviewExpired,
    this.onBatchSweep,
  });

  final int reclaimedBytes;
  final int sweptCount;
  final int expiredCount;
  final VoidCallback onReviewExpired;
  final VoidCallback? onBatchSweep;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final mbText = _formatBytes(reclaimedBytes);

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: SizedBox(
        height: 236,
        child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 6,
            right: 22,
            top: 16,
            bottom: 16,
            child: Transform.rotate(
              angle: -0.03,
              child: Container(
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF23272B)
                      : const Color(0xFFDDE2E7),
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
            ),
          ),
          Positioned(
            left: 22,
            right: 6,
            top: 16,
            bottom: 16,
            child: Transform.rotate(
              angle: 0.03,
              child: Container(
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF2C3136)
                      : const Color(0xFFE6EAEE),
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
            ),
          ),
          Positioned.fill(
            left: 10,
            right: 10,
            child: SpringTap(
              pressedScale: 0.98,
              onTap: expiredCount > 0 ? onReviewExpired : null,
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? const [
                            Color(0xFF2E3439),
                            Color(0xFF202428),
                            Color(0xFF171A1D),
                          ]
                        : const [
                            Color(0xFF282D30),
                            AppTheme.obsidian,
                            Color(0xFF121416),
                          ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(isDark ? 65 : 38),
                      blurRadius: 24,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withAlpha(24),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    LucideIcons.sparkles,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Storage Reclaimed • $sweptCount swept',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (expiredCount > 0 && onBatchSweep != null) ...[
                          const SizedBox(width: 8),
                          SpringTap(
                            onTap: onBatchSweep,
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Colors.white.withAlpha(24),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                LucideIcons.trash2,
                                size: 17,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const Spacer(),
                    AnimatedSwitcher(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 240),
                      transitionBuilder: (child, anim) {
                        if (reduceMotion) return child;
                        return FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.2),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        );
                      },
                      child: Text(
                        mbText,
                        key: ValueKey(mbText),
                        style: theme.textTheme.headlineLarge?.copyWith(
                          color: Colors.white,
                          fontSize: 34,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      height: 52,
                      padding: const EdgeInsets.fromLTRB(18, 5, 5, 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(28),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              expiredCount > 0
                                  ? 'Swipe Digest ($expiredCount)'
                                  : 'All caught up',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                          Container(
                            width: 42,
                            height: 42,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              expiredCount > 0
                                  ? LucideIcons.chevronRight
                                  : LucideIcons.check,
                              size: 20,
                              color: AppTheme.obsidian,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  static String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    const mb = 1024 * 1024;
    const gb = 1024 * mb;
    if (bytes >= gb) {
      return '${(bytes / gb).toStringAsFixed(2)} GB';
    }
    return '${(bytes / mb).toStringAsFixed(1)} MB';
  }
}
