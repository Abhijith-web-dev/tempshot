import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:tempshot/core/services/onnx_screen_classifier.dart';

void main() {
  group('OnnxScreenClassifier', () {
    test('preprocesses image into NCHW multiple-of-32 padded Float32List', () {
      final sample = img.Image(width: 100, height: 200);
      img.fill(sample, color: img.ColorRgb8(255, 128, 0));
      final pngBytes = Uint8List.fromList(img.encodePng(sample));

      final result = OnnxScreenClassifier.preprocessImageBytes(
        pngBytes,
        maxLongestSidePx: 384,
      );
      expect(result, isNotNull);
      // 100x200 scaled to longest side 384 -> 192x384 (both multiples of 32).
      expect(result!.shape, [1, 3, 384, 192]);
      expect(result.tensor.length, 1 * 3 * 384 * 192);

      // R=255 => (1.0 - 0.485) / 0.229 ≈ 2.2489
      expect(result.tensor[0], closeTo((1.0 - 0.485) / 0.229, 0.01));
      expect(result.dHash.length, 16);
      expect(result.flatUiRatio, greaterThan(0.95));
      expect(result.paletteSparsity, greaterThan(0.95));
    });

    test('computes deterministic 64-bit dHash for identical and distinct images',
        () async {
      final imgA = img.Image(width: 64, height: 64);
      final imgB = img.Image(width: 64, height: 64);
      final imgC = img.Image(width: 64, height: 64);
      for (var y = 0; y < 64; y++) {
        for (var x = 0; x < 64; x++) {
          imgA.setPixelRgb(x, y, x * 3, y * 2, 100);
          imgB.setPixelRgb(x, y, x * 3, y * 2, 100);
          imgC.setPixelRgb(x, y, 255 - x * 3, 255 - y * 2, 50);
        }
      }
      final hashA = await OnnxScreenClassifier.computeDHashFromBytes(
        Uint8List.fromList(img.encodePng(imgA)),
      );
      final hashB = await OnnxScreenClassifier.computeDHashFromBytes(
        Uint8List.fromList(img.encodePng(imgB)),
      );
      final hashC = await OnnxScreenClassifier.computeDHashFromBytes(
        Uint8List.fromList(img.encodePng(imgC)),
      );
      expect(hashA.length, 16);
      expect(hashA, hashB);
      expect(hashA, isNot(hashC));
    });

    test('decodes screen and safety logits with softmax confidence', () {
      final screenLogits = List<double>.filled(
        OnnxScreenClassifier.screenLabels.length,
        0.0,
      );
      final financesIdx =
          OnnxScreenClassifier.screenLabels.indexOf('finances');
      screenLogits[financesIdx] = 8.0;

      final safetyLogits = [0.0, 0.0, 5.0]; // safe
      final pred = OnnxScreenClassifier.decodeLogits(screenLogits, safetyLogits);

      expect(pred.screenLabel, 'finances');
      expect(pred.screenConfidence, greaterThan(0.95));
      expect(pred.isPhoneScreenshot, isTrue);
      expect(pred.safetyLabel, 'safe');

      final otherLogits = List<double>.filled(
        OnnxScreenClassifier.screenLabels.length,
        0.0,
      );
      otherLogits[OnnxScreenClassifier.screenLabels.indexOf('other')] = 9.0;
      final nonScreen = OnnxScreenClassifier.decodeLogits(otherLogits, safetyLogits);
      expect(nonScreen.screenLabel, 'other');
      expect(nonScreen.isPhoneScreenshot, isFalse);
    });

    test('256px preprocess pipeline exceeds 25 images/sec throughput', () {
      final sample = img.Image(width: 240, height: 480);
      img.fill(sample, color: img.ColorRgb8(244, 242, 236));
      final pngBytes = Uint8List.fromList(img.encodePng(sample));

      final sw = Stopwatch()..start();
      for (var i = 0; i < 50; i++) {
        final res = OnnxScreenClassifier.preprocessImageBytes(
          pngBytes,
          maxLongestSidePx: 256,
        );
        expect(res, isNotNull);
      }
      sw.stop();
      // 50 images in < 2000ms => >= 25 images/sec.
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });
  });
}
