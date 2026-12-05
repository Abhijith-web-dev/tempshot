import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

class RustAiPrediction {
  const RustAiPrediction({
    required this.categoryId,
    required this.confidence,
    required this.secondCategoryId,
    required this.secondConfidence,
    required this.usedNativeFfi,
  });

  final String categoryId;
  final double confidence;
  final String secondCategoryId;
  final double secondConfidence;
  final bool usedNativeFfi;
}

typedef _NativeClassifyC = ffi.Int32 Function(
  ffi.Pointer<ffi.Uint8> textPtr,
  ffi.IntPtr textLen,
  ffi.Float flatUiRatio,
  ffi.Float uiEdgeSharpness,
  ffi.Float paletteSparsity,
  ffi.Pointer<ffi.Int32> outClassIdx,
  ffi.Pointer<ffi.Float> outConfidence,
  ffi.Pointer<ffi.Int32> outSecondIdx,
  ffi.Pointer<ffi.Float> outSecondConf,
);

typedef _NativeClassifyDart = int Function(
  ffi.Pointer<ffi.Uint8> textPtr,
  int textLen,
  double flatUiRatio,
  double uiEdgeSharpness,
  double paletteSparsity,
  ffi.Pointer<ffi.Int32> outClassIdx,
  ffi.Pointer<ffi.Float> outConfidence,
  ffi.Pointer<ffi.Int32> outSecondIdx,
  ffi.Pointer<ffi.Float> outSecondConf,
);

/// Custom Rust-trained 39-class quantized local AI model (`libtempshot_ai.so`)
/// with a bit-identical pure-Dart fallback for headless tests and non-Android targets.
class RustAiClassifier {
  RustAiClassifier._();
  static final RustAiClassifier instance = RustAiClassifier._();

  static const int _hashDim = 2048;
  static const int _denseDim = 16;
  static const int _totalDim = _hashDim + _denseDim;

  static const List<String> classes = [
    'ephemeral',
    'qr',
    'payment',
    'bills',
    'medical',
    'reports',
    'timetable',
    'ticket',
    'forms',
    'maps',
    'notes',
    'social',
    'greetings',
    'posters',
    'wishlist',
    'career',
    'coupons',
    'general',
    'protected',
    'slides',
    'code_errors',
    'todo',
    'contacts',
    'memes',
    'quotes',
    'hotels',
    'food_orders',
    'recipes',
    'movies',
    'music',
    'fashion',
    'fitness',
    'gaming',
    'wifi_network',
    'app_settings',
    'wallpapers',
    'calendar_events',
    'news',
    'blank_captures',
  ];

  bool _initialized = false;
  _NativeClassifyDart? _nativeFn;
  _QuantizedBinModel? _dartModel;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    if (!kIsWeb && Platform.isAndroid) {
      try {
        final lib = ffi.DynamicLibrary.open('libtempshot_ai.so');
        _nativeFn = lib.lookupFunction<_NativeClassifyC, _NativeClassifyDart>(
          'tempshot_classify_ffi',
        );
        return;
      } catch (e) {
        debugPrint('RustAiClassifier native FFI fallback to asset: $e');
      }
    }

