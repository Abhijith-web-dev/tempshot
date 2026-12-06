import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/services/app_update_service.dart';
import '../../../core/services/notification_service.dart';
import '../../dashboard/providers/screenshot_list_provider.dart';

enum AppUpdateStatus {
  idle,
  checking,
  upToDate,
  available,
  syncing,
  downloading,
  needsPermission,
  signatureConflict,
  readyToInstall,
  error,
}

class AppUpdateState {
  const AppUpdateState({
    this.status = AppUpdateStatus.idle,
    this.installed = const InstalledAppInfo(
      version: AppUpdateService.fallbackVersion,
      buildNumber: AppUpdateService.fallbackBuildNumber,
      supportedAbis: ['arm64-v8a'],
    ),
    this.release,
    this.downloadProgress = 0.0,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.downloadedApkPath,
    this.savedDownloadsPath,
    this.hasSignatureConflict = false,
    this.errorMessage,
    this.lastCheckedAt,
    this.autoCheckEnabled = true,
    this.notifyUpToDate = false,
    this.showPopupModal = false,
    this.bannerDismissed = false,
  });

  final AppUpdateStatus status;
  final InstalledAppInfo installed;
  final UpdateReleaseInfo? release;
  final double downloadProgress;
  final int receivedBytes;
  final int totalBytes;
  final String? downloadedApkPath;
  final String? savedDownloadsPath;
  final bool hasSignatureConflict;
  final String? errorMessage;
  final DateTime? lastCheckedAt;
  final bool autoCheckEnabled;
  final bool notifyUpToDate;
  final bool showPopupModal;
  final bool bannerDismissed;

  bool get showHomeBanner =>
      !bannerDismissed &&
      (status == AppUpdateStatus.available ||
          status == AppUpdateStatus.syncing ||
          status == AppUpdateStatus.downloading ||
          status == AppUpdateStatus.needsPermission ||
          status == AppUpdateStatus.signatureConflict ||
          status == AppUpdateStatus.readyToInstall);

  AppUpdateState copyWith({
    AppUpdateStatus? status,
    InstalledAppInfo? installed,
    UpdateReleaseInfo? release,
    double? downloadProgress,
    int? receivedBytes,
    int? totalBytes,
    String? downloadedApkPath,
    String? savedDownloadsPath,
    bool? hasSignatureConflict,
    String? errorMessage,
    DateTime? lastCheckedAt,
    bool? autoCheckEnabled,
    bool? notifyUpToDate,
    bool? showPopupModal,
    bool? bannerDismissed,
    bool clearError = false,
  }) {
    return AppUpdateState(
      status: status ?? this.status,
      installed: installed ?? this.installed,
      release: release ?? this.release,
      downloadProgress: downloadProgress ?? this.downloadProgress,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      downloadedApkPath: downloadedApkPath ?? this.downloadedApkPath,
      savedDownloadsPath: savedDownloadsPath ?? this.savedDownloadsPath,
      hasSignatureConflict: hasSignatureConflict ?? this.hasSignatureConflict,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
      autoCheckEnabled: autoCheckEnabled ?? this.autoCheckEnabled,
      notifyUpToDate: notifyUpToDate ?? this.notifyUpToDate,
      showPopupModal: showPopupModal ?? this.showPopupModal,
      bannerDismissed: bannerDismissed ?? this.bannerDismissed,
    );
  }
}

final appUpdateServiceProvider = Provider<AppUpdateService>((ref) {
  return AppUpdateService();
});

final appUpdateProvider =
    StateNotifierProvider<AppUpdateController, AppUpdateState>((ref) {
  return AppUpdateController(
    ref.watch(appUpdateServiceProvider),
    ref.watch(appDatabaseProvider),
    () => ref.read(galleryServiceProvider).scanScreenshotsAlbum(),
  );
});

