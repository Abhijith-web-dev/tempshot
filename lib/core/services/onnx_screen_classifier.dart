import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:image/image.dart' as img;

class OnnxScreenPrediction {
  const OnnxScreenPrediction({
    required this.screenLabel,
    required this.screenConfidence,
    required this.safetyLabel,
    required this.safetyConfidence,
    this.dHash = '',
    this.flatUiRatio = 0.0,
    this.uiEdgeSharpness = 0.0,
    this.paletteSparsity = 0.0,
  });

  final String screenLabel;
  final double screenConfidence;
  final String safetyLabel;
  final double safetyConfidence;
  final String dHash;
  final double flatUiRatio;
  final double uiEdgeSharpness;
  final double paletteSparsity;

  bool get isPhoneScreenshot => screenLabel != 'other';
}

/// On-device ONNX visual classifier backed by `yapwithai/phone-screen-classifier`
/// (`model.fp16.onnx`, 16.62 MB, 24 mobile UI screen classes + safety).
class OnnxScreenClassifier {
  OnnxScreenClassifier({this.maxLongestSidePx = 256});

  static const modelAssetPath =
      'assets/models/phone_screen_classifier.fp16.onnx';
  static const int _paddingMultiple = 32;
  static const List<double> _mean = [0.485, 0.456, 0.406];
  static const List<double> _std = [0.229, 0.224, 0.225];

  static const List<String> screenLabels = [
    'audio',
    'calendar',
    'camera',
    'comments',
    'contacts',
    'email',
    'excel',
    'feed',
    'finances',
    'food',
    'gallery',
    'game',
    'generic',
    'maps',
    'message-chat',
    'message-list',
    'notes',
    'other',
    'post',
    'profile',
    'reading',
    'shopping',
    'streaming',
    'weather',
  ];

  static const List<String> safetyLabels = ['hot', 'nsfw', 'safe'];

  final int maxLongestSidePx;
  OrtSession? _session;
  Future<OrtSession?>? _initFuture;
  bool _unavailable = false;

  Future<OrtSession?> _getSession() {
    if (_unavailable) return Future.value(null);
    if (_session != null) return Future.value(_session);
    return _initFuture ??= _initSession();
  }

  Future<OrtSession?> _initSession() async {
    try {
      final ort = OnnxRuntime();
      _session = await ort.createSessionFromAsset(
        modelAssetPath,
        options: OrtSessionOptions(intraOpNumThreads: 4),
      );
      return _session;
    } catch (_) {
      _unavailable = true;
      return null;
    }
  }

  Future<OnnxScreenPrediction?> predictFile(File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    return predictBytes(bytes);
  }

  Future<OnnxScreenPrediction?> predictBytes(Uint8List imageBytes) async {
    final session = await _getSession();
    if (session == null) return null;

    // Decode & normalize pixels in a background isolate so UI frames stay smooth.
    final sidePx = maxLongestSidePx;
    final preprocessed = await Isolate.run(
      () => preprocessImageBytes(imageBytes, maxLongestSidePx: sidePx),
    );
    if (preprocessed == null) return null;

    final inputName =
        session.inputNames.isNotEmpty ? session.inputNames.first : 'image';
    final inputTensor = await OrtValue.fromList(
      preprocessed.tensor,
      preprocessed.shape,
    );

    Map<String, OrtValue>? outputs;
    try {
      outputs = await session.run({inputName: inputTensor});
      final outputKeys = session.outputNames.isNotEmpty
          ? session.outputNames
          : outputs.keys.toList();
      if (outputKeys.length < 2) return null;

      final screenRaw = await outputs[outputKeys[0]]!.asFlattenedList();
      final safetyRaw = await outputs[outputKeys[1]]!.asFlattenedList();

      final pred = decodeLogits(
        screenRaw.map((e) => (e as num).toDouble()).toList(),
        safetyRaw.map((e) => (e as num).toDouble()).toList(),
      );
      return OnnxScreenPrediction(
        screenLabel: pred.screenLabel,
        screenConfidence: pred.screenConfidence,
        safetyLabel: pred.safetyLabel,
        safetyConfidence: pred.safetyConfidence,
        dHash: preprocessed.dHash,
        flatUiRatio: preprocessed.flatUiRatio,
        uiEdgeSharpness: preprocessed.uiEdgeSharpness,
        paletteSparsity: preprocessed.paletteSparsity,
      );
    } finally {
      await inputTensor.dispose();
      if (outputs != null) {
        for (final val in outputs.values) {
          await val.dispose();
        }
      }
    }
  }