    await _loadDartAssetModel();
  }

  Future<void> _loadDartAssetModel() async {
    if (_dartModel != null) return;
    Uint8List? bytes;
    try {
      final bd = await rootBundle.load('assets/models/rust_35class_model.bin');
      bytes = bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
    } catch (_) {
      final file = File('assets/models/rust_35class_model.bin');
      if (await file.exists()) {
        bytes = await file.readAsBytes();
      }
    }
    if (bytes != null) {
      _dartModel = _QuantizedBinModel.fromBytes(bytes);
    }
  }

  /// Synchronous prediction once initialized (or lazy-loads from disk in unit tests).
  RustAiPrediction? predict({
    required String text,
    double flatUiRatio = 0.65,
    double uiEdgeSharpness = 0.30,
    double paletteSparsity = 0.50,
  }) {
    if (!_initialized) {
      if (!kIsWeb && Platform.isAndroid) {
        try {
          final lib = ffi.DynamicLibrary.open('libtempshot_ai.so');
          _nativeFn = lib.lookupFunction<_NativeClassifyC, _NativeClassifyDart>(
            'tempshot_classify_ffi',
          );
          _initialized = true;
        } catch (_) {}
      }
      if (_nativeFn == null && _dartModel == null) {
        final file = File('assets/models/rust_35class_model.bin');
        if (file.existsSync()) {
          _dartModel = _QuantizedBinModel.fromBytes(file.readAsBytesSync());
          _initialized = true;
        }
      }
    }

    if (_nativeFn != null) {
      return _predictFfi(
        text: text,
        flatUiRatio: flatUiRatio,
        uiEdgeSharpness: uiEdgeSharpness,
        paletteSparsity: paletteSparsity,
      );
    }

    final model = _dartModel;
    if (model == null) return null;
    final feat = _extractFeatures(
      text,
      flatUiRatio,
      uiEdgeSharpness,
      paletteSparsity,
    );
    return model.predict(feat, usedNativeFfi: false);
  }

  RustAiPrediction? _predictFfi({
    required String text,
    required double flatUiRatio,
    required double uiEdgeSharpness,
    required double paletteSparsity,
  }) {
    final fn = _nativeFn;
    if (fn == null) return null;

    final utf8Bytes = utf8.encode(text);
    // Allocate a single scratch buffer: [text bytes | 4 x 4-byte outputs]
    final totalAlloc = utf8Bytes.length + 16;
    final raw = _malloc(totalAlloc);
    if (raw == ffi.nullptr) return null;

    try {
      if (utf8Bytes.isNotEmpty) {
        raw.asTypedList(utf8Bytes.length).setAll(0, utf8Bytes);
      }
      final outBase = raw.address + utf8Bytes.length;
      // Align to 4 bytes
      final alignedAddr = (outBase + 3) & ~3;
      final outClass = ffi.Pointer<ffi.Int32>.fromAddress(alignedAddr);
      final outConf = ffi.Pointer<ffi.Float>.fromAddress(alignedAddr + 4);
      final outSecond = ffi.Pointer<ffi.Int32>.fromAddress(alignedAddr + 8);
      final outSecondConf = ffi.Pointer<ffi.Float>.fromAddress(alignedAddr + 12);

      final rc = fn(
        utf8Bytes.isEmpty ? ffi.nullptr : raw,
        utf8Bytes.length,
        flatUiRatio,
        uiEdgeSharpness,
        paletteSparsity,
        outClass,
        outConf,
        outSecond,
        outSecondConf,
      );
      if (rc != 0) return null;

      final idx1 = outClass.value.clamp(0, classes.length - 1);
      final idx2 = outSecond.value.clamp(0, classes.length - 1);
      return RustAiPrediction(
        categoryId: classes[idx1],
        confidence: outConf.value.clamp(0.0, 1.0),
        secondCategoryId: classes[idx2],
        secondConfidence: outSecondConf.value.clamp(0.0, 1.0),
        usedNativeFfi: true,
      );
    } finally {
      _free(raw);
    }
  }

  static final ffi.Pointer<ffi.Uint8> Function(int) _malloc = () {
    final libc = Platform.isWindows
        ? ffi.DynamicLibrary.open('msvcrt.dll')
        : ffi.DynamicLibrary.process();
    return libc.lookupFunction<
        ffi.Pointer<ffi.Uint8> Function(ffi.IntPtr),
        ffi.Pointer<ffi.Uint8> Function(int)>('malloc');
  }();

  static final void Function(ffi.Pointer<ffi.Uint8>) _free = () {
    final libc = Platform.isWindows
        ? ffi.DynamicLibrary.open('msvcrt.dll')
        : ffi.DynamicLibrary.process();
    return libc.lookupFunction<
        ffi.Void Function(ffi.Pointer<ffi.Uint8>),
        void Function(ffi.Pointer<ffi.Uint8>)>('free');
  }();

  static int _fnv1a32(List<int> bytes) {
    var hash = 0x811c9dc5;
    for (final b in bytes) {
      hash ^= (b & 0xff);
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash;
  }

  static void _addHashed(Float32List vec, List<int> token, double weight) {
    final h = _fnv1a32(token);
    final idx = h % _hashDim;
    final sign = ((h >> 31) & 1) == 0 ? 1.0 : -1.0;
    vec[idx] += sign * weight;
  }

  static Float32List _extractFeatures(
    String text,
    double flatUiRatio,
    double uiEdgeSharpness,
    double paletteSparsity,
  ) {
    final feat = Float32List(_totalDim);
    final lower = text.toLowerCase();

    final words = <String>[];
    final cur = StringBuffer();
    var alnumCount = 0;

    for (var i = 0; i < lower.length; i++) {
      final code = lower.codeUnitAt(i);
      final isAlnum =
          (code >= 48 && code <= 57) || (code >= 97 && code <= 122);
      if (isAlnum) {
        alnumCount++;
        cur.writeCharCode(code);
      } else if (cur.isNotEmpty) {
        words.add(cur.toString());
        cur.clear();
      }
    }
    if (cur.isNotEmpty) {
      words.add(cur.toString());
    }

    for (var i = 0; i < words.length; i++) {
      final w = words[i];
      if (w.length >= 2) {
        final wb = utf8.encode(w);
        _addHashed(feat, wb, 1.0);
        if (w.length >= 4 && w.length <= 16) {
          for (var j = 0; j <= wb.length - 4; j++) {
            _addHashed(feat, wb.sublist(j, j + 4), 0.35);
          }
        }
      }
      if (i + 1 < words.length) {
        _addHashed(feat, utf8.encode('${w}_${words[i + 1]}'), 1.25);
      }
    }

    var normSq = 0.0;
    for (var i = 0; i < _hashDim; i++) {
      final v = feat[i];
      if (v != 0.0) {
        final s = (v >= 0 ? 1.0 : -1.0) * (1.0 + math.log(v.abs()));
        feat[i] = s;
        normSq += s * s;
      }
    }
    if (normSq > 0.0) {
      final inv = 1.0 / math.sqrt(normSq);
      for (var i = 0; i < _hashDim; i++) {
        feat[i] *= inv;
      }
    }

    final lines = lower
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .toList(growable: false);
    final lineCount = lines.length;
    final avgLineLen = lineCount == 0 ? 0.0 : lower.length / lineCount;

    final hasCurrency = lower.contains('₹') ||
        lower.contains('\$') ||
        lower.contains('€') ||
        lower.contains('inr') ||
        lower.contains('rs.') ||
        lower.contains('rs ');
    final hasUpi = lower.contains('@ok') ||
        lower.contains('@ybl') ||
        lower.contains('@paytm') ||
        lower.contains('@upi') ||
        lower.contains('utr') ||
        lower.contains('upi');
    final hasOtp = (lower.contains('otp') ||
            lower.contains('verification code') ||
            lower.contains('one-time') ||
            lower.contains('one time') ||
            lower.contains('security code')) &&
        words.any((w) =>
            w.length >= 4 && w.length <= 8 && int.tryParse(w) != null);
    final hasDatetime =
        (lower.contains('am') || lower.contains('pm')) && lower.contains(':');
    final hasPhoneOrEmail =
        lower.contains('+91') || (lower.contains('@') && lower.contains('.'));
    final hasUrlOrQr =
        lower.contains('http') || lower.contains('qr') || lower.contains('barcode');
    final hasCodeSyntax = lower.contains('exception') ||
        lower.contains('error:') ||
        lower.contains('traceback') ||
        lower.contains('stderr') ||
        lower.contains('exit code') ||
        lower.contains('stack trace') ||
        lower.contains('npm err') ||
        lower.contains('fatal:');
    final hasChecklist = lower.contains('[ ]') ||
        lower.contains('[x]') ||
        lower.contains('☐') ||
        lower.contains('☑') ||
        lower.contains('to-do') ||
        lower.contains('checklist');
    final hasScoreOrMetric = lower.contains('%') ||
        lower.contains('kcal') ||
        lower.contains('bpm') ||
        lower.contains('pts') ||
        lower.contains('high score') ||
        lower.contains('xp');

    feat[_hashDim + 0] = hasCurrency ? 1.0 : 0.0;
    feat[_hashDim + 1] = hasUpi ? 1.0 : 0.0;
    feat[_hashDim + 2] = hasOtp ? 1.0 : 0.0;
    feat[_hashDim + 3] = hasDatetime ? 1.0 : 0.0;
    feat[_hashDim + 4] = hasPhoneOrEmail ? 1.0 : 0.0;
    feat[_hashDim + 5] = hasUrlOrQr ? 1.0 : 0.0;
    feat[_hashDim + 6] = hasCodeSyntax ? 1.0 : 0.0;
    feat[_hashDim + 7] = hasChecklist ? 1.0 : 0.0;
    feat[_hashDim + 8] = hasScoreOrMetric ? 1.0 : 0.0;
    feat[_hashDim + 9] = math.min(1.0, alnumCount / 200.0);
    feat[_hashDim + 10] = math.min(1.0, lineCount / 25.0);
    feat[_hashDim + 11] = math.min(1.0, avgLineLen / 50.0);
    feat[_hashDim + 12] = flatUiRatio.clamp(0.0, 1.0);
    feat[_hashDim + 13] = uiEdgeSharpness.clamp(0.0, 1.0);
    feat[_hashDim + 14] = paletteSparsity.clamp(0.0, 1.0);
    feat[_hashDim + 15] =
        (alnumCount < 8 && (flatUiRatio > 0.72 || paletteSparsity > 0.75))
            ? 1.0
            : 0.0;

    return feat;
  }
}

