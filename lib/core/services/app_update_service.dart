import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class InstalledAppInfo {
  const InstalledAppInfo({
    required this.version,
    required this.buildNumber,
    required this.supportedAbis,
  });

  final String version;
  final int buildNumber;
  final List<String> supportedAbis;
}

class UpdateReleaseInfo {
  const UpdateReleaseInfo({
    required this.version,
    required this.buildNumber,
    required this.tag,
    required this.notes,
    required this.apkUrl,
    required this.htmlUrl,
    this.assetSizeBytes = 0,
  });

  final String version;
  final int buildNumber;
  final String tag;
  final String notes;
  final String apkUrl;
  final String htmlUrl;
  final int assetSizeBytes;
}

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.installed,
    required this.latest,
    required this.updateAvailable,
  });

  final InstalledAppInfo installed;
  final UpdateReleaseInfo? latest;
  final bool updateAvailable;
}

/// Checks GitHub (`Abhijith-web-dev/tempshot`) releases / `version.json` for
/// newer APKs matching the device's CPU ABI, downloads via streaming IO, and
/// launches Android's package installer via FileProvider MethodChannel.
class AppUpdateService {
  AppUpdateService({HttpClient? httpClient})
      : _clientOverride = httpClient;

  static const githubOwner = 'Abhijith-web-dev';
  static const githubRepo = 'tempshot';
  static const fallbackVersion = '1.0.1';
  static const fallbackBuildNumber = 2;

  static const _channel = MethodChannel('com.tempshot.tempshot/app_update');

  static final Uri latestReleaseUri = Uri.parse(
    'https://api.github.com/repos/$githubOwner/$githubRepo/releases/latest',
  );
  static final Uri rawVersionManifestUri = Uri.parse(
    'https://raw.githubusercontent.com/$githubOwner/$githubRepo/main/version.json',
  );

  final HttpClient? _clientOverride;

  Future<InstalledAppInfo> readInstalledInfo() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('getAppInfo');
      if (raw != null) {
        final rawAbis = (raw['supportedAbis'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const <String>['arm64-v8a'];
        return InstalledAppInfo(
          version: normalizeVersion(
            (raw['versionName'] as String?) ?? fallbackVersion,
          ),
          buildNumber: (raw['versionCode'] as num?)?.toInt() ??
              fallbackBuildNumber,
          supportedAbis: rawAbis,
        );
      }
    } catch (_) {
      // Headless unit tests or non-Android fallback.
    }
    return const InstalledAppInfo(
      version: fallbackVersion,
      buildNumber: fallbackBuildNumber,
      supportedAbis: ['arm64-v8a'],
    );
  }

  /// Checks GitHub Releases API first, falling back to `main/version.json`.
  Future<UpdateCheckResult> checkForUpdate() async {
    final installed = await readInstalledInfo();
    final client = _clientOverride ?? HttpClient();
    client.connectionTimeout = const Duration(seconds: 8);

    try {
      UpdateReleaseInfo? release =
          await _fetchFromReleasesApi(client, installed.supportedAbis);
      release ??=
          await _fetchFromRawVersionJson(client, installed.supportedAbis);

      if (release == null) {
        return UpdateCheckResult(
          installed: installed,
          latest: null,
          updateAvailable: false,
        );
      }

      final hasUpdate = isNewerVersion(
        remoteVersion: release.version,
        localVersion: installed.version,
        remoteBuild: release.buildNumber,
        localBuild: installed.buildNumber,
      );

      return UpdateCheckResult(
        installed: installed,
        latest: release,
        updateAvailable: hasUpdate,
      );
    } finally {
      if (_clientOverride == null) {
        client.close(force: false);
      }
    }
  }

