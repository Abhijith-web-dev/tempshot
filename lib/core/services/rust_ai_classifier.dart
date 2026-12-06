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
    this.energyScore = -5.0,
    this.keepState = 1,
  });

  final String categoryId;
  final double confidence;
  final String secondCategoryId;
  final double secondConfidence;
  final bool usedNativeFfi;
  final double energyScore;
  final int keepState; // 1 = stored, 2 = unsorted/review

  bool get isOod => energyScore > -2.4;
  bool get shouldStore => keepState == 1;
}

typedef _NativeClassifyV4C = ffi.Int32 Function(
  ffi.Pointer<ffi.Uint8> textPtr,
  ffi.IntPtr textLen,
  ffi.Pointer<ffi.Uint8> onnxLabelPtr,
  ffi.IntPtr onnxLabelLen,
  ffi.Pointer<ffi.Float> cuesPtr,
  ffi.IntPtr cuesLen,
  ffi.Pointer<ffi.Int32> outClassIdx,
  ffi.Pointer<ffi.Float> outConfidence,
  ffi.Pointer<ffi.Int32> outSecondIdx,
  ffi.Pointer<ffi.Float> outSecondConf,
  ffi.Pointer<ffi.Float> outEnergyScore,
  ffi.Pointer<ffi.Uint8> outKeepState,
);

typedef _NativeClassifyV4Dart = int Function(
  ffi.Pointer<ffi.Uint8> textPtr,
  int textLen,
  ffi.Pointer<ffi.Uint8> onnxLabelPtr,
  int onnxLabelLen,
  ffi.Pointer<ffi.Float> cuesPtr,
  int cuesLen,
  ffi.Pointer<ffi.Int32> outClassIdx,
  ffi.Pointer<ffi.Float> outConfidence,
  ffi.Pointer<ffi.Int32> outSecondIdx,
  ffi.Pointer<ffi.Float> outSecondConf,
  ffi.Pointer<ffi.Float> outEnergyScore,
  ffi.Pointer<ffi.Uint8> outKeepState,
);

/// Custom Rust-trained 39-class quantized local AI model (`libtempshot_ai.so`)
/// using 65,536 script-tagged n-gram/keyword/ONNX buckets, 40 dense
/// image-structure/layout/entity cues, and temperature-calibrated softmax (`TSAI` v3, ~2.56 MB).
class RustAiClassifier {
  RustAiClassifier._();
  static final RustAiClassifier instance = RustAiClassifier._();

