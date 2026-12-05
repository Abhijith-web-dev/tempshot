import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_card_swiper/flutter_card_swiper.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/classification_rules.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/bento_ui.dart';
import '../../../core/widgets/motion_kit.dart';
import '../../../core/widgets/screenshot_thumbnail.dart';
import '../../dashboard/providers/screenshot_list_provider.dart';
import '../providers/swipe_queue_provider.dart';
import 'trash_review_screen.dart';

class SwipeDigestScreen extends ConsumerStatefulWidget {
  const SwipeDigestScreen({super.key, this.categoryFilter});

  final String? categoryFilter;

  @override
  ConsumerState<SwipeDigestScreen> createState() => _SwipeDigestScreenState();
}

class _SwipeDigestScreenState extends ConsumerState<SwipeDigestScreen> {
  final CardSwiperController _swiperController = CardSwiperController();
  List<TrackedScreenshot>? _deckItems;
  bool _deckCompleted = false;
  int _topCardIndex = 0;

  @override
  void dispose() {
    _swiperController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final expiredAsync = ref.watch(expiredScreenshotsProvider);
    final session = ref.watch(swipeSessionProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Swipe Digest')),
      body: expiredAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (expired) {
          final filtered = widget.categoryFilter == null
              ? expired
              : expired
                  .where((e) => e.category == widget.categoryFilter)
                  .toList();
          // Snapshot the deck on first load so mid-session DB updates don't shift indices.
          _deckItems ??= List<TrackedScreenshot>.from(filtered);
          final items = _deckItems!;

          if (items.isEmpty || _deckCompleted) {
            return _CompletionView(
              session: session,
              onOpenQueue: () {
                Navigator.of(context).pushReplacement(
                  MotionPageRoute<void>(
                    builder: (_) => const TrashReviewScreen(),
                  ),
                );
              },
              onCommitTrash: () async {
                final trashed =
                    await ref.read(swipeSessionProvider.notifier).commitTrash();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Moved ${trashed.length} screenshots to OS Trash.',
                    ),
                  ),
                );
                Navigator.of(context).pop();
              },
              onDone: () => Navigator.of(context).pop(),
            );
          }

