import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../database/app_database.dart';
import 'app_update_service.dart';
import 'gallery_service.dart';
import 'notification_service.dart';
import 'ocr_classifier_service.dart';

const scanScreenshotsTaskName = 'com.tempshot.scanScreenshots';
const scanScreenshotsImmediateTaskName = 'com.tempshot.scanScreenshotsImmediate';
const periodicUpdateUniqueName = 'tempshot_periodic_worker_25m';
const periodicUpdateTaskName = 'app_periodic_update_check';
const oneOffUpdateTaskName = 'app_oneoff_update_check';
const Duration backgroundUpdateFrequency = Duration(minutes: 25);

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    final db = AppDatabase();
    final classifier = OcrClassifierService();
    var lastNotified = 0;

    try {
      await NotificationService.instance.initialize();

      // 1. App Sync: incremental gallery scan + daily digest check
      if (task == scanScreenshotsTaskName ||
          task == scanScreenshotsImmediateTaskName ||
          task == periodicUpdateTaskName ||
          task == Workmanager.iOSBackgroundTask) {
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
      }

      // 2. Background Self-Updater Check (25-minute cadence + 5m initial probe)
      if (task == periodicUpdateTaskName ||
          task == oneOffUpdateTaskName ||
          task == scanScreenshotsTaskName ||
          task == Workmanager.iOSBackgroundTask) {
        final autoCheck = await db.getPreference('auto_check_updates');
        if (autoCheck != 'false') {
          final updater = AppUpdateService();
          final res = await updater.checkForUpdate(forceRefresh: true);
          await NotificationService.instance.clearNotifiedUpdateIfInstalled(
            db,
            res.installed.buildNumber,
          );
          if (res.updateAvailable && res.latest != null) {
            await NotificationService.instance.showAppUpdateNotification(
              db,
              res.latest!,
            );
          }
        }
      }
    } catch (e) {
      debugPrint('[BackgroundWorker] Error: $e');
    } finally {
      await NotificationService.instance.cancelBackgroundScanProgress();
      classifier.dispose();
      await db.close();
    }
    return Future.value(true);
  });
}

class BackgroundWorkerService {
  BackgroundWorkerService._();

  static Future<void> initialize() async {
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().cancelByUniqueName(scanScreenshotsTaskName);
    await Workmanager().registerPeriodicTask(
      periodicUpdateUniqueName,
      periodicUpdateTaskName,
      frequency: backgroundUpdateFrequency,
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      backoffPolicy: BackoffPolicy.exponential,
      backoffPolicyDelay: const Duration(minutes: 5),
      constraints: Constraints(networkType: NetworkType.connected),
    );
    await Workmanager().registerOneOffTask(
      oneOffUpdateTaskName,
      oneOffUpdateTaskName,
      initialDelay: const Duration(minutes: 5),
      existingWorkPolicy: ExistingWorkPolicy.keep,
      constraints: Constraints(networkType: NetworkType.connected),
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
