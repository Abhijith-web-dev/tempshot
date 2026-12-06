import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../constants/classification_rules.dart';
import '../database/app_database.dart';
import 'app_update_service.dart';

/// Top-level background notification action handler.
@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  final payload = response.payload;
  final actionId = response.actionId;
  if (payload == null || actionId == null) return;

  final db = AppDatabase();
  try {
    switch (actionId) {
      case NotificationService.actionKeepForever:
        await db.updateScreenshotStatus(
          payload,
          ScreenshotStatus.kept,
          clearExpiresAt: true,
        );
      case NotificationService.actionExpire24h:
        await db.updateScreenshotStatus(
          payload,
          ScreenshotStatus.pending,
          expiresAt: DateTime.now().add(const Duration(hours: 24)),
        );
      case NotificationService.actionTrashNow:
        await db.updateScreenshotStatus(
          payload,
          ScreenshotStatus.pending,
          expiresAt: DateTime.now(),
        );
    }
  } finally {
    await db.close();
  }
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const _digestNotificationId = 9001;
  static const _bgScanNotificationId = 9002;
  static const _updateNotificationId = 9003;
  static const _digestChannelId = 'snapsweep_digest';
  static const _instantChannelId = 'snapsweep_instant';
  static const _bgScanChannelId = 'snapsweep_bg_scan';
  static const _updateChannelId = 'tempshot_app_updates';

  static const payloadAppUpdate = 'app_update';
  static const _prefNotifiedBuild = 'last_notified_update_build';
  static const _prefNotifiedTs = 'last_notified_update_ts';

  static const actionKeepForever = 'keep_forever';
  static const actionExpire24h = 'expire_24h';
  static const actionTrashNow = 'trash_now';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  static String? _pendingLaunchPayload;
  static void Function(String payload)? onNotificationTap;

  static String? consumePendingLaunchPayload() {
    final p = _pendingLaunchPayload;
    _pendingLaunchPayload = null;
    return p;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    _syncLocalTimezone();

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: false,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    try {
      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp ?? false) {
        final payload = launchDetails?.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) {
          _pendingLaunchPayload = payload;
        }
      }
      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) {
            onNotificationTap?.call(payload);
          }
          notificationTapBackground(response);
        },
        onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
      );
      _initialized = true;
    } catch (_) {
      // Safe fallback if notification channel/icon lookup fails on OEM ROMs.
    }
  }

  /// Aligns `tz.local` with the device's current UTC offset so scheduled
  /// digests fire in local wall-clock time instead of UTC.
  static void _syncLocalTimezone() {
    final targetOffset = DateTime.now().timeZoneOffset;
    for (final loc in tz.timeZoneDatabase.locations.values) {
      if (loc.currentTimeZone.offset == targetOffset) {
        tz.setLocalLocation(loc);
        return;
      }
    }
  }

  Future<void> requestPermissions() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  /// Schedules the daily 9:00 PM (or custom time) Swipe-to-Clean digest.
  Future<void> scheduleDailyDigest({
    int hour = 21,
    int minute = 0,
    int expiredCount = 0,
  }) async {
    await initialize();

    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    final body = expiredCount > 0
        ? '$expiredCount expired screenshots are ready for your 15-second swipe cleanup.'
        : 'Time for your quick evening screenshot check-in.';

    try {
      await _plugin.zonedSchedule(
        id: _digestNotificationId,
        title: 'tempshot Evening Digest',
        body: body,
        scheduledDate: scheduled,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _digestChannelId,
            'Evening Swipe Digest',
            channelDescription: 'Daily reminder to sweep expired screenshots',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {
      // Never block app launch or worker if OS denies alarm scheduling.
    }
  }

  /// Shows an optional silent heads-up notification with quick actions.
  Future<void> showInstantCaptureHeadsUp({
    required String assetId,
    required String categoryLabel,
  }) async {
    await initialize();
    await _plugin.show(
      id: assetId.hashCode & 0x7fffffff,
      title: 'Screenshot classified: $categoryLabel',
      body: 'Choose how long to keep this capture.',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _instantChannelId,
          'Instant Screenshot Actions',
          channelDescription: 'Quick actions for newly captured screenshots',
          importance: Importance.low,
          priority: Priority.low,
          actions: [
            AndroidNotificationAction(
              actionKeepForever,
              'Keep Forever',
              showsUserInterface: false,
            ),
            AndroidNotificationAction(
              actionExpire24h,
              'Expire in 24h',
              showsUserInterface: false,
            ),
            AndroidNotificationAction(
              actionTrashNow,
              'Trash Now',
              showsUserInterface: false,
            ),
          ],
        ),
        iOS: DarwinNotificationDetails(presentSound: false),
      ),
      payload: assetId,
    );
  }

  /// Shows a silent ongoing progress notification when scanning continues in background.
  Future<void> showBackgroundScanProgress(int processed, int total) async {
    try {
      await initialize();
      final indeterminate = total <= 0;
      await _plugin.show(
        id: _bgScanNotificationId,
        title: 'Scanning screenshots in background',
        body: indeterminate
            ? 'Checking for new screenshots...'
            : '$processed / $total checked',
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _bgScanChannelId,
            'Background Screenshot Scan',
            channelDescription: 'Silent progress while indexing screenshots',
            importance: Importance.low,
            priority: Priority.low,
            onlyAlertOnce: true,
            ongoing: true,
            showProgress: true,
            indeterminate: indeterminate,
            maxProgress: total > 0 ? total : 0,
            progress: processed.clamp(0, total > 0 ? total : 0),
          ),
          iOS: const DarwinNotificationDetails(presentSound: false),
        ),
      );
    } catch (_) {}
  }

  /// Dismisses the background scan progress notification when finished.
  Future<void> cancelBackgroundScanProgress() async {
    try {
      await _plugin.cancel(id: _bgScanNotificationId);
    } catch (_) {}
  }

  /// Clears stored update-notification throttle once that build or newer is installed.
  Future<void> clearNotifiedUpdateIfInstalled(
    AppDatabase db,
    int currentBuildNumber,
  ) async {
    final prevBuildStr = await db.getPreference(_prefNotifiedBuild);
    final prevBuild = int.tryParse(prevBuildStr ?? '') ?? 0;
    if (prevBuild > 0 && currentBuildNumber >= prevBuild) {
      await db.setPreference(_prefNotifiedBuild, '0');
      await db.setPreference(_prefNotifiedTs, '0');
      try {
        await _plugin.cancel(id: _updateNotificationId);
      } catch (_) {}
    }
  }

  /// Shows a high-priority heads-up update notification with a 2-hour repeat
  /// throttle per buildNumber (immediate when a higher build appears or [force]).
  Future<bool> showAppUpdateNotification(
    AppDatabase db,
    UpdateReleaseInfo release, {
    bool force = false,
    Duration repeatInterval = const Duration(hours: 2),
    bool skipPluginShow = false,
  }) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final lastBuild =
        int.tryParse((await db.getPreference(_prefNotifiedBuild)) ?? '') ?? 0;
    final lastTs =
        int.tryParse((await db.getPreference(_prefNotifiedTs)) ?? '') ?? 0;

    final isHigherBuild = release.buildNumber > lastBuild;
    final elapsedMs = nowMs - lastTs;
    if (!force &&
        !isHigherBuild &&
        lastTs > 0 &&
        elapsedMs < repeatInterval.inMilliseconds) {
      return false;
    }

    await db.setPreference(_prefNotifiedBuild, '${release.buildNumber}');
    await db.setPreference(_prefNotifiedTs, '$nowMs');

    if (skipPluginShow) return true;

    try {
      await initialize();
      await _plugin.show(
        id: _updateNotificationId,
        title: 'tempshot v${release.version} Available',
        body: release.notes.isNotEmpty
            ? release.notes
            : 'Tap to download and install the latest offline build.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _updateChannelId,
            'App Updates',
            channelDescription: 'Heads-up alerts when a new tempshot APK is ready',
            importance: Importance.max,
            priority: Priority.max,
            visibility: NotificationVisibility.public,
            enableVibration: true,
            playSound: true,
          ),
          iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
        ),
        payload: payloadAppUpdate,
      );
    } catch (_) {}
    return true;
  }
}
