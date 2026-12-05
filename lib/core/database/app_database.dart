import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../constants/classification_rules.dart';

part 'app_database.g.dart';

class TrackedScreenshots extends Table {
  /// Native MediaStore ID (Android) or PHAsset localIdentifier (iOS).
  TextColumn get assetId => text()();

  /// Reference-only device storage path (images are never copied into app storage).
  TextColumn get filePath => text().withDefault(const Constant(''))();

  /// Category: 'ephemeral', 'payment', 'ticket', 'forms', 'notes', 'social', 'wishlist', 'general', 'protected'.
  TextColumn get category => text()();

  /// Extracted OCR text indexed for offline instant search.
  TextColumn get ocrText => text().withDefault(const Constant(''))();

  /// Lightweight 120-char single-line OCR preview for lag-free list rendering.
  TextColumn get ocrPreview => text().withDefault(const Constant(''))();

  /// Zlib-compressed full UTF-8 OCR text for compact on-disk storage.
  BlobColumn get ocrCompressed => blob().nullable()();

  /// File size in bytes for accurate storage-reclaimed analytics.
  IntColumn get fileSizeBytes => integer().withDefault(const Constant(0))();

  /// Original screenshot capture timestamp.
  DateTimeColumn get capturedAt => dateTime()();

  /// Calculated expiration timestamp (null if status == 'kept').
  DateTimeColumn get expiresAt => dateTime().nullable()();

  /// Lifecycle state: 'pending' | 'kept' | 'trash_queued' | 'trashed' | 'deleted_externally'.
  TextColumn get status => text().withDefault(const Constant('pending'))();

  /// Whether this capture was flagged as a rapid burst duplicate.
  BoolColumn get isBurstDuplicate =>
      boolean().withDefault(const Constant(false))();

  /// 64-bit hex perceptual dHash for ultra-fast exact & near-duplicate matching.
  TextColumn get contentHash => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {assetId};
}

class CategoryRules extends Table {
  TextColumn get category => text()();
  IntColumn get defaultTtlHours => integer()();
  BoolColumn get autoKeep => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {category};
}

class AppPreferences extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Lightweight projection excluding full OCR blobs for 60 FPS list scrolling.
class ScreenshotSummary {
  const ScreenshotSummary({
    required this.assetId,
    required this.filePath,
    required this.category,
    required this.ocrPreview,
    required this.fileSizeBytes,
    required this.capturedAt,
    required this.expiresAt,
    required this.status,
    required this.isBurstDuplicate,
    this.contentHash = '',
  });

  final String assetId;
  final String filePath;
  final String category;
  final String ocrPreview;
  final int fileSizeBytes;
  final DateTime capturedAt;
  final DateTime? expiresAt;
  final String status;
  final bool isBurstDuplicate;
  final String contentHash;
}

