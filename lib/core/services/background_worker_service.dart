import 'package:workmanager/workmanager.dart';

import '../database/app_database.dart';
import 'gallery_service.dart';
import 'notification_service.dart';
import 'ocr_classifier_service.dart';

const scanScreenshotsTaskName = 'com.tempshot.scanScreenshots';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task == scanScreenshotsTaskName ||
        task == Workmanager.iOSBackgroundTask) {
      final db = AppDatabase();
      final classifier = OcrClassifierService();
      try {
        final gallery = GalleryService(database: db, classifier: classifier);
        await gallery.scanScreenshotsAlbum();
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
}
