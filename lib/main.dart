import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/services/background_worker_service.dart';
import 'core/services/notification_service.dart';

Future<void> main() async {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    FlutterError.onError = (details) {
      FlutterError.presentError(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) => true;

    // Cap decoded in-memory bitmap cache to prevent RAM spikes on large galleries.
    PaintingBinding.instance.imageCache.maximumSize = 120;
    PaintingBinding.instance.imageCache.maximumSizeBytes = 60 << 20;

    // Guard platform service startup so OS restrictions / background quirks never
    // abort launch before runApp() in release APKs.
    try {
      await NotificationService.instance.initialize();
      await NotificationService.instance.scheduleDailyDigest();
    } catch (_) {}

    try {
      await BackgroundWorkerService.initialize();
    } catch (_) {}

    runApp(
      const ProviderScope(
        child: TempshotApp(),
      ),
    );
  }, (error, stack) {
    // Prevent uncaught async zone errors from terminating the release isolate.
  });
}
