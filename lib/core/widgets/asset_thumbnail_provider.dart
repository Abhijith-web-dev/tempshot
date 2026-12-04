import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:photo_manager/photo_manager.dart';

/// Cached ImageProvider backed by [AssetEntity.thumbnailDataWithSize] so
/// Flutter's bounded [ImageCache] reuses decoded bitmaps without re-invoking
/// platform channels on every widget rebuild.
@immutable
class AssetThumbnailProvider extends ImageProvider<AssetThumbnailProvider> {
  const AssetThumbnailProvider({
    required this.assetId,
    this.thumbSize = 240,
  });

  final String assetId;
  final int thumbSize;

  @override
  Future<AssetThumbnailProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<AssetThumbnailProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    AssetThumbnailProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: 1.0,
      informationCollector: () => [
        DiagnosticsProperty<ImageProvider>('Image provider', this),
        DiagnosticsProperty<String>('AssetId', assetId),
      ],
    );
  }

  Future<ui.Codec> _loadAsync(
    AssetThumbnailProvider key,
    ImageDecoderCallback decode,
  ) async {
    final entity = await AssetEntity.fromId(key.assetId);
    final bytes = await entity?.thumbnailDataWithSize(
      ThumbnailSize.square(key.thumbSize),
      quality: 80,
    );
    if (bytes == null || bytes.isEmpty) {
      throw StateError('Thumbnail unavailable for ${key.assetId}');
    }
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AssetThumbnailProvider &&
        other.assetId == assetId &&
        other.thumbSize == thumbSize;
  }

  @override
  int get hashCode => Object.hash(assetId, thumbSize);
}
