import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tempshot/app.dart';
import 'package:tempshot/core/constants/classification_rules.dart';
import 'package:tempshot/core/database/app_database.dart';
import 'package:tempshot/core/services/app_update_service.dart';
import 'package:tempshot/core/services/gallery_service.dart';
import 'package:tempshot/core/services/ocr_classifier_service.dart';
import 'package:tempshot/core/widgets/bento_ui.dart';
import 'package:tempshot/features/categories/presentation/category_detail_screen.dart';
import 'package:tempshot/features/categories/presentation/category_split_screen.dart';
import 'package:tempshot/features/dashboard/presentation/home_screen.dart';
import 'package:tempshot/features/dashboard/presentation/widgets/scan_progress_card.dart';
import 'package:tempshot/features/dashboard/providers/screenshot_list_provider.dart';
import 'package:tempshot/features/search/presentation/ocr_search_screen.dart';
import 'package:tempshot/features/settings/presentation/app_update_screen.dart';
import 'package:tempshot/features/settings/presentation/ttl_rules_screen.dart';
import 'package:tempshot/features/settings/providers/app_update_provider.dart';
import 'package:tempshot/features/swipe_cleaner/presentation/duplicate_cleaner_screen.dart';
import 'package:tempshot/features/swipe_cleaner/presentation/swipe_digest_screen.dart';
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

    // Filter to Schedules & QR tab section
    final schedTab = find.text('Schedules & QR');
    await tester.ensureVisible(schedTab);
    await tester.tap(schedTab);
    await tester.pumpAndSettle();
    expect(find.text(ScreenshotCategory.qr.label), findsOneWidget);
    expect(find.text(ScreenshotCategory.timetable.label), findsOneWidget);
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
    await db.setPreference(kTermsAcceptedKey, 'true');
    await db.setPreference('notify_up_to_date', 'false');
    await db.setPreference(kTermsAcceptedKey, 'true');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          galleryServiceProvider.overrideWithValue(noopGallery),
          appUpdateServiceProvider.overrideWithValue(_NoopUpdateService()),
        ],
        child: const TempshotApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Swipe'), findsOneWidget);
    expect(find.text('Queue'), findsOneWidget);
    expect(find.text('Split'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Rules'), findsOneWidget);

    await tester.tap(find.text('Queue'));
    await tester.pumpAndSettle();
    expect(find.byType(TrashReviewScreen), findsOneWidget);
    expect(find.text('Delete Queue (0)'), findsOneWidget);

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
    await db.setPreference(kTermsAcceptedKey, 'true');
    await db.setPreference('notify_up_to_date', 'false');
    await db.setPreference(kTermsAcceptedKey, 'true');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          galleryServiceProvider.overrideWithValue(noopGallery),
          appUpdateServiceProvider.overrideWithValue(_NoopUpdateService()),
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

    // Pop back to Home, switch to Queue bottom tab & Swipe tab cleanly at 320px
    Navigator.of(tester.element(find.byType(DuplicateCleanerScreen))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete Queue'));
    await tester.pumpAndSettle();
    expect(find.byType(TrashReviewScreen), findsOneWidget);
    expect(find.text('Delete Queue (1)'), findsOneWidget);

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
    await db.setPreference(kTermsAcceptedKey, 'true');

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

  testWidgets('SwipeDigestScreen left-swipe stages items into unified Queue',
      (tester) async {
    final now = DateTime.now();
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'sd1',
        filePath: const Value('/Pictures/Screenshots/sd1.png'),
        category: ScreenshotCategory.qr.id,
        capturedAt: now.subtract(const Duration(days: 5)),
        expiresAt: Value(now.subtract(const Duration(hours: 2))),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: SwipeDigestScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Trash'));
    await tester.pumpAndSettle();

    expect(find.text('Digest Complete'), findsOneWidget);
    expect(find.text('Open Delete Queue (1)'), findsOneWidget);

    final row = await db.getByAssetId('sd1');
    expect(row?.status, ScreenshotStatus.trashQueued);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('Bento HomeScreen and floating pill navbar fit 320px at 1.25x',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final noopGallery = _NoopGalleryService(
      database: db,
      classifier: OcrClassifierService(),
    );
    await db.setPreference(kTermsAcceptedKey, 'true');
    await db.setPreference('notify_up_to_date', 'false');
    await db.setPreference(kTermsAcceptedKey, 'true');

    final now = DateTime.now();
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'bento_1',
        filePath: const Value('/Pictures/Screenshots/bento_1.png'),
        category: ScreenshotCategory.payment.id,
        fileSizeBytes: const Value(2 * 1024 * 1024),
        capturedAt: now,
        expiresAt: Value(now.subtract(const Duration(hours: 1))),
      ),
    );
    await db.setPreference(kTermsAcceptedKey, 'true');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          galleryServiceProvider.overrideWithValue(noopGallery),
          appUpdateServiceProvider.overrideWithValue(_NoopUpdateService()),
        ],
        child: const MediaQuery(
          data: MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.25),
          ),
          child: TempshotApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('tempshot'), findsOneWidget);
    expect(find.text('Storage Reclaimed'), findsOneWidget);
    expect(find.text('Swipe Digest (1)'), findsOneWidget);
    expect(find.text('Duplicates'), findsOneWidget);
    expect(find.text('Delete Queue'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('ScanProgressCard displays segmented bar loading UI and ETA',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final started = DateTime.now().subtract(const Duration(seconds: 10));
    final progress = ScanProgress(
      processed: 40,
      total: 100,
      newCount: 12,
      burstDuplicatesFound: 2,
      permissionGranted: true,
      startedAt: started,
    );

    expect(progress.fraction, closeTo(0.4, 0.001));
    final eta = progress.estimatedRemaining(
      now: started.add(const Duration(seconds: 10)),
    );
    expect(eta?.inSeconds, 15);
    expect(
      progress.formatEtaLabel(now: started.add(const Duration(seconds: 10))),
      '~15s LEFT',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.25),
          ),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ScanProgressCard(progress: progress),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 260));

    expect(find.text('Scanning Screenshots'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(find.text('40 / 100 checked • 12 added'), findsOneWidget);
    expect(find.text('WAIT TIME'), findsOneWidget);
    expect(find.byType(SegmentedMeter), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('StorageMeterCard shows MB freed and Swipe Digest MB ratio',
      (tester) async {
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'freed_1',
        category: ScreenshotCategory.general.id,
        fileSizeBytes: const Value(10 * 1024 * 1024),
        capturedAt: DateTime.now(),
        status: const Value(ScreenshotStatus.trashed),
      ),
    );
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'digest_1',
        category: ScreenshotCategory.ephemeral.id,
        fileSizeBytes: const Value(10 * 1024 * 1024),
        capturedAt: DateTime.now().subtract(const Duration(days: 2)),
        expiresAt: Value(DateTime.now().subtract(const Duration(hours: 1))),
        status: const Value(ScreenshotStatus.pending),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('10.0 MB'), findsOneWidget);
    expect(find.text('10.0 MB freed (1 swept) • 10.0 MB in digest'),
        findsOneWidget);
    expect(find.text('10.0 MB • 1 EXPIRED'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('TempshotApp shows update popup ONLY when newer release exists',
      (tester) async {
    final noopGallery = _NoopGalleryService(
      database: db,
      classifier: OcrClassifierService(),
    );
    await db.setPreference(kTermsAcceptedKey, 'true');

    // 1. Up to date -> NO popup modal on open.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          galleryServiceProvider.overrideWithValue(noopGallery),
          appUpdateServiceProvider.overrideWithValue(_NoopUpdateService()),
        ],
        child: const TempshotApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('App is Up to Date'), findsNothing);
    expect(find.text('New Update Available'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    // 2. Newer release available -> popup modal opens automatically.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          galleryServiceProvider.overrideWithValue(noopGallery),
          appUpdateServiceProvider.overrideWithValue(
            _NoopUpdateService(updateAvailable: true),
          ),
        ],
        child: const TempshotApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('New Update Available'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('Update Now'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.text('New Update Available'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('TinderSwipeScreen Undo restores swiped card cleanly',
      (tester) async {
    final now = DateTime.now();
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'undo_1',
        filePath: const Value('/Pictures/Screenshots/undo_1.png'),
        category: ScreenshotCategory.general.id,
        capturedAt: now,
      ),
    );
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'undo_2',
        filePath: const Value('/Pictures/Screenshots/undo_2.png'),
        category: ScreenshotCategory.general.id,
        capturedAt: now.subtract(const Duration(minutes: 1)),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: TinderSwipeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect((await db.getByAssetId('undo_1'))?.status, ScreenshotStatus.trashQueued);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect((await db.getByAssetId('undo_1'))?.status, ScreenshotStatus.pending);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('TinderSwipeScreen advances in one swipe even on +7d snooze',
      (tester) async {
    final now = DateTime.now();
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'snooze_1',
        filePath: const Value('/Pictures/Screenshots/snooze_1.png'),
        category: ScreenshotCategory.bills.id,
        ocrPreview: const Value('First Card Bill'),
        capturedAt: now,
      ),
    );
    await db.upsertScreenshot(
      TrackedScreenshotsCompanion.insert(
        assetId: 'snooze_2',
        filePath: const Value('/Pictures/Screenshots/snooze_2.png'),
        category: ScreenshotCategory.notes.id,
        ocrPreview: const Value('Second Card Note'),
        capturedAt: now.subtract(const Duration(minutes: 1)),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: TinderSwipeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Tap +7d once: card 1 stays pending in DB but must advance without re-showing card 1.
    await tester.tap(find.text('+7d'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing left to swipe'), findsNothing);

    // Tap Delete once on card 2: deck completes in 2 total actions (1 per card).
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect((await db.getByAssetId('snooze_2'))?.status, ScreenshotStatus.trashQueued);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets(
      'TempshotApp blocks scanning when Terms are skipped and re-prompts on Scan tap',
      (tester) async {
    final gallery = _NoopGalleryService(
      database: db,
      classifier: OcrClassifierService(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          galleryServiceProvider.overrideWithValue(gallery),
          appUpdateServiceProvider.overrideWithValue(_NoopUpdateService()),
        ],
        child: const TempshotApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Launch-time legal terms dialog must appear; skipping must prevent scanning.
    expect(find.text('Terms & Deletion Consent'), findsOneWidget);
    await tester.tap(find.text('Skip for Now'));
    await tester.pumpAndSettle();
    expect(gallery.scanCalls, 0);

    // Tapping Scan while unaccepted must block scan and re-prompt Terms.
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    expect(find.text('Terms & Deletion Consent'), findsOneWidget);
    expect(gallery.scanCalls, 0);

    // Checking the consent box and agreeing enables scanning immediately.
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I Agree & Continue'));
    await tester.pumpAndSettle();
    expect(gallery.scanCalls, 1);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets(
      'AppUpdateScreen displays self-updater status, release notes, and GitHub folder',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          appUpdateServiceProvider.overrideWithValue(
            _NoopUpdateService(updateAvailable: true),
          ),
        ],
        child: const MaterialApp(home: AppUpdateScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Self-Updater'), findsOneWidget);
    expect(find.text('tempshot Self-Updater'), findsOneWidget);
    expect(
      find.text('https://github.com/Abhijith-web-dev/tempshot-apk-updater/tree/main'),
      findsOneWidget,
    );

    await tester.tap(find.text('Check for Updates'));
    await tester.pumpAndSettle();

    expect(find.text('Latest Release • v1.0.2+3'), findsOneWidget);
    expect(find.text('Download & Install'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'TtlRulesScreen checks for updates and shows Update button when available',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          appUpdateServiceProvider.overrideWithValue(
            _NoopUpdateService(updateAvailable: true),
          ),
        ],
        child: const MaterialApp(home: TtlRulesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Update'), findsOneWidget);
    expect(find.text('Update v1.0.2'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}

class _NoopUpdateService extends AppUpdateService {
  _NoopUpdateService({this.updateAvailable = false});

  final bool updateAvailable;

  @override
  Future<InstalledAppInfo> readInstalledInfo() async => const InstalledAppInfo(
        version: '1.0.1',
        buildNumber: 2,
        supportedAbis: ['arm64-v8a'],
      );

  @override
  Future<UpdateCheckResult> checkForUpdate({bool forceRefresh = true}) async =>
      UpdateCheckResult(
        installed: const InstalledAppInfo(
          version: '1.0.1',
          buildNumber: 2,
          supportedAbis: ['arm64-v8a'],
        ),
        latest: updateAvailable
            ? const UpdateReleaseInfo(
                version: '1.0.2',
                buildNumber: 3,
                tag: 'v1.0.2',
                notes: 'Background scanning & 25+ img/s optimization.',
                apkUrl: 'https://example.com/arm64.apk',
                htmlUrl: 'https://github.com/Abhijith-web-dev/tempshot/releases',
              )
            : null,
        updateAvailable: updateAvailable,
      );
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
