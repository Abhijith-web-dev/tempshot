import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/services/gallery_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/bento_ui.dart';

/// BRIK Notched Deep-Teal Bento Scanner Progress Card matching StorageMeterCard.
///
/// Renders segmented vertical lavender loading bars, real-time percentage,
/// processed/total item counter, and live estimated waiting time (ETA).
class ScanProgressCard extends StatefulWidget {
  const ScanProgressCard({
    super.key,
    required this.progress,
  });

  final ScanProgress? progress;

  @override
  State<ScanProgressCard> createState() => _ScanProgressCardState();
}

class _ScanProgressCardState extends State<ScanProgressCard> {
  Timer? _ticker;
  int _pulseStep = 3;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant ScanProgressCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress?.isComplete != widget.progress?.isComplete ||
        oldWidget.progress?.total != widget.progress?.total) {
      _syncTicker();
    }
  }

  void _syncTicker() {
    _ticker?.cancel();
    final p = widget.progress;
    if (p != null && p.isComplete) return;
    // Refresh ETA countdown & subtle indeterminate bar pulse every 900ms.
    _ticker = Timer.periodic(const Duration(milliseconds: 900), (_) {
      if (!mounted) return;
      setState(() {
        _pulseStep = (_pulseStep % 10) + 3;
      });
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final p = widget.progress;

    final total = p?.total ?? 0;
    final processed = p?.processed ?? 0;
    final newCount = p?.newCount ?? 0;
    final fraction = p?.fraction;
    final percentInt = fraction != null ? (fraction * 100).round().clamp(0, 100) : null;

    final meterProgress = fraction ?? (reduceMotion ? 0.35 : _pulseStep / 14);
    final etaLabel = p?.formatEtaLabel() ?? 'PREPARING';
    final etaDuration = p?.estimatedRemaining();

    final waitSubtitle = etaDuration != null && total > 0
        ? 'Estimated wait: ${etaLabel.toLowerCase().replaceAll(' left', '')} remaining'
        : (total > 0
            ? 'Calculating scan speed ($processed / $total)'
            : 'Indexing storage & preparing OCR engine...');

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
                            total > 0
                                ? 'Scanning Screenshots'
                                : 'Scanning Device Storage',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: AppTheme.warmBone,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            total > 0
                                ? '$processed / $total checked • $newCount added'
                                : 'Reading gallery albums on device',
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
                    LavenderPillBadge(
                      icon: LucideIcons.clock,
                      label: etaLabel,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    AnimatedSwitcher(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      child: Text(
                        percentInt != null ? '$percentInt%' : '...',
                        key: ValueKey<String>(
                          percentInt != null ? '$percentInt%' : 'prep',
                        ),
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
            padding: const EdgeInsets.fromLTRB(18, 13, 18, 13),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.deepTeal,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'WAIT TIME',
                    style: TextStyle(
                      color: AppTheme.warmBone,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    waitSubtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isDark ? AppTheme.warmBone : AppTheme.deepTeal,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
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
}