class _QuantizedBinModel {
  _QuantizedBinModel({
    required this.numClasses,
    required this.dim,
    required this.biases,
    required this.scales,
    required this.weightsQ,
  });

  final int numClasses;
  final int dim;
  final Float32List biases;
  final Float32List scales;
  final Int8List weightsQ;

  static _QuantizedBinModel? fromBytes(Uint8List bytes) {
    if (bytes.length < 16 ||
        bytes[0] != 0x54 ||
        bytes[1] != 0x53 ||
        bytes[2] != 0x41 ||
        bytes[3] != 0x49) {
      return null;
    }
    final bd = ByteData.sublistView(bytes);
    final numClasses = bd.getUint32(8, Endian.little);
    final dim = bd.getUint32(12, Endian.little);
    final expected = 16 + numClasses * 8 + numClasses * dim;
    if (bytes.length < expected) return null;

    var pos = 16;
    final biases = Float32List(numClasses);
    for (var i = 0; i < numClasses; i++) {
      biases[i] = bd.getFloat32(pos, Endian.little);
      pos += 4;
    }
    final scales = Float32List(numClasses);
    for (var i = 0; i < numClasses; i++) {
      scales[i] = bd.getFloat32(pos, Endian.little);
      pos += 4;
    }
    final weightsQ = Int8List.sublistView(bytes, pos, pos + numClasses * dim);
    return _QuantizedBinModel(
      numClasses: numClasses,
      dim: dim,
      biases: biases,
      scales: scales,
      weightsQ: weightsQ,
    );
  }

