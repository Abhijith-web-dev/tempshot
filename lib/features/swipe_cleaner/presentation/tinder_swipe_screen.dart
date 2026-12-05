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
import 'duplicate_cleaner_screen.dart';
import 'trash_review_screen.dart';

/// Dedicated Tinder-style swipe page styled after SwipeDigestScreen:
/// - Swipe Left: Stage location reference in separate Delete Review Queue
/// - Swipe Up: Snooze TTL (+7 days)
/// - Swipe Right: Store location reference (`kept`, zero image copy)
/// - Tap: Full-screen zoom + copyable OCR text
class TinderSwipeScreen extends ConsumerStatefulWidget {
  const TinderSwipeScreen({super.key});

  @override
  ConsumerState<TinderSwipeScreen> createState() => _TinderSwipeScreenState();
}

class _TinderSwipeScreenState extends ConsumerState<TinderSwipeScreen> {
  final CardSwiperController _controller = CardSwiperController();
  List<ScreenshotSummary> _deckItems = const [];
  final Set<String> _swipedIds = {};
  final Set<String> _leftLiveIds = {};
  final List<({String assetId, String prevStatus, DateTime? prevExpiresAt})>
      _undoStack = [];
  bool _deckExpiredOnly = false;
  int _deckEpoch = 0;
  int _topCardIndex = 0;

  void _syncDeck(List<ScreenshotSummary> liveItems, bool expiredOnly) {
    if (liveItems.isEmpty) {
      if (_deckItems.isNotEmpty) {
        _deckItems = const [];
        _topCardIndex = 0;
      }
      _swipedIds.clear();
      _leftLiveIds.clear();
      _deckExpiredOnly = expiredOnly;
      return;
    }

    final liveIds = liveItems.map((e) => e.assetId).toSet();
    // Mark swiped items only after the DB stream actually drops them, so an
    // in-flight async DB write or a +7d snooze never triggers a false deck reset.
    for (final id in _swipedIds) {
      if (!liveIds.contains(id)) {
        _leftLiveIds.add(id);
      }
    }

    final restoredSwipedItem = liveItems.any(
      (item) => _leftLiveIds.contains(item.assetId),
    );
    if (_deckItems.isEmpty ||
        _deckExpiredOnly != expiredOnly ||
        _topCardIndex >= _deckItems.length ||
        restoredSwipedItem) {
      _deckItems = List<ScreenshotSummary>.of(liveItems);
      _swipedIds.clear();
      _leftLiveIds.clear();
      _undoStack.clear();
      _deckExpiredOnly = expiredOnly;
      _topCardIndex = 0;
      _deckEpoch++;
    }
  }

  void _prewarmAhead(int startIndex) {
    if (!mounted) return;
    for (var offset = 1; offset <= 2; offset++) {
      final idx = startIndex + offset;
      if (idx >= 0 && idx < _deckItems.length) {
        ScreenshotThumbnail.prewarm(context, _deckItems[idx].assetId);
      }
    }
  }

