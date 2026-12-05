import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:photo_manager/photo_manager.dart';

import '../constants/classification_rules.dart';
import '../database/app_database.dart';
import 'ocr_classifier_service.dart';
import 'onnx_screen_classifier.dart';

class ScanProgress {
  const ScanProgress({
    required this.processed,
    required this.total,
    required this.newCount,
    required this.burstDuplicatesFound,
    required this.permissionGranted,
    this.isComplete = false,
    this.startedAt,
  });

  final int processed;
  final int total;
  final int newCount;
  final int burstDuplicatesFound;
  final bool permissionGranted;
  final bool isComplete;
  final DateTime? startedAt;

  double? get fraction =>
      total > 0 ? (processed / total).clamp(0.0, 1.0) : null;

  /// Estimates remaining wait duration from real throughput once >= 2 items
  /// and >= 400ms have elapsed.
  Duration? estimatedRemaining({DateTime? now}) {
    if (isComplete || total <= 0 || startedAt == null || processed < 2) {
      return null;
    }
    final elapsedMs = (now ?? DateTime.now()).difference(startedAt!).inMilliseconds;
    if (elapsedMs < 400) return null;
    final remaining = (total - processed).clamp(0, total);
    if (remaining == 0) return Duration.zero;
    final msPerItem = elapsedMs / processed;
    final estMs = (msPerItem * remaining).round().clamp(1000, 59 * 60 * 1000);
    return Duration(milliseconds: estMs);
  }

  String formatEtaLabel({DateTime? now}) {
    final eta = estimatedRemaining(now: now);
    if (eta == null) return total > 0 ? 'ESTIMATING' : 'PREPARING';
    final secs = eta.inSeconds;
    if (secs <= 0) return 'FINISHING';
    if (secs < 60) return '~${secs}s LEFT';
    final mins = secs ~/ 60;
    final remSecs = secs % 60;
    return remSecs == 0 ? '~${mins}m LEFT' : '~${mins}m ${remSecs}s LEFT';
  }
}

class GalleryService {
  GalleryService({
    required AppDatabase database,
    required OcrClassifierService classifier,
  })  : _db = database,
        _classifier = classifier;

  final AppDatabase _db;
  final OcrClassifierService _classifier;

  static const int _pageSize = 50;
  static const int _concurrency = 2;
  static const ThumbnailSize _ocrThumbSize = ThumbnailSize(640, 1136);