@DriftDatabase(tables: [TrackedScreenshots, CategoryRules, AppPreferences])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 11;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedDefaultRules();
        },
        onUpgrade: (m, from, to) async {
          if (from < 10) {
            await _seedDefaultRules();
          }
          if (from < 5) {
            await m.addColumn(trackedScreenshots, trackedScreenshots.filePath);
            await m.addColumn(
              trackedScreenshots,
              trackedScreenshots.ocrPreview,
            );
            await m.addColumn(
              trackedScreenshots,
              trackedScreenshots.ocrCompressed,
            );
          }
          if (from < 9) {
            await m.addColumn(
              trackedScreenshots,
              trackedScreenshots.contentHash,
            );
          }
          if (from < 11) {
            await _compactExistingOcrRows();
          }
        },
      );

  static final ZLibCodec _bestZlib = ZLibCodec(level: 9);

  /// Normalizes whitespace and compresses OCR text with ZLib level-9 for compact SQLite storage.
  static Uint8List? compressOcrText(String rawText) {
    final normalized = rawText
        .replaceAll(RegExp(r'[\u200B-\u200D\uFEFF]'), '')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
    if (normalized.isEmpty) return null;
    return Uint8List.fromList(_bestZlib.encode(utf8.encode(normalized)));
  }

  /// Builds a deduplicated, bounded lowercase token index (~70-85% smaller than raw OCR)
  /// so SQLite `LIKE` search stays fast without storing full uncompressed OCR text twice.
  static String buildCompactSearchIndex(String rawText, {int maxChars = 280}) {
    final tokens = <String>{};
    for (final m in RegExp(r'[A-Za-z0-9@._-]{2,}').allMatches(rawText)) {
      tokens.add(m.group(0)!.toLowerCase());
    }
    if (tokens.isEmpty) return '';
    final buf = StringBuffer();
    for (final token in tokens) {
      if (buf.isNotEmpty) {
        if (buf.length + 1 + token.length > maxChars) break;
        buf.write(' ');
      } else if (token.length > maxChars) {
        buf.write(token.substring(0, maxChars));
        break;
      }
      buf.write(token);
    }
    return buf.toString();
  }

  Future<void> _compactExistingOcrRows() async {
    final rows = await select(trackedScreenshots).get();
    await batch((b) {
      for (final r in rows) {
        if (r.ocrText.isEmpty && r.ocrCompressed != null) continue;
        final fullText = decompressOcrText(r);
        if (fullText.isEmpty) continue;
        final compressed = compressOcrText(fullText);
        final compactTokens = buildCompactSearchIndex(fullText);
        final preview =
            r.ocrPreview.isNotEmpty ? r.ocrPreview : makeOcrPreview(fullText);
        b.update(
          trackedScreenshots,
          TrackedScreenshotsCompanion(
            ocrCompressed: Value(compressed),
            ocrText: Value(compactTokens),
            ocrPreview: Value(preview),
          ),
          where: (t) => t.assetId.equals(r.assetId),
        );
      }
    });
  }

  /// Decompresses full OCR text from [row], falling back to [row.ocrText].
  static String decompressOcrText(TrackedScreenshot row) {
    final blob = row.ocrCompressed;
    if (blob != null && blob.isNotEmpty) {
      try {
        return utf8.decode(zlib.decode(blob));
      } catch (_) {}
    }
    return row.ocrText;
  }

  /// Creates a compact 120-character single-line preview for list cards.
  static String makeOcrPreview(String rawText) {
    final collapsed = rawText.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (collapsed.length <= 120) return collapsed;
    return '${collapsed.substring(0, 117)}...';
  }

  Future<void> _seedDefaultRules() async {
    await batch((b) {
      b.insertAll(
        categoryRules,
        [
          for (final cat in ScreenshotCategory.values)
            CategoryRulesCompanion.insert(
              category: cat.id,
              defaultTtlHours: cat.defaultTtlHours,
              autoKeep: Value(
                cat == ScreenshotCategory.protected ||
                    cat == ScreenshotCategory.medical,
              ),
            ),
        ],
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  /// Returns all tracked asset IDs (including ignored non-screenshots) to skip in O(1).
  Future<Set<String>> getAllTrackedIds() async {
    final rows = await (selectOnly(trackedScreenshots)
          ..addColumns([trackedScreenshots.assetId]))
        .get();
    return rows.map((r) => r.read(trackedScreenshots.assetId)!).toSet();
  }

  /// Records rejected non-screenshot IDs as `ignored` stubs so incremental scans skip them.
  Future<void> markIgnoredAssets(List<({String id, DateTime capturedAt})> items) async {
    if (items.isEmpty) return;
    await batch((b) {
      b.insertAll(
        trackedScreenshots,
        [
          for (final item in items)
            TrackedScreenshotsCompanion.insert(
              assetId: item.id,
              category: ScreenshotCategory.general.id,
              capturedAt: item.capturedAt,
              status: const Value(ScreenshotStatus.ignored),
            ),
        ],
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  Future<TrackedScreenshot?> getByAssetId(String assetId) {
    return (select(trackedScreenshots)
          ..where((t) => t.assetId.equals(assetId)))
        .getSingleOrNull();
  }

  Future<void> upsertScreenshot(TrackedScreenshotsCompanion entry) {
    return into(trackedScreenshots).insertOnConflictUpdate(entry);
  }

  Future<void> updateScreenshotStatus(
    String assetId,
    String newStatus, {
    DateTime? expiresAt,
    bool clearExpiresAt = false,
  }) {
    return (update(trackedScreenshots)
          ..where((t) => t.assetId.equals(assetId)))
        .write(
      TrackedScreenshotsCompanion(
        status: Value(newStatus),
        expiresAt: clearExpiresAt
            ? const Value(null)
            : (expiresAt != null ? Value(expiresAt) : const Value.absent()),
      ),
    );
  }

  /// Marks multiple assets as trashed in a single transaction.
  Future<void> markAsTrashed(List<String> assetIds) async {
    if (assetIds.isEmpty) return;
    await (update(trackedScreenshots)
          ..where((t) => t.assetId.isIn(assetIds)))
        .write(
      const TrackedScreenshotsCompanion(
        status: Value(ScreenshotStatus.trashed),
      ),
    );
  }

  /// Stages selected screenshots into the Delete Queue (`trash_queued`).
  Future<void> queueForTrash(List<String> assetIds) async {
    if (assetIds.isEmpty) return;
    await (update(trackedScreenshots)
          ..where((t) => t.assetId.isIn(assetIds)))
        .write(
      const TrackedScreenshotsCompanion(
        status: Value(ScreenshotStatus.trashQueued),
      ),
    );
  }

  /// Batch-updates perceptual `contentHash` values after fast duplicate indexing.
  Future<void> updateContentHashes(Map<String, String> hashes) async {
    if (hashes.isEmpty) return;
    await batch((b) {
      for (final entry in hashes.entries) {
        b.update(
          trackedScreenshots,
          TrackedScreenshotsCompanion(contentHash: Value(entry.value)),
          where: (t) => t.assetId.equals(entry.key),
        );
      }
    });
  }

  /// Returns active asset IDs that still have an empty `contentHash` for fast backfill.
  Future<List<String>> getAssetIdsMissingHash({int limit = 300}) async {
    final rows = await (selectOnly(trackedScreenshots)
          ..addColumns([trackedScreenshots.assetId])
          ..where(
            (trackedScreenshots.status.equals(ScreenshotStatus.pending) |
                    trackedScreenshots.status.equals(ScreenshotStatus.kept)) &
                trackedScreenshots.contentHash.equals(''),
          )
          ..orderBy([OrderingTerm.desc(trackedScreenshots.capturedAt)])
          ..limit(limit))
        .get();
    return rows.map((r) => r.read(trackedScreenshots.assetId)!).toList();
  }

  /// Restores selected or all trash-queued items back to active pending state.
  Future<void> restoreFromTrashQueue(List<String> assetIds) async {
    if (assetIds.isEmpty) return;
    await (update(trackedScreenshots)
          ..where((t) => t.assetId.isIn(assetIds)))
        .write(
      const TrackedScreenshotsCompanion(
        status: Value(ScreenshotStatus.pending),
      ),
    );
  }

  /// Watches lightweight active summaries for duplicate clustering (excludes OCR blobs).
  Stream<List<ScreenshotSummary>> watchAllActiveSummaries({int limit = 1000}) {
    final query = selectOnly(trackedScreenshots)
      ..addColumns([
        trackedScreenshots.assetId,
        trackedScreenshots.filePath,
        trackedScreenshots.category,
        trackedScreenshots.ocrPreview,
        trackedScreenshots.ocrText,
        trackedScreenshots.fileSizeBytes,
        trackedScreenshots.capturedAt,
        trackedScreenshots.expiresAt,
        trackedScreenshots.status,
        trackedScreenshots.isBurstDuplicate,
        trackedScreenshots.contentHash,
      ])
      ..where(trackedScreenshots.status.equals(ScreenshotStatus.pending) |
          trackedScreenshots.status.equals(ScreenshotStatus.kept))
      ..orderBy([OrderingTerm.desc(trackedScreenshots.capturedAt)])
      ..limit(limit);

    return query.watch().map((rows) => rows.map(_rowToSummary).toList());
  }

  /// Watches lightweight paginated active summaries without loading full OCR blobs.
  Stream<List<ScreenshotSummary>> watchActiveSummaries({
    String? category,
    int limit = 40,
  }) {
    final query = selectOnly(trackedScreenshots)
      ..addColumns([
        trackedScreenshots.assetId,
        trackedScreenshots.filePath,
        trackedScreenshots.category,
        trackedScreenshots.ocrPreview,
        trackedScreenshots.ocrText,
        trackedScreenshots.fileSizeBytes,
        trackedScreenshots.capturedAt,
        trackedScreenshots.expiresAt,
        trackedScreenshots.status,
        trackedScreenshots.isBurstDuplicate,
        trackedScreenshots.contentHash,
      ])
      ..where(trackedScreenshots.status.equals(ScreenshotStatus.pending) |
          trackedScreenshots.status.equals(ScreenshotStatus.kept));

    if (category != null && category != 'all') {
      query.where(trackedScreenshots.category.equals(category));
    }
    query
      ..orderBy([OrderingTerm.desc(trackedScreenshots.capturedAt)])
      ..limit(limit);

    return query.watch().map((rows) => rows.map(_rowToSummary).toList());
  }

  /// Watches all screenshots queued for deletion via Tinder left-swipe.
  Stream<List<ScreenshotSummary>> watchTrashQueueSummaries() {
    final query = selectOnly(trackedScreenshots)
      ..addColumns([
        trackedScreenshots.assetId,
        trackedScreenshots.filePath,
        trackedScreenshots.category,
        trackedScreenshots.ocrPreview,
        trackedScreenshots.ocrText,
        trackedScreenshots.fileSizeBytes,
        trackedScreenshots.capturedAt,
        trackedScreenshots.expiresAt,
        trackedScreenshots.status,
        trackedScreenshots.isBurstDuplicate,
        trackedScreenshots.contentHash,
      ])
      ..where(trackedScreenshots.status.equals(ScreenshotStatus.trashQueued))
      ..orderBy([OrderingTerm.desc(trackedScreenshots.capturedAt)]);

    return query.watch().map((rows) => rows.map(_rowToSummary).toList());
  }

  /// Watches Tinder-swipe candidates (all pending or expired-only) with bounded limit.
  Stream<List<ScreenshotSummary>> watchSwipeCandidates({
    required bool expiredOnly,
    int limit = 40,
  }) {
    final now = DateTime.now();
    final query = selectOnly(trackedScreenshots)
      ..addColumns([
        trackedScreenshots.assetId,
        trackedScreenshots.filePath,
        trackedScreenshots.category,
        trackedScreenshots.ocrPreview,
        trackedScreenshots.ocrText,
        trackedScreenshots.fileSizeBytes,
        trackedScreenshots.capturedAt,
        trackedScreenshots.expiresAt,
        trackedScreenshots.status,
        trackedScreenshots.isBurstDuplicate,
        trackedScreenshots.contentHash,
      ])
      ..where(trackedScreenshots.status.equals(ScreenshotStatus.pending));

    if (expiredOnly) {
      query.where(trackedScreenshots.expiresAt.isNotNull() &
          trackedScreenshots.expiresAt.isSmallerOrEqualValue(now));
    }

    query
      ..orderBy([OrderingTerm.desc(trackedScreenshots.capturedAt)])
      ..limit(limit);

    return query.watch().map((rows) => rows.map(_rowToSummary).toList());
  }

  ScreenshotSummary _rowToSummary(TypedResult r) {
    final preview = r.read(trackedScreenshots.ocrPreview) ?? '';
    final fallback = r.read(trackedScreenshots.ocrText) ?? '';
    return ScreenshotSummary(
      assetId: r.read(trackedScreenshots.assetId)!,
      filePath: r.read(trackedScreenshots.filePath) ?? '',
      category: r.read(trackedScreenshots.category)!,
      ocrPreview: preview.isNotEmpty ? preview : makeOcrPreview(fallback),
      fileSizeBytes: r.read(trackedScreenshots.fileSizeBytes) ?? 0,
      capturedAt: r.read(trackedScreenshots.capturedAt)!,
      expiresAt: r.read(trackedScreenshots.expiresAt),
      status: r.read(trackedScreenshots.status)!,
      isBurstDuplicate: r.read(trackedScreenshots.isBurstDuplicate) ?? false,
      contentHash: r.read(trackedScreenshots.contentHash) ?? '',
    );
  }

  /// Watches active (pending + kept) screenshots ordered newest-first.
  Stream<List<TrackedScreenshot>> watchActiveScreenshots({
    String? category,
    int limit = 100,
  }) {
    final query = select(trackedScreenshots)
      ..where((t) =>
          t.status.equals(ScreenshotStatus.pending) |
          t.status.equals(ScreenshotStatus.kept));
    if (category != null && category != 'all') {
      query.where((t) => t.category.equals(category));
    }
    query
      ..orderBy([(t) => OrderingTerm.desc(t.capturedAt)])
      ..limit(limit);
    return query.watch();
  }

  /// Watches pending screenshots whose TTL has expired as of [now].
  Stream<List<TrackedScreenshot>> watchExpiredScreenshots(DateTime now) {
    return (select(trackedScreenshots)
          ..where((t) =>
              t.status.equals(ScreenshotStatus.pending) &
              t.expiresAt.isNotNull() &
              t.expiresAt.isSmallerOrEqualValue(now))
          ..orderBy([(t) => OrderingTerm.asc(t.expiresAt)]))
        .watch();
  }

  Future<List<TrackedScreenshot>> getExpiredScreenshots(DateTime now) {
    return (select(trackedScreenshots)
          ..where((t) =>
              t.status.equals(ScreenshotStatus.pending) &
              t.expiresAt.isNotNull() &
              t.expiresAt.isSmallerOrEqualValue(now))
          ..orderBy([(t) => OrderingTerm.asc(t.expiresAt)]))
        .get();
  }

  /// Watches total bytes and count of trashed screenshots plus pending Swipe Digest size.
  Stream<
      ({
        int reclaimedBytes,
        int reclaimedCount,
        int digestBytes,
        int digestCount,
      })> watchStorageBreakdown() {
    final now = DateTime.now();
    final query = selectOnly(trackedScreenshots)
      ..addColumns([
        trackedScreenshots.status,
        trackedScreenshots.expiresAt,
        trackedScreenshots.fileSizeBytes,
      ])
      ..where(trackedScreenshots.status.equals(ScreenshotStatus.trashed) |
          trackedScreenshots.status.equals(ScreenshotStatus.pending));

    return query.watch().map((rows) {
      var reclaimedBytes = 0;
      var reclaimedCount = 0;
      var digestBytes = 0;
      var digestCount = 0;
      for (final row in rows) {
        final status = row.read(trackedScreenshots.status);
        final bytes = row.read(trackedScreenshots.fileSizeBytes) ?? 0;
        if (status == ScreenshotStatus.trashed) {
          reclaimedBytes += bytes;
          reclaimedCount++;
        } else if (status == ScreenshotStatus.pending) {
          final exp = row.read(trackedScreenshots.expiresAt);
          if (exp != null && !exp.isAfter(now)) {
            digestBytes += bytes;
            digestCount++;
          }
        }
      }
      return (
        reclaimedBytes: reclaimedBytes,
        reclaimedCount: reclaimedCount,
        digestBytes: digestBytes,
        digestCount: digestCount,
      );
    });
  }

  /// Watches total bytes and count of trashed screenshots.
  Stream<({int totalBytes, int totalCount})> watchStorageReclaimed() {
    return (select(trackedScreenshots)
          ..where((t) => t.status.equals(ScreenshotStatus.trashed)))
        .watch()
        .map((rows) {
      final bytes = rows.fold<int>(0, (sum, r) => sum + r.fileSizeBytes);
      return (totalBytes: bytes, totalCount: rows.length);
    });
  }

  /// Offline full-text search across OCR token index, preview, and category.
  Stream<List<TrackedScreenshot>> watchSearch(String query, {int limit = 60}) {
    final trimmed = query.trim().toLowerCase();
    final stmt = select(trackedScreenshots)
      ..where((t) =>
          t.status.equals(ScreenshotStatus.pending) |
          t.status.equals(ScreenshotStatus.kept));
    if (trimmed.isNotEmpty) {
      final pattern = '%$trimmed%';
      stmt.where(
        (t) =>
            t.ocrText.like(pattern) |
            t.ocrPreview.like(pattern) |
            t.category.like(pattern),
      );
    }
    stmt
      ..orderBy([(t) => OrderingTerm.desc(t.capturedAt)])
      ..limit(limit);
    return stmt.watch();
  }

  Stream<List<CategoryRule>> watchCategoryRules() {
    return select(categoryRules).watch();
  }

  Future<Map<String, CategoryRule>> getCategoryRulesMap() async {
    final rows = await select(categoryRules).get();
    return {for (final r in rows) r.category: r};
  }

  Future<void> upsertCategoryRule(CategoryRulesCompanion rule) {
    return into(categoryRules).insertOnConflictUpdate(rule);
  }

  Future<String?> getPreference(String key) async {
    final row = await (select(appPreferences)
          ..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> setPreference(String key, String value) {
    return into(appPreferences).insertOnConflictUpdate(
      AppPreferencesCompanion.insert(key: key, value: value),
    );
  }

  /// Watches per-category counts, expired counts, and storage bytes.
  Stream<Map<String, CategoryStat>> watchCategoryStats() {
    final query = selectOnly(trackedScreenshots)
      ..addColumns([
        trackedScreenshots.category,
        trackedScreenshots.status,
        trackedScreenshots.expiresAt,
        trackedScreenshots.fileSizeBytes,
      ])
      ..where(trackedScreenshots.status.equals(ScreenshotStatus.pending) |
          trackedScreenshots.status.equals(ScreenshotStatus.kept));

    return query.watch().map((rows) {
      final now = DateTime.now();
      final map = <String, CategoryStat>{
        for (final cat in ScreenshotCategory.values)
          cat.id: CategoryStat(category: cat.id),
      };
      for (final row in rows) {
        final category = row.read(trackedScreenshots.category)!;
        final status = row.read(trackedScreenshots.status)!;
        final expiresAt = row.read(trackedScreenshots.expiresAt);
        final bytes = row.read(trackedScreenshots.fileSizeBytes) ?? 0;

        final prev = map[category] ?? CategoryStat(category: category);
        final isExpired = status == ScreenshotStatus.pending &&
            expiresAt != null &&
            !expiresAt.isAfter(now);
        map[category] = CategoryStat(
          category: category,
          totalCount: prev.totalCount + 1,
          expiredCount: prev.expiredCount + (isExpired ? 1 : 0),
          totalBytes: prev.totalBytes + bytes,
        );
      }
      return map;
    });
  }

  /// Re-categorizes a screenshot and recalculates its expiry from [CategoryRules].
  Future<void> updateScreenshotCategory(
    String assetId,
    String newCategory,
  ) async {
    final existing = await getByAssetId(assetId);
    if (existing == null) return;
    final rules = await getCategoryRulesMap();
    final rule = rules[newCategory];
    final cat = ScreenshotCategory.fromId(newCategory);
    final autoKeep = rule?.autoKeep ??
        (cat == ScreenshotCategory.protected ||
            cat == ScreenshotCategory.medical);
    final ttlHours = rule?.defaultTtlHours ?? cat.defaultTtlHours;

    await (update(trackedScreenshots)
          ..where((t) => t.assetId.equals(assetId)))
        .write(
      TrackedScreenshotsCompanion(
        category: Value(newCategory),
        status: Value(autoKeep ? ScreenshotStatus.kept : ScreenshotStatus.pending),
        expiresAt: autoKeep || ttlHours <= 0
            ? const Value(null)
            : Value(existing.capturedAt.add(Duration(hours: ttlHours))),
      ),
    );
  }

  Future<List<TrackedScreenshot>> getScreenshotsByCategory(String category) {
    return (select(trackedScreenshots)
          ..where((t) =>
              t.category.equals(category) &
              (t.status.equals(ScreenshotStatus.pending) |
                  t.status.equals(ScreenshotStatus.kept)))
          ..orderBy([(t) => OrderingTerm.desc(t.capturedAt)]))
        .get();
  }
}

class CategoryStat {
  const CategoryStat({
    required this.category,
    this.totalCount = 0,
    this.expiredCount = 0,
    this.totalBytes = 0,
  });

  final String category;
  final int totalCount;
  final int expiredCount;
  final int totalBytes;
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'snapsweep.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
