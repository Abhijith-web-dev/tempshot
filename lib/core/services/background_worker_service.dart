import 'package:workmanager/workmanager.dart';

import '../database/app_database.dart';
import 'gallery_service.dart';
import 'notification_service.dart';
import 'ocr_classifier_service.dart';

const scanScreenshotsTaskName = 'com.tempshot.scanScreenshots';
const scanScreenshotsImmediateTaskName = 'com.tempshot.scanScreenshotsImmediate';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task == scanScreenshotsTaskName ||
        task == scanScreenshotsImmediateTaskName ||
        task == Workmanager.iOSBackgroundTask) {
      final db = AppDatabase();
      final classifier = OcrClassifierService();
      var lastNotified = 0;
      try {
        final gallery = GalleryService(database: db, classifier: classifier);
        await gallery.scanScreenshotsAlbum(
          onProgress: (progress) {
            if (!progress.isComplete &&
                (progress.processed == 0 ||
                    progress.processed - lastNotified >= 20)) {
              lastNotified = progress.processed;
              NotificationService.instance.showBackgroundScanProgress(
                progress.processed,
                progress.total,
              );
            }
          },
        );
        final expired = await db.getExpiredScreenshots(DateTime.now());
        if (expired.isNotEmpty) {
          final hourStr = await db.getPreference('digest_hour');
          final minStr = await db.getPreference('digest_minute');
          await NotificationService.instance.scheduleDailyDigest(
            hour: int.tryParse(hourStr ?? '') ?? 21,
            minute: int.tryParse(minStr ?? '') ?? 0,
            expiredCount: expired.length,
          );
        }
      } finally {
        await NotificationService.instance.cancelBackgroundScanProgress();
        classifier.dispose();
        await db.close();
      }
    }
    return Future.value(true);
  });
}

class BackgroundWorkerService {
  BackgroundWorkerService._();

  static Future<void> initialize() async {
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask(
      scanScreenshotsTaskName,
      scanScreenshotsTaskName,
      frequency: const Duration(hours: 6),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  }

  /// Enqueues an immediate background scan when the user minimizes the app mid-scan.
  static Future<void> enqueueImmediateScan() async {
    try {
      await Workmanager().registerOneOffTask(
        scanScreenshotsImmediateTaskName,
        scanScreenshotsImmediateTaskName,
        existingWorkPolicy: ExistingWorkPolicy.keep,
      );
    } catch (_) {}
  }
}