class AppUpdateController extends StateNotifier<AppUpdateState> {
  AppUpdateController(this._service, this._db, [this._syncGallery])
      : super(const AppUpdateState()) {
    _hydrate();
  }

  static const Duration periodicCheckInterval = Duration(minutes: 25);

  final AppUpdateService _service;
  final AppDatabase _db;
  final Future<Object?> Function()? _syncGallery;
  static const _autoCheckPrefKey = 'auto_check_updates';
  static const _notifyUpToDatePrefKey = 'notify_up_to_date';
  DateTime? _lastAutoCheckAt;
  Timer? _foregroundTimer;

  Future<void> _hydrate() async {
    final installed = await _service.readInstalledInfo();
    final pref = await _db.getPreference(_autoCheckPrefKey);
    final upToDatePref = await _db.getPreference(_notifyUpToDatePrefKey);
    await NotificationService.instance
        .clearNotifiedUpdateIfInstalled(_db, installed.buildNumber);
    if (!mounted) return;
    state = state.copyWith(
      installed: installed,
      autoCheckEnabled: pref != 'false',
      notifyUpToDate: upToDatePref == 'true',
    );
  }

  /// Starts a 25-minute foreground check loop while the app stays open.
  void startForegroundPeriodicChecks() {
    if (_foregroundTimer != null) return;
    _foregroundTimer = Timer.periodic(periodicCheckInterval, (_) {
      runAutoCheckIfEnabled(force: true);
    });
  }

  @override
  void dispose() {
    _foregroundTimer?.cancel();
    _foregroundTimer = null;
    super.dispose();
  }

  /// Checks GitHub on app open/resume (debounced by 15s) and shows the
  /// update popup modal ONLY when a newer version is available.
  Future<void> runAutoCheckIfEnabled({bool force = false}) async {
    final now = DateTime.now();
    if (!force &&
        _lastAutoCheckAt != null &&
        now.difference(_lastAutoCheckAt!).inSeconds < 15) {
      if (state.status == AppUpdateStatus.available && !state.showPopupModal) {
        state = state.copyWith(showPopupModal: true);
      }
      return;
    }
    _lastAutoCheckAt = now;
    final pref = await _db.getPreference(_autoCheckPrefKey);
    final enabled = pref != 'false';
    if (!mounted) return;
    state = state.copyWith(
      autoCheckEnabled: enabled,
      notifyUpToDate: false,
      bannerDismissed: false,
    );
    if (!enabled) return;
    await checkForUpdates(silent: true, triggerModal: true);
  }

  Future<void> setAutoCheckEnabled(bool enabled) async {
    await _db.setPreference(_autoCheckPrefKey, '$enabled');
    if (mounted) state = state.copyWith(autoCheckEnabled: enabled);
  }

  Future<void> setNotifyUpToDate(bool enabled) async {
    await _db.setPreference(_notifyUpToDatePrefKey, '$enabled');
    if (mounted) state = state.copyWith(notifyUpToDate: enabled);
  }

  void dismissPopupModal() {
    state = state.copyWith(showPopupModal: false);
  }

  Future<void> checkForUpdates({
    bool silent = false,
    bool triggerModal = false,
  }) async {
    if (state.status == AppUpdateStatus.checking ||
        state.status == AppUpdateStatus.syncing ||
        state.status == AppUpdateStatus.downloading) {
      return;
    }
    state = state.copyWith(
      status: AppUpdateStatus.checking,
      clearError: true,
    );
    try {
      final result = await _service.checkForUpdate(forceRefresh: true);
      if (!mounted) return;

      final remoteSig = result.latest?.signingSha256;
      final localSig = result.installed.signingSha256;
      final sigConflict = result.updateAvailable &&
          remoteSig != null &&
          localSig != null &&
          remoteSig != localSig;

      await NotificationService.instance.clearNotifiedUpdateIfInstalled(
        _db,
        result.installed.buildNumber,
      );

      final shouldPopup = triggerModal && result.updateAvailable;
      if (result.updateAvailable && result.latest != null && !silent) {
        await NotificationService.instance.showAppUpdateNotification(
          _db,
          result.latest!,
          force: true,
        );
      }

      if (!mounted) return;
      state = state.copyWith(
        installed: result.installed,
        release: result.latest,
        lastCheckedAt: DateTime.now(),
        hasSignatureConflict: sigConflict,
        status: result.updateAvailable
            ? AppUpdateStatus.available
            : AppUpdateStatus.upToDate,
        showPopupModal: shouldPopup,
        bannerDismissed: false,
      );
    } catch (e) {
      if (!mounted) return;
      if (silent) {
        state = state.copyWith(status: AppUpdateStatus.idle);
      } else {
        state = state.copyWith(
          status: AppUpdateStatus.error,
          errorMessage: 'Unable to reach GitHub releases. Check connection.',
        );
      }
    }
  }

