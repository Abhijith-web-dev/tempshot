import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import 'asset_thumbnail_provider.dart';

/// Displays a memory-bounded, ImageCache-backed thumbnail for [assetId].
class ScreenshotThumbnail extends StatelessWidget {
  const ScreenshotThumbnail({
    super.key,
    required this.assetId,
    this.width = 64,
    this.height = 64,
    this.borderRadius = 12,
    this.thumbSize = 240,
    this.fit = BoxFit.cover,
  });

  final String assetId;
  final double? width;
  final double? height;
  final double borderRadius;
  final int thumbSize;
  final BoxFit fit;

  /// Pre-warms the Flutter ImageCache for upcoming swipe cards so swiping stays 60fps.
  static Future<void> prewarm(
    BuildContext context,
    String assetId, {
    int thumbSize = 720,
  }) {
    final decodeTarget = thumbSize.clamp(120, 900);
    final provider = ResizeImage(
      AssetThumbnailProvider(assetId: assetId, thumbSize: decodeTarget),
      width: decodeTarget,
      policy: ResizeImagePolicy.fit,
    );
    return precacheImage(provider, context).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(
        LucideIcons.image,
        size: 22,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );

    final decodeTarget = thumbSize.clamp(120, 900);
    final provider = ResizeImage(
      AssetThumbnailProvider(assetId: assetId, thumbSize: decodeTarget),
      width: decodeTarget,
      policy: ResizeImagePolicy.fit,
    );

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: SizedBox(
          width: width,
          height: height,
          child: Image(
            image: provider,
            fit: fit,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => placeholder,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded || reduceMotion) {
                return frame == null && !wasSynchronouslyLoaded
                    ? placeholder
                    : child;
              }
              return AnimatedOpacity(
                opacity: frame == null ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                child: frame == null ? placeholder : child,
              );
            },
          ),
        ),
      ),
    );
  }
}
