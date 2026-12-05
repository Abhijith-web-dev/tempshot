import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/services/app_update_service.dart';
import '../../dashboard/providers/screenshot_list_provider.dart';

enum AppUpdateStatus {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  needsPermission,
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
  final String? errorMessage;
  final DateTime? lastCheckedAt;
  final bool autoCheckEnabled;
  final bool notifyUpToDate;
  final bool showPopupModal;
  final bool bannerDismissed;

  bool get showHomeBanner =>
      !bannerDismissed &&
      (status == AppUpdateStatus.available ||
          status == AppUpdateStatus.downloading ||
          status == AppUpdateStatus.needsPermission ||
          status == AppUpdateStatus.readyToInstall);

  AppUpdateState copyWith({
    AppUpdateStatus? status,
    InstalledAppInfo? installed,
    UpdateReleaseInfo? release,
    double? downloadProgress,
    int? receivedBytes,
    int? totalBytes,
    String? downloadedApkPath,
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
  );
});

class AppUpdateController extends StateNotifier<AppUpdateState> {
  AppUpdateController(this._service, this._db)
      : super(const AppUpdateState()) {
    _hydrate();
  }

  final AppUpdateService _service;
  final AppDatabase _db;
  static const _autoCheckPrefKey = 'auto_check_updates';
  static const _notifyUpToDatePrefKey = 'notify_up_to_date';
  DateTime? _lastAutoCheckAt;

  Future<void> _hydrate() async {
    final installed = await _service.readInstalledInfo();
    final pref = await _db.getPreference(_autoCheckPrefKey);
    final upToDatePref = await _db.getPreference(_notifyUpToDatePrefKey);
    if (!mounted) return;
    state = state.copyWith(
      installed: installed,
      autoCheckEnabled: pref != 'false',
      notifyUpToDate: upToDatePref == 'true',
    );
  }

  /// Checks GitHub on app open/resume (debounced by 15s) and shows the
  /// update popup modal ONLY when a newer version is available.
  Future<void> runAutoCheckIfEnabled({bool force = false}) async {
    final now = DateTime.now();
    if (!force &&
        _lastAutoCheckAt != null &&
        now.difference(_lastAutoCheckAt!).inSeconds < 15) {
      return;
    }
    _lastAutoCheckAt = now;
    final pref = await _db.getPreference(_autoCheckPrefKey);
    final enabled = pref != 'false';
    if (!mounted) return;
    state = state.copyWith(
      autoCheckEnabled: enabled,
      notifyUpToDate: false,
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
        state.status == AppUpdateStatus.downloading) {
      return;
    }
    state = state.copyWith(
      status: AppUpdateStatus.checking,
      clearError: true,
    );
    try {
      final result = await _service.checkForUpdate();
      if (!mounted) return;
      final shouldPopup = triggerModal && result.updateAvailable;
      state = state.copyWith(
        installed: result.installed,
        release: result.latest,
        lastCheckedAt: DateTime.now(),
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

  Future<void> downloadAndInstall() async {
    final release = state.release;
    if (release == null) return;
    if (state.status == AppUpdateStatus.downloading) return;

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
        status: result.installStatus == 'needs_permission'
            ? AppUpdateStatus.needsPermission
            : AppUpdateStatus.readyToInstall,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        status: AppUpdateStatus.error,
        errorMessage: 'Download failed: $e',
      );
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
      status: status == 'needs_permission'
          ? AppUpdateStatus.needsPermission
          : AppUpdateStatus.readyToInstall,
    );
  }

  void dismissBanner() {
    state = state.copyWith(bannerDismissed: true);
  }
}