  Future<UpdateReleaseInfo?> _fetchFromReleasesApi(
    HttpClient client,
    List<String> abis,
  ) async {
    try {
      final req = await client.getUrl(latestReleaseUri);
      req.headers.set(HttpHeaders.userAgentHeader, 'tempshot-updater');
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) {
        await res.drain<void>();
        return null;
      }
      final body = await res.transform(utf8.decoder).join();
      final json = jsonDecode(body);
      if (json is! Map<String, dynamic>) return null;

      final tag = (json['tag_name'] as String?) ?? '';
      final version = normalizeVersion(tag);
      if (version.isEmpty) return null;

      final assets = (json['assets'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .where((a) => ((a['name'] as String?) ?? '').endsWith('.apk'))
          .toList();
      if (assets.isEmpty) return null;

      final picked = _pickBestAsset(assets, abis);
      final apkUrl = (picked['browser_download_url'] as String?) ?? '';
      if (apkUrl.isEmpty) return null;

      return UpdateReleaseInfo(
        version: version,
        buildNumber: 0,
        tag: tag,
        notes: ((json['body'] as String?) ?? '').trim(),
        apkUrl: apkUrl,
        htmlUrl: (json['html_url'] as String?) ??
            'https://github.com/$githubOwner/$githubRepo/releases',
        assetSizeBytes: (picked['size'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  Future<UpdateReleaseInfo?> _fetchFromRawVersionJson(
    HttpClient client,
    List<String> abis,
  ) async {
    final req = await client.getUrl(rawVersionManifestUri);
    req.headers.set(HttpHeaders.userAgentHeader, 'tempshot-updater');
    final res = await req.close().timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) {
      await res.drain<void>();
      throw HttpException('GitHub returned HTTP ${res.statusCode}');
    }
    final body = await res.transform(utf8.decoder).join();
    final json = jsonDecode(body);
    if (json is! Map<String, dynamic>) return null;

    final version = normalizeVersion((json['version'] as String?) ?? '');
    if (version.isEmpty) return null;

    final apksRaw = json['apks'];
    final apkMap = apksRaw is Map<String, dynamic>
        ? apksRaw.map((k, v) => MapEntry(k, v.toString()))
        : const <String, String>{};
    final apkUrl = selectApkUrlForAbis(apkMap, abis) ?? '';
    if (apkUrl.isEmpty) return null;

    return UpdateReleaseInfo(
      version: version,
      buildNumber: (json['buildNumber'] as num?)?.toInt() ?? 0,
      tag: (json['tag'] as String?) ?? 'v$version',
      notes: ((json['notes'] as String?) ?? '').trim(),
      apkUrl: apkUrl,
      htmlUrl: (json['htmlUrl'] as String?) ??
          'https://github.com/$githubOwner/$githubRepo/releases',
    );
  }

  /// Downloads APK bytes into temporary app cache and invokes OS installer.
  Future<({String filePath, String installStatus})> downloadAndInstallUpdate(
    UpdateReleaseInfo release, {
    void Function(double progress, int receivedBytes, int totalBytes)? onProgress,
  }) async {
    final client = _clientOverride ?? HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    IOSink? sink;
    try {
      final tempDir = await getTemporaryDirectory();
      final safeVer = release.version.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
      final targetFile = File('${tempDir.path}/tempshot_update_$safeVer.apk');
      if (await targetFile.exists()) {
        await targetFile.delete();
      }

      final req = await client.getUrl(Uri.parse(release.apkUrl));
      req.followRedirects = true;
      req.headers.set(HttpHeaders.userAgentHeader, 'tempshot-updater');
      final res = await req.close().timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        await res.drain<void>();
        throw HttpException('Failed to download APK (HTTP ${res.statusCode})');
      }

      final totalBytes =
          res.contentLength > 0 ? res.contentLength : release.assetSizeBytes;
      var receivedBytes = 0;
      sink = targetFile.openWrite();

      await for (final chunk in res) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (onProgress != null) {
          final pct = totalBytes > 0
              ? (receivedBytes / totalBytes).clamp(0.0, 1.0)
              : 0.0;
          onProgress(pct, receivedBytes, totalBytes);
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;

      final savedSize = await targetFile.length();
      if (savedSize < 1024 * 1024) {
        throw const HttpException('Downloaded file is incomplete or invalid APK.');
      }

      final status = await installApkFile(targetFile.path);
      return (filePath: targetFile.path, installStatus: status);
    } finally {
      await sink?.close();
      if (_clientOverride == null) {
        client.close(force: false);
      }
    }
  }

  Future<String> installApkFile(String path) async {
    final status = await _channel.invokeMethod<String>(
      'installApk',
      <String, dynamic>{'path': path},
    );
    return status ?? 'launched';
  }

  static Map<String, dynamic> _pickBestAsset(
    List<Map<String, dynamic>> assets,
    List<String> abis,
  ) {
    for (final abi in abis) {
      final match = assets.where((a) {
        final name = ((a['name'] as String?) ?? '').toLowerCase();
        return name.contains(abi.toLowerCase());
      });
      if (match.isNotEmpty) return match.first;
    }
    final universal = assets.where((a) {
      final name = ((a['name'] as String?) ?? '').toLowerCase();
      return name.contains('universal') || name == 'app-release.apk';
    });
    return universal.isNotEmpty ? universal.first : assets.first;
  }

  static String? selectApkUrlForAbis(
    Map<String, String> apks,
    List<String> abis,
  ) {
    for (final abi in abis) {
      final direct = apks[abi];
      if (direct != null && direct.isNotEmpty) return direct;
    }
    return apks['universal'] ?? (apks.isEmpty ? null : apks.values.first);
  }

  static String normalizeVersion(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    return cleaned.split('+').first;
  }

  /// Compares semantic versions (`major.minor.patch`) and optional build number.
  static bool isNewerVersion({
    required String remoteVersion,
    required String localVersion,
    int remoteBuild = 0,
    int localBuild = 0,
  }) {
    final rParts = _parseSemVer(normalizeVersion(remoteVersion));
    final lParts = _parseSemVer(normalizeVersion(localVersion));
    for (var i = 0; i < 3; i++) {
      if (rParts[i] > lParts[i]) return true;
      if (rParts[i] < lParts[i]) return false;
    }
    return remoteBuild > 0 && localBuild > 0 && remoteBuild > localBuild;
  }

  static List<int> _parseSemVer(String v) {
    final parts = v.split('.');
    return List<int>.generate(3, (i) {
      if (i >= parts.length) return 0;
      final digits = RegExp(r'\d+').firstMatch(parts[i])?.group(0);
      return int.tryParse(digits ?? '') ?? 0;
    });
  }
}
