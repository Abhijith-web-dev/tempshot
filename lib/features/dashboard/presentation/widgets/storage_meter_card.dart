import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/bento_ui.dart';
import '../../../../core/widgets/motion_kit.dart';

/// BRIK Notched Deep-Teal Bento Hero:
/// Top Slab: Storage Reclaimed readout + Lavender segmented vertical bar meter.
/// Notched Seam -> Contrast Launch Zone: Swipe Digest (N) + rectangular CTA.
class StorageMeterCard extends StatelessWidget {
  const StorageMeterCard({
    super.key,
    required this.reclaimedBytes,
    required this.sweptCount,
    required this.expiredCount,
    required this.onReviewExpired,
    this.digestBytes = 0,
    this.onBatchSweep,
  });

  final int reclaimedBytes;
  final int sweptCount;
  final int expiredCount;
  final int digestBytes;
  final VoidCallback onReviewExpired;
  final VoidCallback? onBatchSweep;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final mbText = _formatBytes(reclaimedBytes);
    final digestMbText = _formatBytes(digestBytes);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    // Express exact MB proportion freed vs pending Swipe Digest MB on the 14-bar meter.
    final totalPoolBytes = reclaimedBytes + digestBytes;
    final meterProgress = totalPoolBytes <= 0
        ? 0.0
        : (reclaimedBytes / totalPoolBytes).clamp(0.0, 1.0);

    return RepaintBoundary(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BentoSlab(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Storage Reclaimed',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: AppTheme.warmBone,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$mbText freed ($sweptCount swept) • $digestMbText in digest',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppTheme.warmBone.withValues(alpha: 0.66),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (expiredCount > 0 && onBatchSweep != null)
                      SpringTap(
                        onTap: onBatchSweep,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.warmBone.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            LucideIcons.trash2,
                            size: 16,
                            color: AppTheme.lavender,
                          ),
                        ),
                      )
                    else
                      LavenderPillBadge(label: '$sweptCount SWEPT'),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    AnimatedSwitcher(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 260),
                      transitionBuilder: (child, anim) {
                        if (reduceMotion) return child;
                        return FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.18),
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
                          color: AppTheme.warmBone,
                          fontSize: 31,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -1.1,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: SegmentedMeter(
                        progress: meterProgress,
                        segments: 14,
                        height: 24,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const BentoNotchDivider(),
          BentoSlab(
            dark: false,
            padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: expiredCount > 0
                              ? AppTheme.deepTeal
                              : (isDark
                                  ? AppTheme.voidTeal
                                  : AppTheme.warmBoneMuted),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          expiredCount > 0
                              ? (digestBytes > 0
                                  ? '$digestMbText • $expiredCount EXPIRED'
                                  : '$expiredCount EXPIRED READY')
                              : 'ALL CAUGHT UP',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: expiredCount > 0
                                ? AppTheme.warmBone
                                : (isDark
                                    ? AppTheme.lavender
                                    : AppTheme.deepTeal),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        expiredCount > 0
                            ? 'Swipe Digest ($expiredCount)'
                            : 'Zero expired clutter',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                SpringTap(
                  onTap: expiredCount > 0 ? onReviewExpired : null,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: expiredCount > 0
                          ? (isDark ? AppTheme.lavender : AppTheme.deepTeal)
                          : (isDark
                              ? AppTheme.voidTeal.withValues(alpha: 0.7)
                              : AppTheme.warmBoneMuted),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          expiredCount > 0 ? 'START' : 'DONE',
                          style: TextStyle(
                            color: expiredCount > 0
                                ? (isDark
                                    ? AppTheme.deepTeal
                                    : AppTheme.warmBone)
                                : theme.textTheme.bodySmall?.color,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                        if (expiredCount > 0) ...[
                          const SizedBox(width: 4),
                          Icon(
                            LucideIcons.chevronRight,
                            size: 14,
                            color: isDark
                                ? AppTheme.deepTeal
                                : AppTheme.warmBone,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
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
