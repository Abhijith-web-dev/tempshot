import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/classification_rules.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/bento_ui.dart';
import '../../../core/widgets/motion_kit.dart';
import '../../../core/widgets/screenshot_thumbnail.dart';
import '../../dashboard/presentation/screenshot_detail_screen.dart';
import '../../dashboard/providers/screenshot_list_provider.dart';

/// Delete Queue Page displaying all left-swiped screenshots in a visual
/// grid with multi-select Restore or Permanent Device Deletion.
class TrashReviewScreen extends ConsumerStatefulWidget {
  const TrashReviewScreen({super.key, this.isEmbeddedTab = false});

  final bool isEmbeddedTab;

  @override
  ConsumerState<TrashReviewScreen> createState() => _TrashReviewScreenState();
}

class _TrashReviewScreenState extends ConsumerState<TrashReviewScreen> {
  final Set<String> _selectedIds = <String>{};
  bool _isDeleting = false;

  @override
  Widget build(BuildContext context) {
    final queueAsync = ref.watch(trashQueueSummariesProvider);
    final theme = Theme.of(context);
    final items = queueAsync.valueOrNull ?? const <ScreenshotSummary>[];

    // Prune stale selections after restore/delete.
    final validIds = items.map((e) => e.assetId).toSet();
    _selectedIds.removeWhere((id) => !validIds.contains(id));

    final allSelected =
        items.isNotEmpty && _selectedIds.length == items.length;
    final targetItems = _selectedIds.isEmpty
        ? items
        : items.where((e) => _selectedIds.contains(e.assetId)).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedIds.isEmpty
              ? 'Delete Queue (${items.length})'
              : '${_selectedIds.length} Selected',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: () {
                setState(() {
                  if (allSelected) {
                    _selectedIds.clear();
                  } else {
                    _selectedIds
                      ..clear()
                      ..addAll(validIds);
                  }
                });
              },
              child: Text(allSelected ? 'Clear' : 'Select All'),
            ),
        ],
      ),
      body: queueAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (items) {
          if (items.isEmpty) {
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
                        'Delete Queue is empty',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: AppTheme.warmBone,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Swipe left on any screenshot in the Swipe tab to stage its location here.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.warmBone.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final targetBytes = targetItems.fold<int>(
            0,
            (sum, item) => sum + item.fileSizeBytes,
          );
          final targetMb = (targetBytes / (1024 * 1024)).toStringAsFixed(1);
          final isSelectionMode = _selectedIds.isNotEmpty;

          return Column(
            children: [
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.72,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final selected = _selectedIds.contains(item.assetId);
                    return _TrashGridCard(
                      item: item,
                      selected: selected,
                      onToggleSelect: () {
                        setState(() {
                          if (selected) {
                            _selectedIds.remove(item.assetId);
                          } else {
                            _selectedIds.add(item.assetId);
                          }
                        });
                      },
                      onOpenPreview: () async {
                        final full = await ref
                            .read(appDatabaseProvider)
                            .getByAssetId(item.assetId);
                        if (!context.mounted || full == null) return;
                        Navigator.of(context).push(
                          MotionPageRoute<void>(
                            builder: (_) => ScreenshotDetailScreen(item: full),
                          ),
                        );
                      },
                      onRestoreOne: () => ref
                          .read(appDatabaseProvider)
                          .restoreFromTrashQueue([item.assetId]),
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                bottom: !widget.isEmbeddedTab,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    widget.isEmbeddedTab ? 98 : 16,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isDeleting
                              ? null
                              : () async {
                                  final ids =
                                      targetItems.map((e) => e.assetId).toList();
                                  await ref
                                      .read(appDatabaseProvider)
                                      .restoreFromTrashQueue(ids);
                                  if (mounted) {
                                    setState(_selectedIds.clear);
                                  }
                                },
                          icon: const Icon(LucideIcons.rotateCcw, size: 17),
                          label: Text(
                            isSelectionMode
                                ? 'Restore (${targetItems.length})'
                                : 'Restore All',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: SpringTap(
                          onTap: _isDeleting
                              ? null
                              : () => _confirmDelete(
                                    context,
                                    targetItems,
                                    targetMb,
                                  ),
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: theme.colorScheme.error,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _isDeleting
                                ? null
                                : () => _confirmDelete(
                                      context,
                                      targetItems,
                                      targetMb,
                                    ),
                            icon: const Icon(LucideIcons.trash2, size: 18),
                            label: Text(
                              _isDeleting
                                  ? 'Deleting...'
                                  : 'Delete (${targetItems.length} • $targetMb MB)',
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

  Future<void> _confirmDelete(
    BuildContext context,
    List<ScreenshotSummary> targetItems,
    String targetMb,
  ) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${targetItems.length} Screenshots ($targetMb MB)?'),
        content: const Text(
          'Choose permanent deletion from your device or move to the 30-day OS Trash bin.',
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
    setState(() => _isDeleting = true);
    try {
      final ids = targetItems.map((e) => e.assetId).toList();
      final gallery = ref.read(galleryServiceProvider);
      final deleted = choice == 'permanent'
          ? await gallery.deletePermanentlyFromDevice(ids)
          : await gallery.moveToOsTrash(ids);

      if (!context.mounted) return;
      setState(() => _selectedIds.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            choice == 'permanent'
                ? 'Permanently deleted ${deleted.length} screenshots from device.'
                : 'Moved ${deleted.length} screenshots to OS Trash.',
          ),
        ),
      );
      if (!widget.isEmbeddedTab &&
          Navigator.of(context).canPop() &&
          deleted.length == targetItems.length) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }
}

class _TrashGridCard extends StatelessWidget {
  const _TrashGridCard({
    required this.item,
    required this.selected,
    required this.onToggleSelect,
    required this.onOpenPreview,
    required this.onRestoreOne,
  });

  final ScreenshotSummary item;
  final bool selected;
  final VoidCallback onToggleSelect;
  final VoidCallback onOpenPreview;
  final VoidCallback onRestoreOne;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final catColor = AppTheme.categoryColor(item.category);
    final catLabel = ScreenshotCategory.fromId(item.category).label;

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: selected
              ? theme.colorScheme.error
              : theme.colorScheme.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onOpenPreview,
        onLongPress: onToggleSelect,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ScreenshotThumbnail(
                    assetId: item.assetId,
                    width: double.infinity,
                    height: double.infinity,
                    borderRadius: 0,
                    thumbSize: 320,
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: GestureDetector(
                      onTap: onToggleSelect,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: selected
                              ? theme.colorScheme.error
                              : Colors.black.withAlpha(110),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: Icon(
                          selected ? LucideIcons.check : LucideIcons.circle,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    catLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: catColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.filePath.isNotEmpty
                        ? item.filePath
                        : 'Asset ID: ${item.assetId}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 10.5),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${(item.fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: onRestoreOne,
                        child: Text(
                          'Restore',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
