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
    this.signingSha256,
  });

  final String version;
  final int buildNumber;
  final List<String> supportedAbis;
  final String? signingSha256;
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
    this.signingSha256,
    this.isMandatory = false,
    this.releaseDate,
    this.minSupportedVersion,
  });

  final String version;
  final int buildNumber;
  final String tag;
  final String notes;
  final String apkUrl;
  final String htmlUrl;
  final int assetSizeBytes;
  final String? signingSha256;
  final bool isMandatory;
  final String? releaseDate;
  final String? minSupportedVersion;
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

/// Hardened self-updater service for `Abhijith-web-dev/tempshot`:
/// 1. 5-tier uncached GitHub metadata lookup (`api.github.com/contents` first)
/// 2. Strict HTTPS allowlist + signing SHA-256 pre-flight check
/// 3. Streaming APK download into `<tempDir>/updates/` with size verification
/// 4. Native Android `PackageInstaller.Session` + signing conflict migration
class AppUpdateService {
  AppUpdateService({HttpClient? httpClient}) : _clientOverride = httpClient;

  static const githubOwner = 'Abhijith-web-dev';
  static const githubRepo = 'tempshot-apk-updater';
  static const fallbackVersion = '1.0.6';
  static const fallbackBuildNumber = 7;
  static const expectedReleaseSigningSha256 =
      'ADD6042919A3E7EDD7EB33938ED7D7B25FA3B847A2518183114F840DBE247C80';

  static const _channel = MethodChannel('com.tempshot.tempshot/app_update');

  static const Set<String> _trustedApkHosts = {
    'github.com',
    'raw.githubusercontent.com',
    'objects.githubusercontent.com',
    'release-assets.githubusercontent.com',
  };

  static const Set<String> _trustedMetadataHosts = {
    ..._trustedApkHosts,
    'api.github.com',
    'cdn.jsdelivr.net',
  };

  static final Uri contentsApiManifestUri = Uri.parse(
    'https://api.github.com/repos/$githubOwner/$githubRepo/contents/version.json?ref=main',
  );
  static final Uri rawVersionManifestUri = Uri.parse(
    'https://raw.githubusercontent.com/$githubOwner/$githubRepo/main/version.json',
  );
  static final Uri webRawVersionManifestUri = Uri.parse(
    'https://github.com/$githubOwner/$githubRepo/raw/main/version.json',
  );
  static final Uri latestReleaseUri = Uri.parse(
    'https://api.github.com/repos/$githubOwner/$githubRepo/releases/latest',
  );
  static final Uri jsDelivrManifestUri = Uri.parse(
    'https://cdn.jsdelivr.net/gh/$githubOwner/$githubRepo@main/version.json',
  );

  final HttpClient? _clientOverride;

  static bool isTrustedUpdateUrl(String rawUrl, {bool allowMetadataHosts = false}) {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    final host = uri.host.toLowerCase();
    final allowed = allowMetadataHosts ? _trustedMetadataHosts : _trustedApkHosts;
    return allowed.contains(host);
  }

  static String? normalizeSha256(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final cleaned = raw.replaceAll(':', '').trim().toUpperCase();
    return cleaned.isEmpty ? null : cleaned;
  }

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
          buildNumber:
              (raw['versionCode'] as num?)?.toInt() ?? fallbackBuildNumber,
          supportedAbis: rawAbis,
          signingSha256: normalizeSha256(raw['signingSha256'] as String?),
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

  Future<bool> canRequestPackageInstalls() async {
    try {
      return await _channel.invokeMethod<bool>('canRequestPackageInstalls') ??
          true;
    } catch (_) {
      return true;
    }
  }

  Future<void> openInstallPermissionSettings() async {
    try {
      await _channel.invokeMethod<bool>('openInstallPermissionSettings');
    } catch (_) {}
  }

  Future<String?> getInstalledSignatureSha256() async {
    try {
      final sig =
          await _channel.invokeMethod<String>('getInstalledSignatureSha256');
      return normalizeSha256(sig);
    } catch (_) {
      return null;
    }
  }