  /// Paginates through stored device images using a memory-bounded,
  /// isolate-offloaded EXIF + ONNX + ML Kit OCR pipeline with incremental stop.
  Future<ScanProgress> scanScreenshotsAlbum({
    void Function(ScanProgress progress)? onProgress,
    bool fullRescan = false,
  }) async {
    final permission = await PhotoManager.requestPermissionExtend();
    if (!permission.hasAccess) {
      const denied = ScanProgress(
        processed: 0,
        total: 0,
        newCount: 0,
        burstDuplicatesFound: 0,
        permissionGranted: false,
        isComplete: true,
      );
      onProgress?.call(denied);
      return denied;
    }

    final screenshotsOnly =
        (await _db.getPreference('screenshots_album_only')) == 'true';
    final album = await _findTargetAlbum(screenshotsOnly: screenshotsOnly);
    if (album == null) {
      const empty = ScanProgress(
        processed: 0,
        total: 0,
        newCount: 0,
        burstDuplicatesFound: 0,
        permissionGranted: true,
        isComplete: true,
      );
      onProgress?.call(empty);
      return empty;
    }

    final totalCount = await album.assetCountAsync;
    if (totalCount == 0) {
      const empty = ScanProgress(
        processed: 0,
        total: 0,
        newCount: 0,
        burstDuplicatesFound: 0,
        permissionGranted: true,
        isComplete: true,
      );
      onProgress?.call(empty);
      return empty;
    }

    final existingIds = await _db.getAllTrackedIds();
    final rules = await _db.getCategoryRulesMap();
    final fullScanDone =
        (await _db.getPreference('full_collection_scan_done')) == 'true';
    final allowEarlyStop = !fullRescan && fullScanDone;

    final scanStartedAt = DateTime.now();
    var lastEmit = scanStartedAt.subtract(const Duration(seconds: 1));
    var processed = 0;
    var newCount = 0;
    var burstCount = 0;
    var consecutiveTrackedPages = 0;
    var completedFullPass = true;
    AssetEntity? previousAsset;

    void emitProgress({bool force = false}) {
      if (onProgress == null) return;
      final now = DateTime.now();
      if (!force && now.difference(lastEmit).inMilliseconds < 120) return;
      lastEmit = now;
      onProgress(
        ScanProgress(
          processed: processed,
          total: totalCount,
          newCount: newCount,
          burstDuplicatesFound: burstCount,
          permissionGranted: true,
          startedAt: scanStartedAt,
        ),
      );
    }

    emitProgress(force: true);

    final totalPages = (totalCount / _pageSize).ceil();
    for (var page = 0; page < totalPages; page++) {
      final assets = await album.getAssetListPaged(page: page, size: _pageSize);
      if (assets.isEmpty) break;

      var allAlreadyTracked = true;
      final candidates = <AssetEntity>[];
      for (final asset in assets) {
        if (existingIds.contains(asset.id)) {
          previousAsset = asset;
          processed++;
          continue;
        }
        allAlreadyTracked = false;
        if (_shouldSkipBeforeDecode(asset)) {
          processed++;
          continue;
        }
        candidates.add(asset);
      }

      // Only allow early-stop after at least one complete collection pass has finished.
      if (allowEarlyStop && allAlreadyTracked) {
        consecutiveTrackedPages++;
        if (consecutiveTrackedPages >= 2) {
          completedFullPass = false;
          emitProgress(force: true);
          break;
        }
      } else {
        consecutiveTrackedPages = 0;
      }

      // Bounded 2-worker parallel processing with frame yields to eliminate UI jank.
      for (var i = 0; i < candidates.length; i += _concurrency) {
        final chunk = candidates.sublist(
          i,
          (i + _concurrency) < candidates.length
              ? i + _concurrency
              : candidates.length,
        );

        final results = await Future.wait(
          chunk.map((asset) => _processCandidate(asset, rules)),
        );
        processed += chunk.length;

        final companions = <TrackedScreenshotsCompanion>[];
        for (final item in results) {
          if (item == null) continue;
          final isDuplicate = previousAsset != null &&
              OcrClassifierService.isBurstDuplicate(
                previousCapturedAt: previousAsset.createDateTime,
                previousWidth: previousAsset.width,
                previousHeight: previousAsset.height,
                currentCapturedAt: item.asset.createDateTime,
                currentWidth: item.asset.width,
                currentHeight: item.asset.height,
              );
          previousAsset = item.asset;
          if (isDuplicate) burstCount++;

          final capturedAt = item.asset.createDateTime;
          final expiresAt =
              item.result.shouldAutoKeep || item.result.ttl == null
                  ? null
                  : capturedAt.add(item.result.ttl!);
          final status = item.result.shouldAutoKeep
              ? ScreenshotStatus.kept
              : ScreenshotStatus.pending;

          final rawText = item.result.extractedText;
          companions.add(
            TrackedScreenshotsCompanion.insert(
              assetId: item.asset.id,
              filePath: Value(item.filePath),
              category: item.result.category,
              ocrText: Value(rawText),
              ocrPreview: Value(AppDatabase.makeOcrPreview(rawText)),
              ocrCompressed: Value(AppDatabase.compressOcrText(rawText)),
              fileSizeBytes: Value(item.fileSizeBytes),
              capturedAt: capturedAt,
              expiresAt: Value(expiresAt),
              status: Value(status),
              isBurstDuplicate: Value(isDuplicate),
              contentHash: Value(item.result.contentHash),
            ),
          );
          existingIds.add(item.asset.id);
          newCount++;
        }

        if (companions.isNotEmpty) {
          await _db.batch((b) {
            b.insertAllOnConflictUpdate(_db.trackedScreenshots, companions);
          });
        }

        emitProgress();
        // Yield back to UI event loop so scrolling & animations stay fluid.
        await Future<void>.delayed(const Duration(milliseconds: 8));
      }

      emitProgress(force: true);
    }

    if (!screenshotsOnly && completedFullPass) {
      await _db.setPreference('full_collection_scan_done', 'true');
    }

    final summary = ScanProgress(
      processed: processed,
      total: totalCount,
      newCount: newCount,
      burstDuplicatesFound: burstCount,
      permissionGranted: true,
      isComplete: true,
      startedAt: scanStartedAt,
    );
    onProgress?.call(summary);
    return summary;
  }

