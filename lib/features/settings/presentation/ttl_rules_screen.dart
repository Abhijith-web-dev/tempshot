import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/classification_rules.dart';
import '../../../core/database/app_database.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/bento_ui.dart';
import '../../../core/widgets/motion_kit.dart';
import '../../../core/widgets/terms_consent_dialog.dart';
import '../../dashboard/providers/screenshot_list_provider.dart';
import '../providers/app_update_provider.dart';
import 'app_update_screen.dart';
import 'widgets/update_banner_card.dart';

class TtlRulesScreen extends ConsumerStatefulWidget {
  const TtlRulesScreen({super.key});

  @override
  ConsumerState<TtlRulesScreen> createState() => _TtlRulesScreenState();
}

class _TtlRulesScreenState extends ConsumerState<TtlRulesScreen> {
  bool _instantHeadsUp = false;
  bool _screenshotsAlbumOnly = false;
  TimeOfDay _digestTime = const TimeOfDay(hour: 21, minute: 0);

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    Future.microtask(() {
      if (mounted) {
        ref.read(appUpdateProvider.notifier).runAutoCheckIfEnabled();
      }
    });
  }

  Future<void> _loadPrefs() async {
    final db = ref.read(appDatabaseProvider);
    final instant = await db.getPreference('instant_heads_up');
    final albumOnly = await db.getPreference('screenshots_album_only');
    final hourStr = await db.getPreference('digest_hour');
    final minStr = await db.getPreference('digest_minute');
    if (!mounted) return;
    setState(() {
      _instantHeadsUp = instant == 'true';
      _screenshotsAlbumOnly = albumOnly == 'true';
      _digestTime = TimeOfDay(
        hour: int.tryParse(hourStr ?? '') ?? 21,
        minute: int.tryParse(minStr ?? '') ?? 0,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final rulesAsync = ref.watch(categoryRulesProvider);
    final themeMode = ref.watch(themeModeProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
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
                          'tempshot Rules',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: AppTheme.warmBone,
                            fontSize: 21,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Customize appearance, retention & scan behavior',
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
                  Consumer(
                    builder: (context, ref, _) {
                      final update = ref.watch(appUpdateProvider);
                      if (update.status == AppUpdateStatus.available &&
                          update.release != null) {
                        return ActionChip(
                          avatar: const Icon(LucideIcons.download, size: 14),
                          label: Text('Update v${update.release!.version}'),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const AppUpdateScreen(
                                  autoStartDownload: true,
                                ),
                              ),
                            );
                          },
                        );
                      }
                      return const LavenderPillBadge(label: 'AUTO TTL');
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.sunMoon, size: 20),
                        const SizedBox(width: 10),
                        Text(
                          'Appearance',
                          style: theme.textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(LucideIcons.smartphone, size: 16),
                            label: Text('System'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(LucideIcons.sun, size: 16),
                            label: Text('Light'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(LucideIcons.moon, size: 16),
                            label: Text('Dark'),
                          ),
                        ],
                        selected: {themeMode},
                        onSelectionChanged: (modes) {
                          ref
                              .read(themeModeProvider.notifier)
                              .setThemeMode(modes.first);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            const SystemUpdateCard(),
            const SizedBox(height: 14),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(LucideIcons.bell),
                    title: const Text('Daily Swipe Digest Time'),
                    subtitle: Text(_digestTime.format(context)),
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: _digestTime,
                      );
                      if (picked == null) return;
                      final db = ref.read(appDatabaseProvider);
                      await db.setPreference('digest_hour', '${picked.hour}');
                      await db.setPreference(
                        'digest_minute',
                        '${picked.minute}',
                      );
                      await NotificationService.instance.scheduleDailyDigest(
                        hour: picked.hour,
                        minute: picked.minute,
                      );
                      if (mounted) setState(() => _digestTime = picked);
                    },
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(LucideIcons.zap),
                    title: const Text('Instant Capture Heads-Up'),
                    subtitle: const Text(
                      'Show quick-action notification after new screenshots',
                    ),
                    value: _instantHeadsUp,
                    onChanged: (value) async {
                      await ref
                          .read(appDatabaseProvider)
                          .setPreference('instant_heads_up', '$value');
                      if (value) {
                        await NotificationService.instance.requestPermissions();
                      }
                      if (mounted) setState(() => _instantHeadsUp = value);
                    },
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(LucideIcons.folderSearch),
                    title: const Text('Scan Screenshots Folder Only'),
                    subtitle: const Text(
                      'Off: auto-recognize screenshots across entire phone gallery',
                    ),
                    value: _screenshotsAlbumOnly,
                    onChanged: (value) async {
                      await ref
                          .read(appDatabaseProvider)
                          .setPreference('screenshots_album_only', '$value');
                      if (mounted) setState(() => _screenshotsAlbumOnly = value);
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(LucideIcons.scan),
                    title: const Text('Scan Entire Phone Collection'),
                    subtitle: const Text(
                      'Force a complete sweep across all stored device images',
                    ),
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: () async {
                      final res = await ensureTermsAndScan(
                        context,
                        ref,
                        fullRescan: true,
                      );
                      if (res != null && context.mounted) {
                        ref.read(activeTabIndexProvider.notifier).state = 0;
                      }
                    },
                  ),
                  const Divider(height: 1),
                  Consumer(
                    builder: (context, ref, _) {
                      final update = ref.watch(appUpdateProvider);
                      final ctrl = ref.read(appUpdateProvider.notifier);
                      final hasUpdate =
                          update.status == AppUpdateStatus.available &&
                              update.release != null;
                      final isChecking =
                          update.status == AppUpdateStatus.checking;
                      final isDownloading =
                          update.status == AppUpdateStatus.downloading ||
                              update.status == AppUpdateStatus.syncing;

                      final subtitle = switch (update.status) {
                        AppUpdateStatus.available =>
                          'New version v${update.release!.version}+${update.release!.buildNumber} available',
                        AppUpdateStatus.checking =>
                          'Checking GitHub for updates...',
                        AppUpdateStatus.upToDate =>
                          'Up to date • v${update.installed.version}+${update.installed.buildNumber}',
                        AppUpdateStatus.downloading =>
                          'Downloading ${(update.downloadProgress * 100).round()}%...',
                        AppUpdateStatus.readyToInstall ||
                        AppUpdateStatus.needsPermission =>
                          'Update downloaded • Ready to install',
                        AppUpdateStatus.signatureConflict =>
                          'Signing key changed • Tap to migrate',
                        AppUpdateStatus.error =>
                          update.errorMessage ?? 'Unable to check updates',
                        _ =>
                          'Check for updates or open the Self-Updater page',
                      };

                      return ListTile(
                        leading: const Icon(LucideIcons.downloadCloud),
                        title: const Text('App Updater & Release Notes'),
                        subtitle: Text(subtitle),
                        trailing: hasUpdate
                            ? FilledButton(
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const AppUpdateScreen(
                                        autoStartDownload: true,
                                      ),
                                    ),
                                  );
                                },
                                child: const Text('Update'),
                              )
                            : OutlinedButton(
                                onPressed: (isChecking || isDownloading)
                                    ? null
                                    : () => ctrl.checkForUpdates(),
                                child: Text(
                                  isChecking ? 'Checking...' : 'Check Update',
                                ),
                              ),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const AppUpdateScreen(),
                            ),
                          );
                        },
                      );
                    },
                  ),
                  const Divider(height: 1),
                  Consumer(
                    builder: (context, ref, _) {
                      final accepted =
                          ref.watch(termsAcceptedProvider).valueOrNull ?? false;
                      return ListTile(
                        leading: const Icon(LucideIcons.shieldCheck),
                        title: const Text('Terms & Deletion Consent'),
                        subtitle: Text(
                          accepted
                              ? 'Accepted • Deletions require your permission'
                              : 'Action required before scanning screenshots',
                        ),
                        trailing: const Icon(LucideIcons.chevronRight),
                        onTap: () => showTermsConsentDialog(
                          context,
                          ref,
                          readOnly: accepted,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text('Category Lifecycles', style: theme.textTheme.titleLarge),
            const SizedBox(height: 10),
            rulesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Text('Error: $err'),
              data: (rules) => Column(
                children: [
                  for (var i = 0; i < rules.length; i++)
                    StaggeredEntrance(
                      index: i,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _RuleTile(rule: rules[i]),
                      ),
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

class _RuleTile extends ConsumerWidget {
  const _RuleTile({required this.rule});

  final CategoryRule rule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cat = ScreenshotCategory.fromId(rule.category);

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        title: Text(cat.label, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          rule.autoKeep
              ? 'Protected • Never auto-expires'
              : 'Expires after ${_formatHours(rule.defaultTtlHours)}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!rule.autoKeep)
              IconButton(
                tooltip: 'Edit TTL',
                icon: const Icon(LucideIcons.slidersHorizontal, size: 18),
                onPressed: () => _pickTtl(context, ref),
              ),
            Switch(
              value: rule.autoKeep,
              onChanged: (val) {
                ref.read(appDatabaseProvider).upsertCategoryRule(
                      CategoryRulesCompanion(
                        category: Value(rule.category),
                        defaultTtlHours: Value(rule.defaultTtlHours),
                        autoKeep: Value(val),
                      ),
                    );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickTtl(BuildContext context, WidgetRef ref) async {
    const options = [6, 12, 24, 48, 24 * 5, 24 * 7, 24 * 14, 24 * 30];
    final selected = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('${ScreenshotCategory.fromId(rule.category).label} TTL'),
        children: [
          for (final hours in options)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, hours),
              child: Text(_formatHours(hours)),
            ),
        ],
      ),
    );
    if (selected == null) return;
    await ref.read(appDatabaseProvider).upsertCategoryRule(
          CategoryRulesCompanion(
            category: Value(rule.category),
            defaultTtlHours: Value(selected),
            autoKeep: Value(rule.autoKeep),
          ),
        );
  }

  static String _formatHours(int hours) {
    if (hours >= 24 && hours % 24 == 0) {
      final days = hours ~/ 24;
      return '$days ${days == 1 ? 'day' : 'days'}';
    }
    return '$hours ${hours == 1 ? 'hour' : 'hours'}';
  }
}
