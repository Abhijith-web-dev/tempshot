import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/classification_rules.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/motion_kit.dart';
import '../../../core/widgets/screenshot_thumbnail.dart';
import '../providers/screenshot_list_provider.dart';

/// Screen-2 inspired detail screen with Hero image, floating circular controls,
/// overlapping rounded sheet, OCR copy, and horizontal related captures.
class ScreenshotDetailScreen extends ConsumerWidget {
  const ScreenshotDetailScreen({super.key, required this.item});

  final TrackedScreenshot item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final category = ScreenshotCategory.fromId(item.category);
    final catColor = AppTheme.categoryColor(item.category);
    final relatedAsync = ref.watch(activeScreenshotsProvider);
    final isKept = item.status == ScreenshotStatus.kept;
    final fullOcrText = AppDatabase.decompressOcrText(item);

    return Scaffold(
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 360,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(
                        tag: 'screenshot_${item.assetId}',
                        child: ScreenshotThumbnail(
                          assetId: item.assetId,
                          width: double.infinity,
                          height: 360,
                          borderRadius: 0,
                          thumbSize: 900,
                        ),
                      ),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _CircleIconBtn(
                                  icon: LucideIcons.chevronLeft,
                                  onTap: () => Navigator.of(context).pop(),
                                ),
                                _CircleIconBtn(
                                  icon: isKept
                                      ? LucideIcons.heartHandshake
                                      : LucideIcons.heart,
                                  iconColor: isKept ? Colors.redAccent : null,
                                  onTap: () async {
                                    await ref
                                        .read(appDatabaseProvider)
                                        .updateScreenshotStatus(
                                          item.assetId,
                                          isKept
                                              ? ScreenshotStatus.pending
                                              : ScreenshotStatus.kept,
                                          clearExpiresAt: !isKept,
                                          expiresAt: isKept
                                              ? DateTime.now().add(
                                                  const Duration(hours: 48),
                                                )
                                              : null,
                                        );
                                    if (!context.mounted) return;
                                    Navigator.of(context).pop();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Transform.translate(
                  offset: const Offset(0, -24),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppTheme.borderHairline,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    category.label,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _formatMeta(item),
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: catColor.withAlpha(24),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                isKept ? 'Protected' : 'Auto-TTL',
                                style: TextStyle(
                                  color: catColor,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Extracted OCR Text',
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const Spacer(),
                                  if (fullOcrText.isNotEmpty)
                                    SpringTap(
                                      onTap: () {
                                        Clipboard.setData(
                                          ClipboardData(text: fullOcrText),
                                        );
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text('Copied OCR text'),
                                          ),
                                        );
                                      },
                                      child: const Row(
                                        children: [
                                          Icon(LucideIcons.copy, size: 15),
                                          SizedBox(width: 4),
                                          Text(
                                            'Copy',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SelectableText(
                                fullOcrText.isEmpty
                                    ? 'No text detected in this screenshot.'
                                    : fullOcrText,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _moveCategory(context, ref),
                                icon: const Icon(
                                  LucideIcons.folderSync,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Recategorize',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () async {
                                  await ref
                                      .read(galleryServiceProvider)
                                      .moveToOsTrash([item.assetId]);
                                  if (!context.mounted) return;
                                  Navigator.of(context).pop();
                                },
                                icon: const Icon(LucideIcons.trash2, size: 18),
                                label: const Text(
                                  'Move to Trash',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        relatedAsync.maybeWhen(
                          data: (all) {
                            final similar = all
                                .where(
                                  (e) =>
                                      e.category == item.category &&
                                      e.assetId != item.assetId,
                                )
                                .take(5)
                                .toList();
                            if (similar.isEmpty) return const SizedBox.shrink();
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'More in ${category.label}',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: 150,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: similar.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(width: 12),
                                    itemBuilder: (ctx, idx) {
                                      final other = similar[idx];
                                      return SpringTap(
                                        onTap: () => Navigator.of(context)
                                            .pushReplacement(
                                          MotionPageRoute<void>(
                                            builder: (_) =>
                                                ScreenshotDetailScreen(
                                              item: other,
                                            ),
                                          ),
                                        ),
                                        child: Container(
                                          width: 180,
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .surface,
                                            borderRadius:
                                                BorderRadius.circular(20),
                                            border: Border.all(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .outlineVariant,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              ScreenshotThumbnail(
                                                assetId: other.assetId,
                                                width: 68,
                                                height: 128,
                                                borderRadius: 14,
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Text(
                                                      other.ocrText.isEmpty
                                                          ? category.label
                                                          : other.ocrText
                                                              .replaceAll(
                                                                '\n',
                                                                ' ',
                                                              ),
                                                      maxLines: 3,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodySmall,
                                                    ),
                                                    Align(
                                                      alignment:
                                                          Alignment.bottomRight,
                                                      child: Container(
                                                        width: 32,
                                                        height: 32,
                                                        decoration:
                                                            const BoxDecoration(
                                                          color:
                                                              AppTheme.obsidian,
                                                          shape:
                                                              BoxShape.circle,
                                                        ),
                                                        child: const Icon(
                                                          LucideIcons.arrowRight,
                                                          size: 16,
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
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
                            );
                          },
                          orElse: () => const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _moveCategory(BuildContext context, WidgetRef ref) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Move to Category',
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            for (final cat in ScreenshotCategory.values)
              ListTile(
                title: Text(cat.label),
                trailing: cat.id == item.category
                    ? const Icon(LucideIcons.check)
                    : null,
                onTap: () => Navigator.pop(ctx, cat.id),
              ),
          ],
        ),
      ),
    );
    if (picked == null || picked == item.category) return;
    await ref
        .read(appDatabaseProvider)
        .updateScreenshotCategory(item.assetId, picked);
    if (context.mounted) Navigator.of(context).pop();
  }

  static String _formatMeta(TrackedScreenshot item) {
    final mb = (item.fileSizeBytes / (1024 * 1024)).toStringAsFixed(1);
    final dt = item.capturedAt;
    final date =
        '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    return '$date • $mb MB';
  }
}

class _CircleIconBtn extends StatelessWidget {
  const _CircleIconBtn({
    required this.icon,
    required this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return SpringTap(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(235),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(24),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Icon(icon, size: 20, color: iconColor ?? AppTheme.obsidian),
      ),
    );
  }
}