  /// Fast 0ms filter to skip explicit DCIM camera files without dropping cropped screenshots.
  static bool _shouldSkipBeforeDecode(AssetEntity asset) {
    if ((asset.subtype & 4) != 0) return false;
    final pathLower = (asset.relativePath ?? '').toLowerCase();
    final titleLower = (asset.title ?? '').toLowerCase();
    if (pathLower.contains('screenshot') ||
        titleLower.contains('screenshot') ||
        titleLower.startsWith('screen_shot') ||
        titleLower.startsWith('screen-shot') ||
        titleLower.startsWith('screencapture')) {
      return false;
    }

    final isCameraPrefix = titleLower.startsWith('img_') ||
        titleLower.startsWith('dsc_') ||
        titleLower.startsWith('pxl_') ||
        titleLower.startsWith('mvimg_');
    final isCameraExt = titleLower.endsWith('.jpg') ||
        titleLower.endsWith('.jpeg') ||
        titleLower.endsWith('.heic');
    if (isCameraPrefix && isCameraExt) return true;
    if (pathLower.contains('dcim/camera') && isCameraExt) return true;

    return false;
  }

  Future<
      ({
        AssetEntity asset,
        ClassificationResult result,
        int fileSizeBytes,
        String filePath,
      })?> _processCandidate(
    AssetEntity asset,
    Map<String, CategoryRule> rules,
  ) async {
    final pathLower = (asset.relativePath ?? '').toLowerCase();
    final titleLower = (asset.title ?? '').toLowerCase();
    final isScreenshotPath = (asset.subtype & 4) != 0 ||
        pathLower.contains('screenshot') ||
        titleLower.contains('screenshot');

    final origFile = await asset.file;
    final resolvedPath = origFile?.path ?? '${asset.relativePath ?? ''}${asset.title ?? ''}';
    var hasCameraExif = false;
    if (origFile != null && await origFile.exists() && !isScreenshotPath) {
      final headerBytes = await _readHeaderBytes(origFile);
      hasCameraExif = await OcrClassifierService.hasCameraExifTags(headerBytes);
      if (hasCameraExif) return null;
    }

    File? tempThumbFile;
    try {
      final thumbBytes = await asset.thumbnailDataWithSize(
        _ocrThumbSize,
        quality: 80,
      );

      File? targetFile;
      if (thumbBytes != null && thumbBytes.isNotEmpty) {
        tempThumbFile = File(
          p.join(
            Directory.systemTemp.path,
            'ss_ocr_${asset.id.hashCode}_${DateTime.now().microsecondsSinceEpoch}.jpg',
          ),
        );
        await tempThumbFile.writeAsBytes(thumbBytes, flush: false);
        targetFile = tempThumbFile;
      } else {
        targetFile = origFile;
      }

      if (targetFile == null || !await targetFile.exists()) return null;

      final result = await _classifier.classifyImage(
        targetFile,
        customRules: rules,
        preloadedBytes: thumbBytes,
      );

      final confirmedScreenshot = OcrClassifierService.isLikelyScreenshot(
        relativePath: asset.relativePath,
        title: asset.title,
        width: asset.width,
        height: asset.height,
        subtype: asset.subtype,
        hasCameraExif: hasCameraExif,
        onnxScreenLabel: result.onnxScreenLabel,
        onnxScreenConfidence: result.onnxScreenConfidence,
        ocrText: result.extractedText,
        hasUiChrome: result.hasUiChrome,
        textLineCount: result.textLineCount,
      );
      if (!confirmedScreenshot) return null;

      // Skip plain photos of people/subjects that contain zero meaningful OCR text.
      final alnumCount =
          result.extractedText.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').length;
      final isNoTextSubjectPhoto = alnumCount < 8 &&
          result.category == ScreenshotCategory.general.id &&
          (result.onnxScreenLabel == null ||
              const {
                'other',
                'camera',
                'gallery',
                'profile',
                'post',
                'feed',
                'streaming',
              }.contains(result.onnxScreenLabel));
      if (isNoTextSubjectPhoto) return null;

      final fileSize = origFile != null && await origFile.exists()
          ? await origFile.length()
          : (thumbBytes?.length ?? 0);

      return (
        asset: asset,
        result: result,
        fileSizeBytes: fileSize,
        filePath: resolvedPath,
      );
    } finally {
      if (tempThumbFile != null && await tempThumbFile.exists()) {
        await tempThumbFile.delete().catchError((_) => tempThumbFile!);
      }
    }
  }

  static Future<Uint8List> _readHeaderBytes(
    File file, {
    int maxBytes = 65536,
  }) async {
    final raf = await file.open();
    try {
      return await raf.read(maxBytes);
    } finally {
      await raf.close();
    }
  }

