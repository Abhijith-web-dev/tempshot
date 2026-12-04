import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/services/background_worker_service.dart';
import 'core/services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Cap decoded in-memory bitmap cache to prevent RAM spikes on large galleries.
  PaintingBinding.instance.imageCache.maximumSize = 120;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 60 << 20;

  await NotificationService.instance.initialize();
  await NotificationService.instance.scheduleDailyDigest();
  await BackgroundWorkerService.initialize();

  runApp(
    const ProviderScope(
      child: TempshotApp(),
    ),
  );
}
