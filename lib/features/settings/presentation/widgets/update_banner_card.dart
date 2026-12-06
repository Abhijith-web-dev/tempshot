import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/bento_ui.dart';
import '../../../../core/widgets/motion_kit.dart';
import '../../providers/app_update_provider.dart';
import '../app_update_screen.dart';

/// Compact BRIK Bento System Update card shared by HomeScreen banner and Rules tab.
class SystemUpdateCard extends ConsumerWidget {
  const SystemUpdateCard({
    super.key,
    this.compactBanner = false,
  });

  final bool compactBanner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(appUpdateProvider);
    final controller = ref.read(appUpdateProvider.notifier);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final release = update.release;

    if (compactBanner && !update.showHomeBanner) {
      return const SizedBox.shrink();
    }

    final isDownloading = update.status == AppUpdateStatus.downloading;
    final isSyncing = update.status == AppUpdateStatus.syncing;
    final isChecking = update.status == AppUpdateStatus.checking;
    final pctInt = (update.downloadProgress * 100).round().clamp(0, 100);

    final badgeLabel = switch (update.status) {
      AppUpdateStatus.available => 'v${release?.version ?? ''} READY',
      AppUpdateStatus.syncing => 'SYNCING',
      AppUpdateStatus.downloading => '$pctInt% DOWNLOAD',
      AppUpdateStatus.readyToInstall => 'INSTALL READY',
      AppUpdateStatus.needsPermission => 'ALLOW INSTALL',
      AppUpdateStatus.signatureConflict => 'KEY MISMATCH',
      AppUpdateStatus.checking => 'CHECKING',
      AppUpdateStatus.upToDate => 'UP TO DATE',
      AppUpdateStatus.error => 'OFFLINE',
      AppUpdateStatus.idle => 'v${update.installed.version}',
    };

    final titleText = switch (update.status) {
      AppUpdateStatus.available => 'Update Available • v${release?.version ?? ''}',
      AppUpdateStatus.syncing => 'Syncing Screenshot Vault...',
      AppUpdateStatus.downloading => 'Downloading Update',
      AppUpdateStatus.readyToInstall => 'Update Ready to Install',
      AppUpdateStatus.needsPermission => 'Allow App Installs',
      AppUpdateStatus.signatureConflict => 'Signing Key Changed',
      AppUpdateStatus.checking => 'Checking GitHub Releases...',
      AppUpdateStatus.upToDate => 'tempshot is Up to Date',
      AppUpdateStatus.error => 'System Update Check Failed',
      AppUpdateStatus.idle => 'System Update',
    };

    final subtitleText = switch (update.status) {
      AppUpdateStatus.available => release != null && release.notes.isNotEmpty
          ? release.notes
          : 'New release ready from GitHub (${update.installed.supportedAbis.first})',
      AppUpdateStatus.syncing =>
        'Saving latest captures & SQLite index before upgrading...',
      AppUpdateStatus.downloading => update.totalBytes > 0
          ? '${_fmtMb(update.receivedBytes)} / ${_fmtMb(update.totalBytes)} MB'
          : '${_fmtMb(update.receivedBytes)} MB downloaded',
      AppUpdateStatus.needsPermission =>
        'Enable "Install unknown apps" for tempshot, then tap Install.',
      AppUpdateStatus.signatureConflict =>
        'Saved APK to Downloads? Tap below to export APK & uninstall old build.',
      AppUpdateStatus.readyToInstall =>
        'Tap Install to finish updating to v${release?.version ?? ''}.',
      AppUpdateStatus.upToDate =>
        'Installed v${update.installed.version} (+${update.installed.buildNumber})',
      AppUpdateStatus.error =>
        update.errorMessage ?? 'Unable to reach GitHub releases.',
      _ =>
        'Installed v${update.installed.version} (+${update.installed.buildNumber})',
    };

    final card = RepaintBoundary(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BentoSlab(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      LucideIcons.sparkles,
                      size: 16,
                      color: AppTheme.lavender,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        titleText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppTheme.warmBone,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      flex: 0,
                      child: LavenderPillBadge(
                        label: badgeLabel,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                      ),
                    ),
                    if (compactBanner && !isDownloading) ...[
                      const SizedBox(width: 4),
                      SpringTap(
                        onTap: controller.dismissBanner,
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: AppTheme.warmBone.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            LucideIcons.x,
                            size: 13,
                            color: AppTheme.warmBone,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  subtitleText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.warmBone.withValues(alpha: 0.7),
                  ),
                ),
                if (isDownloading) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text(
                        '$pctInt%',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: AppTheme.warmBone,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SegmentedMeter(
                          progress: update.downloadProgress,
                          segments: 14,
                          height: 20,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (update.status == AppUpdateStatus.signatureConflict)
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.lavender,
                            foregroundColor: AppTheme.deepTeal,
                          ),
                          onPressed: controller.saveApkAndUninstallOld,
                          icon: const Icon(LucideIcons.folderDown, size: 17),
                          label: const Text('Save APK & Uninstall Old'),
                        ),
                      )
                    else if (update.status == AppUpdateStatus.available)
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.lavender,
                            foregroundColor: AppTheme.deepTeal,
                          ),
                          onPressed: controller.downloadAndInstall,
                          icon: const Icon(LucideIcons.download, size: 17),
                          label: const Text('Update Now'),
                        ),
                      )
                    else if (update.status == AppUpdateStatus.readyToInstall ||
                        update.status == AppUpdateStatus.needsPermission)
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.lavender,
                            foregroundColor: AppTheme.deepTeal,
                          ),
                          onPressed: controller.retryInstall,
                          icon: const Icon(LucideIcons.packageCheck, size: 17),
                          label: const Text('Install Update'),
                        ),
                      )
                    else
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.lavender,
                            foregroundColor: AppTheme.deepTeal,
                          ),
                          onPressed: isChecking || isDownloading || isSyncing
                              ? null
                              : () => controller.checkForUpdates(),
                          icon: isChecking || isSyncing
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppTheme.deepTeal,
                                  ),
                                )
                              : const Icon(LucideIcons.refreshCw, size: 16),
                          label: Text(
                            isChecking
                                ? 'Checking GitHub...'
                                : (isSyncing
                                    ? 'Syncing Vault...'
                                    : (isDownloading
                                        ? 'Downloading...'
                                        : 'Check for Updates')),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (!compactBanner) ...[
            const BentoNotchDivider(),
            BentoSlab(
              dark: false,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: SwitchListTile(
                secondary: Icon(
                  LucideIcons.github,
                  color: isDark ? AppTheme.lavender : AppTheme.deepTeal,
                ),
                title: const Text('Auto-Check GitHub Updates'),
                subtitle: const Text(
                  'Check Abhijith-web-dev/tempshot automatically on launch',
                ),
                value: update.autoCheckEnabled,
                onChanged: (v) {
                  MotionHaptics.selection();
                  controller.setAutoCheckEnabled(v);
                },
              ),
            ),
          ],
        ],
      ),
    );
    return compactBanner
        ? Padding(padding: const EdgeInsets.only(bottom: 10), child: card)
        : card;
  }

  static String _fmtMb(int bytes) =>
      (bytes / (1024 * 1024)).toStringAsFixed(1);
}