  Future<AssetPathEntity?> _findTargetAlbum({
    required bool screenshotsOnly,
  }) async {
    if (screenshotsOnly) {
      final albums = await PhotoManager.getAssetPathList(
        type: RequestType.image,
        hasAll: false,
      );
      for (final album in albums) {
        final name = album.name.toLowerCase();
        if (name == 'screenshots' || name.contains('screenshot')) {
          return album;
        }
      }
      return null;
    }

    final allAlbums = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      hasAll: true,
    );
    if (allAlbums.isEmpty) return null;
    return allAlbums.firstWhere(
      (a) => a.isAll,
      orElse: () => allAlbums.first,
    );
  }

  /// Copies [assetIds] into a dedicated device album (e.g. `tempshot - Payments`)
  /// and optionally moves the originals to OS Trash.
  Future<int> exportCategoryToAlbum(
    List<String> assetIds,
    String albumName, {
    bool removeOriginals = false,
  }) async {
    var exportedCount = 0;
    final exportedIds = <String>[];

    for (final id in assetIds) {
      final entity = await AssetEntity.fromId(id);
      final file = await entity?.file;
      if (file == null || !await file.exists()) continue;

      final saved = await PhotoManager.editor.saveImageWithPath(
        file.path,
        title: entity?.title ?? 'tempshot_${id.hashCode}.png',
        relativePath: 'Pictures/$albumName',
      );
      if (saved.id.isNotEmpty) {
        exportedCount++;
        exportedIds.add(id);
      }
    }

    if (removeOriginals && exportedIds.isNotEmpty) {
      await moveToOsTrash(exportedIds);
    }
    return exportedCount;
  }

  /// Permanently deletes [assetIds] from the device (Android MediaStore delete
  /// request; moves to Recently Deleted on iOS).
  Future<List<String>> deletePermanentlyFromDevice(
    List<String> assetIds,
  ) async {
    if (assetIds.isEmpty) return [];
    final deletedIds = await PhotoManager.editor.deleteWithIds(assetIds);
    await _db.markAsTrashed(deletedIds);
    return deletedIds;
  }

  /// Moves [assetIds] to the native OS Trash (30-day recovery on Android 11+).
  Future<List<String>> moveToOsTrash(List<String> assetIds) async {
    if (assetIds.isEmpty) return [];
    List<String> trashedIds;
    if (Platform.isAndroid) {
      final entities = <AssetEntity>[];
      for (final id in assetIds) {
        final entity = await AssetEntity.fromId(id);
        if (entity != null) entities.add(entity);
      }
      trashedIds = entities.isEmpty
          ? const []
          : await PhotoManager.editor.android.moveToTrash(entities);
    } else {
      trashedIds = await PhotoManager.editor.deleteWithIds(assetIds);
    }
    await _db.markAsTrashed(trashedIds);
    return trashedIds;
  }

  /// Rapidly computes 64-bit perceptual dHashes in 4-worker parallel batches
  /// using tiny 128px thumbnails for any already-indexed items missing hashes.
  Future<int> indexMissingDuplicateHashes() async {
    const workers = 4;
    var updated = 0;

    while (true) {
      final missingIds = await _db.getAssetIdsMissingHash(limit: 120);
      if (missingIds.isEmpty) break;

      final hashBatch = <String, String>{};
      for (var i = 0; i < missingIds.length; i += workers) {
        final slice = missingIds.sublist(
          i,
          (i + workers) < missingIds.length ? i + workers : missingIds.length,
        );
        final computed = await Future.wait(
          slice.map((id) async {
            final entity = await AssetEntity.fromId(id);
            final bytes = await entity?.thumbnailDataWithSize(
              const ThumbnailSize.square(128),
              quality: 75,
            );
            if (bytes == null || bytes.isEmpty) {
              return MapEntry(id, 'unavailable');
            }
            final hash =
                await OnnxScreenClassifier.computeDHashFromBytes(bytes);
            return MapEntry(id, hash.isEmpty ? 'unavailable' : hash);
          }),
        );
        for (final entry in computed) {
          hashBatch[entry.key] = entry.value;
          if (entry.value != 'unavailable') updated++;
        }
      }

      if (hashBatch.isEmpty) break;
      await _db.updateContentHashes(hashBatch);
      if (missingIds.length < 120) break;
    }

    return updated;
  }

  static void startAutoObserver(ValueChanged<MethodCall> callback) {
    PhotoManager.addChangeCallback(callback);
    PhotoManager.startChangeNotify();
  }

  static void stopAutoObserver(ValueChanged<MethodCall> callback) {
    PhotoManager.removeChangeCallback(callback);
    PhotoManager.stopChangeNotify();
  }
}
