import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

final searchQueryProvider = StateProvider<String>((ref) => '');

final searchResultsProvider = StreamProvider<List<TrackedScreenshot>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final query = ref.watch(searchQueryProvider);
  return db.watchSearch(query);
});

class OcrSearchScreen extends ConsumerWidget {
  const OcrSearchScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultsAsync = ref.watch(searchResultsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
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
                                'Offline Search',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: AppTheme.warmBone,
                                  fontSize: 21,
                                ),
                              ),
                              Text(
                                '100% on-device OCR & visual index',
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
                        const LavenderPillBadge(label: 'PRIVATE'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: TextField(
                      decoration: const InputDecoration(
                        hintText: 'Search text (Zomato, 450, Google Forms)...',
                        prefixIcon: Icon(LucideIcons.search),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                      ),
                      onChanged: (value) =>
                          ref.read(searchQueryProvider.notifier).state = value,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: resultsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(child: Text('Error: $err')),
                data: (items) {
                  if (items.isEmpty) {
                    return const Center(
                      child: Text('No matching screenshots found.'),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 112),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final catColor = AppTheme.categoryColor(item.category);
                      return SpringTap(
                        onTap: () {
                          Navigator.of(context).push(
                            MotionPageRoute<void>(
                              builder: (_) =>
                                  ScreenshotDetailScreen(item: item),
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
                            title: Text(
                              ScreenshotCategory.fromId(item.category).label,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: catColor,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                item.ocrText.isEmpty
                                    ? 'No extracted text'
                                    : item.ocrText.replaceAll('\n', ' '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            trailing: IconButton(
                              tooltip: 'Copy OCR text',
                              icon: const Icon(LucideIcons.copy, size: 18),
                              onPressed: item.ocrText.isEmpty
                                  ? null
                                  : () {
                                      Clipboard.setData(
                                        ClipboardData(
                                          text: AppDatabase.decompressOcrText(
                                            item,
                                          ),
                                        ),
                                      );
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text('Copied OCR text'),
                                        ),
                                      );
                                    },
                            ),
                          ),
                        ),
                      );
                    },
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