  /// Runs pre-update App Sync (delta gallery scan + SQLite WAL checkpoint),
  /// then streams & verifies the APK and invokes Android `PackageInstaller`.
  Future<void> downloadAndInstall() async {
    final release = state.release;
    if (release == null) return;
    if (state.status == AppUpdateStatus.downloading ||
        state.status == AppUpdateStatus.syncing) {
      return;
    }

    // 1. Pre-update App Sync so no recent screenshots or Queue changes are lost.
    state = state.copyWith(
      status: AppUpdateStatus.syncing,
      clearError: true,
    );
    try {
      if (_syncGallery != null) {
        await _syncGallery().timeout(const Duration(seconds: 6));
      }
      await _db.customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
    } catch (_) {
      // Never block update download if gallery permission isn't granted yet.
    }
    if (!mounted) return;

    state = state.copyWith(
      status: AppUpdateStatus.downloading,
      downloadProgress: 0.0,
      receivedBytes: 0,
      totalBytes: release.assetSizeBytes,
      clearError: true,
    );

    try {
      final result = await _service.downloadAndInstallUpdate(
        release,
        onProgress: (pct, received, total) {
          if (!mounted) return;
          state = state.copyWith(
            downloadProgress: pct,
            receivedBytes: received,
            totalBytes: total,
          );
        },
      );
      if (!mounted) return;
      state = state.copyWith(
        downloadedApkPath: result.filePath,
        downloadProgress: 1.0,
        status: _mapInstallStatus(result.installStatus),
        hasSignatureConflict: result.installStatus == 'CONFLICT',
        errorMessage: result.installStatus.startsWith('FAILURE:')
            ? result.installStatus.substring('FAILURE:'.length)
            : null,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        status: AppUpdateStatus.error,
        errorMessage: 'Download failed: $e',
      );
    }
  }

  AppUpdateStatus _mapInstallStatus(String installStatus) {
    switch (installStatus) {
      case 'NEEDS_PERMISSION':
      case 'needs_permission':
        return AppUpdateStatus.needsPermission;
      case 'CONFLICT':
        return AppUpdateStatus.signatureConflict;
      case 'STORAGE':
        return AppUpdateStatus.error;
      default:
        return AppUpdateStatus.readyToInstall;
    }
  }

  Future<void> retryInstall() async {
    final path = state.downloadedApkPath;
    if (path == null) {
      await downloadAndInstall();
      return;
    }
    final status = await _service.installApkFile(path);
    if (!mounted) return;
    state = state.copyWith(
      status: _mapInstallStatus(status),
      hasSignatureConflict: status == 'CONFLICT',
    );
  }

  Future<void> saveApkAndUninstallOld() async {
    final path = state.downloadedApkPath;
    if (path == null) return;
    final saved = await _service.saveApkToDownloads(path);
    if (mounted) {
      state = state.copyWith(savedDownloadsPath: saved);
    }
    await _service.uninstallCurrentApp();
  }

  void dismissBanner() {
    state = state.copyWith(bannerDismissed: true);
  }
}