  static const int _hashDim = 65536;
  static const int _denseDim = 40;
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
  _NativeClassifyV4Dart? _nativeFn;
  _QuantizedBinModel? _dartModel;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    if (!kIsWeb && Platform.isAndroid) {
      try {
        final lib = ffi.DynamicLibrary.open('libtempshot_ai.so');
        _nativeFn =
            lib.lookupFunction<_NativeClassifyV4C, _NativeClassifyV4Dart>(
          'tempshot_classify_v4_ffi',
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
    String onnxLabel = '',
    double flatUiRatio = 0.65,
    double uiEdgeSharpness = 0.30,
    double paletteSparsity = 0.50,
    double topFraction = 0.0,
    double bottomFraction = 0.0,
    double chatAlternation = 0.0,
    double lineHeightVariance = 0.0,
    double textCoverage = 0.0,
    double darkBgRatio = 0.0,
    double brightBgRatio = 0.0,
    double saturationMean = 0.0,
    double centerEdgeDensity = 0.0,
    double gridLineScore = 0.0,
    double aspectRatioNorm = 0.72,
    double topBottomContrast = 0.0,
    double blockCountNorm = 0.0,
    double leftAlignedRatio = 0.0,
    double centerAlignedRatio = 0.0,
    double numericBlockRatio = 0.0,
  }) {
    if (!_initialized) {
      if (!kIsWeb && Platform.isAndroid) {
        try {
          final lib = ffi.DynamicLibrary.open('libtempshot_ai.so');
          _nativeFn =
              lib.lookupFunction<_NativeClassifyV4C, _NativeClassifyV4Dart>(
            'tempshot_classify_v4_ffi',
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
      final rawPred = _predictFfi(
        text: text,
        onnxLabel: onnxLabel,
        cues: [
          flatUiRatio,
          uiEdgeSharpness,
          paletteSparsity,
          topFraction,
          bottomFraction,
          chatAlternation,
          lineHeightVariance,
          textCoverage,
          darkBgRatio,
          brightBgRatio,
          saturationMean,
          centerEdgeDensity,
          gridLineScore,
          aspectRatioNorm,
          topBottomContrast,
          blockCountNorm,
          leftAlignedRatio,
          centerAlignedRatio,
          numericBlockRatio,
        ],
      );
      return rawPred == null ? null : _applyPairwiseDisambiguation(text, rawPred);
    }

    final model = _dartModel;
    if (model == null) return null;
    final feat = _extractFeatures(
      text,
      onnxLabel: onnxLabel,
      flatUiRatio: flatUiRatio,
      uiEdgeSharpness: uiEdgeSharpness,
      paletteSparsity: paletteSparsity,
      topFraction: topFraction,
      bottomFraction: bottomFraction,
      chatAlternation: chatAlternation,
      lineHeightVariance: lineHeightVariance,
      textCoverage: textCoverage,
      darkBgRatio: darkBgRatio,
      brightBgRatio: brightBgRatio,
      saturationMean: saturationMean,
      centerEdgeDensity: centerEdgeDensity,
      gridLineScore: gridLineScore,
      aspectRatioNorm: aspectRatioNorm,
      topBottomContrast: topBottomContrast,
      blockCountNorm: blockCountNorm,
      leftAlignedRatio: leftAlignedRatio,
      centerAlignedRatio: centerAlignedRatio,
      numericBlockRatio: numericBlockRatio,
    );
    return _applyPairwiseDisambiguation(
      text,
      model.predict(feat, usedNativeFfi: false),
    );
  }

  RustAiPrediction? _predictFfi({
    required String text,
    required String onnxLabel,
    required List<double> cues,
  }) {
    final fn = _nativeFn;
    if (fn == null) return null;

    final utf8Bytes = utf8.encode(text);
    final onnxBytes = utf8.encode(onnxLabel);
    final cuesBytesLen = cues.length * 4;
    final totalAlloc = utf8Bytes.length + onnxBytes.length + cuesBytesLen + 36;
    final raw = _malloc(totalAlloc);
    if (raw == ffi.nullptr) return null;

    try {
      if (utf8Bytes.isNotEmpty) {
        raw.asTypedList(utf8Bytes.length).setAll(0, utf8Bytes);
      }
      final onnxPtr = onnxBytes.isEmpty
          ? ffi.nullptr
          : ffi.Pointer<ffi.Uint8>.fromAddress(raw.address + utf8Bytes.length);
      if (onnxBytes.isNotEmpty) {
        onnxPtr.asTypedList(onnxBytes.length).setAll(0, onnxBytes);
      }
      final cuesBase = (raw.address + utf8Bytes.length + onnxBytes.length + 3) & ~3;
      final cuesPtr = ffi.Pointer<ffi.Float>.fromAddress(cuesBase);
      for (var i = 0; i < cues.length; i++) {
        cuesPtr[i] = cues[i];
      }
      final alignedAddr = cuesBase + cuesBytesLen;
      final outClass = ffi.Pointer<ffi.Int32>.fromAddress(alignedAddr);
      final outConf = ffi.Pointer<ffi.Float>.fromAddress(alignedAddr + 4);
      final outSecond = ffi.Pointer<ffi.Int32>.fromAddress(alignedAddr + 8);
      final outSecondConf = ffi.Pointer<ffi.Float>.fromAddress(alignedAddr + 12);
      final outEnergy = ffi.Pointer<ffi.Float>.fromAddress(alignedAddr + 16);
      final outKeepState = ffi.Pointer<ffi.Uint8>.fromAddress(alignedAddr + 20);

      final rc = fn(
        utf8Bytes.isEmpty ? ffi.nullptr : raw,
        utf8Bytes.length,
        onnxPtr,
        onnxBytes.length,
        cuesPtr,
        cues.length,
        outClass,
        outConf,
        outSecond,
        outSecondConf,
        outEnergy,
        outKeepState,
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
        energyScore: outEnergy.value,
        keepState: outKeepState.value == 2 ? 2 : 1,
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

  static void _addCanonicalLexicon(String lower, Float32List feat) {
    if (lower.contains('bhugtan') ||
        lower.contains('paise bheje') ||
        lower.contains('paisa') ||
        lower.contains('paid to') ||
        lower.contains('payment successful') ||
        lower.contains('utr') ||
        lower.contains('@ok') ||
        lower.contains('@ybl') ||
        lower.contains('@paytm')) {
      _addHashed(feat, utf8.encode('CANON_PAYMENT_SUCCESS'), 1.8);
    }
    if (lower.contains('due date') ||
        lower.contains('antim tithi') ||
        lower.contains('bill amount') ||
        lower.contains('invoice') ||
        lower.contains('gstin') ||
        lower.contains('cgst') ||
        lower.contains('sgst')) {
      _addHashed(feat, utf8.encode('CANON_DUE_DATE_BILL'), 1.8);
    }
    if (lower.contains('available balance') ||
        lower.contains('closing balance') ||
        lower.contains('mini statement') ||
        lower.contains('account summary') ||
        lower.contains('ledger balance') ||
        lower.contains('ifsc')) {
      _addHashed(feat, utf8.encode('CANON_BANK_STATEMENT'), 1.8);
    }
    if (lower.contains('pnr') ||
        lower.contains('boarding pass') ||
        lower.contains('seat') ||
        lower.contains('gate') ||
        lower.contains('coach')) {
      _addHashed(feat, utf8.encode('CANON_TRAVEL_TICKET'), 1.7);
    }
    if (lower.contains('arriving in') ||
        lower.contains('out for delivery') ||
        lower.contains('tracking id') ||
        lower.contains('order confirmed') ||
        lower.contains('return id')) {
      _addHashed(feat, utf8.encode('CANON_ORDER_DELIVERY'), 1.6);
    }
  }

  static Float32List _extractFeatures(
    String text, {
    required String onnxLabel,
    required double flatUiRatio,
    required double uiEdgeSharpness,
    required double paletteSparsity,
    required double topFraction,
    required double bottomFraction,
    required double chatAlternation,
    required double lineHeightVariance,
    required double textCoverage,
    required double darkBgRatio,
    required double brightBgRatio,
    required double saturationMean,
    required double centerEdgeDensity,
    required double gridLineScore,
    required double aspectRatioNorm,
    required double topBottomContrast,
    required double blockCountNorm,
    required double leftAlignedRatio,
    required double centerAlignedRatio,
    required double numericBlockRatio,
  }) {
    final feat = Float32List(_totalDim);
    final lower = text.toLowerCase();

    final words = <String>[];
    final cur = StringBuffer();
    var alnumCount = 0;
    var digitCount = 0;
    var devanagariCount = 0;
    var otherIndicCount = 0;

    for (var i = 0; i < lower.length; i++) {
      final code = lower.codeUnitAt(i);
      if (code >= 0x0900 && code <= 0x097F) {
        devanagariCount++;
      } else if (code >= 0x0980 && code <= 0x0D7F) {
        otherIndicCount++;
      }
      final isAlnum =
          (code >= 48 && code <= 57) || (code >= 97 && code <= 122);
      if (isAlnum) {
        alnumCount++;
        if (code >= 48 && code <= 57) digitCount++;
        cur.writeCharCode(code);
      } else if (cur.isNotEmpty) {
        words.add(cur.toString());
        cur.clear();
      }
    }
    if (cur.isNotEmpty) {
      words.add(cur.toString());
    }

    final scriptTag = devanagariCount > 3
        ? 'deva:'
        : (otherIndicCount > 3 ? 'indic:' : 'latn:');

    for (var i = 0; i < words.length; i++) {
      final w = words[i];
      if (w.length >= 2) {
        final wb = utf8.encode(w);
        _addHashed(feat, wb, 1.0);
        if (w.length >= 3 && w.length <= 18) {
          for (final n in const [3, 4, 5]) {
            if (w.length >= n) {
              final weight = n == 3 ? 0.22 : (n == 4 ? 0.35 : 0.30);
              for (var j = 0; j <= w.length - n; j++) {
                _addHashed(
                  feat,
                  utf8.encode('$scriptTag${w.substring(j, j + n)}'),
                  weight,
                );
              }
            }
          }
        }
      }
      if (i + 1 < words.length) {
        _addHashed(feat, utf8.encode('${w}_${words[i + 1]}'), 1.25);
      }
    }

    _addCanonicalLexicon(lower, feat);
    final kw = _addKeywordBankTokens(lower, feat);
    if (onnxLabel.trim().isNotEmpty) {
      _addHashed(
        feat,
        utf8.encode('ONNX_${onnxLabel.trim().toLowerCase()}'),
        1.8,
      );
    }

    final ent = _extractIndianEntities(lower, words);
    if (ent.aadhaar) _addHashed(feat, utf8.encode('ENT_VERHOEFF_AADHAAR'), 2.4);
    if (ent.pan) _addHashed(feat, utf8.encode('ENT_PAN'), 2.2);
    if (ent.ifsc) _addHashed(feat, utf8.encode('ENT_IFSC'), 2.0);
    if (ent.gstin) _addHashed(feat, utf8.encode('ENT_GSTIN'), 2.0);
    if (ent.utr) _addHashed(feat, utf8.encode('ENT_12D_UTR'), 1.9);
    if (ent.pnr) _addHashed(feat, utf8.encode('ENT_10D_PNR'), 1.9);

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
    final hasUtrOrGstin = ent.utr || ent.gstin || ent.pan || ent.ifsc || ent.aadhaar;

    final digitRatio =
        alnumCount == 0 ? 0.0 : (digitCount / alnumCount).clamp(0.0, 1.0);
    final indicRatio = text.isEmpty
        ? 0.0
        : ((devanagariCount + otherIndicCount) / text.length).clamp(0.0, 1.0);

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
    feat[_hashDim + 16] = digitRatio;
    feat[_hashDim + 17] = indicRatio;
    feat[_hashDim + 18] = hasUtrOrGstin ? 1.0 : 0.0;
    feat[_hashDim + 19] = topFraction.clamp(0.0, 1.0);
    feat[_hashDim + 20] = bottomFraction.clamp(0.0, 1.0);
    feat[_hashDim + 21] = chatAlternation.clamp(0.0, 1.0);
    feat[_hashDim + 22] = lineHeightVariance.clamp(0.0, 1.0);
    feat[_hashDim + 23] = textCoverage.clamp(0.0, 1.0);
    feat[_hashDim + 24] = darkBgRatio.clamp(0.0, 1.0);
    feat[_hashDim + 25] = brightBgRatio.clamp(0.0, 1.0);
    feat[_hashDim + 26] = saturationMean.clamp(0.0, 1.0);
    feat[_hashDim + 27] = centerEdgeDensity.clamp(0.0, 1.0);
    feat[_hashDim + 28] = gridLineScore.clamp(0.0, 1.0);
    feat[_hashDim + 29] = aspectRatioNorm.clamp(0.0, 1.0);
    feat[_hashDim + 30] = topBottomContrast.clamp(0.0, 1.0);
    feat[_hashDim + 31] = blockCountNorm.clamp(0.0, 1.0);
    feat[_hashDim + 32] = leftAlignedRatio.clamp(0.0, 1.0);
    feat[_hashDim + 33] = centerAlignedRatio.clamp(0.0, 1.0);
    feat[_hashDim + 34] = numericBlockRatio.clamp(0.0, 1.0);
    feat[_hashDim + 35] = kw.fin;
    feat[_hashDim + 36] = kw.travel;
    feat[_hashDim + 37] = kw.med;
    feat[_hashDim + 38] = kw.social;
    feat[_hashDim + 39] = kw.tech;

    return feat;
  }

  static double _countHits(String lower, List<String> terms) {
    var hits = 0;
    for (final t in terms) {
      if (lower.contains(t)) hits++;
    }
    return (hits / 3.0).clamp(0.0, 1.0);
  }

  static ({double fin, double travel, double med, double social, double tech})
      _addKeywordBankTokens(String lower, Float32List feat) {
    final kwPay = _countHits(lower, const [
      'upi', 'utr', 'gpay', 'phonepe', 'paytm', 'imps', 'neft', 'ifsc', 'bhugtan', 'paid to', 'debited', 'credited',
    ]);
    final kwBill = _countHits(lower, const [
      'tax invoice', 'gstin', 'cgst', 'sgst', 'igst', 'electricity bill', 'broadband bill', 'amount due', 'due date', 'grand total', 'subtotal',
    ]);
    final kwMed = _countHits(lower, const [
      'prescription', 'rx', 'diagnosis', 'blood test', 'hba1c', 'hemoglobin', 'lipid profile', 'dosage', 'clinic', 'hospital', 'pathology',
    ]);
    final kwReport = _countHits(lower, const [
      'quarterly report', 'financial statement', 'balance sheet', 'audit report', 'marksheet', 'cgpa', 'sgpa', 'kpi', 'revenue',
    ]);
    final kwTravel = _countHits(lower, const [
      'pnr', 'irctc', 'boarding pass', 'e-ticket', 'flight', 'coach', 'berth', 'gate', 'hotel', 'airbnb', 'check-in', 'check-out',
    ]);
    final kwSocial = _countHits(lower, const [
      'whatsapp', 'telegram', 'instagram', 'linkedin', 'liked by', 'comments', 'reposts', 'double tick', 'unread messages', 'forwarded',
    ]);
    final kwTech = _countHits(lower, const [
      'exception', 'traceback', 'stack trace', 'rangeerror', 'nosuchmethoderror', 'stderr', 'exit code', 'npm err', 'fatal:', 'panic',
    ]);
    final kwTodo = _countHits(lower, const [
      '[ ]', '[x]', '☐', '☑', 'checklist', 'to-do', 'task list', 'action items',
    ]);
    final kwQr = _countHits(lower, const [
      'scan to pay', 'qr code', 'upi qr', 'bhim upi', 'barcode', 'scan & pay', 'merchant qr',
    ]);
    final kwId = _countHits(lower, const [
      'aadhaar', 'uidai', 'government of india', 'pan card', 'permanent account number', 'driving licence', 'passport',
    ]);

    if (kwPay > 0) _addHashed(feat, utf8.encode('KW_PAY'), 1.5 * kwPay);
    if (kwBill > 0) _addHashed(feat, utf8.encode('KW_BILL'), 1.5 * kwBill);
    if (kwMed > 0) _addHashed(feat, utf8.encode('KW_MED'), 1.5 * kwMed);
    if (kwReport > 0) _addHashed(feat, utf8.encode('KW_REPORT'), 1.5 * kwReport);
    if (kwTravel > 0) _addHashed(feat, utf8.encode('KW_TRAVEL'), 1.5 * kwTravel);
    if (kwSocial > 0) _addHashed(feat, utf8.encode('KW_SOCIAL'), 1.5 * kwSocial);
    if (kwTech > 0) _addHashed(feat, utf8.encode('KW_TECH'), 1.5 * kwTech);
    if (kwTodo > 0) _addHashed(feat, utf8.encode('KW_TODO'), 1.5 * kwTodo);
    if (kwQr > 0) _addHashed(feat, utf8.encode('KW_QR'), 1.5 * kwQr);
    if (kwId > 0) _addHashed(feat, utf8.encode('KW_ID'), 1.5 * kwId);

    return (
      fin: (kwPay + kwBill).clamp(0.0, 1.0),
      travel: kwTravel,
      med: (kwMed + kwReport).clamp(0.0, 1.0),
      social: kwSocial,
      tech: (kwTech + kwTodo).clamp(0.0, 1.0),
    );
  }

  static const List<List<int>> _verhoeffD = [
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
    [1, 2, 3, 4, 0, 6, 7, 8, 9, 5],
    [2, 3, 4, 0, 1, 7, 8, 9, 5, 6],
    [3, 4, 0, 1, 2, 8, 9, 5, 6, 7],
    [4, 0, 1, 2, 3, 9, 5, 6, 7, 8],
    [5, 9, 8, 7, 6, 0, 4, 3, 2, 1],
    [6, 5, 9, 8, 7, 1, 0, 4, 3, 2],
    [7, 6, 5, 9, 8, 2, 1, 0, 4, 3],
    [8, 7, 6, 5, 9, 3, 2, 1, 0, 4],
    [9, 8, 7, 6, 5, 4, 3, 2, 1, 0],
  ];
  static const List<List<int>> _verhoeffP = [
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
    [1, 5, 7, 6, 2, 8, 3, 0, 9, 4],
    [5, 8, 0, 3, 7, 9, 6, 1, 4, 2],
    [8, 9, 1, 6, 0, 4, 3, 5, 2, 7],
    [9, 4, 5, 3, 1, 2, 6, 8, 7, 0],
    [4, 2, 8, 6, 5, 7, 3, 9, 0, 1],
    [2, 7, 9, 3, 8, 0, 6, 4, 1, 5],
    [7, 0, 4, 6, 9, 1, 3, 2, 5, 8],
  ];

  static bool verhoeffValid(String digits) {
    if (digits.length != 12) return false;
    var c = 0;
    for (var i = 0; i < 12; i++) {
      final code = digits.codeUnitAt(11 - i);
      if (code < 48 || code > 57) return false;
      c = _verhoeffD[c][_verhoeffP[i % 8][code - 48]];
    }
    return c == 0;
  }

  static bool _isAlpha(int code) => code >= 97 && code <= 122;
  static bool _isDigit(int code) => code >= 48 && code <= 57;

  static bool _isPan(String w) {
    if (w.length != 10) return false;
    for (var i = 0; i < 5; i++) {
      if (!_isAlpha(w.codeUnitAt(i))) return false;
    }
    for (var i = 5; i < 9; i++) {
      if (!_isDigit(w.codeUnitAt(i))) return false;
    }
    return _isAlpha(w.codeUnitAt(9));
  }

  static bool _isIfsc(String w) {
    if (w.length != 11) return false;
    for (var i = 0; i < 4; i++) {
      if (!_isAlpha(w.codeUnitAt(i))) return false;
    }
    if (w.codeUnitAt(4) != 48) return false;
    for (var i = 5; i < 11; i++) {
      final c = w.codeUnitAt(i);
      if (!_isAlpha(c) && !_isDigit(c)) return false;
    }
    return true;
  }

  static bool _isGstin(String w) {
    if (w.length != 15) return false;
    return _isDigit(w.codeUnitAt(0)) &&
        _isDigit(w.codeUnitAt(1)) &&
        _isPan(w.substring(2, 12)) &&
        (_isAlpha(w.codeUnitAt(12)) || _isDigit(w.codeUnitAt(12))) &&
        w.codeUnitAt(13) == 122 &&
        (_isAlpha(w.codeUnitAt(14)) || _isDigit(w.codeUnitAt(14)));
  }

  static ({
    bool aadhaar,
    bool pan,
    bool ifsc,
    bool gstin,
    bool utr,
    bool pnr,
  }) _extractIndianEntities(String lower, List<String> words) {
    var aadhaar = false;
    var pan = false;
    var ifsc = false;
    var gstin = false;
    var utr = false;
    var pnr = false;

    final hasPayCue = lower.contains('utr') ||
        lower.contains('upi') ||
        lower.contains('imps') ||
        lower.contains('neft') ||
        lower.contains('ref') ||
        lower.contains('paid');
    final hasPnrCue = lower.contains('pnr') ||
        lower.contains('irctc') ||
        lower.contains('train') ||
        lower.contains('flight') ||
        lower.contains('boarding');
    final hasAadhaarCue = lower.contains('aadhaar') ||
        lower.contains('uidai') ||
        lower.contains('vid') ||
        lower.contains('government of india');

    for (var i = 0; i < words.length; i++) {
      final w = words[i];
      if (_isPan(w)) pan = true;
      if (_isIfsc(w)) ifsc = true;
      if (_isGstin(w)) gstin = true;

      final allDigits = w.isNotEmpty && w.codeUnits.every(_isDigit);
      if (allDigits && w.length == 12) {
        if (verhoeffValid(w) && !hasPayCue) {
          aadhaar = true;
        } else if (hasPayCue) {
          utr = true;
        }
      } else if (allDigits && w.length == 10 && hasPnrCue) {
        pnr = true;
      }

      if (i + 2 < words.length &&
          w.length == 4 &&
          words[i + 1].length == 4 &&
          words[i + 2].length == 4) {
        final joined = '$w${words[i + 1]}${words[i + 2]}';
        if (verhoeffValid(joined) && (hasAadhaarCue || !hasPayCue)) {
          aadhaar = true;
        }
      }
    }

    return (
      aadhaar: aadhaar,
      pan: pan,
      ifsc: ifsc,
      gstin: gstin,
      utr: utr,
      pnr: pnr,
    );
  }

  /// Pairwise confusable disambiguation when top-2 margin is small (< 0.25).
  static RustAiPrediction _applyPairwiseDisambiguation(
    String text,
    RustAiPrediction pred,
  ) {
    if ((pred.confidence - pred.secondConfidence) >= 0.25) return pred;
    final lower = text.toLowerCase();
    final a = pred.categoryId;
    final b = pred.secondCategoryId;
    final pair = {a, b};

    String? preferred;
    if (pair.containsAll({'payment', 'bills'})) {
      if (lower.contains('gstin') ||
          lower.contains('cgst') ||
          lower.contains('sgst') ||
          lower.contains('tax invoice')) {
        preferred = 'bills';
      } else if (lower.contains('utr') ||
          lower.contains('upi') ||
          lower.contains('paid to') ||
          lower.contains('bhugtan')) {
        preferred = 'payment';
      }
    } else if (pair.containsAll({'ticket', 'food_orders'})) {
      if (lower.contains('swiggy') ||
          lower.contains('zomato') ||
          lower.contains('delivered') ||
          lower.contains('biryani') ||
          lower.contains('dosa')) {
        preferred = 'food_orders';
      } else if (lower.contains('pnr') ||
          lower.contains('irctc') ||
          lower.contains('boarding') ||
          lower.contains('seat')) {
        preferred = 'ticket';
      }
    } else if (pair.containsAll({'notes', 'todo'})) {
      if (lower.contains('[ ]') ||
          lower.contains('[x]') ||
          lower.contains('☐') ||
          lower.contains('☑') ||
          lower.contains('checklist')) {
        preferred = 'todo';
      }
    } else if (pair.containsAll({'notes', 'code_errors'})) {
      if (lower.contains('exception') ||
          lower.contains('traceback') ||
          lower.contains('stack trace') ||
          lower.contains('rangeerror')) {
        preferred = 'code_errors';
      }
    }

    if (preferred != null && preferred == b) {
      return RustAiPrediction(
        categoryId: b,
        confidence: pred.secondConfidence,
        secondCategoryId: a,
        secondConfidence: pred.confidence,
        usedNativeFfi: pred.usedNativeFfi,
        energyScore: pred.energyScore,
        keepState: pred.keepState,
      );
    }
    return pred;
  }
}

class _QuantizedBinModel {
  _QuantizedBinModel({
    required this.numClasses,
    required this.dim,
    required this.temperature,
    required this.biases,
    required this.scales,
    required this.weightsQ,
  });

  final int numClasses;
  final int dim;
  final double temperature;
  final Float32List biases;
  final Float32List scales;
  final Int8List weightsQ;

  static _QuantizedBinModel? fromBytes(Uint8List bytes) {
    if (bytes.length < 20 ||
        bytes[0] != 0x54 ||
        bytes[1] != 0x53 ||
        bytes[2] != 0x41 ||
        bytes[3] != 0x49) {
      return null;
    }
    final bd = ByteData.sublistView(bytes);
    final version = bd.getUint32(4, Endian.little);
    if (version != 3) return null;
    final numClasses = bd.getUint32(8, Endian.little);
    final dim = bd.getUint32(12, Endian.little);
    final temperature = math.max(0.1, bd.getFloat32(16, Endian.little));
    final expected = 20 + numClasses * 8 + numClasses * dim;
    if (bytes.length < expected) return null;

    var pos = 20;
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
      temperature: temperature,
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
      final logit = (biases[c] + scales[c] * dot) / temperature;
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

    final energyScore =
        -temperature * (maxLogit + math.log(math.max(1e-12, sumExp)));
    final bestClass = RustAiClassifier.classes[bestIdx];
    final keepState = (bestP >= 0.42 &&
            energyScore <= -2.4 &&
            bestClass != 'general' &&
            bestClass != 'blank_captures')
        ? 1
        : 2;

    return RustAiPrediction(
      categoryId: bestClass,
      confidence: bestP.clamp(0.0, 1.0),
      secondCategoryId: RustAiClassifier.classes[secondIdx],
      secondConfidence: secondP.clamp(0.0, 1.0),
      usedNativeFfi: usedNativeFfi,
      energyScore: energyScore,
      keepState: keepState,
    );
  }
}
