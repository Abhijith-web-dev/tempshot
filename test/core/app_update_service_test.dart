import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tempshot/core/database/app_database.dart';
import 'package:tempshot/core/services/app_update_service.dart';
import 'package:tempshot/core/services/background_worker_service.dart';
import 'package:tempshot/core/services/notification_service.dart';
import 'package:tempshot/features/dashboard/providers/screenshot_list_provider.dart';
import 'package:tempshot/features/settings/presentation/widgets/update_banner_card.dart';
import 'package:tempshot/features/settings/providers/app_update_provider.dart';

void main() {
  test('AppUpdateService.isNewerVersion compares semver tags and build numbers',
      () {
    expect(
      AppUpdateService.isNewerVersion(
        remoteVersion: 'v1.0.2',
        localVersion: '1.0.1',
      ),
      isTrue,
    );
    expect(
      AppUpdateService.isNewerVersion(
        remoteVersion: '1.1.0',
        localVersion: '1.0.9',
      ),
      isTrue,
    );
    expect(
      AppUpdateService.isNewerVersion(
        remoteVersion: '1.0.1',
        localVersion: '1.0.1',
        remoteBuild: 3,
        localBuild: 2,
      ),
      isTrue,
    );
    expect(
      AppUpdateService.isNewerVersion(
        remoteVersion: '1.0.1',
        localVersion: '1.0.1',
        remoteBuild: 2,
        localBuild: 2,
      ),
      isFalse,
    );
  });

  test('AppUpdateService.selectApkUrlForAbis picks device ABI APK first', () {
    const apks = {
      'arm64-v8a': 'https://example.com/arm64.apk',
      'armeabi-v7a': 'https://example.com/armv7.apk',
      'x86_64': 'https://example.com/x86_64.apk',
    };
    expect(
      AppUpdateService.selectApkUrlForAbis(apks, ['arm64-v8a', 'armeabi-v7a']),
      'https://example.com/arm64.apk',
    );
    expect(
      AppUpdateService.selectApkUrlForAbis(apks, ['x86_64']),
      'https://example.com/x86_64.apk',
    );
  });

  testWidgets('SystemUpdateCard displays GitHub update banner at 320px 1.25x',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final fakeService = _FakeUpdateService(
      result: const UpdateCheckResult(
        installed: InstalledAppInfo(
          version: '1.0.1',
          buildNumber: 2,
          supportedAbis: ['arm64-v8a'],
        ),
        latest: UpdateReleaseInfo(
          version: '1.0.2',
          buildNumber: 3,
          tag: 'v1.0.2',
          notes: 'Faster OCR & stability fixes.',
          apkUrl: 'https://example.com/arm64.apk',
          htmlUrl: 'https://github.com/Abhijith-web-dev/tempshot/releases',
        ),
        updateAvailable: true,
      ),
    );

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        appUpdateServiceProvider.overrideWithValue(fakeService),
      ],
    );
    addTearDown(container.dispose);

    await container.read(appUpdateProvider.notifier).runAutoCheckIfEnabled();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.25),
            ),
            child: Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: SystemUpdateCard(compactBanner: true),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Update Available • v1.0.2'), findsOneWidget);
    expect(find.text('Update Now'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  test('AppUpdateService enforces HTTPS GitHub host allowlist & 25m cadence', () {
    expect(
      AppUpdateService.isTrustedUpdateUrl(
        'https://github.com/Abhijith-web-dev/tempshot/raw/main/release/app.apk',
      ),
      isTrue,
    );
    expect(
      AppUpdateService.isTrustedUpdateUrl(
        'https://raw.githubusercontent.com/Abhijith-web-dev/tempshot/main/version.json',
      ),
      isTrue,
    );
    expect(
      AppUpdateService.isTrustedUpdateUrl(
        'http://github.com/Abhijith-web-dev/tempshot/raw/main/app.apk',
      ),
      isFalse,
    );
    expect(
      AppUpdateService.isTrustedUpdateUrl('https://evil.example.com/app.apk'),
      isFalse,
    );
    expect(backgroundUpdateFrequency, const Duration(minutes: 25));
    expect(
      AppUpdateController.periodicCheckInterval,
      const Duration(minutes: 25),
    );
  });

  test('NotificationService throttles same-build update alerts and clears on upgrade',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    const rel3 = UpdateReleaseInfo(
      version: '1.0.2',
      buildNumber: 3,
      tag: 'v1.0.2',
      notes: 'Bug fixes',
      apkUrl: 'https://github.com/Abhijith-web-dev/tempshot/raw/main/app.apk',
      htmlUrl: 'https://github.com/Abhijith-web-dev/tempshot/releases',
    );
    const rel4 = UpdateReleaseInfo(
      version: '1.0.3',
      buildNumber: 4,
      tag: 'v1.0.3',
      notes: 'New AI',
      apkUrl: 'https://github.com/Abhijith-web-dev/tempshot/raw/main/app.apk',
      htmlUrl: 'https://github.com/Abhijith-web-dev/tempshot/releases',
    );

    final first = await NotificationService.instance.showAppUpdateNotification(
      db,
      rel3,
      skipPluginShow: true,
    );
    expect(first, isTrue);

    final secondSameBuild =
        await NotificationService.instance.showAppUpdateNotification(
      db,
      rel3,
      skipPluginShow: true,
    );
    expect(secondSameBuild, isFalse);

    final higherBuild =
        await NotificationService.instance.showAppUpdateNotification(
      db,
      rel4,
      skipPluginShow: true,
    );
    expect(higherBuild, isTrue);

    await NotificationService.instance.clearNotifiedUpdateIfInstalled(db, 4);
    final afterUpgrade =
        await NotificationService.instance.showAppUpdateNotification(
      db,
      rel4,
      skipPluginShow: true,
    );
    expect(afterUpgrade, isTrue);
  });
}

class _FakeUpdateService extends AppUpdateService {
  _FakeUpdateService({required this.result});

  final UpdateCheckResult result;

  @override
  Future<InstalledAppInfo> readInstalledInfo() async => result.installed;

  @override
  Future<UpdateCheckResult> checkForUpdate({bool forceRefresh = true}) async =>
      result;
}
