import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/classification_rules.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/bento_ui.dart';
import '../../../core/widgets/motion_kit.dart';
import '../../dashboard/providers/screenshot_list_provider.dart';
import '../../swipe_cleaner/presentation/swipe_digest_screen.dart';
import 'category_detail_screen.dart';

/// Screen-3 inspired Category Split Hub with pill tabs, expandable accordion
/// category cards, and dedicated Payments & Receipts separation.
class CategorySplitScreen extends ConsumerStatefulWidget {
  const CategorySplitScreen({super.key});

  @override
  ConsumerState<CategorySplitScreen> createState() =>
      _CategorySplitScreenState();
}

class _CategorySplitScreenState extends ConsumerState<CategorySplitScreen> {
  String _viewFilter = 'all'; // 'all' | 'expired' | 'protected'
  String? _expandedCategoryId;

  @override
  Widget build(BuildContext context) {
    final statsAsync = ref.watch(categoryStatsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: statsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Error: $err')),
          data: (statsMap) {
            final paymentStat = statsMap[ScreenshotCategory.payment.id] ??
                const CategoryStat(category: 'payment');
            final otherCategories = ScreenshotCategory.values
                .where((c) => c != ScreenshotCategory.payment)
                .where((c) {
              if (_viewFilter == 'finance') {
                return c == ScreenshotCategory.bills ||
                    c == ScreenshotCategory.coupons ||
                    c == ScreenshotCategory.wishlist ||
                    c == ScreenshotCategory.fashion;
              }
              if (_viewFilter == 'health_docs') {
                return c == ScreenshotCategory.medical ||
                    c == ScreenshotCategory.reports ||
                    c == ScreenshotCategory.forms ||
                    c == ScreenshotCategory.protected ||
                    c == ScreenshotCategory.slides ||
                    c == ScreenshotCategory.codeErrors ||
                    c == ScreenshotCategory.todo ||
                    c == ScreenshotCategory.recipes ||
                    c == ScreenshotCategory.fitness;
              }
              if (_viewFilter == 'social_wishes') {
                return c == ScreenshotCategory.greetings ||
                    c == ScreenshotCategory.posters ||
                    c == ScreenshotCategory.social ||
                    c == ScreenshotCategory.memes ||
                    c == ScreenshotCategory.quotes ||
                    c == ScreenshotCategory.movies ||
                    c == ScreenshotCategory.music ||
                    c == ScreenshotCategory.gaming ||
                    c == ScreenshotCategory.wallpapers ||
                    c == ScreenshotCategory.news;
              }
              if (_viewFilter == 'schedules_qr') {
                return c == ScreenshotCategory.qr ||
                    c == ScreenshotCategory.timetable ||
                    c == ScreenshotCategory.ticket ||
                    c == ScreenshotCategory.maps ||
                    c == ScreenshotCategory.ephemeral ||
                    c == ScreenshotCategory.hotels ||
                    c == ScreenshotCategory.foodOrders ||
                    c == ScreenshotCategory.calendarEvents ||
                    c == ScreenshotCategory.wifiNetwork ||
                    c == ScreenshotCategory.appSettings ||
                    c == ScreenshotCategory.contacts;
              }
              if (_viewFilter == 'expired') {
                return (statsMap[c.id]?.expiredCount ?? 0) > 0;
              }
              if (_viewFilter == 'protected') {
                return c == ScreenshotCategory.protected ||
                    c == ScreenshotCategory.medical ||
                    c == ScreenshotCategory.notes ||
                    c == ScreenshotCategory.wifiNetwork ||
                    c == ScreenshotCategory.contacts;
              }
              return true;
            }).toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 112),
              children: [
                BentoSlab(
                  padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'tempshot Split',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: AppTheme.warmBone,
                                fontSize: 21,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'ONNX visual + OCR smart buckets',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.warmBone.withValues(alpha: 0.68),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      LavenderPillBadge(
                        label: '${ScreenshotCategory.values.length} BUCKETS',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _SplitTabPill(
                        label: 'All Buckets',
                        selected: _viewFilter == 'all',
                        onTap: () => setState(() => _viewFilter = 'all'),
                      ),
                      const SizedBox(width: 8),
                      _SplitTabPill(
                        label: 'Finance & Bills',
                        selected: _viewFilter == 'finance',
                        onTap: () => setState(() => _viewFilter = 'finance'),
                      ),
                      const SizedBox(width: 8),
                      _SplitTabPill(
                        label: 'Health & Docs',
                        selected: _viewFilter == 'health_docs',
                        onTap: () =>
                            setState(() => _viewFilter = 'health_docs'),
                      ),
                      const SizedBox(width: 8),
                      _SplitTabPill(
                        label: 'Social & Wishes',
                        selected: _viewFilter == 'social_wishes',
                        onTap: () =>
                            setState(() => _viewFilter = 'social_wishes'),
                      ),
                      const SizedBox(width: 8),
                      _SplitTabPill(
                        label: 'Schedules & QR',
                        selected: _viewFilter == 'schedules_qr',
                        onTap: () =>
                            setState(() => _viewFilter = 'schedules_qr'),
                      ),
                      const SizedBox(width: 8),
                      _SplitTabPill(
                        label: 'Expiring',
                        selected: _viewFilter == 'expired',
                        onTap: () => setState(() => _viewFilter = 'expired'),
                      ),
                      const SizedBox(width: 8),
                      _SplitTabPill(
                        label: 'Vault',
                        selected: _viewFilter == 'protected',
                        onTap: () => setState(() => _viewFilter = 'protected'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _PaymentSpotlightCard(
                  stat: paymentStat,
                  onOpenDetail: () =>
                      _openCategory(context, ScreenshotCategory.payment),
                  onSeparateAlbum: paymentStat.totalCount > 0
                      ? () => _separatePaymentsAlbum(context, ref)
                      : null,
                ),
                const SizedBox(height: 22),
                Text(
                  'All Screenshot Categories',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < otherCategories.length; i++)
                  StaggeredEntrance(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ExpandableCategoryCard(
                        category: otherCategories[i],
                        stat: statsMap[otherCategories[i].id] ??
                            CategoryStat(category: otherCategories[i].id),
                        isExpanded: _expandedCategoryId == otherCategories[i].id,
                        onToggleExpand: () {
                          final id = otherCategories[i].id;
                          setState(() {
                            _expandedCategoryId =
                                _expandedCategoryId == id ? null : id;
                          });
                        },
                        onOpenDetail: () =>
                            _openCategory(context, otherCategories[i]),
                        onSwipeCategory: () {
                          Navigator.of(context).push(
                            MotionPageRoute<void>(
                              builder: (_) => SwipeDigestScreen(
                                categoryFilter: otherCategories[i].id,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _openCategory(BuildContext context, ScreenshotCategory cat) {
    Navigator.of(context).push(
      MotionPageRoute<void>(
        builder: (_) => CategoryDetailScreen(category: cat),
      ),
    );
  }

  Future<void> _separatePaymentsAlbum(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final removeOriginals = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Separate Payment Screenshots'),
        content: const Text(
          'Export all Payment & UPI screenshots to the "tempshot - Payments" device album.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Copy Only'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Move (Copy & Trash)'),
          ),
        ],
      ),
    );
    if (removeOriginals == null) return;

    final db = ref.read(appDatabaseProvider);
    final items =
        await db.getScreenshotsByCategory(ScreenshotCategory.payment.id);
    final ids = items.map((e) => e.assetId).toList();
    final count = await ref.read(galleryServiceProvider).exportCategoryToAlbum(
          ids,
          'tempshot - Payments',
          removeOriginals: removeOriginals,
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Separated $count payment screenshots into tempshot - Payments.',
        ),
      ),
    );
  }
}

class _SplitTabPill extends StatelessWidget {
  const _SplitTabPill({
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
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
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
            fontSize: 13,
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

class _PaymentSpotlightCard extends StatelessWidget {
  const _PaymentSpotlightCard({
    required this.stat,
    required this.onOpenDetail,
    required this.onSeparateAlbum,
  });

  final CategoryStat stat;
  final VoidCallback onOpenDetail;
  final VoidCallback? onSeparateAlbum;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BentoSlab(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.lavender.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  LucideIcons.receipt,
                  color: AppTheme.lavender,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Payments & Receipts',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppTheme.warmBone,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${stat.totalCount} items • ${_formatMb(stat.totalBytes)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.warmBone.withValues(alpha: 0.72),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Auto-detected UPI, GPay, PhonePe, and invoice captures with extracted amounts & merchants.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppTheme.warmBone.withValues(alpha: 0.74),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.lavender,
                    foregroundColor: AppTheme.deepTeal,
                  ),
                  onPressed: onSeparateAlbum,
                  icon: const Icon(LucideIcons.folderOutput, size: 17),
                  label: const Text('Split to Album'),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.warmBone,
                  side: BorderSide(
                    color: AppTheme.warmBone.withValues(alpha: 0.28),
                  ),
                ),
                onPressed: onOpenDetail,
                child: const Text('View All'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExpandableCategoryCard extends StatelessWidget {
  const _ExpandableCategoryCard({
    required this.category,
    required this.stat,
    required this.isExpanded,
    required this.onToggleExpand,
    required this.onOpenDetail,
    required this.onSwipeCategory,
  });

  final ScreenshotCategory category;
  final CategoryStat stat;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final VoidCallback onOpenDetail;
  final VoidCallback onSwipeCategory;

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.categoryColor(category.id);
    final theme = Theme.of(context);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onToggleExpand,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: color.withAlpha(26),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        _iconForCategory(category),
                        color: color,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            category.label,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${stat.totalCount} items • ${_formatMb(stat.totalBytes)}'
                            '${stat.expiredCount > 0 ? ' • ${stat.expiredCount} expired' : ''}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 220),
                      child: const Icon(LucideIcons.chevronDown, size: 18),
                    ),
                  ],
                ),
                if (isExpanded) ...[
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: onOpenDetail,
                          child: const Text('Browse Items'),
                        ),
                      ),
                      if (stat.expiredCount > 0) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: onSwipeCategory,
                            child: Text('Swipe (${stat.expiredCount})'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static IconData _iconForCategory(ScreenshotCategory category) {
    switch (category) {
      case ScreenshotCategory.ephemeral:
        return LucideIcons.clock;
      case ScreenshotCategory.qr:
        return LucideIcons.qrCode;
      case ScreenshotCategory.payment:
        return LucideIcons.receipt;
      case ScreenshotCategory.bills:
        return LucideIcons.fileText;
      case ScreenshotCategory.medical:
        return LucideIcons.heartPulse;
      case ScreenshotCategory.reports:
        return LucideIcons.barChart3;
      case ScreenshotCategory.timetable:
        return LucideIcons.calendar;
      case ScreenshotCategory.ticket:
        return LucideIcons.ticket;
      case ScreenshotCategory.forms:
        return LucideIcons.clipboardList;
      case ScreenshotCategory.notes:
        return LucideIcons.stickyNote;
      case ScreenshotCategory.social:
        return LucideIcons.messageSquare;
      case ScreenshotCategory.greetings:
        return LucideIcons.smile;
      case ScreenshotCategory.posters:
        return LucideIcons.megaphone;
      case ScreenshotCategory.wishlist:
        return LucideIcons.shoppingBag;
      case ScreenshotCategory.career:
        return LucideIcons.briefcase;
      case ScreenshotCategory.coupons:
        return LucideIcons.tag;
      case ScreenshotCategory.maps:
        return LucideIcons.mapPin;
      case ScreenshotCategory.protected:
        return LucideIcons.shieldCheck;
      case ScreenshotCategory.general:
        return LucideIcons.image;
      case ScreenshotCategory.slides:
        return LucideIcons.presentation;
      case ScreenshotCategory.codeErrors:
        return LucideIcons.terminal;
      case ScreenshotCategory.todo:
        return LucideIcons.checkSquare;
      case ScreenshotCategory.contacts:
        return LucideIcons.contact;
      case ScreenshotCategory.memes:
        return LucideIcons.laugh;
      case ScreenshotCategory.quotes:
        return LucideIcons.quote;
      case ScreenshotCategory.hotels:
        return LucideIcons.bed;
      case ScreenshotCategory.foodOrders:
        return LucideIcons.utensils;
      case ScreenshotCategory.recipes:
        return LucideIcons.chefHat;
      case ScreenshotCategory.movies:
        return LucideIcons.film;
      case ScreenshotCategory.music:
        return LucideIcons.music;
      case ScreenshotCategory.fashion:
        return LucideIcons.shirt;
      case ScreenshotCategory.fitness:
        return LucideIcons.dumbbell;
      case ScreenshotCategory.gaming:
        return LucideIcons.gamepad2;
      case ScreenshotCategory.wifiNetwork:
        return LucideIcons.wifi;
      case ScreenshotCategory.appSettings:
        return LucideIcons.settings;
      case ScreenshotCategory.wallpapers:
        return LucideIcons.smartphone;
      case ScreenshotCategory.calendarEvents:
        return LucideIcons.calendarCheck;
      case ScreenshotCategory.news:
        return LucideIcons.newspaper;
      case ScreenshotCategory.blankCaptures:
        return LucideIcons.eyeOff;
    }
  }
}

String _formatMb(int bytes) {
  if (bytes <= 0) return '0 MB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}
