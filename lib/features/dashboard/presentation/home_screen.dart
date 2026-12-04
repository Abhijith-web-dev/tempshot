import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/classification_rules.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/motion_kit.dart';
import '../../../core/widgets/screenshot_thumbnail.dart';
import '../../swipe_cleaner/presentation/duplicate_cleaner_screen.dart';
import '../../swipe_cleaner/presentation/swipe_digest_screen.dart';
import '../../swipe_cleaner/presentation/trash_review_screen.dart';
import '../providers/screenshot_list_provider.dart';
import 'screenshot_detail_screen.dart';
import 'widgets/storage_meter_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reclaimedAsync = ref.watch(storageReclaimedProvider);
    final expiredAsync = ref.watch(expiredScreenshotsProvider);
    final activeAsync = ref.watch(activeSummariesProvider);
    final selectedCategory = ref.watch(selectedCategoryFilterProvider);
    final scanState = ref.watch(scanControllerProvider);
    final currentLimit = ref.watch(homePageLimitProvider);

    final reclaimed =
        reclaimedAsync.valueOrNull ?? (totalBytes: 0, totalCount: 0);
    final expired = expiredAsync.valueOrNull ?? const <TrackedScreenshot>[];
    final trashQueueCount =
        ref.watch(trashQueueSummariesProvider).valueOrNull?.length ?? 0;
    final duplicateCount = ref.watch(duplicateCopyCountProvider);
    final lastScanAt = ref.watch(lastScanAtProvider).valueOrNull;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('tempshot',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.headlineLarge),
                              const SizedBox(height: 2),
                              Text(
                                lastScanAt != null
                                    ? 'Last scan: ${_formatLastScan(lastScanAt)}'
                                    : 'Tap Scan to index screenshots',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        SpringTap(
                          onTap: () {
                            final next =
                                isDark ? ThemeMode.light : ThemeMode.dark;
                            ref
                                .read(themeModeProvider.notifier)
                                .setThemeMode(next);
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: theme.colorScheme.outlineVariant,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              isDark ? LucideIcons.sun : LucideIcons.moon,
                              size: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SpringTap(
                          onTap: scanState.isLoading
                              ? null
                              : () async {
                                  final summary = await ref
                                      .read(scanControllerProvider.notifier)
                                      .scanNow();
                                  if (!context.mounted || summary == null) {
                                    return;
                                  }
                                  final msg = summary.permissionGranted
                                      ? 'Scanned ${summary.processed} images (${summary.newCount} new screenshots)'
                                      : 'Gallery permission is required to scan Screenshots.';
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(SnackBar(content: Text(msg)));
                                },
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (scanState.isLoading)
                                  SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: theme.colorScheme.onPrimary,
                                    ),
                                  )
                                else
                                  Icon(
                                    LucideIcons.scan,
                                    size: 16,
                                    color: theme.colorScheme.onPrimary,
                                  ),
                                const SizedBox(width: 6),
                                Text(
                                  scanState.isLoading ? 'Scanning' : 'Scan',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: theme.colorScheme.onPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: SpringTap(
                            onTap: () => ref
                                .read(activeTabIndexProvider.notifier)
                                .state = 3,
                            child: Container(
                              height: 50,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 18),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(28),
                                border: Border.all(
                                  color: theme.colorScheme.outlineVariant,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    LucideIcons.search,
                                    size: 19,
                                    color: theme.textTheme.bodySmall?.color,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Search OCR text...',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SpringTap(
                          onTap: () => ref
                              .read(activeTabIndexProvider.notifier)
                              .state = 2,
                          child: Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              LucideIcons.slidersHorizontal,
                              size: 19,
                              color: theme.colorScheme.onPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _QuickUtilityTile(
                            icon: LucideIcons.layers,
                            label: 'Duplicates',
                            subtitle: duplicateCount > 0
                                ? '$duplicateCount extra copies'
                                : 'Find & clean copies',
                            highlight: duplicateCount > 0,
                            onTap: () {
                              Navigator.of(context).push(
                                MotionPageRoute<void>(
                                  builder: (_) =>
                                      const DuplicateCleanerScreen(),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuickUtilityTile(
                            icon: LucideIcons.trash2,
                            label: 'Delete Queue',
                            subtitle: trashQueueCount > 0
                                ? '$trashQueueCount queued'
                                : 'Review & delete',
                            isDanger: trashQueueCount > 0,
                            onTap: () {
                              Navigator.of(context).push(
                                MotionPageRoute<void>(
                                  builder: (_) => const TrashReviewScreen(),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (scanState.isLoading ||
                        (scanState.valueOrNull != null &&
                            !scanState.valueOrNull!.isComplete)) ...[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                scanState.valueOrNull != null &&
                                        scanState.valueOrNull!.total > 0
                                    ? 'Auto-recognizing screenshots: ${scanState.valueOrNull!.processed} / ${scanState.valueOrNull!.total}'
                                    : 'Scanning device storage for screenshots...',
                                style: theme.textTheme.labelLarge,
                              ),
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  minHeight: 6,
                                  value: (scanState.valueOrNull != null &&
                                          scanState.valueOrNull!.total > 0)
                                      ? scanState.valueOrNull!.processed /
                                          scanState.valueOrNull!.total
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ] else if (scanState.valueOrNull != null &&
                        !scanState.valueOrNull!.permissionGranted) ...[
                      Card(
                        color: theme.colorScheme.errorContainer,
                        child: ListTile(
                          leading: const Icon(LucideIcons.folderLock),
                          title: const Text('Gallery Permission Needed'),
                          subtitle: const Text(
                            'Grant access so tempshot can auto-fetch & classify screenshots.',
                          ),
                          trailing: FilledButton(
                            onPressed: () => ref
                                .read(scanControllerProvider.notifier)
                                .scanNow(),
                            child: const Text('Grant'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    StorageMeterCard(
                      reclaimedBytes: reclaimed.totalBytes,
                      sweptCount: reclaimed.totalCount,
                      expiredCount: expired.length,
                      onReviewExpired: () {
                        Navigator.of(context).push(
                          MotionPageRoute<void>(
                            builder: (_) => const SwipeDigestScreen(),
                          ),
                        );
                      },
                      onBatchSweep: expired.isEmpty
                          ? null
                          : () => _confirmBatchSweep(context, ref, expired),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),

            // Sticky category filter header while scrolling screenshot cards.
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickyCategoryHeaderDelegate(
                selectedCategory: selectedCategory,
                onSelectCategory: (catId) => ref
                    .read(selectedCategoryFilterProvider.notifier)
                    .state = catId,
              ),
            ),

            // Virtualized SliverList.builder for zero-lag scrolling on large libraries.
            activeAsync.when(
              loading: () => const SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                ),
              ),
              error: (err, _) => SliverToBoxAdapter(
                child: Center(child: Text('Error: $err')),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 112),
                    sliver: SliverToBoxAdapter(
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            children: [
                              Icon(
                                LucideIcons.sparkles,
                                size: 34,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Your Screenshots vault is clean',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Tap Scan above to index stored screenshots.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }

                final hasMore = items.length >= currentLimit;
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 112),
                  sliver: SliverList.builder(
                    itemCount: items.length + (hasMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == items.length) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: OutlinedButton(
                            onPressed: () => ref
                                .read(homePageLimitProvider.notifier)
                                .state = currentLimit + 40,
                            child: const Text('Load More Screenshots'),
                          ),
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _ScreenshotSummaryTile(item: items[index]),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmBatchSweep(
    BuildContext context,
    WidgetRef ref,
    List<TrackedScreenshot> expired,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Sweep ${expired.length} Expired Screenshots?'),
        content: const Text(
          'They will be moved to your OS Trash / Recently Deleted bin with a 30-day recovery window.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Move to Trash'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final ids = expired.map((e) => e.assetId).toList();
    final trashed = await ref.read(galleryServiceProvider).moveToOsTrash(ids);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Moved ${trashed.length} screenshots to OS Trash.')),
    );
  }

  static String _formatLastScan(DateTime dt) {
    final now = DateTime.now();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final isToday =
        dt.year == now.year && dt.month == now.month && dt.day == now.day;
    if (isToday) return 'Today $hh:$mm';
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }
}

class _StickyCategoryHeaderDelegate extends SliverPersistentHeaderDelegate {
  _StickyCategoryHeaderDelegate({
    required this.selectedCategory,
    required this.onSelectCategory,
  });

  final String selectedCategory;
  final ValueChanged<String> onSelectCategory;

  @override
  double get minExtent => 116;

  @override
  double get maxExtent => 116;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final theme = Theme.of(context);
    return ClipRect(
      child: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          border: overlapsContent
              ? Border(
                  bottom: BorderSide(color: theme.colorScheme.outlineVariant),
                )
              : null,
        ),
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Select category',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _CategoryPill(
                      label: 'All',
                      selected: selectedCategory == 'all',
                      onSelected: () => onSelectCategory('all'),
                    ),
                    for (final cat in ScreenshotCategory.values)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: _CategoryPill(
                          label: cat.label,
                          selected: selectedCategory == cat.id,
                          onSelected: () => onSelectCategory(cat.id),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_StickyCategoryHeaderDelegate oldDelegate) {
    return oldDelegate.selectedCategory != selectedCategory;
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SpringTap(
      pressedScale: 0.94,
      onTap: onSelected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? theme.colorScheme.primary
              : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected
                ? theme.colorScheme.onPrimary
                : theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _ScreenshotSummaryTile extends ConsumerWidget {
  const _ScreenshotSummaryTile({required this.item});

  final ScreenshotSummary item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final catColor = AppTheme.categoryColor(item.category);
    final catLabel = ScreenshotCategory.fromId(item.category).label;

    return SpringTap(
      pressedScale: 0.98,
      onTap: () async {
        final full =
            await ref.read(appDatabaseProvider).getByAssetId(item.assetId);
        if (!context.mounted || full == null) return;
        Navigator.of(context).push(
          MotionPageRoute<void>(
            builder: (_) => ScreenshotDetailScreen(item: full),
          ),
        );
      },
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Hero(
                tag: 'screenshot_${item.assetId}',
                child: ScreenshotThumbnail(
                  assetId: item.assetId,
                  width: 66,
                  height: 66,
                  borderRadius: 16,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: catColor.withAlpha(24),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              catLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: catColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        if (item.isBurstDuplicate) ...[
                          const SizedBox(width: 6),
                          Text(
                            'Duplicate',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.ocrPreview.isEmpty
                          ? _expiryText(item)
                          : item.ocrPreview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(_expiryText(item), style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(LucideIcons.moreVertical, size: 18),
                onSelected: (action) async {
                  final db = ref.read(appDatabaseProvider);
                  if (action == 'keep') {
                    await db.updateScreenshotStatus(
                      item.assetId,
                      ScreenshotStatus.kept,
                      clearExpiresAt: true,
                    );
                  } else if (action == 'trash') {
                    await ref
                        .read(galleryServiceProvider)
                        .moveToOsTrash([item.assetId]);
                  } else if (action.startsWith('move:')) {
                    await db.updateScreenshotCategory(
                      item.assetId,
                      action.substring(5),
                    );
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'keep',
                    child: Text('Keep Forever'),
                  ),
                  for (final cat in ScreenshotCategory.values)
                    if (cat.id != item.category)
                      PopupMenuItem(
                        value: 'move:${cat.id}',
                        child: Text('Move to ${cat.label}'),
                      ),
                  const PopupMenuItem(
                    value: 'trash',
                    child: Text('Move to Trash'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _expiryText(ScreenshotSummary item) {
    if (item.status == ScreenshotStatus.kept || item.expiresAt == null) {
      return 'Kept forever';
    }
    final diff = item.expiresAt!.difference(DateTime.now());
    if (diff.isNegative) return 'Expired • Ready for cleanup';
    if (diff.inDays >= 1) return 'Expires in ${diff.inDays}d';
    if (diff.inHours >= 1) return 'Expires in ${diff.inHours}h';
    return 'Expires in ${diff.inMinutes}m';
  }
}

class _QuickUtilityTile extends StatelessWidget {
  const _QuickUtilityTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
    this.highlight = false,
    this.isDanger = false,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlight;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bgColor = isDanger
        ? theme.colorScheme.errorContainer
        : (highlight
            ? theme.colorScheme.secondaryContainer
            : theme.colorScheme.surface);
    final iconColor = isDanger
        ? theme.colorScheme.error
        : theme.colorScheme.onSurface;

    return SpringTap(
      pressedScale: 0.97,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isDanger
                ? theme.colorScheme.error.withAlpha(70)
                : theme.colorScheme.outlineVariant,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontSize: 13.5,
                      color: isDanger ? theme.colorScheme.error : null,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                  ),
                ],
              ),
            ),
            Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: theme.textTheme.bodySmall?.color,
            ),
          ],
        ),
      ),
    );
  }
}