  Future<void> _undoLastSwipe() async {
    if (_undoStack.isEmpty) return;
    final last = _undoStack.removeLast();
    _swipedIds.remove(last.assetId);
    _leftLiveIds.remove(last.assetId);
    MotionHaptics.selection();
    _controller.undo();
    if (_topCardIndex > 0) {
      setState(() => _topCardIndex--);
    }
    await ref.read(appDatabaseProvider).updateScreenshotStatus(
          last.assetId,
          last.prevStatus,
          expiresAt: last.prevExpiresAt,
          clearExpiresAt: last.prevExpiresAt == null,
        );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final expiredOnly = ref.watch(tinderExpiredOnlyProvider);
    final candidatesAsync = ref.watch(swipeCandidatesProvider);
    final trashQueueAsync = ref.watch(trashQueueSummariesProvider);
    final dupCount = ref.watch(duplicateCopyCountProvider);
    final trashQueue =
        trashQueueAsync.valueOrNull ?? const <ScreenshotSummary>[];
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BentoSlab(
                    padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Swipe',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: AppTheme.warmBone,
                                  fontSize: 22,
                                ),
                              ),
                              Text(
                                'Fast gesture cleanup deck',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color:
                                      AppTheme.warmBone.withValues(alpha: 0.66),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        SpringTap(
                          onTap: () {
                            Navigator.of(context).push(
                              MotionPageRoute<void>(
                                builder: (_) => const TrashReviewScreen(),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: trashQueue.isEmpty
                                  ? AppTheme.lavender
                                  : theme.colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.trash2,
                                  size: 14,
                                  color: trashQueue.isEmpty
                                      ? AppTheme.deepTeal
                                      : theme.colorScheme.error,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'Queue (${trashQueue.length})',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                    color: trashQueue.isEmpty
                                        ? AppTheme.deepTeal
                                        : theme.colorScheme.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _FilterTogglePill(
                          label: 'All Pending',
                          selected: !expiredOnly,
                          onTap: () => ref
                              .read(tinderExpiredOnlyProvider.notifier)
                              .state = false,
                        ),
                        const SizedBox(width: 8),
                        _FilterTogglePill(
                          label: 'Expired',
                          selected: expiredOnly,
                          onTap: () => ref
                              .read(tinderExpiredOnlyProvider.notifier)
                              .state = true,
                        ),
                        const SizedBox(width: 8),
                        SpringTap(
                          onTap: () {
                            Navigator.of(context).push(
                              MotionPageRoute<void>(
                                builder: (_) => const DuplicateCleanerScreen(),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: dupCount > 0
                                  ? AppTheme.lavender
                                  : theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: dupCount > 0
                                    ? Colors.transparent
                                    : theme.colorScheme.outlineVariant,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.layers,
                                  size: 14,
                                  color: dupCount > 0
                                      ? AppTheme.deepTeal
                                      : theme.colorScheme.onSurface,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  dupCount > 0 ? 'Dupes ($dupCount)' : 'Dupes',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                    color: dupCount > 0
                                        ? AppTheme.deepTeal
                                        : theme.colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: candidatesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(child: Text('Error: $err')),
                data: (items) {
                  if (items.isEmpty) {
                    _syncDeck(items, expiredOnly);
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                        child: BentoSlab(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const GestureTrailGraphic(size: 126),
                              const SizedBox(height: 14),
                              Text(
                                'Nothing left to swipe',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: AppTheme.warmBone,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                trashQueue.isEmpty
                                    ? 'All your screenshots are sorted.'
                                    : '${trashQueue.length} items are staged in your Trash Queue.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color:
                                      AppTheme.warmBone.withValues(alpha: 0.72),
                                ),
                              ),
                              if (trashQueue.isNotEmpty) ...[
                                const SizedBox(height: 18),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppTheme.lavender,
                                    foregroundColor: AppTheme.deepTeal,
                                  ),
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MotionPageRoute<void>(
                                        builder: (_) =>
                                            const TrashReviewScreen(),
                                      ),
                                    );
                                  },
                                  icon: const Icon(LucideIcons.trash2, size: 18),
                                  label: Text(
                                    'Review Trash (${trashQueue.length})',
                                  ),
                                ),
                              ],
                              if (_undoStack.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppTheme.warmBone,
                                    side: BorderSide(
                                      color: AppTheme.warmBone
                                          .withValues(alpha: 0.28),
                                    ),
                                  ),
                                  onPressed: _undoLastSwipe,
                                  icon: const Icon(
                                    LucideIcons.rotateCcw,
                                    size: 16,
                                  ),
                                  label: const Text('Undo Last Swipe'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  }

                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 6,
                        ),
                        child: Row(
                          children: [
                            Text(
                              '${items.length} to review',
                              style: theme.textTheme.labelLarge,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Left: Trash • Up: +7d • Right: Store',
                                textAlign: TextAlign.end,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            _syncDeck(items, expiredOnly);
                            final deck = _deckItems;
                            return CardSwiper(
                              key: ValueKey('deck_${expiredOnly}_$_deckEpoch'),
                              controller: _controller,
                              cardsCount: deck.length,
                              numberOfCardsDisplayed:
                                  deck.length >= 2 ? 2 : deck.length,
                              backCardOffset: const Offset(0, 20),
                              scale: 0.94,
                              isLoop: false,
                              allowedSwipeDirection:
                                  const AllowedSwipeDirection.only(
                                left: true,
                                right: true,
                                up: true,
                              ),
                              onSwipe: (prevIndex, currentIndex, direction) {
                                final item = deck[prevIndex];
                                _swipedIds.add(item.assetId);
                                _undoStack.add((
                                  assetId: item.assetId,
                                  prevStatus: item.status,
                                  prevExpiresAt: item.expiresAt,
                                ));
                                final nextIdx = currentIndex ?? deck.length;
                                setState(() => _topCardIndex = nextIdx);
                                _prewarmAhead(nextIdx);

                                if (direction == CardSwiperDirection.right) {
                                  MotionHaptics.light();
                                } else if (direction ==
                                    CardSwiperDirection.left) {
                                  MotionHaptics.medium();
                                } else if (direction ==
                                    CardSwiperDirection.top) {
                                  MotionHaptics.light();
                                }

                                // Commit DB update immediately; `_syncDeck` keeps the active
                                // CardSwiper deck intact so 60fps fling animations never glitch.
                                final db = ref.read(appDatabaseProvider);
                                if (direction == CardSwiperDirection.right) {
                                  db.updateScreenshotStatus(
                                    item.assetId,
                                    ScreenshotStatus.kept,
                                    clearExpiresAt: true,
                                  );
                                } else if (direction ==
                                    CardSwiperDirection.left) {
                                  db.updateScreenshotStatus(
                                    item.assetId,
                                    ScreenshotStatus.trashQueued,
                                  );
                                } else if (direction ==
                                    CardSwiperDirection.top) {
                                  db.updateScreenshotStatus(
                                    item.assetId,
                                    ScreenshotStatus.pending,
                                    expiresAt: DateTime.now().add(
                                      const Duration(days: 7),
                                    ),
                                  );
                                }
                                return true;
                              },
                              cardBuilder: (
                                context,
                                index,
                                horizontalOffsetPct,
                                verticalOffsetPct,
                              ) {
                                final item = deck[index];
                                return _SwipeDigestStyleCard(
                                  key: ValueKey(item.assetId),
                                  item: item,
                                  isTopCard: index == _topCardIndex,
                                  horizontalOffsetPct:
                                      horizontalOffsetPct.toDouble(),
                                  verticalOffsetPct:
                                      verticalOffsetPct.toDouble(),
                                  onTap: () =>
                                      _openFullScreenDetail(context, item),
                                );
                              },
                            );
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 6, 18, 108),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _DigestActionButton(
                              icon: LucideIcons.rotateCcw,
                              label: 'Undo',
                              color: _undoStack.isEmpty
                                  ? theme.disabledColor
                                  : theme.colorScheme.onSurface,
                              onPressed:
                                  _undoStack.isEmpty ? () {} : _undoLastSwipe,
                            ),
                            _DigestActionButton(
                              icon: LucideIcons.trash2,
                              label: 'Delete',
                              color: theme.colorScheme.error,
                              onPressed: () =>
                                  _controller.swipe(CardSwiperDirection.left),
                            ),
                            _DigestActionButton(
                              icon: LucideIcons.clock,
                              label: '+7d',
                              color: Colors.amber.shade700,
                              onPressed: () =>
                                  _controller.swipe(CardSwiperDirection.top),
                            ),
                            _DigestActionButton(
                              icon: LucideIcons.shieldCheck,
                              label: 'Store',
                              color: Colors.green.shade600,
                              onPressed: () =>
                                  _controller.swipe(CardSwiperDirection.right),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFullScreenDetail(
    BuildContext context,
    ScreenshotSummary summary,
  ) async {
    final full =
        await ref.read(appDatabaseProvider).getByAssetId(summary.assetId);
    if (!context.mounted) return;
    final fullOcr = full != null
        ? AppDatabase.decompressOcrText(full)
        : summary.ocrPreview;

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
                assetId: summary.assetId,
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
                if (fullOcr.isNotEmpty)
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: fullOcr));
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
              fullOcr.isEmpty
                  ? 'No text detected in this screenshot.'
                  : fullOcr,
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterTogglePill extends StatelessWidget {
  const _FilterTogglePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return SpringTap(
      pressedScale: 0.94,
      enableHaptics: false,
      onTap: () {
        MotionHaptics.selection();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? AppTheme.lavender : AppTheme.deepTeal)
              : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? Colors.transparent
                : theme.colorScheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected
                ? (isDark ? AppTheme.deepTeal : AppTheme.warmBone)
                : theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _SwipeDigestStyleCard extends StatelessWidget {
  const _SwipeDigestStyleCard({
    super.key,
    required this.item,
    required this.isTopCard,
    required this.horizontalOffsetPct,
    required this.verticalOffsetPct,
    required this.onTap,
  });

  final ScreenshotSummary item;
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

    final activeEdgeColor = deleteOpacity >= 0.10
        ? Theme.of(context).colorScheme.error
        : (storeOpacity >= 0.10
            ? const Color(0xFF10B981)
            : (snoozeOpacity >= 0.12 ? Colors.amber.shade600 : null));
    final activeEdgeAlpha =
        [deleteOpacity, storeOpacity, snoozeOpacity].reduce(
      (a, b) => a > b ? a : b,
    );

    return RepaintBoundary(
      child: SpringTap(
        pressedScale: 0.985,
        onTap: onTap,
        child: Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: activeEdgeColor != null
                ? BorderSide(
                    color: activeEdgeColor.withValues(alpha: activeEdgeAlpha),
                    width: 2.5,
                  )
                : BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
          ),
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
                    thumbSize: 720,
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
                      if (item.ocrPreview.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          item.ocrPreview,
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
                  child: _SwipeStamp(
                    label: 'STORE',
                    icon: LucideIcons.shieldCheck,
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
                  child: _SwipeStamp(
                    label: 'TRASH',
                    icon: LucideIcons.trash2,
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
                  child: _SwipeStamp(
                    label: '+7 DAYS',
                    icon: LucideIcons.clock,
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

class _SwipeStamp extends StatelessWidget {
  const _SwipeStamp({
    required this.label,
    required this.icon,
    required this.color,
    this.opacity = 1.0,
  });

  final String label;
  final IconData icon;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final alpha = opacity.clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.deepTeal.withValues(alpha: 0.88 * alpha),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: color.withValues(alpha: alpha),
          width: 2.2,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.25 * alpha),
            blurRadius: 16,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: color.withValues(alpha: alpha)),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color.withValues(alpha: alpha),
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _DigestActionButton extends StatelessWidget {
  const _DigestActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SpringTap(
      pressedScale: 0.9,
      onTap: onPressed,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: color.withAlpha(26),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 24, color: color),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