/// BRIK Bento On-Open System Update Popup Modal displaying whether a newer
/// GitHub release is available or the installed version is already up to date.
Future<void> showSystemUpdateModal(BuildContext context, WidgetRef ref) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => const _SystemUpdateDialog(),
  ).whenComplete(() {
    ref.read(appUpdateProvider.notifier).dismissPopupModal();
  });
}

class _SystemUpdateDialog extends ConsumerWidget {
  const _SystemUpdateDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(appUpdateProvider);
    final controller = ref.read(appUpdateProvider.notifier);
    final theme = Theme.of(context);
    final release = update.release;
    final hasUpdate = update.status == AppUpdateStatus.available ||
        update.status == AppUpdateStatus.syncing ||
        update.status == AppUpdateStatus.downloading ||
        update.status == AppUpdateStatus.readyToInstall ||
        update.status == AppUpdateStatus.needsPermission ||
        update.status == AppUpdateStatus.signatureConflict;
    final isDownloading = update.status == AppUpdateStatus.downloading;
    final isSyncing = update.status == AppUpdateStatus.syncing;
    final pctInt = (update.downloadProgress * 100).round().clamp(0, 100);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BentoSlab(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      hasUpdate
                          ? LucideIcons.sparkles
                          : LucideIcons.checkCircle2,
                      color: AppTheme.lavender,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        hasUpdate
                            ? 'New Update Available'
                            : 'App is Up to Date',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppTheme.warmBone,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    LavenderPillBadge(
                      label: hasUpdate
                          ? 'v${release?.version ?? ''}'
                          : 'v${update.installed.version}',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  hasUpdate
                      ? (release != null && release.notes.isNotEmpty
                          ? release.notes
                          : 'Version ${release?.version ?? ''} is ready from GitHub.')
                      : 'Running latest version v${update.installed.version} (+${update.installed.buildNumber}).',
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.warmBone.withValues(alpha: 0.76),
                    height: 1.4,
                  ),
                ),
                if (isDownloading) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text(
                        '$pctInt%',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: AppTheme.warmBone,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SegmentedMeter(
                          progress: update.downloadProgress,
                          segments: 12,
                          height: 18,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.warmBone,
                          side: BorderSide(
                            color: AppTheme.warmBone.withValues(alpha: 0.28),
                          ),
                        ),
                        onPressed: () {
                          controller.dismissPopupModal();
                          Navigator.of(context).pop();
                        },
                        child: Text(hasUpdate ? 'Later' : 'Done'),
                      ),
                    ),
                    if (hasUpdate) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.lavender,
                            foregroundColor: AppTheme.deepTeal,
                          ),
                          onPressed: isDownloading || isSyncing
                              ? null
                              : () {
                                  if (update.status ==
                                      AppUpdateStatus.signatureConflict) {
                                    controller.saveApkAndUninstallOld();
                                  } else if (update.status ==
                                          AppUpdateStatus.readyToInstall ||
                                      update.status ==
                                          AppUpdateStatus.needsPermission) {
                                    controller.retryInstall();
                                  } else {
                                    controller.dismissPopupModal();
                                    final nav = Navigator.of(context);
                                    nav.pop();
                                    nav.push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => const AppUpdateScreen(
                                          autoStartDownload: true,
                                        ),
                                      ),
                                    );
                                  }
                                },
                          child: Text(
                            isSyncing
                                ? 'Syncing...'
                                : isDownloading
                                    ? 'Downloading'
                                    : (update.status ==
                                            AppUpdateStatus.signatureConflict
                                        ? 'Save & Uninstall'
                                        : (update.status ==
                                                    AppUpdateStatus
                                                        .readyToInstall ||
                                                update.status ==
                                                    AppUpdateStatus
                                                        .needsPermission
                                            ? 'Install'
                                            : 'Update Now')),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (!hasUpdate) ...[
            const BentoNotchDivider(),
            BentoSlab(
              dark: false,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              child: CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  'Only popup when update is available',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                ),
                value: !update.notifyUpToDate,
                onChanged: (onlyOutdated) {
                  if (onlyOutdated != null) {
                    controller.setNotifyUpToDate(!onlyOutdated);
                  }
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