          return Column(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
                child: Row(
                  children: [
                    Text(
                      '${items.length} to review',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Left: Trash • Up: +7d • Right: Keep',
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CardSwiper(
                  controller: _swiperController,
                  cardsCount: items.length,
                  numberOfCardsDisplayed:
                      items.length >= 3 ? 3 : items.length,
                  isLoop: false,
                  allowedSwipeDirection: const AllowedSwipeDirection.only(
                    left: true,
                    right: true,
                    up: true,
                  ),
                  onEnd: () => setState(() => _deckCompleted = true),
                  onSwipe: (prevIndex, currentIndex, direction) {
                    final item = items[prevIndex];
                    final nextIdx = currentIndex ?? items.length;
                    setState(() => _topCardIndex = nextIdx);
                    for (var offset = 1; offset <= 2; offset++) {
                      final idx = nextIdx + offset;
                      if (idx < items.length) {
                        ScreenshotThumbnail.prewarm(
                          context,
                          items[idx].assetId,
                          thumbSize: 800,
                        );
                      }
                    }
                    final notifier = ref.read(swipeSessionProvider.notifier);
                    if (direction == CardSwiperDirection.left) {
                      MotionHaptics.medium();
                      notifier.queueTrash(item.assetId);
                    } else if (direction == CardSwiperDirection.right) {
                      MotionHaptics.light();
                      notifier.keepForever(item.assetId);
                    } else if (direction == CardSwiperDirection.top) {
                      MotionHaptics.light();
                      notifier.snoozeSevenDays(item.assetId);
                    }
                    return true;
                  },
                  cardBuilder: (context, index, hPct, vPct) {
                    final item = items[index];
                    return _SwipeCard(
                      item: item,
                      isTopCard: index == _topCardIndex,
                      horizontalOffsetPct: hPct.toDouble(),
                      verticalOffsetPct: vPct.toDouble(),
                      onTap: () => _openFullScreenDetail(context, item),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _ActionCircleButton(
                      icon: LucideIcons.trash2,
                      color: Theme.of(context).colorScheme.error,
                      tooltip: 'Trash',
                      onPressed: () =>
                          _swiperController.swipe(CardSwiperDirection.left),
                    ),
                    _ActionCircleButton(
                      icon: LucideIcons.clock,
                      color: Colors.amber.shade700,
                      tooltip: 'Snooze +7d',
                      onPressed: () =>
                          _swiperController.swipe(CardSwiperDirection.top),
                    ),
                    _ActionCircleButton(
                      icon: LucideIcons.shieldCheck,
                      color: Colors.green.shade600,
                      tooltip: 'Keep Forever',
                      onPressed: () =>
                          _swiperController.swipe(CardSwiperDirection.right),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openFullScreenDetail(BuildContext context, TrackedScreenshot item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        builder: (_, scrollController) => ListView(
          controller: scrollController,
          padding: const EdgeInsets.all(20),
          children: [
            InteractiveViewer(
              child: ScreenshotThumbnail(
                assetId: item.assetId,
                width: double.infinity,
                height: 360,
                thumbSize: 900,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  'Extracted OCR Text',
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
                const Spacer(),
                if (item.ocrText.isNotEmpty)
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: item.ocrText));
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('Copied OCR text')),
                      );
                    },
                    icon: const Icon(LucideIcons.copy, size: 16),
                    label: const Text('Copy'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(
              item.ocrText.isEmpty
                  ? 'No text detected in this screenshot.'
                  : item.ocrText,
            ),
          ],
        ),
      ),
    );
  }
}

class _SwipeCard extends StatelessWidget {
  const _SwipeCard({
    required this.item,
    required this.isTopCard,
    required this.horizontalOffsetPct,
    required this.verticalOffsetPct,
    required this.onTap,
  });

  final TrackedScreenshot item;
  final bool isTopCard;
  final double horizontalOffsetPct;
  final double verticalOffsetPct;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final catColor = AppTheme.categoryColor(item.category);
    final catLabel = ScreenshotCategory.fromId(item.category).label;
    final storeOpacity =
        isTopCard ? (horizontalOffsetPct / 100).clamp(0.0, 1.0) : 0.0;
    final deleteOpacity =
        isTopCard ? (-horizontalOffsetPct / 100).clamp(0.0, 1.0) : 0.0;
    final snoozeOpacity =
        isTopCard ? (-verticalOffsetPct / 100).clamp(0.0, 1.0) : 0.0;

    return RepaintBoundary(
      child: SpringTap(
        pressedScale: 0.985,
        onTap: onTap,
        child: Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ScreenshotThumbnail(
                      assetId: item.assetId,
                      width: double.infinity,
                      height: double.infinity,
                      borderRadius: 0,
                      thumbSize: 800,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: catColor.withAlpha(26),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  catLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: catColor,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Tap to zoom',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        if (item.ocrText.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            item.ocrText.replaceAll('\n', ' '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (storeOpacity >= 0.10)
                Positioned(
                  top: 24,
                  left: 20,
                  child: Transform.rotate(
                    angle: -0.14,
                    child: _DigestStamp(
                      label: 'STORE',
                      color: const Color(0xFF10B981),
                      opacity: storeOpacity,
                    ),
                  ),
                ),
              if (deleteOpacity >= 0.10)
                Positioned(
                  top: 24,
                  right: 20,
                  child: Transform.rotate(
                    angle: 0.14,
                    child: _DigestStamp(
                      label: 'TRASH',
                      color: Theme.of(context).colorScheme.error,
                      opacity: deleteOpacity,
                    ),
                  ),
                ),
              if (snoozeOpacity >= 0.14 &&
                  snoozeOpacity > storeOpacity &&
                  snoozeOpacity > deleteOpacity)
                Positioned(
                  bottom: 96,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: _DigestStamp(
                      label: '+7 DAYS',
                      color: Colors.amber.shade600,
                      opacity: snoozeOpacity,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DigestStamp extends StatelessWidget {
  const _DigestStamp({
    required this.label,
    required this.color,
    required this.opacity,
  });

  final String label;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final alpha = opacity.clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: AppTheme.deepTeal.withValues(alpha: 0.88 * alpha),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: alpha), width: 2.2),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color.withValues(alpha: alpha),
          fontSize: 16,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _ActionCircleButton extends StatelessWidget {
  const _ActionCircleButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SpringTap(
        pressedScale: 0.9,
        onTap: onPressed,
        child: Container(
          width: 62,
          height: 62,
          decoration: BoxDecoration(
            color: color.withAlpha(26),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 26, color: color),
        ),
      ),
    );
  }
}

class _CompletionView extends StatelessWidget {
  const _CompletionView({
    required this.session,
    required this.onOpenQueue,
    required this.onCommitTrash,
    required this.onDone,
  });

  final SwipeSessionState session;
  final VoidCallback onOpenQueue;
  final VoidCallback onCommitTrash;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final trashCount = session.queuedForTrashIds.length;
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: BentoSlab(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const GestureTrailGraphic(size: 126),
              const SizedBox(height: 16),
              Text(
                'Digest Complete',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: AppTheme.warmBone,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$trashCount added to Delete Queue • ${session.keptCount} kept • ${session.snoozedCount} snoozed',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppTheme.warmBone.withValues(alpha: 0.74),
                ),
              ),
              const SizedBox(height: 24),
              if (trashCount > 0) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.lavender,
                      foregroundColor: AppTheme.deepTeal,
                    ),
                    onPressed: onOpenQueue,
                    icon: const Icon(LucideIcons.listChecks),
                    label: Text('Open Delete Queue ($trashCount)'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.warmBone,
                      side: BorderSide(
                        color: AppTheme.warmBone.withValues(alpha: 0.28),
                      ),
                    ),
                    onPressed: session.isCommitting ? null : onCommitTrash,
                    icon: const Icon(LucideIcons.trash2),
                    label: Text(
                      session.isCommitting
                          ? 'Moving to OS Trash...'
                          : 'Move $trashCount to OS Trash',
                    ),
                  ),
                ),
              ] else
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.lavender,
                      foregroundColor: AppTheme.deepTeal,
                    ),
                    onPressed: onDone,
                    child: const Text('Back to Home'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
