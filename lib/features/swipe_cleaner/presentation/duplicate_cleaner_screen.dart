import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/classification_rules.dart';
import '../../../core/database/app_database.dart';
import '../../../core/services/ocr_classifier_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/bento_ui.dart';
import '../../../core/widgets/motion_kit.dart';
import '../../../core/widgets/screenshot_thumbnail.dart';
import '../../dashboard/presentation/screenshot_detail_screen.dart';
import '../../dashboard/providers/screenshot_list_provider.dart';

/// Separate dedicated page for ultra-fast duplicate image detection & bulk deletion.
class DuplicateCleanerScreen extends ConsumerStatefulWidget {
  const DuplicateCleanerScreen({super.key});

  @override
  ConsumerState<DuplicateCleanerScreen> createState() =>
      _DuplicateCleanerScreenState();
}

class _DuplicateCleanerScreenState
    extends ConsumerState<DuplicateCleanerScreen> {
  final Set<String> _selectedIds = <String>{};
  bool _initializedDefaults = false;
  bool _isBusy = false;
  bool _isIndexing = false;

  Future<void> _indexHashes({bool showFeedback = true}) async {
    if (_isIndexing) return;
    setState(() => _isIndexing = true);
    try {
      final indexed =
          await ref.read(galleryServiceProvider).indexMissingDuplicateHashes();
      if (!mounted || !showFeedback) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            indexed > 0
                ? 'Indexed $indexed images for visual duplicate detection.'
                : 'All images are already hash-indexed.',
          ),
        ),
      );
    } catch (_) {
      // Safe fallback when running headless tests without native PhotoManager channel.
    } finally {
      if (mounted) setState(() => _isIndexing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final clustersAsync = ref.watch(duplicateClustersProvider);
    final theme = Theme.of(context);
    final clusters =
        clustersAsync.valueOrNull ?? const <DuplicateCluster>[];

    final allCopyIds = <String>{
      for (final c in clusters)
        for (final copy in c.copies) copy.assetId,
    };
    final allItemIds = <String>{
      for (final c in clusters)
        for (final item in c.allItems) item.assetId,
    };

    if (!_initializedDefaults && clusters.isNotEmpty) {
      _selectedIds
        ..clear()
        ..addAll(allCopyIds);
      _initializedDefaults = true;
    } else {
      _selectedIds.removeWhere((id) => !allItemIds.contains(id));
    }

    final itemById = <String, ScreenshotSummary>{
      for (final c in clusters)
        for (final item in c.allItems) item.assetId: item,
    };
    final selectedItems = [
      for (final id in _selectedIds)
        if (itemById.containsKey(id)) itemById[id]!,
    ];
    final selectedBytes = selectedItems.fold<int>(
      0,
      (sum, item) => sum + item.fileSizeBytes,
    );
    final selectedMb = (selectedBytes / (1024 * 1024)).toStringAsFixed(1);
    final allExtrasSelected = allCopyIds.isNotEmpty &&
        allCopyIds.every((id) => _selectedIds.contains(id));

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Duplicates (${allCopyIds.length})',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (clusters.isNotEmpty)
            TextButton(
              onPressed: () {
                setState(() {
                  if (allExtrasSelected) {
                    _selectedIds.clear();
                  } else {
                    _selectedIds
                      ..clear()
                      ..addAll(allCopyIds);
                  }
                });
              },
              child: Text(allExtrasSelected ? 'Clear' : 'Auto-Select'),
            ),
          IconButton(
            tooltip: 'Fast visual hash scan',
            onPressed: _isIndexing ? null : () => _indexHashes(),
            icon: _isIndexing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(LucideIcons.refreshCw, size: 19),
          ),
        ],
      ),
      body: clustersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (clusters) {
          if (clusters.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: BentoSlab(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const GestureTrailGraphic(size: 118),
                      const SizedBox(height: 14),
                      Text(
                        'No duplicate images found',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: AppTheme.warmBone,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Run Fast Hash Scan to index any older screenshots for exact & near-identical visual matching.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.warmBone.withValues(alpha: 0.72),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.lavender,
                          foregroundColor: AppTheme.deepTeal,
                        ),
                        onPressed: _isIndexing ? null : () => _indexHashes(),
                        icon: const Icon(LucideIcons.sparkles, size: 17),
                        label: Text(
                          _isIndexing ? 'Indexing...' : 'Fast Hash Scan',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final totalExtraBytes = clusters.fold<int>(
            0,
            (sum, c) => sum + c.reclaimableBytes,
          );
          final totalExtraMb =
              (totalExtraBytes / (1024 * 1024)).toStringAsFixed(1);

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: BentoSlab(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  radius: 22,
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.layers,
                        size: 19,
                        color: AppTheme.lavender,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${clusters.length} duplicate groups • $totalExtraMb MB reclaimable',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: AppTheme.warmBone,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const LavenderPillBadge(label: 'dHASH'),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: clusters.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final cluster = clusters[index];
                    return RepaintBoundary(
                      child: _DuplicateClusterCard(
                        cluster: cluster,
                        selectedIds: _selectedIds,
                        onToggleId: (id) {
                          setState(() {
                            if (_selectedIds.contains(id)) {
                              _selectedIds.remove(id);
                            } else {
                              _selectedIds.add(id);
                            }
                          });
                        },
                        onPreviewId: (id) async {
                          final full = await ref
                              .read(appDatabaseProvider)
                              .getByAssetId(id);
                          if (!context.mounted || full == null) return;
                          Navigator.of(context).push(
                            MotionPageRoute<void>(
                              builder: (_) =>
                                  ScreenshotDetailScreen(item: full),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _isBusy || selectedItems.isEmpty
                              ? null
                              : () => _queueSelected(selectedItems),
                          child: Text(
                            'Queue (${selectedItems.length})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: SpringTap(
                          onTap: _isBusy || selectedItems.isEmpty
                              ? null
                              : () => _confirmDelete(
                                    context,
                                    selectedItems,
                                    selectedMb,
                                  ),
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: theme.colorScheme.error,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _isBusy || selectedItems.isEmpty
                                ? null
                                : () => _confirmDelete(
                                      context,
                                      selectedItems,
                                      selectedMb,
                                    ),
                            icon: const Icon(LucideIcons.trash2, size: 18),
                            label: Text(
                              _isBusy
                                  ? 'Deleting...'
                                  : 'Delete (${selectedItems.length} • $selectedMb MB)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _queueSelected(List<ScreenshotSummary> selectedItems) async {
    setState(() => _isBusy = true);
    try {
      final ids = selectedItems.map((e) => e.assetId).toList();
      await ref.read(appDatabaseProvider).queueForTrash(ids);
      if (!mounted) return;
      setState(() => _selectedIds.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Moved ${ids.length} duplicates to Delete Queue.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    List<ScreenshotSummary> targets,
    String mb,
  ) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${targets.length} Duplicates ($mb MB)?'),
        content: const Text(
          'Your original keeper copy stays safe. Choose permanent deletion or move duplicates to OS Trash.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, 'os_trash'),
            child: const Text('OS Trash'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, 'permanent'),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );
    if (choice == null) return;

    setState(() => _isBusy = true);
    try {
      final ids = targets.map((e) => e.assetId).toList();
      final gallery = ref.read(galleryServiceProvider);
      final removed = choice == 'permanent'
          ? await gallery.deletePermanentlyFromDevice(ids)
          : await gallery.moveToOsTrash(ids);
      if (!context.mounted) return;
      setState(() => _selectedIds.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            choice == 'permanent'
                ? 'Permanently deleted ${removed.length} duplicate images.'
                : 'Moved ${removed.length} duplicate images to OS Trash.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }
}

class _DuplicateClusterCard extends StatelessWidget {
  const _DuplicateClusterCard({
    required this.cluster,
    required this.selectedIds,
    required this.onToggleId,
    required this.onPreviewId,
  });

  final DuplicateCluster cluster;
  final Set<String> selectedIds;
  final ValueChanged<String> onToggleId;
  final ValueChanged<String> onPreviewId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final catLabel = ScreenshotCategory.fromId(cluster.keeper.category).label;
    final extraMb =
        (cluster.reclaimableBytes / (1024 * 1024)).toStringAsFixed(1);
    final items = cluster.allItems;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    '${cluster.reason} • $catLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '${cluster.copies.length} extra • $extraMb MB',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 158,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final item = items[idx];
                  final isKeeper = idx == 0;
                  final selected = selectedIds.contains(item.assetId);
                  final mb = (item.fileSizeBytes / (1024 * 1024))
                      .toStringAsFixed(1);

                  return GestureDetector(
                    onTap: () => onToggleId(item.assetId),
                    onLongPress: () => onPreviewId(item.assetId),
                    child: Container(
                      width: 112,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected
                              ? theme.colorScheme.error
                              : (isKeeper
                                  ? const Color(0xFF059669)
                                  : theme.colorScheme.outlineVariant),
                          width: (selected || isKeeper) ? 2 : 1,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ScreenshotThumbnail(
                            assetId: item.assetId,
                            width: 112,
                            height: 158,
                            borderRadius: 0,
                            thumbSize: 280,
                          ),
                          Positioned(
                            top: 6,
                            left: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isKeeper
                                    ? const Color(0xFF059669)
                                    : (selected
                                        ? theme.colorScheme.error
                                        : Colors.black.withAlpha(150)),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                isKeeper ? 'KEEP' : 'COPY',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: selected
                                    ? theme.colorScheme.error
                                    : Colors.black.withAlpha(110),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.5,
                                ),
                              ),
                              child: Icon(
                                selected
                                    ? LucideIcons.check
                                    : LucideIcons.circle,
                                size: 13,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              color: Colors.black.withAlpha(140),
                              child: Text(
                                '$mb MB',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