  Future<String?> saveApkToDownloads(String path) async {
    try {
      return await _channel.invokeMethod<String>(
        'saveApkToDownloads',
        <String, dynamic>{'path': path},
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> uninstallCurrentApp() async {
    try {
      await _channel.invokeMethod<bool>('uninstallCurrentApp');
    } catch (_) {}
  }

  /// 5-tier metadata lookup with retry and no-cache headers.
  Future<UpdateCheckResult> checkForUpdate({bool forceRefresh = true}) async {
    final installed = await readInstalledInfo();
    final client = _clientOverride ?? HttpClient();
    client.connectionTimeout = const Duration(seconds: 6);

    try {
      UpdateReleaseInfo? release;
      for (var attempt = 1; attempt <= 2; attempt++) {
        release = await _lookupAcrossTiers(
          client,
          installed.supportedAbis,
          forceRefresh: forceRefresh,
        );
        if (release != null) break;
        if (attempt < 2) {
          await Future<void>.delayed(Duration(milliseconds: 500 * attempt));
        }
      }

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

  Future<UpdateReleaseInfo?> _lookupAcrossTiers(
    HttpClient client,
    List<String> abis, {
    required bool forceRefresh,
  }) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final tiers = <Future<UpdateReleaseInfo?> Function()>[
      () => _fetchManifest(
            client,
            contentsApiManifestUri,
            abis,
            accept: 'application/vnd.github.raw+json',
          ),
      () => _fetchManifest(
            client,
            forceRefresh
                ? rawVersionManifestUri.replace(queryParameters: {'t': '$ts'})
                : rawVersionManifestUri,
            abis,
          ),
      () => _fetchManifest(
            client,
            forceRefresh
                ? webRawVersionManifestUri.replace(queryParameters: {'t': '$ts'})
                : webRawVersionManifestUri,
            abis,
          ),
      () => _fetchFromReleasesApi(client, abis),
      () => _fetchManifest(
            client,
            forceRefresh
                ? jsDelivrManifestUri.replace(queryParameters: {'t': '$ts'})
                : jsDelivrManifestUri,
            abis,
          ),
    ];

    for (final tier in tiers) {
      try {
        final info = await tier();
        if (info != null) return info;
      } catch (_) {
        // Proceed to next fallback tier.
      }
    }
    return null;
  }

  Future<UpdateReleaseInfo?> _fetchManifest(
    HttpClient client,
    Uri uri,
    List<String> abis, {
    String accept = 'application/json',
  }) async {
    final req = await client.getUrl(uri);
    req.followRedirects = true;
    req.headers.set(HttpHeaders.userAgentHeader, 'tempshot-updater');
    req.headers.set(HttpHeaders.acceptHeader, accept);
    req.headers.set(
      HttpHeaders.cacheControlHeader,
      'no-cache, no-store, max-age=0, must-revalidate',
    );
    req.headers.set('Pragma', 'no-cache');
    req.headers.set('Expires', '0');

    final res = await req.close().timeout(const Duration(seconds: 5));
    if (res.statusCode != 200) {
      await res.drain<void>();
      return null;
    }

    var body = await res.transform(utf8.decoder).join();
    body = body.replaceFirst('\uFEFF', '').trim();
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) return null;

    final version = normalizeVersion((decoded['version'] as String?) ?? '');
    if (version.isEmpty) return null;

    final rawMap = decoded['downloadUrls'] ?? decoded['apks'];
    final apkMap = <String, String>{};
    if (rawMap is Map<String, dynamic>) {
      for (final entry in rawMap.entries) {
        final url = entry.value.toString();
        if (isTrustedUpdateUrl(url)) {
          apkMap[entry.key] = url;
        }
      }
    }

    final selectedAbi = selectBestAbiKey(apkMap, abis);
    final apkUrl = selectedAbi == null ? '' : (apkMap[selectedAbi] ?? '');
    if (apkUrl.isEmpty) return null;

    final fileSizesRaw = decoded['fileSizes'];
    var expectedBytes = 0;
    if (fileSizesRaw is Map<String, dynamic> && selectedAbi != null) {
      expectedBytes = (fileSizesRaw[selectedAbi] as num?)?.toInt() ?? 0;
    }

    final manifestSig = normalizeSha256(decoded['signingSha256'] as String?);
    if (manifestSig != null && manifestSig != expectedReleaseSigningSha256) {
      return null;
    }

    return UpdateReleaseInfo(
      version: version,
      buildNumber: (decoded['buildNumber'] as num?)?.toInt() ?? 0,
      tag: (decoded['tag'] as String?) ?? 'v$version',
      notes: ((decoded['releaseNotes'] ?? decoded['notes']) as String? ?? '')
          .trim(),
      apkUrl: apkUrl,
      htmlUrl: (decoded['htmlUrl'] as String?) ??
          'https://github.com/$githubOwner/$githubRepo/tree/main',
      assetSizeBytes: expectedBytes,
      signingSha256: manifestSig ?? expectedReleaseSigningSha256,
      isMandatory: decoded['isMandatory'] == true,
      releaseDate: decoded['releaseDate'] as String?,
      minSupportedVersion: decoded['minSupportedVersion'] as String?,
    );
  }

  Future<UpdateReleaseInfo?> _fetchFromReleasesApi(
    HttpClient client,
    List<String> abis,
  ) async {
    final req = await client.getUrl(latestReleaseUri);
    req.headers.set(HttpHeaders.userAgentHeader, 'tempshot-updater');
    req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
    req.headers.set(
      HttpHeaders.cacheControlHeader,
      'no-cache, no-store, max-age=0, must-revalidate',
    );
    final res = await req.close().timeout(const Duration(seconds: 5));
    if (res.statusCode != 200) {
      await res.drain<void>();
      return null;
    }
    final body = (await res.transform(utf8.decoder).join())
        .replaceFirst('\uFEFF', '')
        .trim();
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
    if (apkUrl.isEmpty || !isTrustedUpdateUrl(apkUrl)) return null;

    return UpdateReleaseInfo(
      version: version,
      buildNumber: 0,
      tag: tag,
      notes: ((json['body'] as String?) ?? '').trim(),
      apkUrl: apkUrl,
      htmlUrl: (json['html_url'] as String?) ??
          'https://github.com/$githubOwner/$githubRepo/tree/main',
      assetSizeBytes: (picked['size'] as num?)?.toInt() ?? 0,
    );
  }

  /// Downloads APK bytes into `<tempDir>/updates/`, cleans old APKs, verifies size,
  /// and invokes Android `PackageInstaller.Session`.
  Future<({String filePath, String installStatus})> downloadAndInstallUpdate(
    UpdateReleaseInfo release, {
    void Function(double progress, int receivedBytes, int totalBytes)? onProgress,
  }) async {
    if (!isTrustedUpdateUrl(release.apkUrl)) {
      throw const HttpException('Blocked untrusted APK download host.');
    }

    final client = _clientOverride ?? HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    IOSink? sink;
    File? targetFile;
    var downloadSucceeded = false;

    try {
      final tempDir = await getTemporaryDirectory();
      final updatesDir = Directory('${tempDir.path}/updates');
      if (!await updatesDir.exists()) {
        await updatesDir.create(recursive: true);
      } else {
        await for (final entity in updatesDir.list()) {
          if (entity is File && entity.path.endsWith('.apk')) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      }

      final safeName = 'tempshot_${release.version}_${release.buildNumber}.apk'
          .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      targetFile = File('${updatesDir.path}/$safeName');

      final req = await client.getUrl(Uri.parse(release.apkUrl));
      req.followRedirects = true;
      req.headers.set(HttpHeaders.userAgentHeader, 'tempshot-updater');
      final res = await req.close().timeout(const Duration(seconds: 25));
      if (res.statusCode != 200) {
        await res.drain<void>();
        throw HttpException('Failed to download APK (HTTP ${res.statusCode})');
      }

      final totalBytes =
          res.contentLength > 0 ? res.contentLength : release.assetSizeBytes;
      var receivedBytes = 0;
      var lastReportedBytes = 0;
      sink = targetFile.openWrite();

      await for (final chunk in res.timeout(const Duration(seconds: 30))) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (onProgress != null &&
            (receivedBytes - lastReportedBytes >= 100 * 1024 ||
                (totalBytes > 0 && receivedBytes >= totalBytes))) {
          lastReportedBytes = receivedBytes;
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
      if (release.assetSizeBytes > 0 && savedSize != release.assetSizeBytes) {
        throw HttpException(
          'APK size mismatch (expected ${release.assetSizeBytes} bytes, got $savedSize).',
        );
      }

      onProgress?.call(1.0, savedSize, savedSize);
      downloadSucceeded = true;

      final status = await installApkFile(targetFile.path);
      return (filePath: targetFile.path, installStatus: status);
    } finally {
      await sink?.close();
      if (!downloadSucceeded && targetFile != null && await targetFile.exists()) {
        try {
          await targetFile.delete();
        } catch (_) {}
      }
      if (_clientOverride == null) {
        client.close(force: false);
      }
    }
  }

  Future<String> installApkFile(String path) async {
    final status = await _channel.invokeMethod<String>(
      'installApkWithPackageInstaller',
      <String, dynamic>{'path': path},
    );
    return status ?? 'SUCCESS';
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

  static String? selectBestAbiKey(
    Map<String, String> apks,
    List<String> abis,
  ) {
    for (final abi in abis) {
      final direct = apks[abi];
      if (direct != null && direct.isNotEmpty) return abi;
    }
    if (apks.containsKey('arm64-v8a') &&
        (apks['arm64-v8a']?.isNotEmpty ?? false)) {
      return 'arm64-v8a';
    }
    if (apks.containsKey('universal') &&
        (apks['universal']?.isNotEmpty ?? false)) {
      return 'universal';
    }
    return apks.isEmpty ? null : apks.keys.first;
  }

  static String? selectApkUrlForAbis(
    Map<String, String> apks,
    List<String> abis,
  ) {
    final key = selectBestAbiKey(apks, abis);
    return key == null ? null : apks[key];
  }

  static String normalizeVersion(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    return cleaned.split('+').first;
  }

  /// Compares build numbers first, then semantic `major.minor.patch` tie-breaker.
  static bool isNewerVersion({
    required String remoteVersion,
    required String localVersion,
    int remoteBuild = 0,
    int localBuild = 0,
  }) {
    if (remoteBuild > 0 && localBuild > 0) {
      if (remoteBuild > localBuild) return true;
      if (remoteBuild < localBuild) return false;
    }
    final rParts = _parseSemVer(normalizeVersion(remoteVersion));
    final lParts = _parseSemVer(normalizeVersion(localVersion));
    for (var i = 0; i < 3; i++) {
      if (rParts[i] > lParts[i]) return true;
      if (rParts[i] < lParts[i]) return false;
    }
    return false;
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
