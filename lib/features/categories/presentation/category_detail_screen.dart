import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/classification_rules.dart';
import '../../../core/database/app_database.dart';
import '../../../core/services/ocr_classifier_service.dart';
import '../../../core/widgets/motion_kit.dart';
import '../../../core/widgets/screenshot_thumbnail.dart';
import '../../dashboard/presentation/screenshot_detail_screen.dart';
import '../../dashboard/providers/screenshot_list_provider.dart';

final categoryItemsProvider =
    StreamProvider.family<List<TrackedScreenshot>, String>((ref, categoryId) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchActiveScreenshots(category: categoryId);
});

class CategoryDetailScreen extends ConsumerWidget {
  const CategoryDetailScreen({super.key, required this.category});

  final ScreenshotCategory category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final itemsAsync = ref.watch(categoryItemsProvider(category.id));

    return Scaffold(
      appBar: AppBar(
        title: Text(category.label),
        actions: [
          IconButton(
            tooltip: 'Export to Album',
            icon: const Icon(LucideIcons.folderOutput),
            onPressed: () async {
              final items = itemsAsync.valueOrNull ?? [];
              if (items.isEmpty) return;
              final count =
                  await ref.read(galleryServiceProvider).exportCategoryToAlbum(
                        items.map((e) => e.assetId).toList(),
                        'tempshot - ${category.label}',
                      );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Copied $count items to tempshot - ${category.label}.',
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: itemsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (items) {
          if (items.isEmpty) {
            return Center(
              child: Text('No screenshots in ${category.label}.'),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(18),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final item = items[index];
              final isPayment = category == ScreenshotCategory.payment;
              final isMaps = category == ScreenshotCategory.maps;
              final paymentInfo = isPayment
                  ? OcrClassifierService.extractPaymentDetails(item.ocrText)
                  : (amount: null, merchant: null);
              final mapInfo = isMaps
                  ? OcrClassifierService.extractLocationDetails(item.ocrText)
                  : (coordinates: null, routeEta: null);
              final docHighlight = OcrClassifierService.extractDocumentHighlight(
                category.id,
                item.ocrText,
              );

              return SpringTap(
                onTap: () {
                  Navigator.of(context).push(
                    MotionPageRoute<void>(
                      builder: (_) => ScreenshotDetailScreen(item: item),
                    ),
                  );
                },
                child: Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    leading: Hero(
                      tag: 'screenshot_${item.assetId}',
                      child: ScreenshotThumbnail(
                        assetId: item.assetId,
                        borderRadius: 14,
                      ),
                    ),
                    title: isPayment &&
                            (paymentInfo.amount != null ||
                                paymentInfo.merchant != null)
                        ? Text(
                            [
                              if (paymentInfo.amount != null)
                                paymentInfo.amount!,
                              if (paymentInfo.merchant != null)
                                paymentInfo.merchant!,
                            ].join(' • '),
                            style:
                                const TextStyle(fontWeight: FontWeight.w700),
                          )
                        : isMaps &&
                                (mapInfo.coordinates != null ||
                                    mapInfo.routeEta != null)
                            ? Text(
                                [
                                  if (mapInfo.routeEta != null)
                                    mapInfo.routeEta!,
                                  if (mapInfo.coordinates != null)
                                    mapInfo.coordinates!,
                                ].join(' • '),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            : docHighlight != null
                                ? Text(
                                    docHighlight,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  )
                                : Text(
                            item.ocrPreview.isNotEmpty
                                ? item.ocrPreview
                                : (item.ocrText.isEmpty
                                    ? 'Captured ${_shortDate(item.capturedAt)}'
                                    : item.ocrText.replaceAll('\n', ' ')),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600),
                          ),
                    subtitle: Text(
                      '${_shortDate(item.capturedAt)} • '
                      '${(item.fileSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB',
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (value) async {
                        final db = ref.read(appDatabaseProvider);
                        if (value == 'copy' && item.ocrText.isNotEmpty) {
                          await Clipboard.setData(
                            ClipboardData(
                              text: AppDatabase.decompressOcrText(item),
                            ),
                          );
                        } else if (value == 'trash') {
                          await ref
                              .read(galleryServiceProvider)
                              .moveToOsTrash([item.assetId]);
                        } else if (value.startsWith('move:')) {
                          final targetCat = value.substring(5);
                          await db.updateScreenshotCategory(
                            item.assetId,
                            targetCat,
                          );
                        }
                      },
                      itemBuilder: (_) => [
                        if (item.ocrText.isNotEmpty)
                          const PopupMenuItem(
                            value: 'copy',
                            child: Text('Copy OCR Text'),
                          ),
                        for (final target in ScreenshotCategory.values)
                          if (target != category)
                            PopupMenuItem(
                              value: 'move:${target.id}',
                              child: Text('Move to ${target.label}'),
                            ),
                        const PopupMenuItem(
                          value: 'trash',
                          child: Text('Move to Trash'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  static String _shortDate(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }
}
