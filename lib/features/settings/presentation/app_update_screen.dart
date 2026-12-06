import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/services/app_update_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/bento_ui.dart';
import '../providers/app_update_provider.dart';

/// Dedicated Self-Updater page showing installed build metadata, GitHub
/// release folder (`Abhijith-web-dev/tempshot/tree/main/release`), live APK
/// download progress, release notes, and 25-minute background sync controls.
class AppUpdateScreen extends ConsumerStatefulWidget {
  const AppUpdateScreen({
    super.key,
    this.autoStartDownload = false,
  });

  final bool autoStartDownload;

  static const String releaseFolderUrl =
      'https://github.com/${AppUpdateService.githubOwner}/${AppUpdateService.githubRepo}/tree/main/release';

  @override
  ConsumerState<AppUpdateScreen> createState() => _AppUpdateScreenState();
}

class _AppUpdateScreenState extends ConsumerState<AppUpdateScreen>
    with WidgetsBindingObserver {
  bool _autoStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.autoStartDownload) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _autoStarted) return;
        _autoStarted = true;
        final state = ref.read(appUpdateProvider);
        if (state.status == AppUpdateStatus.available) {
          ref.read(appUpdateProvider.notifier).downloadAndInstall();
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final updateState = ref.read(appUpdateProvider);
      if (updateState.status == AppUpdateStatus.needsPermission) {
        ref.read(appUpdateProvider.notifier).retryInstall();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = ref.watch(appUpdateProvider);
    final controller = ref.read(appUpdateProvider.notifier);
    final theme = Theme.of(context);
    final release = update.release;
    final pctInt = (update.downloadProgress * 100).round().clamp(0, 100);
    final isBusy = update.status == AppUpdateStatus.checking ||
        update.status == AppUpdateStatus.syncing ||
        update.status == AppUpdateStatus.downloading;

    final statusLabel = switch (update.status) {
      AppUpdateStatus.available => 'UPDATE AVAILABLE',
      AppUpdateStatus.syncing => 'SYNCING VAULT',
      AppUpdateStatus.downloading => 'DOWNLOADING $pctInt%',
      AppUpdateStatus.readyToInstall => 'READY TO INSTALL',
      AppUpdateStatus.needsPermission => 'ALLOW INSTALL',
      AppUpdateStatus.signatureConflict => 'KEY CONFLICT',
      AppUpdateStatus.checking => 'CHECKING...',
      AppUpdateStatus.upToDate => 'UP TO DATE',
      AppUpdateStatus.error => 'CHECK FAILED',
      AppUpdateStatus.idle => 'READY',
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Self-Updater'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
        children: [
          BentoSlab(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'tempshot Self-Updater',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: AppTheme.warmBone,
                              fontSize: 20,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Installed v${update.installed.version}+${update.installed.buildNumber} • ${update.installed.supportedAbis.join(', ')}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppTheme.warmBone.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                    LavenderPillBadge(label: statusLabel),
                  ],
                ),
                if (update.status == AppUpdateStatus.downloading ||
                    update.status == AppUpdateStatus.syncing) ...[
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      minHeight: 8,
                      value: update.status == AppUpdateStatus.syncing
                          ? null
                          : update.downloadProgress.clamp(0.0, 1.0),
                      backgroundColor: Colors.white12,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    update.status == AppUpdateStatus.syncing
                        ? 'Syncing screenshot vault & SQLite WAL before downloading...'
                        : update.totalBytes > 0
                            ? '${_fmtMb(update.receivedBytes)} / ${_fmtMb(update.totalBytes)} MB ($pctInt%)'
                            : '${_fmtMb(update.receivedBytes)} MB downloaded',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.warmBone.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.sparkles, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          release != null
                              ? 'Latest Release • v${release.version}+${release.buildNumber}'
                              : 'GitHub Release Status',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    update.status == AppUpdateStatus.error
                        ? (update.errorMessage ?? 'Unable to check for updates.')
                        : release != null
                            ? (release.notes.isNotEmpty
                                ? release.notes
                                : 'Release package verified from GitHub.')
                            : 'Tap "Check for Updates" to query Abhijith-web-dev/tempshot on GitHub.',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (release != null) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        if (release.releaseDate != null)
                          Text(
                            'Released: ${release.releaseDate}',
                            style: theme.textTheme.labelSmall,
                          ),
                        if (release.assetSizeBytes > 0)
                          Text(
                            'APK Size: ${_fmtMb(release.assetSizeBytes)} MB',
                            style: theme.textTheme.labelSmall,
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: isBusy
                            ? null
                            : () => controller.checkForUpdates(),
                        icon: const Icon(LucideIcons.refreshCw, size: 16),
                        label: const Text('Check for Updates'),
                      ),
                      if (update.status == AppUpdateStatus.available)
                        FilledButton.icon(
                          onPressed: controller.downloadAndInstall,
                          icon: const Icon(LucideIcons.download, size: 16),
                          label: const Text('Download & Install'),
                        ),
                      if (update.status == AppUpdateStatus.readyToInstall)
                        FilledButton.icon(
                          onPressed: controller.retryInstall,
                          icon: const Icon(LucideIcons.packageCheck, size: 16),
                          label: const Text('Install Update'),
                        ),
                      if (update.status == AppUpdateStatus.needsPermission) ...[
                        FilledButton.icon(
                          onPressed: () => ref
                              .read(appUpdateServiceProvider)
                              .openInstallPermissionSettings(),
                          icon: const Icon(LucideIcons.shieldAlert, size: 16),
                          label: const Text('Allow Unknown Apps'),
                        ),
                        OutlinedButton.icon(
                          onPressed: controller.retryInstall,
                          icon: const Icon(LucideIcons.packageCheck, size: 16),
                          label: const Text('Retry Install'),
                        ),
                      ],
                      if (update.status == AppUpdateStatus.signatureConflict)
                        FilledButton.icon(
                          onPressed: controller.saveApkAndUninstallOld,
                          icon: const Icon(LucideIcons.folderDown, size: 16),
                          label: const Text('Export APK & Migrate'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(LucideIcons.clock),
                  title: const Text('Background Auto-Check (25m)'),
                  subtitle: Text(
                    update.lastCheckedAt != null
                        ? 'Last checked: ${update.lastCheckedAt!.toLocal().toString().substring(0, 16)}'
                        : 'Checks GitHub version.json automatically on launch & every 25 minutes',
                  ),
                  value: update.autoCheckEnabled,
                  onChanged: controller.setAutoCheckEnabled,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(LucideIcons.github),
                  title: const Text('GitHub Release Folder'),
                  subtitle: const Text(AppUpdateScreen.releaseFolderUrl),
                  trailing: const Icon(LucideIcons.copy, size: 18),
                  onTap: () async {
                    await Clipboard.setData(
                      const ClipboardData(
                        text: AppUpdateScreen.releaseFolderUrl,
                      ),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Copied GitHub release folder URL'),
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _fmtMb(int bytes) =>
      (bytes / (1024 * 1024)).toStringAsFixed(1);
}
