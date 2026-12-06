import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/services/gallery_service.dart';
import '../../../core/services/ocr_classifier_service.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final ocrClassifierProvider = Provider<OcrClassifierService>((ref) {
  final service = OcrClassifierService();
  ref.onDispose(service.dispose);
  return service;
});

final galleryServiceProvider = Provider<GalleryService>((ref) {
  return GalleryService(
    database: ref.watch(appDatabaseProvider),
    classifier: ref.watch(ocrClassifierProvider),
  );
});

final activeTabIndexProvider = StateProvider<int>((ref) => 0);

final selectedCategoryFilterProvider = StateProvider<String>((ref) => 'all');

final homePageLimitProvider = StateProvider<int>((ref) => 40);

/// Lightweight paginated stream for smooth 60 FPS dashboard scrolling.
final activeSummariesProvider = StreamProvider<List<ScreenshotSummary>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final category = ref.watch(selectedCategoryFilterProvider);
  final limit = ref.watch(homePageLimitProvider);
  return db.watchActiveSummaries(category: category, limit: limit);
});

final activeScreenshotsProvider = StreamProvider<List<TrackedScreenshot>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final category = ref.watch(selectedCategoryFilterProvider);
  return db.watchActiveScreenshots(category: category);
});

final expiredScreenshotsProvider =
    StreamProvider<List<TrackedScreenshot>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchExpiredScreenshots(DateTime.now());
});

final trashQueueSummariesProvider =
    StreamProvider<List<ScreenshotSummary>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchTrashQueueSummaries();
});

/// Fast O(N) live duplicate clusters across active screenshots.
final duplicateClustersProvider =
    StreamProvider<List<DuplicateCluster>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db
      .watchAllActiveSummaries()
      .map(OcrClassifierService.findDuplicateClusters);
});

final duplicateCopyCountProvider = Provider<int>((ref) {
  final clusters =
      ref.watch(duplicateClustersProvider).valueOrNull ?? const [];
  return clusters.fold<int>(0, (sum, c) => sum + c.copies.length);
});

final tinderExpiredOnlyProvider = StateProvider<bool>((ref) => false);

final swipeCandidatesProvider =
    StreamProvider<List<ScreenshotSummary>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final expiredOnly = ref.watch(tinderExpiredOnlyProvider);
  return db.watchSwipeCandidates(expiredOnly: expiredOnly, limit: 40);
});

final storageReclaimedProvider =
    StreamProvider<({int totalBytes, int totalCount})>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchStorageReclaimed();
});

final storageBreakdownProvider = StreamProvider<
    ({
      int reclaimedBytes,
      int reclaimedCount,
      int digestBytes,
      int digestCount,
    })>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchStorageBreakdown();
});

final categoryStatsProvider = StreamProvider<Map<String, CategoryStat>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchCategoryStats();
});

final categoryRulesProvider = StreamProvider<List<CategoryRule>>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return db.watchCategoryRules();
});

final themeModeProvider =
    StateNotifierProvider<ThemeModeController, ThemeMode>((ref) {
  return ThemeModeController(ref.watch(appDatabaseProvider));
});

class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController(this._db) : super(ThemeMode.system) {
    _load();
  }

  final AppDatabase _db;
  static const _prefKey = 'theme_mode';

  Future<void> _load() async {
    final stored = await _db.getPreference(_prefKey);
    if (!mounted || stored == null) return;
    state = switch (stored) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final serialized = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _db.setPreference(_prefKey, serialized);
  }
}

const String kTermsAcceptedKey = 'terms_accepted_v1';

final termsAcceptedProvider =
    StateNotifierProvider<TermsConsentController, AsyncValue<bool>>((ref) {
  return TermsConsentController(ref.watch(appDatabaseProvider));
});

class TermsConsentController extends StateNotifier<AsyncValue<bool>> {
  TermsConsentController(this._db) : super(const AsyncLoading()) {
    refresh();
  }

  final AppDatabase _db;

  Future<bool> refresh() async {
    final accepted = (await _db.getPreference(kTermsAcceptedKey)) == 'true';
    if (mounted) state = AsyncData(accepted);
    return accepted;
  }

  Future<void> accept() async {
    await _db.setPreference(kTermsAcceptedKey, 'true');
    await _db.setPreference(
      'terms_accepted_at',
      DateTime.now().toIso8601String(),
    );
    if (mounted) state = const AsyncData(true);
  }
}

final lastScanAtProvider = FutureProvider<DateTime?>((ref) async {
  ref.watch(scanControllerProvider);
  final raw = await ref.watch(appDatabaseProvider).getPreference('last_scan_at');
  return raw == null ? null : DateTime.tryParse(raw);
});

final scanControllerProvider =
    StateNotifierProvider<ScanController, AsyncValue<ScanProgress?>>((ref) {
  return ScanController(
    ref.watch(galleryServiceProvider),
    ref.watch(appDatabaseProvider),
  );
});

class ScanController extends StateNotifier<AsyncValue<ScanProgress?>> {
  ScanController(this._galleryService, this._db) : super(const AsyncData(null));

  final GalleryService _galleryService;
  final AppDatabase _db;
  static const _initialScanDoneKey = 'initial_auto_scan_done';
  static const _lastScanAtKey = 'last_scan_at';
  bool _isScanning = false;

  bool get isScanning => _isScanning;

  Future<bool> hasAcceptedTerms() async {
    return (await _db.getPreference(kTermsAcceptedKey)) == 'true';
  }

  /// Automatically runs a scan ONLY on the very first app launch (before any
  /// permission-granted scan has completed) and ONLY after Terms are accepted.
  Future<ScanProgress?> runInitialScanIfNeeded() async {
    if (!await hasAcceptedTerms()) return null;
    final alreadyDone = await _db.getPreference(_initialScanDoneKey);
    if (alreadyDone == 'true') return null;
    return scanNow();
  }

  Future<ScanProgress?> scanNow({bool fullRescan = false}) async {
    if (_isScanning) return state.valueOrNull;
    if (!await hasAcceptedTerms()) return null;
    _isScanning = true;
    state = const AsyncLoading();
    try {
      final summary = await _galleryService.scanScreenshotsAlbum(
        fullRescan: fullRescan,
        onProgress: (progress) {
          if (mounted) state = AsyncData(progress);
        },
      );
      if (summary.permissionGranted) {
        await _db.setPreference(_initialScanDoneKey, 'true');
        await _db.setPreference(
          _lastScanAtKey,
          DateTime.now().toIso8601String(),
        );
        // Silently backfill any missing perceptual hashes in the background.
        _galleryService.indexMissingDuplicateHashes().catchError((_) => 0);
      }
      if (mounted) state = AsyncData(summary);
      return summary;
    } catch (e, st) {
      if (mounted) state = AsyncError(e, st);
      return null;
    } finally {
      _isScanning = false;
    }
  }
}
