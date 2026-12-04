import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tempshot/app.dart';
import 'package:tempshot/core/constants/classification_rules.dart';
import 'package:tempshot/core/database/app_database.dart';
import 'package:tempshot/core/services/gallery_service.dart';
import 'package:tempshot/core/services/ocr_classifier_service.dart';
import 'package:tempshot/features/categories/presentation/category_detail_screen.dart';
import 'package:tempshot/features/categories/presentation/category_split_screen.dart';
import 'package:tempshot/features/dashboard/presentation/home_screen.dart';
import 'package:tempshot/features/dashboard/providers/screenshot_list_provider.dart';
import 'package:tempshot/features/search/presentation/ocr_search_screen.dart';
import 'package:tempshot/features/swipe_cleaner/presentation/duplicate_cleaner_screen.dart';
import 'package:tempshot/features/swipe_cleaner/presentation/tinder_swipe_screen.dart';
import 'package:tempshot/features/swipe_cleaner/presentation/trash_review_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('HomeScreen displays reclaimed storage and active screenshot',
      (tester) async {
    final now = DateTime.now();
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'a1',
        category: ScreenshotCategory.ephemeral.id,
        ocrText: const Value('OTP 998877'),
        fileSizeBytes: const Value(1048576),
        capturedAt: now,
        expiresAt: Value(now.subtract(const Duration(minutes: 5))),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('tempshot'), findsOneWidget);
    expect(find.textContaining('Storage Reclaimed'), findsOneWidget);
    expect(find.text('Swipe Digest (1)'), findsOneWidget);
    expect(find.text(ScreenshotCategory.ephemeral.label), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('OcrSearchScreen filters screenshots by OCR text',
      (tester) async {
    final now = DateTime.now();
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'a1',
        category: ScreenshotCategory.payment.id,
        ocrText: const Value('Paid to Zomato 450'),
        capturedAt: now,
      ),
    );
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'a2',
        category: ScreenshotCategory.general.id,
        ocrText: const Value('Random meme'),
        capturedAt: now,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: const MaterialApp(home: OcrSearchScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Zomato');
    await tester.pumpAndSettle();

    expect(find.text('Paid to Zomato 450'), findsOneWidget);
    expect(find.text('Random meme'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('CategorySplitScreen and CategoryDetailScreen separate payments',
      (tester) async {
    final now = DateTime.now();
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'pay-1',
        category: ScreenshotCategory.payment.id,
        ocrText: const Value('Paid to Zomato\n₹450\nUPI Transaction ID: 999'),
        fileSizeBytes: const Value(1048576),
        capturedAt: now,
      ),
    );
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'otp-1',
        category: ScreenshotCategory.ephemeral.id,
        ocrText: const Value('OTP 123456'),
        fileSizeBytes: const Value(524288),
        capturedAt: now,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: CategorySplitScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Payments & Receipts'), findsOneWidget);
    expect(find.text('1 items • 1.0 MB'), findsOneWidget);

    // Filter to Health & Docs tab section
    await tester.tap(find.text('Health & Docs'));
    await tester.pumpAndSettle();
    expect(find.text(ScreenshotCategory.medical.label), findsOneWidget);
    expect(find.text(ScreenshotCategory.reports.label), findsOneWidget);
    expect(find.text(ScreenshotCategory.bills.label), findsNothing);

    // Filter to Social & Wishes tab section
    final socialTab = find.text('Social & Wishes');
    await tester.ensureVisible(socialTab);
    await tester.tap(socialTab);
    await tester.pumpAndSettle();
    expect(find.text(ScreenshotCategory.greetings.label), findsOneWidget);
    expect(find.text(ScreenshotCategory.posters.label), findsOneWidget);
    expect(find.text(ScreenshotCategory.social.label), findsOneWidget);
    expect(find.text(ScreenshotCategory.bills.label), findsNothing);

    final allTab = find.text('All Buckets');
    await tester.ensureVisible(allTab);
    await tester.tap(allTab);
    await tester.pumpAndSettle();

    await tester.tap(find.text('View All'));
    await tester.pumpAndSettle();

    expect(find.byType(CategoryDetailScreen), findsOneWidget);
    expect(find.text('₹450 • Zomato'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('TempshotApp renders named floating pill navbar and switches tabs',
      (tester) async {
    final noopGallery = _NoopGalleryService(
      database: db,
      classifier: OcrClassifierService(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          galleryServiceProvider.overrideWithValue(noopGallery),
        ],
        child: const TempshotApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Swipe'), findsOneWidget);
    expect(find.text('Split'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Rules'), findsOneWidget);

    await tester.tap(find.text('Split'));
    await tester.pumpAndSettle();
    expect(find.text('tempshot Split'), findsOneWidget);

    await tester.tap(find.text('Rules'));
    await tester.pumpAndSettle();
    expect(find.text('tempshot Rules'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);

    // Switch to Dark mode via SegmentedButton
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('tempshot Rules'))).brightness,
      Brightness.dark,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('TinderSwipeScreen queues left-swipes into TrashReviewScreen',
      (tester) async {
    final now = DateTime.now();
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 't1',
        filePath: const Value('/Pictures/Screenshots/t1.png'),
        category: ScreenshotCategory.general.id,
        capturedAt: now,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: TinderSwipeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Queue (0)'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Queue (1)'), findsOneWidget);

    await tester.tap(find.text('Queue (1)'));
    await tester.pumpAndSettle();

    expect(find.byType(TrashReviewScreen), findsOneWidget);
    expect(find.text('Delete Queue (1)'), findsOneWidget);
    expect(find.text('/Pictures/Screenshots/t1.png'), findsOneWidget);

    await tester.tap(find.text('Select All'));
    await tester.pumpAndSettle();
    expect(find.text('1 Selected'), findsOneWidget);

    await tester.tap(find.text('Restore (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Queue is empty'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('TinderSwipeScreen keeps sequential deck order and honors reduced motion',
      (tester) async {
    final now = DateTime.now();
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 's1',
        filePath: const Value('/Pictures/Screenshots/s1.png'),
        category: ScreenshotCategory.greetings.id,
        ocrPreview: const Value('Happy Birthday!'),
        capturedAt: now,
      ),
    );
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 's2',
        filePath: const Value('/Pictures/Screenshots/s2.png'),
        category: ScreenshotCategory.posters.id,
        ocrPreview: const Value('Tech Symposium'),
        capturedAt: now.subtract(const Duration(minutes: 1)),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: MaterialApp(home: TinderSwipeScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 to review'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Queue (1)'), findsOneWidget);
    expect(find.text('1 to review'), findsOneWidget);

    await tester.tap(find.text('Store'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing left to swipe'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets(
      'DuplicateCleanerScreen groups copies and compact 320px screen has zero overflow',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.25;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });

    final now = DateTime.now();
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'd1',
        filePath: const Value('/Pictures/Screenshots/d1.png'),
        category: ScreenshotCategory.payment.id,
        fileSizeBytes: const Value(1048576),
        capturedAt: now,
        contentHash: const Value('1122334455667788'),
      ),
    );
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'd2',
        filePath: const Value('/Pictures/Screenshots/d2.png'),
        category: ScreenshotCategory.payment.id,
        fileSizeBytes: const Value(1048576),
        capturedAt: now.subtract(const Duration(minutes: 2)),
        contentHash: const Value('1122334455667788'),
      ),
    );

    final noopGallery = _NoopGalleryService(
      database: db,
      classifier: OcrClassifierService(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          galleryServiceProvider.overrideWithValue(noopGallery),
        ],
        child: const TempshotApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Duplicates'), findsOneWidget);
    expect(find.text('Delete Queue'), findsOneWidget);

    await tester.tap(find.text('Duplicates'));
    await tester.pumpAndSettle();
    expect(find.byType(DuplicateCleanerScreen), findsOneWidget);
    expect(find.text('Duplicates (1)'), findsOneWidget);
    expect(find.text('KEEP'), findsOneWidget);
    expect(find.text('COPY'), findsOneWidget);

    // Move selected duplicate copy to Delete Queue
    await tester.tap(find.text('Queue (1)'));
    await tester.pumpAndSettle();
    expect(find.text('No duplicate images found'), findsOneWidget);

    final row = await db.getByAssetId('d2');
    expect(row?.status, ScreenshotStatus.trashQueued);

    // Pop back to Home, verify Delete Queue page & Swipe tab also render cleanly at 320px
    Navigator.of(tester.element(find.byType(DuplicateCleanerScreen))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete Queue'));
    await tester.pumpAndSettle();
    expect(find.byType(TrashReviewScreen), findsOneWidget);
    expect(find.text('Delete Queue (1)'), findsOneWidget);

    Navigator.of(tester.element(find.byType(TrashReviewScreen))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Swipe'));
    await tester.pumpAndSettle();
    expect(find.text('Queue (1)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets(
      'auto-scans only on first launch and triggers manual scan via Scan button',
      (tester) async {
    final gallery = _NoopGalleryService(
      database: db,
      classifier: OcrClassifierService(),
    );

    // First launch triggers auto-scan once.
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('launch_1'),
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          galleryServiceProvider.overrideWithValue(gallery),
        ],
        child: const TempshotApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(gallery.scanCalls, 1);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    // Second app launch must NOT auto-scan on open.
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('launch_2'),
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          galleryServiceProvider.overrideWithValue(gallery),
        ],
        child: const TempshotApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(gallery.scanCalls, 1);

    // Tapping Scan button runs manual scan.
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    expect(gallery.scanCalls, 2);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}

class _NoopGalleryService extends GalleryService {
  _NoopGalleryService({
    required super.database,
    required super.classifier,
  });

  int scanCalls = 0;

  @override
  Future<ScanProgress> scanScreenshotsAlbum({
    void Function(ScanProgress progress)? onProgress,
    bool fullRescan = false,
  }) async {
    scanCalls++;
    return const ScanProgress(
      processed: 0,
      total: 0,
      newCount: 0,
      burstDuplicatesFound: 0,
      permissionGranted: true,
      isComplete: true,
    );
  }
}
