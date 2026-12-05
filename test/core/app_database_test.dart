import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tempshot/core/constants/classification_rules.dart';
import 'package:tempshot/core/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('seeds default category rules on creation', () async {
    final rules = await db.getCategoryRulesMap();
    expect(rules.length, ScreenshotCategory.values.length);
    expect(rules.length, 39);
    expect(rules['ephemeral']?.defaultTtlHours, 12);
    expect(rules['qr']?.defaultTtlHours, 24 * 3);
    expect(rules['timetable']?.defaultTtlHours, 24 * 30);
    expect(rules['notes']?.defaultTtlHours, 24 * 14);
    expect(rules['social']?.defaultTtlHours, 72);
    expect(rules['greetings']?.defaultTtlHours, 24);
    expect(rules['posters']?.defaultTtlHours, 24 * 7);
    expect(rules['forms']?.defaultTtlHours, 24 * 7);
    expect(rules['wishlist']?.defaultTtlHours, 24 * 5);
    expect(rules['maps']?.defaultTtlHours, 24 * 7);
    expect(rules['bills']?.defaultTtlHours, 24 * 30);
    expect(rules['reports']?.defaultTtlHours, 24 * 14);
    expect(rules['career']?.defaultTtlHours, 24 * 14);
    expect(rules['coupons']?.defaultTtlHours, 24 * 7);
    expect(rules['medical']?.autoKeep, isTrue);
    expect(rules['protected']?.autoKeep, isTrue);
  });

  test('tracks expired screenshots, search, and storage reclaimed', () async {
    final now = DateTime(2026, 12, 3, 21, 0);
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'asset-1',
        category: ScreenshotCategory.payment.id,
        ocrText: const Value('Paid to Zomato 450 via UPI'),
        fileSizeBytes: const Value(2048000),
        capturedAt: now.subtract(const Duration(days: 8)),
        expiresAt: Value(now.subtract(const Duration(hours: 1))),
      ),
    );
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'asset-2',
        category: ScreenshotCategory.general.id,
        ocrText: const Value('Lecture slide notes'),
        fileSizeBytes: const Value(1024000),
        capturedAt: now,
        expiresAt: Value(now.add(const Duration(hours: 48))),
      ),
    );

    final expired = await db.getExpiredScreenshots(now);
    expect(expired.map((e) => e.assetId), ['asset-1']);

    final searchHits = await db.watchSearch('Zomato').first;
    expect(searchHits.map((e) => e.assetId), ['asset-1']);

    await db.markAsTrashed(['asset-1']);
    final reclaimed = await db.watchStorageReclaimed().first;
    expect(reclaimed.totalCount, 1);
    expect(reclaimed.totalBytes, 2048000);
  });

  test('computes category stats and updates category with recalculated TTL',
      () async {
    final now = DateTime(2026, 12, 3, 10, 0);
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'asset-x',
        category: ScreenshotCategory.general.id,
        fileSizeBytes: const Value(500000),
        capturedAt: now,
        expiresAt: Value(now.add(const Duration(hours: 48))),
      ),
    );

    final statsBefore = await db.watchCategoryStats().first;
    expect(statsBefore['general']?.totalCount, 1);
    expect(statsBefore['payment']?.totalCount, 0);

    await db.updateScreenshotCategory('asset-x', ScreenshotCategory.payment.id);
    final updated = await db.getByAssetId('asset-x');
    expect(updated?.category, ScreenshotCategory.payment.id);
    expect(updated?.expiresAt, now.add(const Duration(days: 7)));

    final statsAfter = await db.watchCategoryStats().first;
    expect(statsAfter['payment']?.totalCount, 1);
    expect(statsAfter['general']?.totalCount, 0);
  });

  test('compresses OCR text with zlib and tracks separate trashQueued locations',
      () async {
    const rawOcr = 'Paid to Swiggy ₹320\nUPI Transaction ID 88990011\nRef 42';
    final compressed = AppDatabase.compressOcrText(rawOcr);
    expect(compressed, isNotNull);

    final now = DateTime(2026, 12, 4, 14, 0);
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'q1',
        filePath: const Value('/storage/emulated/0/Pictures/Screenshots/s1.png'),
        category: ScreenshotCategory.payment.id,
        ocrPreview: Value(AppDatabase.makeOcrPreview(rawOcr)),
        ocrCompressed: Value(compressed),
        fileSizeBytes: const Value(512000),
        capturedAt: now,
        status: const Value(ScreenshotStatus.trashQueued),
      ),
    );

    final row = await db.getByAssetId('q1');
    expect(row, isNotNull);
    expect(AppDatabase.decompressOcrText(row!), rawOcr);

    final queue = await db.watchTrashQueueSummaries().first;
    expect(queue.length, 1);
    expect(
      queue.first.filePath,
      '/storage/emulated/0/Pictures/Screenshots/s1.png',
    );

    await db.restoreFromTrashQueue(['q1']);
    final afterRestore = await db.watchTrashQueueSummaries().first;
    expect(afterRestore, isEmpty);
    final restoredRow = await db.getByAssetId('q1');
    expect(restoredRow?.status, ScreenshotStatus.pending);
  });

  test('tracks missing hashes, batch updates hashes, and queues items for deletion',
      () async {
    final now = DateTime(2026, 12, 4, 15, 0);
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'h1',
        category: ScreenshotCategory.general.id,
        capturedAt: now,
      ),
    );
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'h2',
        category: ScreenshotCategory.general.id,
        capturedAt: now.subtract(const Duration(minutes: 1)),
        contentHash: const Value('abcd1234abcd1234'),
      ),
    );

    final missing = await db.getAssetIdsMissingHash();
    expect(missing, ['h1']);

    await db.updateContentHashes({'h1': 'abcd1234abcd1234'});
    expect(await db.getAssetIdsMissingHash(), isEmpty);

    await db.queueForTrash(['h2']);
    final queued = await db.watchTrashQueueSummaries().first;
    expect(queued.map((e) => e.assetId), ['h2']);
  });

  test('compacts duplicate OCR text into level-9 zlib and computes MB breakdown',
      () async {
    const raw =
        'Invoice No INV-991\n\n\nSubtotal ₹500\nCGST ₹25\nSGST ₹25\nInvoice No INV-991   repeated   text';
    final compressed = AppDatabase.compressOcrText(raw);
    final compactTokens = AppDatabase.buildCompactSearchIndex(raw);
    expect(compressed, isNotNull);
    expect(compactTokens.length, lessThanOrEqualTo(280));
    expect(compactTokens.contains('inv-991'), isTrue);

    final now = DateTime.now();
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'mb_freed',
        category: ScreenshotCategory.bills.id,
        fileSizeBytes: const Value(10 * 1024 * 1024),
        capturedAt: now,
        status: const Value(ScreenshotStatus.trashed),
      ),
    );
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'mb_digest',
        category: ScreenshotCategory.ephemeral.id,
        fileSizeBytes: const Value(5 * 1024 * 1024),
        capturedAt: now.subtract(const Duration(days: 2)),
        expiresAt: Value(now.subtract(const Duration(hours: 1))),
        status: const Value(ScreenshotStatus.pending),
      ),
    );
    await db.markIgnoredAssets([(id: 'ignored_cam', capturedAt: now)]);

    final breakdown = await db.watchStorageBreakdown().first;
    expect(breakdown.reclaimedBytes, 10 * 1024 * 1024);
    expect(breakdown.reclaimedCount, 1);
    expect(breakdown.digestBytes, 5 * 1024 * 1024);
    expect(breakdown.digestCount, 1);
    expect((await db.getAllTrackedIds()).contains('ignored_cam'), isTrue);
  });
}