  RustAiPrediction predict(Float32List feat, {required bool usedNativeFfi}) {
    final logits = Float64List(numClasses);
    var maxLogit = double.negativeInfinity;

    for (var c = 0; c < numClasses; c++) {
      final offset = c * dim;
      var dot = 0.0;
      for (var i = 0; i < dim; i++) {
        final fv = feat[i];
        if (fv != 0.0) {
          dot += weightsQ[offset + i] * fv;
        }
      }
      final logit = biases[c] + scales[c] * dot;
      logits[c] = logit;
      if (logit > maxLogit) maxLogit = logit;
    }

    var sumExp = 0.0;
    for (var c = 0; c < numClasses; c++) {
      final e = math.exp(logits[c] - maxLogit);
      logits[c] = e;
      sumExp += e;
    }

    var bestIdx = 0;
    var bestP = -1.0;
    var secondIdx = 0;
    var secondP = -1.0;

    for (var c = 0; c < numClasses; c++) {
      final p = sumExp > 0 ? logits[c] / sumExp : 0.0;
      if (p > bestP) {
        secondP = bestP;
        secondIdx = bestIdx;
        bestP = p;
        bestIdx = c;
      } else if (p > secondP) {
        secondP = p;
        secondIdx = c;
      }
    }

    return RustAiPrediction(
      categoryId: RustAiClassifier.classes[bestIdx],
      confidence: bestP.clamp(0.0, 1.0),
      secondCategoryId: RustAiClassifier.classes[secondIdx],
      secondConfidence: secondP.clamp(0.0, 1.0),
      usedNativeFfi: usedNativeFfi,
    );
  }
}