  /// Preprocesses image bytes into NCHW `[1, 3, H_pad32, W_pad32]` Float32List
  /// and computes perceptual `dHash` plus pure-Dart UI structural visual signals.
  static ({
    Float32List tensor,
    List<int> shape,
    String dHash,
    double flatUiRatio,
    double uiEdgeSharpness,
    double paletteSparsity,
  })? preprocessImageBytes(
    Uint8List imageBytes, {
    int maxLongestSidePx = 768,
  }) {
    final decoded = img.decodeImage(imageBytes);
    if (decoded == null) return null;

    final oriented = img.bakeOrientation(decoded);
    final dHash = computeDHash(oriented);
    final longest = math.max(oriented.width, oriented.height);
    if (longest <= 0) return null;

    final scale = maxLongestSidePx / longest;
    final targetW = math.max(1, (oriented.width * scale).round());
    final targetH = math.max(1, (oriented.height * scale).round());

    final resized = (targetW == oriented.width && targetH == oriented.height)
        ? oriented
        : img.copyResize(
            oriented,
            width: targetW,
            height: targetH,
            interpolation: img.Interpolation.linear,
          );

    final padW = _roundUp(resized.width, _paddingMultiple);
    final padH = _roundUp(resized.height, _paddingMultiple);
    final planeSize = padH * padW;
    final tensor = Float32List(3 * planeSize);

    var flatPairs = 0;
    var sharpEdges = 0;
    var totalPairs = 0;
    final colorBuckets = <int>{};

    for (var y = 0; y < resized.height; y++) {
      final rowOffset = y * padW;
      int? prevR;
      int? prevG;
      int? prevB;
      int? prevLuma;
      for (var x = 0; x < resized.width; x++) {
        final pixel = resized.getPixel(x, y);
        final r = pixel.r.toInt();
        final g = pixel.g.toInt();
        final b = pixel.b.toInt();
        final idx = rowOffset + x;
        tensor[idx] = ((r / 255.0) - _mean[0]) / _std[0];
        tensor[planeSize + idx] = ((g / 255.0) - _mean[1]) / _std[1];
        tensor[(2 * planeSize) + idx] = ((b / 255.0) - _mean[2]) / _std[2];

        final bucket = ((r >> 5) << 6) | ((g >> 5) << 3) | (b >> 5);
        colorBuckets.add(bucket);
        final luma = (r * 299 + g * 587 + b * 114) ~/ 1000;
        if (prevR != null) {
          totalPairs++;
          final diffRgb = (r - prevR).abs() + (g - prevG!).abs() + (b - prevB!).abs();
          if (diffRgb <= 8) flatPairs++;
          if ((luma - prevLuma!).abs() >= 70) sharpEdges++;
        }
        prevR = r;
        prevG = g;
        prevB = b;
        prevLuma = luma;
      }
    }

    final flatUiRatio = totalPairs > 0 ? flatPairs / totalPairs : 0.0;
    final uiEdgeSharpness = totalPairs > 0 ? sharpEdges / totalPairs : 0.0;
    final paletteSparsity =
        1.0 - (colorBuckets.length / 512.0).clamp(0.0, 1.0);

    return (
      tensor: tensor,
      shape: [1, 3, padH, padW],
      dHash: dHash,
      flatUiRatio: flatUiRatio,
      uiEdgeSharpness: uiEdgeSharpness,
      paletteSparsity: paletteSparsity,
    );
  }

  /// Fast 64-bit grayscale difference hash (`9x8` resize -> 16-char hex string).
  static String computeDHash(img.Image source) {
    final tiny = img.copyResize(
      source,
      width: 9,
      height: 8,
      interpolation: img.Interpolation.average,
    );
    var hi = 0;
    var lo = 0;
    var bitIndex = 0;
    for (var y = 0; y < 8; y++) {
      for (var x = 0; x < 8; x++) {
        final p1 = tiny.getPixel(x, y);
        final p2 = tiny.getPixel(x + 1, y);
        final l1 = (p1.r * 299 + p1.g * 587 + p1.b * 114);
        final l2 = (p2.r * 299 + p2.g * 587 + p2.b * 114);
        if (l1 > l2) {
          if (bitIndex < 32) {
            hi |= (1 << (31 - bitIndex));
          } else {
            lo |= (1 << (63 - bitIndex));
          }
        }
        bitIndex++;
      }
    }
    return '${hi.toUnsigned(32).toRadixString(16).padLeft(8, '0')}'
        '${lo.toUnsigned(32).toRadixString(16).padLeft(8, '0')}';
  }

  /// Computes a 64-bit dHash from raw encoded image bytes in a background isolate.
  static Future<String> computeDHashFromBytes(Uint8List bytes) {
    return Isolate.run(() {
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return '';
      return computeDHash(img.bakeOrientation(decoded));
    });
  }

  /// Decodes raw `screen` and `safety` logits using softmax + argmax.
  static OnnxScreenPrediction decodeLogits(
    List<double> screenLogits,
    List<double> safetyLogits,
  ) {
    final screenBest = _softmaxArgmax(screenLogits);
    final safetyBest = _softmaxArgmax(safetyLogits);

    final screenLabel = screenBest.index < screenLabels.length
        ? screenLabels[screenBest.index]
        : 'generic';
    final safetyLabel = safetyBest.index < safetyLabels.length
        ? safetyLabels[safetyBest.index]
        : 'safe';

    return OnnxScreenPrediction(
      screenLabel: screenLabel,
      screenConfidence: screenBest.confidence,
      safetyLabel: safetyLabel,
      safetyConfidence: safetyBest.confidence,
    );
  }

  static ({int index, double confidence}) _softmaxArgmax(List<double> logits) {
    if (logits.isEmpty) return (index: 0, confidence: 0.0);
    var maxLogit = logits[0];
    var bestIdx = 0;
    for (var i = 1; i < logits.length; i++) {
      if (logits[i] > maxLogit) {
        maxLogit = logits[i];
        bestIdx = i;
      }
    }
    var sumExp = 0.0;
    for (final v in logits) {
      sumExp += math.exp(v - maxLogit);
    }
    final conf = sumExp > 0 ? 1.0 / sumExp : 0.0;
    return (index: bestIdx, confidence: conf);
  }

  static int _roundUp(int value, int multiple) {
    return ((value + multiple - 1) ~/ multiple) * multiple;
  }

  Future<void> dispose() async {
    await _session?.close();
    _session = null;
  }
}
