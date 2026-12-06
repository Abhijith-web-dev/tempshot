import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:exif/exif.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../constants/classification_rules.dart';
import '../database/app_database.dart';
import 'auto_filter_confirm_model.dart';
import 'onnx_screen_classifier.dart';
import 'rust_ai_classifier.dart';

class DuplicateCluster {
  const DuplicateCluster({
    required this.keeper,
    required this.copies,
    required this.reason,
  });

  /// Primary preserved copy (`kept` prioritized, then newest capture).
  final ScreenshotSummary keeper;

  /// Redundant duplicate copies suggested for deletion.
  final List<ScreenshotSummary> copies;

  /// Short explanation such as 'Exact visual match', 'Near-identical frame', or 'Duplicate burst'.
  final String reason;

  List<ScreenshotSummary> get allItems => [keeper, ...copies];

  int get reclaimableBytes =>
      copies.fold<int>(0, (sum, item) => sum + item.fileSizeBytes);
}

class ClassificationResult {
  const ClassificationResult({
    required this.category,
    required this.extractedText,
    this.ttl,
    this.shouldAutoKeep = false,
    this.onnxScreenLabel,
    this.onnxScreenConfidence = 0.0,
    this.contentHash = '',
    this.hasUiChrome = false,
    this.textLineCount = 0,
    this.confidence = 0.0,
    this.shouldStoreConfirmed = true,
  });

  final String category;
  final String extractedText;
  final Duration? ttl;
  final bool shouldAutoKeep;
  final String? onnxScreenLabel;
  final double onnxScreenConfidence;
  final String contentHash;
  final bool hasUiChrome;
  final int textLineCount;
  final double confidence;
  final bool shouldStoreConfirmed;
}

class OcrClassifierService {
  OcrClassifierService({
    TextRecognizer? textRecognizer,
    OnnxScreenClassifier? screenClassifier,
  })  : _textRecognizer = textRecognizer,
        _screenClassifier = screenClassifier;

  TextRecognizer? _textRecognizer;
  OnnxScreenClassifier? _screenClassifier;

  TextRecognizer get _recognizer =>
      _textRecognizer ??= TextRecognizer(script: TextRecognitionScript.latin);

  OnnxScreenClassifier get _onnx =>
      _screenClassifier ??= OnnxScreenClassifier();

  static const _standardScreenWidths = {
    720,
    750,
    828,
    1080,
    1125,
    1170,
    1179,
    1200,
    1242,
    1284,
    1290,
    1440,
  };

  static const _cameraExifKeys = [
    'Image Make',
    'Image Model',
    'EXIF ExposureTime',
    'EXIF FNumber',
    'EXIF FocalLength',
    'EXIF ISOSpeedRatings',
  ];

  static final _aadhaarRegex = RegExp(r'\b\d{4}\s\d{4}\s\d{4}\b');
  static final _panRegex = RegExp(r'\b[A-Z]{5}\d{4}[A-Z]\b');
  static final _otpCodeRegex = RegExp(
    r'(?:otp|code|pin|password)\s*(?:is|:|-)?\s*\b\d{4,8}\b',
    caseSensitive: false,
  );
  static final _currencyRegex = RegExp(
    r'(?:₹|Rs\.?|INR|\$|USD|EUR|€)\s*[\d,]+(?:\.\d{1,2})?',
    caseSensitive: false,
  );
  static final _bulletLineRegex = RegExp(
    r'^\s*(?:[-•*]|\d+[.)])\s+\S+',
    multiLine: true,
  );
  static final _codeTokenRegex = RegExp(
    r'\b(?:def |class |function |import |const |return )\b|=>',
  );
  static final _googleFormUrlRegex = RegExp(
    r'(?:docs\.google\.com/forms|forms\.gle/)',
    caseSensitive: false,
  );
  static final _formRequiredFieldRegex = RegExp(
    r'(?:\*\s*(?:required|indicates)|your response has been recorded|submit another response|clear form)',
    caseSensitive: false,
  );
  static final _starRatingRegex = RegExp(r'\b[1-5]\.\d\s*[★*]');
  static final _gpsCoordRegex = RegExp(
    r'\b-?\d{1,2}\.\d{4,7}\s*,\s*-?\d{1,3}\.\d{4,7}\b',
  );
  static final _routeEtaRegex = RegExp(
    r'\b\d+\s*(?:min|hr|hrs)\s*\(\s*\d+(?:\.\d+)?\s*(?:km|mi)\s*\)',
    caseSensitive: false,
  );
  static final _rxDosageRegex = RegExp(
    r'\b(?:\d+\s*mg|\d+\s*ml|rx|hemoglobin|wbc|rbc)\b',
    caseSensitive: false,
  );
  static final _billDueRegex = RegExp(
    r'(?:due\s*date|bill\s*(?:no|number)|gstin)\s*[:\-]?\s*([A-Za-z0-9/\-]{3,24})',
    caseSensitive: false,
  );
  static final _promoCodeRegex = RegExp(
    r'(?:code|coupon|promo)\s*[:\-]?\s*\b([A-Z0-9]{4,14})\b',
  );
  static final _marksheetRegex = RegExp(
    r'\b(?:sgpa|cgpa|semester|mark\s*sheet|statement\s+of\s+marks|grade\s*(?:sheet|card|report)|subject\s*code|marks\s*obtained|max\.?\s*marks|roll\s*no|hall\s*ticket)\b',
    caseSensitive: false,
  );
  static final _posterRegex = RegExp(
    r'\b(?:chief\s*guest|organized\s+by|presented\s+by|entry\s*fee|free\s+entry|register\s*now|save\s+the\s+date|hackathon|symposium|webinar|workshop|auditorium|invites\s+you)\b',
    caseSensitive: false,
  );
  static final _greetingRegex = RegExp(
    r'\b(?:happy\s+(?:birthday|anniversary|diwali|holi|new\s+year|christmas|easter|eid|pongal|navratri|onam|ganesh|rakhi)|good\s+(?:morning|night|evening|afternoon)|warm\s+wishes|best\s+wishes|stay\s+blessed|suprabhat)\b',
    caseSensitive: false,
  );
  static final _explicitPaymentRegex = RegExp(
    r'\b(?:upi\s*(?:id|ref(?:erence)?|transaction|txn)|utr|rrn|transaction\s*(?:id|no|ref)|txn\s*(?:id|no)|debited|credited|sent\s+to|money\s+(?:sent|received)|received\s+from|paid\s+(?:to|successfully)|payment\s+(?:successful|complete(?:d)?)|neft|imps|rtgs)\b',
    caseSensitive: false,
  );
  static final _qrRegex = RegExp(
    r'\b(?:qr\s*code|scan\s*(?:&|and|to)?\s*(?:pay|qr)|upi\s*qr|bharat\s*qr|merchant\s*qr|bar\s*code|barcode)\b',
    caseSensitive: false,
  );
  static final _timetableRegex = RegExp(
    r'\b(?:time\s*table|timetable|class\s*schedule|exam\s*schedule|weekly\s*schedule|semester\s*schedule|shift\s*roster|duty\s*roster|bus\s*schedule|train\s*schedule|lecture\s*hall)\b',
    caseSensitive: false,
  );
  static final _weekdayRegex = RegExp(
    r'\b(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday|mon|tue|wed|thu|fri|sat)\b',
    caseSensitive: false,
  );
  static final _timeSlotRegex = RegExp(
    r'\b(?:0?\d|1\d|2[0-3]):[0-5]\d\s*(?:-|to|–)\s*(?:0?\d|1\d|2[0-3]):[0-5]\d\b',
    caseSensitive: false,
  );
  static const _photoSubjectOnnxLabels = {
    'other',
    'camera',
    'gallery',
    'profile',
    'post',
    'feed',
    'streaming',
  };
  static final _statusBarTimeRegex = RegExp(r'\b(?:[01]?\d|2[0-3]):[0-5]\d\b');
  static final _statusBarSignalRegex = RegExp(
    r'(?:\b\d{1,3}%\b|\b(?:5G|4G|LTE|VoLTE|Wi-?Fi)\b|https?://)',
    caseSensitive: false,
  );

  /// Reads the image header bytes (<1 ms) to detect hardware camera EXIF tags.
  static Future<bool> hasCameraExifTags(Uint8List headerBytes) async {
    if (headerBytes.isEmpty) return false;
    try {
      final tags = await readExifFromBytes(headerBytes);
      if (tags.isEmpty) return false;
      return _cameraExifKeys.any(tags.containsKey);
    } catch (_) {
      return false;
    }
  }

  /// Runs ONNX MobileNetV4 visual pre-screen first, short-circuiting obvious
  /// non-screenshot photos before invoking ML Kit OCR for 25+ img/s throughput.
  Future<ClassificationResult> classifyImage(
    File imageFile, {
    Map<String, CategoryRule>? customRules,
    DateTime? now,
    Uint8List? preloadedBytes,
    bool isScreenshotPath = false,
  }) async {
    await AutoFilterConfirmationModel.load();
    await RustAiClassifier.instance.initialize();
    final onnxPred = await (preloadedBytes != null
        ? _onnx.predictBytes(preloadedBytes)
        : _onnx.predictFile(imageFile));

    if (!isScreenshotPath &&
        onnxPred != null &&
        const {'other', 'camera', 'gallery', 'profile'}
            .contains(onnxPred.screenLabel) &&
        onnxPred.flatUiRatio < 0.14 &&
        onnxPred.uiEdgeSharpness < 0.02) {
      return ClassificationResult(
        category: ScreenshotCategory.general.id,
        extractedText: '',
        ttl: const Duration(hours: 48),
        shouldAutoKeep: false,
        onnxScreenLabel: onnxPred.screenLabel,
        onnxScreenConfidence: onnxPred.screenConfidence,
        contentHash: onnxPred.contentDHash.isNotEmpty
            ? onnxPred.contentDHash
            : onnxPred.dHash,
        hasUiChrome: false,
        textLineCount: 0,
        confidence: 0.5,
        shouldStoreConfirmed: false,
      );
    }

    if (onnxPred != null &&
        onnxPred.flatUiRatio >= 0.92 &&
        onnxPred.uiEdgeSharpness < 0.03) {
      return ClassificationResult(
        category: ScreenshotCategory.blankCaptures.id,
        extractedText: '',
        ttl: Duration(hours: ScreenshotCategory.blankCaptures.defaultTtlHours),
        shouldAutoKeep: false,
        onnxScreenLabel: onnxPred.screenLabel,
        onnxScreenConfidence: onnxPred.screenConfidence,
        contentHash: onnxPred.contentDHash.isNotEmpty
            ? onnxPred.contentDHash
            : onnxPred.dHash,
        hasUiChrome: false,
        textLineCount: 0,
        confidence: 0.94,
        shouldStoreConfirmed: true,
      );
    }

    if (onnxPred != null &&
        onnxPred.screenConfidence >= 0.86 &&
        onnxPred.screenLabel == 'game') {
      return ClassificationResult(
        category: ScreenshotCategory.gaming.id,
        extractedText: '',
        ttl: Duration(hours: ScreenshotCategory.gaming.defaultTtlHours),
        shouldAutoKeep: false,
        onnxScreenLabel: onnxPred.screenLabel,
        onnxScreenConfidence: onnxPred.screenConfidence,
        contentHash: onnxPred.contentDHash.isNotEmpty
            ? onnxPred.contentDHash
            : onnxPred.dHash,
        hasUiChrome: true,
        textLineCount: 0,
        confidence: onnxPred.screenConfidence,
        shouldStoreConfirmed: true,
      );
    }

    final inputImage = InputImage.fromFile(imageFile);
    final recognizedText = await _recognizer.processImage(inputImage);

    final layout = _extractLayoutMetrics(recognizedText);
    final rawText = layout.sortedText.isNotEmpty
        ? layout.sortedText
        : recognizedText.text;
    final hasUiChrome = _detectSpatialUiChrome(recognizedText);
    final lineCount = rawText
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .length;

    final classified = classifyText(
      rawText,
      onnxScreenLabel: onnxPred?.screenLabel,
      onnxScreenConfidence: onnxPred?.screenConfidence ?? 0.0,
      flatUiRatio: onnxPred?.flatUiRatio ?? 0.0,
      uiEdgeSharpness: onnxPred?.uiEdgeSharpness ?? 0.0,
      paletteSparsity: onnxPred?.paletteSparsity ?? 0.0,
      topFraction: layout.topFraction,
      bottomFraction: layout.bottomFraction,
      chatAlternation: layout.chatAlternation,
      lineHeightVariance: layout.lineHeightVariance,
      textCoverage: layout.textCoverage,
      darkBgRatio: onnxPred?.darkBgRatio ?? 0.0,
      brightBgRatio: onnxPred?.brightBgRatio ?? 0.0,
      saturationMean: onnxPred?.saturationMean ?? 0.0,
      centerEdgeDensity: onnxPred?.centerEdgeDensity ?? 0.0,
      gridLineScore: onnxPred?.gridLineScore ?? 0.0,
      aspectRatioNorm: onnxPred?.aspectRatioNorm ?? 0.72,
      topBottomContrast: onnxPred?.topBottomBarContrast ?? 0.0,
      blockCountNorm: layout.blockCountNorm,
      leftAlignedRatio: layout.leftAlignedRatio,
      centerAlignedRatio: layout.centerAlignedRatio,
      numericBlockRatio: layout.numericBlockRatio,
      hasUiChrome: hasUiChrome,
      customRules: customRules,
      now: now,
    );

    final hash = onnxPred == null
        ? ''
        : (onnxPred.contentDHash.isNotEmpty
            ? onnxPred.contentDHash
            : onnxPred.dHash);
    return ClassificationResult(
      category: classified.category,
      extractedText: classified.extractedText,
      ttl: classified.ttl,
      shouldAutoKeep: classified.shouldAutoKeep,
      onnxScreenLabel: onnxPred?.screenLabel,
      onnxScreenConfidence: onnxPred?.screenConfidence ?? 0.0,
      contentHash: hash,
      hasUiChrome: hasUiChrome,
      textLineCount: lineCount,
      confidence: classified.confidence,
      shouldStoreConfirmed: classified.shouldStoreConfirmed,
    );
  }

  static ({
    String sortedText,
    double topFraction,
    double bottomFraction,
    double chatAlternation,
    double lineHeightVariance,
    double textCoverage,
    double blockCountNorm,
    double leftAlignedRatio,
    double centerAlignedRatio,
    double numericBlockRatio,
  }) _extractLayoutMetrics(RecognizedText recognizedText) {
    final blocks = recognizedText.blocks;
    if (blocks.isEmpty) {
      return (
        sortedText: recognizedText.text,
        topFraction: 0.0,
        bottomFraction: 0.0,
        chatAlternation: 0.0,
        lineHeightVariance: 0.0,
        textCoverage: 0.0,
        blockCountNorm: 0.0,
        leftAlignedRatio: 0.0,
        centerAlignedRatio: 0.0,
        numericBlockRatio: 0.0,
      );
    }

    var maxRight = 1.0;
    var maxBottom = 1.0;
    var totalArea = 0.0;
    for (final b in blocks) {
      maxRight = math.max(maxRight, b.boundingBox.right);
      maxBottom = math.max(maxBottom, b.boundingBox.bottom);
      totalArea += b.boundingBox.width.abs() * b.boundingBox.height.abs();
    }

    final sorted = List<TextBlock>.of(blocks)
      ..sort((a, b) {
        final dy = a.boundingBox.top - b.boundingBox.top;
        if (dy.abs() > 14.0) return dy.compareTo(0);
        return a.boundingBox.left.compareTo(b.boundingBox.left);
      });

    var topChars = 0;
    var bottomChars = 0;
    var totalChars = 0;
    var alternations = 0;
    var leftBlocks = 0;
    var centerBlocks = 0;
    var numericBlocks = 0;
    var nonEmptyBlocks = 0;
    String? prevSide;
    final heights = <double>[];

    for (final b in sorted) {
      final trimmed = b.text.trim();
      final len = trimmed.length;
      if (len == 0) continue;
      nonEmptyBlocks++;
      totalChars += len;
      final cy = (b.boundingBox.top + b.boundingBox.bottom) * 0.5 / maxBottom;
      if (cy <= 0.14) topChars += len;
      if (cy >= 0.86) bottomChars += len;

      final cx = (b.boundingBox.left + b.boundingBox.right) * 0.5 / maxRight;
      final side = cx < 0.42 ? 'L' : (cx > 0.58 ? 'R' : 'C');
      if (side == 'L') leftBlocks++;
      if (side == 'C') centerBlocks++;
      final digitCount = trimmed.codeUnits.where((c) => c >= 48 && c <= 57).length;
      if (digitCount * 2 >= len) numericBlocks++;
      if (side != 'C' && prevSide != null && prevSide != side) {
        alternations++;
      }
      if (side != 'C') prevSide = side;

      for (final line in b.lines) {
        heights.add(line.boundingBox.height.abs());
      }
    }

    var heightVarNorm = 0.0;
    if (heights.length >= 2) {
      final meanH = heights.reduce((a, b) => a + b) / heights.length;
      if (meanH > 1.0) {
        final variance = heights
                .map((h) => (h - meanH) * (h - meanH))
                .reduce((a, b) => a + b) /
            heights.length;
        heightVarNorm = (math.sqrt(variance) / meanH).clamp(0.0, 1.0);
      }
    }

    return (
      sortedText: sorted.map((b) => b.text).join('\n'),
      topFraction: totalChars == 0 ? 0.0 : topChars / totalChars,
      bottomFraction: totalChars == 0 ? 0.0 : bottomChars / totalChars,
      chatAlternation: sorted.length <= 1
          ? 0.0
          : (alternations / (sorted.length - 1)).clamp(0.0, 1.0),
      lineHeightVariance: heightVarNorm,
      textCoverage: (totalArea / (maxRight * maxBottom)).clamp(0.0, 1.0),
      blockCountNorm: (nonEmptyBlocks / 20.0).clamp(0.0, 1.0),
      leftAlignedRatio:
          nonEmptyBlocks == 0 ? 0.0 : (leftBlocks / nonEmptyBlocks).clamp(0.0, 1.0),
      centerAlignedRatio:
          nonEmptyBlocks == 0 ? 0.0 : (centerBlocks / nonEmptyBlocks).clamp(0.0, 1.0),
      numericBlockRatio:
          nonEmptyBlocks == 0 ? 0.0 : (numericBlocks / nonEmptyBlocks).clamp(0.0, 1.0),
    );
  }

  static bool _detectSpatialUiChrome(RecognizedText recognizedText) {
    if (recognizedText.blocks.isEmpty) {
      return detectUiChromeText(recognizedText.text);
    }

    double maxBottom = 0;
    for (final block in recognizedText.blocks) {
      maxBottom = math.max(maxBottom, block.boundingBox.bottom);
    }
    if (maxBottom <= 0) return detectUiChromeText(recognizedText.text);

    final topThreshold = maxBottom * 0.14;
    final topText = recognizedText.blocks
        .where((b) => b.boundingBox.top <= topThreshold)
        .map((b) => b.text)
        .join(' ');
    return detectUiChromeText(topText) ||
        detectUiChromeText(recognizedText.text);
  }

  /// Detects status-bar clock, battery %, network indicators, or browser URLs.
  static bool detectUiChromeText(String text) {
    if (text.trim().isEmpty) return false;
    final hasClock = _statusBarTimeRegex.hasMatch(text);
    final hasSignal = _statusBarSignalRegex.hasMatch(text);
    return (hasClock && hasSignal) || text.toLowerCase().contains('https://');
  }

  /// Stage 2: Fuses visual ONNX screen labels with OCR keywords & regexes,
  /// then confirms via the <5MB AutoFilterConfirmationModel.
  static ClassificationResult classifyText(
    String rawText, {
    String? onnxScreenLabel,
    double onnxScreenConfidence = 0.0,
    double flatUiRatio = 0.0,
    double uiEdgeSharpness = 0.0,
    double paletteSparsity = 0.0,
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
    List<String> imageLabels = const [],
    bool hasUiChrome = false,
    bool hasCameraExif = false,
    bool isScreenshotPathOrSubtype = true,
    Map<String, CategoryRule>? customRules,
    DateTime? now,
  }) {
    final lowerText = rawText.toLowerCase();

    // 1. Sensitive Identity Documents -> Protected (Never Auto-Expire)
    var protectedScore = _countMatches(
          lowerText,
          ClassificationKeywords.protectedKeywords,
        ) *
        4;
    for (final match in _aadhaarRegex.allMatches(rawText)) {
      final digits = match.group(0)!.replaceAll(RegExp(r'\s+'), '');
      if (RustAiClassifier.verhoeffValid(digits) ||
          lowerText.contains('aadhaar') ||
          lowerText.contains('uidai')) {
        protectedScore += 6;
        break;
      }
    }
    if (_panRegex.hasMatch(rawText)) protectedScore += 6;

    if (protectedScore >= 4) {
      return _buildResult(
        ScreenshotCategory.protected,
        rawText,
        onnxScreenLabel: onnxScreenLabel,
        onnxScreenConfidence: onnxScreenConfidence,
        imageLabels: imageLabels,
        hasUiChrome: hasUiChrome,
        hasCameraExif: hasCameraExif,
        isScreenshotPathOrSubtype: isScreenshotPathOrSubtype,
        customRules: customRules,
        forceAutoKeep: true,
        confidence: (protectedScore / 10).clamp(0.6, 1.0),
      );
    }

    // 2. Weighted scoring across specialized screenshot categories.
    var ephemeralScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.ephemeralKeywords,
      strongPhrases: const ['verification code', 'one time password'],
    );
    if (_otpCodeRegex.hasMatch(rawText)) ephemeralScore += 3;

    var qrScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.qrKeywords,
      strongPhrases: const [
        'qr code',
        'scan qr',
        'scan to pay',
        'scan & pay',
        'upi qr',
        'barcode',
      ],
    );
    if (_qrRegex.hasMatch(rawText)) qrScore += 5;
    if (imageLabels.any(
      (l) => ClassificationKeywords.qrLabels.any(l.toLowerCase().contains),
    )) {
      qrScore += 6;
    }

    var timetableScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.timetableKeywords,
      strongPhrases: const [
        'timetable',
        'time table',
        'class schedule',
        'exam schedule',
        'weekly schedule',
        'shift roster',
      ],
    );
    if (_timetableRegex.hasMatch(rawText)) timetableScore += 5;
    final distinctWeekdays = _weekdayRegex
        .allMatches(lowerText)
        .map((m) => m.group(0)!.substring(0, 3))
        .toSet()
        .length;
    if (distinctWeekdays >= 3) {
      timetableScore += 5;
    } else if (distinctWeekdays >= 1 && _timeSlotRegex.hasMatch(rawText)) {
      timetableScore += 5;
    }

    var paymentScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.paymentKeywords,
      strongPhrases: const [
        'transaction id',
        'upi id',
        'upi transaction',
        'upi ref',
        'payment successful',
        'paid to',
        'paid successfully',
        'sent to',
        'money received',
      ],
    );
    if (_currencyRegex.hasMatch(rawText) &&
        _explicitPaymentRegex.hasMatch(rawText)) {
      paymentScore += 3;
    }

    var ticketScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.ticketKeywords,
      strongPhrases: const [
        'boarding pass',
        'order confirmed',
        'tracking id',
        'pnr',
        'awb',
        'ride otp',
      ],
    );

    var formsScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.formsKeywords,
      strongPhrases: const [
        'docs.google.com/forms',
        'forms.gle',
        'your response has been recorded',
        'submit another response',
        'clear form',
        'google forms',
      ],
    );
    if (_googleFormUrlRegex.hasMatch(rawText)) formsScore += 4;
    if (_formRequiredFieldRegex.hasMatch(rawText)) formsScore += 3;
    final hasSubmitAndRequired =
        lowerText.contains('submit') && lowerText.contains('required');
    if (hasSubmitAndRequired) formsScore += 3;

    var notesScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.notesKeywords,
      strongPhrases: const ['checklist', 'key takeaways', 'meeting', 'lecture'],
    );
    final bulletMatches = _bulletLineRegex.allMatches(rawText).length;
    if (bulletMatches >= 2) notesScore += 3;
    final nonEmptyLines =
        rawText.split('\n').where((l) => l.trim().isNotEmpty).length;
    final wordCount =
        rawText.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    if (wordCount >= 25 && nonEmptyLines >= 5) notesScore += 2;
    if (_codeTokenRegex.hasMatch(rawText)) notesScore += 2;

    var socialScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.socialKeywords,
      strongPhrases: const ['whatsapp', 'instagram', 'retweet', 'unread messages'],
    );

    var wishlistScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.wishlistKeywords,
      strongPhrases: const ['add to cart', 'buy now', 'add to wishlist', 'm.r.p.'],
    );
    if (_starRatingRegex.hasMatch(rawText)) wishlistScore += 2;

    var mapsScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.mapsKeywords,
      strongPhrases: const [
        'google maps',
        'maps.google.com',
        'goo.gl/maps',
        'maps.app.goo.gl',
        'start navigation',
        'dropped pin',
        'pinned location',
      ],
    );
    if (_gpsCoordRegex.hasMatch(rawText)) mapsScore += 4;
    if (_routeEtaRegex.hasMatch(rawText)) mapsScore += 3;

    var medicalScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.medicalKeywords,
      strongPhrases: const [
        'prescription',
        'lab report',
        'pathology',
        'diagnostic',
        'blood test',
        'patient name',
      ],
    );
    if (_rxDosageRegex.hasMatch(rawText)) medicalScore += 3;

    var billsScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.billsKeywords,
      strongPhrases: const [
        'electricity bill',
        'water bill',
        'gas bill',
        'tax invoice',
        'retail invoice',
        'gst invoice',
        'gstin',
        'cgst',
        'sgst',
        'igst',
        'subtotal',
        'sub total',
        'grand total',
        'net payable',
        'bill no',
        'bill number',
        'invoice no',
        'invoice number',
        'due date',
        'amount due',
        'utility bill',
      ],
    );
    if (_billDueRegex.hasMatch(rawText)) billsScore += 4;
    if ((lowerText.contains('cgst') || lowerText.contains('sgst')) &&
        _currencyRegex.hasMatch(rawText)) {
      billsScore += 4;
    }
    if ((lowerText.contains('subtotal') ||
            lowerText.contains('sub total') ||
            lowerText.contains('grand total')) &&
        _currencyRegex.hasMatch(rawText)) {
      billsScore += 4;
    }

    var reportsScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.reportsKeywords,
      strongPhrases: const [
        'bank statement',
        'account statement',
        'balance sheet',
        'scorecard',
        'mark sheet',
        'marksheet',
        'statement of marks',
        'semester',
        'subject code',
        'analytics',
        'annual report',
      ],
    );
    if (_marksheetRegex.hasMatch(rawText)) reportsScore += 5;

    var greetingsScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.greetingsKeywords,
      strongPhrases: const [
        'good morning',
        'good night',
        'happy birthday',
        'happy anniversary',
        'happy diwali',
        'happy holi',
        'happy new year',
        'best wishes',
      ],
    );
    if (_greetingRegex.hasMatch(rawText)) greetingsScore += 5;

    var postersScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.postersKeywords,
      strongPhrases: const [
        'register now',
        'workshop',
        'webinar',
        'hackathon',
        'symposium',
        'chief guest',
        'entry fee',
        'organized by',
        'venue',
      ],
    );
    if (_posterRegex.hasMatch(rawText)) postersScore += 4;

    var careerScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.careerKeywords,
      strongPhrases: const [
        'apply now',
        'job id',
        'application submitted',
        'offer letter',
        'interview',
        'shortlisted',
      ],
    );

    var couponsScore = _scoreKeywords(
      lowerText,
      ClassificationKeywords.couponsKeywords,
      strongPhrases: const [
        'promo code',
        'coupon code',
        'use code',
        'apply code',
        'valid till',
      ],
    );
    if (_promoCodeRegex.hasMatch(rawText)) couponsScore += 3;

    // Fuse ONNX visual screen class prediction when available.
    if (onnxScreenLabel != null) {
      final boost = onnxScreenConfidence >= 0.45 ? 4 : 2;
      switch (onnxScreenLabel) {
        case 'finances':
          if (qrScore >= 4) {
            qrScore += boost;
          } else if (reportsScore >= 3) {
            reportsScore += boost;
          } else if (billsScore > 0) {
            billsScore += boost;
          } else if (postersScore >= 3 || greetingsScore >= 3) {
            // Do not misclassify marksheets, event posters, or greetings as payments.
          } else if (_explicitPaymentRegex.hasMatch(rawText) ||
              (_currencyRegex.hasMatch(rawText) && paymentScore >= 2)) {
            // Only boost Payment when OCR confirms actual financial/transfer text.
            paymentScore += boost;
          }
        case 'notes':
        case 'reading':
          if (timetableScore >= 4) {
            timetableScore += boost;
          } else {
            notesScore += boost;
          }
        case 'excel':
          if (timetableScore >= 4) {
            timetableScore += boost;
          } else if (reportsScore > 0) {
            reportsScore += boost;
          } else {
            notesScore += boost;
          }
        case 'maps':
          mapsScore += boost;
        case 'shopping':
          // Disambiguate pre-purchase browsing (wishlist) vs confirmed order (ticket).
          if (ticketScore > 0 || lowerText.contains('order confirmed')) {
            ticketScore += boost;
          } else {
            wishlistScore += boost;
          }
        case 'calendar':
          if (timetableScore >= 3 || _timeSlotRegex.hasMatch(rawText)) {
            timetableScore += boost;
          } else {
            ticketScore += (boost - 1).clamp(2, 4);
          }
        case 'food':
          ticketScore += (boost - 1).clamp(2, 4);
        case 'message-chat':
        case 'message-list':
        case 'comments':
        case 'feed':
        case 'post':
        case 'profile':
          if (greetingsScore >= 3) {
            greetingsScore += boost;
          } else if (postersScore >= 3) {
            postersScore += boost;
          } else {
            socialScore += boost;
          }
      }
    }

    // Disambiguate marksheets ("Credited", "Total"), QR scan pages ("UPI QR"), and posters from payments.
    final hasExplicitPayment = _explicitPaymentRegex.hasMatch(rawText);
    if ((reportsScore >= 4 || postersScore >= 4 || qrScore >= 4) &&
        !lowerText.contains('paid successfully') &&
        !lowerText.contains('payment successful') &&
        !lowerText.contains('transaction id') &&
        !lowerText.contains('utr') &&
        !lowerText.contains('debited')) {
      if (!hasExplicitPayment) {
        paymentScore = math.max(0, paymentScore - 4);
      } else if (postersScore >= 5) {
        postersScore += 3;
        paymentScore = math.max(0, paymentScore - 2);
      } else if (qrScore >= 4) {
        qrScore += 3;
        paymentScore = math.max(0, paymentScore - 3);
      }
    }

    final maxScore = [
      ephemeralScore,
      qrScore,
      paymentScore,
      billsScore,
      medicalScore,
      reportsScore,
      timetableScore,
      postersScore,
      greetingsScore,
      ticketScore,
      formsScore,
      notesScore,
      socialScore,
      wishlistScore,
      careerScore,
      couponsScore,
      mapsScore,
    ].reduce(math.max);

    late ScreenshotCategory candidate;
    late double baseConfidence;
    Duration? overrideTtl;

    if (maxScore < 2) {
      candidate = ScreenshotCategory.general;
      baseConfidence = 0.5;
    } else {
      baseConfidence = (maxScore / 8).clamp(0.5, 1.0);
      final ranked = <(ScreenshotCategory, int)>[
        (ScreenshotCategory.medical, medicalScore),
        (ScreenshotCategory.qr, qrScore),
        (ScreenshotCategory.ephemeral, ephemeralScore),
        (ScreenshotCategory.timetable, timetableScore),
        (ScreenshotCategory.bills, billsScore),
        (ScreenshotCategory.reports, reportsScore),
        (ScreenshotCategory.posters, postersScore),
        (ScreenshotCategory.payment, paymentScore),
        (ScreenshotCategory.forms, formsScore),
        (ScreenshotCategory.maps, mapsScore),
        (ScreenshotCategory.coupons, couponsScore),
        (ScreenshotCategory.career, careerScore),
        (ScreenshotCategory.ticket, ticketScore),
        (ScreenshotCategory.greetings, greetingsScore),
        (ScreenshotCategory.wishlist, wishlistScore),
        (ScreenshotCategory.notes, notesScore),
        (ScreenshotCategory.social, socialScore),
      ];
      candidate = ranked.firstWhere((e) => e.$2 == maxScore).$1;
      if (candidate == ScreenshotCategory.ticket) {
        final referenceNow = now ?? DateTime.now();
        final eventDate = extractFutureDate(rawText, now: referenceNow);
        overrideTtl =
            eventDate?.add(const Duration(hours: 24)).difference(referenceNow);
      }
    }

    // Refine or classify via our custom quantized Rust 39-class AI model.
    final rustPred = RustAiClassifier.instance.predict(
      text: rawText,
      onnxLabel: onnxScreenLabel ?? '',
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
    const specializedRustCategories = <String>{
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
    };
    const protectedLegacyBuckets = <String>{
      'protected',
      'medical',
      'qr',
      'payment',
      'bills',
    };
    final trimmedLen = rawText.trim().length;
    if (trimmedLen < 10 &&
        (flatUiRatio > 0.78 || paletteSparsity > 0.80) &&
        (rustPred?.categoryId == 'blank_captures' ||
            (trimmedLen == 0 && flatUiRatio > 0.85))) {
      candidate = ScreenshotCategory.blankCaptures;
      baseConfidence = math.max(baseConfidence, rustPred?.confidence ?? 0.90);
    } else if (rustPred != null && rustPred.categoryId != 'general') {
      final hasVisualContext =
          flatUiRatio > 0.0 || uiEdgeSharpness > 0.0 || paletteSparsity > 0.0;
      final promoThreshold = hasVisualContext ? 0.45 : 0.65;
      if (candidate == ScreenshotCategory.general) {
        if (rustPred.confidence >= promoThreshold) {
          candidate = ScreenshotCategory.fromId(rustPred.categoryId);
          baseConfidence = math.max(baseConfidence, rustPred.confidence);
        }
      } else if ((specializedRustCategories.contains(rustPred.categoryId) ||
              (rustPred.categoryId == 'social' && chatAlternation >= 0.45)) &&
          rustPred.confidence >= 0.28 &&
          !protectedLegacyBuckets.contains(candidate.id) &&
          !(candidate == ScreenshotCategory.ephemeral &&
              _otpCodeRegex.hasMatch(rawText)) &&
          !(candidate == ScreenshotCategory.ticket &&
              (rawText.toLowerCase().contains('pnr') ||
                  rawText.toLowerCase().contains('boarding pass') ||
                  rawText.toLowerCase().contains('tracking id') ||
                  rawText.toLowerCase().contains('awb')))) {
        candidate = ScreenshotCategory.fromId(rustPred.categoryId);
        baseConfidence = math.max(baseConfidence, rustPred.confidence);
      }
    }

    final confirmed = AutoFilterConfirmationModel.instance.evaluate(
      candidateCategory: candidate.id,
      rawText: rawText,
      baseConfidence: baseConfidence,
      hasCameraExif: hasCameraExif,
      isScreenshotPathOrSubtype: isScreenshotPathOrSubtype,
      hasUiChrome: hasUiChrome,
      onnxScreenLabel: onnxScreenLabel,
      onnxScreenConfidence: onnxScreenConfidence,
      flatUiRatio: flatUiRatio,
      uiEdgeSharpness: uiEdgeSharpness,
      paletteSparsity: paletteSparsity,
      imageLabels: imageLabels,
    );

    final finalCategory = ScreenshotCategory.fromId(confirmed.confirmedCategory);
    final selectiveKeep = confirmed.shouldStore &&
        (rustPred == null ||
            rustPred.categoryId == 'general' ||
            !rustPred.isOod ||
            confirmed.categoryConfidence >= 0.72);
    return _buildResult(
      finalCategory,
      rawText,
      onnxScreenLabel: onnxScreenLabel,
      onnxScreenConfidence: onnxScreenConfidence,
      imageLabels: imageLabels,
      hasUiChrome: hasUiChrome,
      hasCameraExif: hasCameraExif,
      isScreenshotPathOrSubtype: isScreenshotPathOrSubtype,
      customRules: customRules,
      overrideTtl: finalCategory == candidate ? overrideTtl : null,
      confidence: confirmed.categoryConfidence,
      shouldStoreConfirmed: selectiveKeep,
    );
  }

  static final RegExp _singleWordToken = RegExp(r'^[a-z0-9]+$');
  static final Map<String, RegExp> _wordRegexCache = {};

  static int _scoreKeywords(
    String lowerText,
    List<String> keywords, {
    List<String> strongPhrases = const [],
  }) {
    var score = 0;
    for (final kw in keywords) {
      final matched = _singleWordToken.hasMatch(kw)
          ? (_wordRegexCache[kw] ??=
                  RegExp(r'\b' + RegExp.escape(kw) + r'\b'))
              .hasMatch(lowerText)
          : lowerText.contains(kw);
      if (matched) {
        score += strongPhrases.contains(kw) ? 3 : 2;
      }
    }
    return score;
  }

  static ClassificationResult _buildResult(
    ScreenshotCategory category,
    String rawText, {
    String? onnxScreenLabel,
    double onnxScreenConfidence = 0.0,
    List<String> imageLabels = const [],
    bool hasUiChrome = false,
    bool hasCameraExif = false,
    bool isScreenshotPathOrSubtype = true,
    Map<String, CategoryRule>? customRules,
    Duration? overrideTtl,
    bool forceAutoKeep = false,
    double confidence = 0.7,
    bool shouldStoreConfirmed = true,
  }) {
    final safeText = _maskAadhaarDigits(rawText);
    final rule = customRules?[category.id];
    final autoKeep = forceAutoKeep ||
        (rule?.autoKeep ?? (category == ScreenshotCategory.medical));
    if (autoKeep) {
      return ClassificationResult(
        category: category.id,
        extractedText: safeText,
        ttl: null,
        shouldAutoKeep: true,
        confidence: confidence,
        shouldStoreConfirmed: shouldStoreConfirmed,
      );
    }

    final ttlHours = rule?.defaultTtlHours ?? category.defaultTtlHours;
    final ttl = overrideTtl ??
        (ttlHours > 0 ? Duration(hours: ttlHours) : const Duration(hours: 48));

    return ClassificationResult(
      category: category.id,
      extractedText: safeText,
      ttl: ttl,
      shouldAutoKeep: false,
      confidence: confidence,
      shouldStoreConfirmed: shouldStoreConfirmed,
    );
  }

  static String _maskAadhaarDigits(String text) {
    return text.replaceAllMapped(_aadhaarRegex, (m) {
      final raw = m.group(0)!;
      final digits = raw.replaceAll(RegExp(r'\s+'), '');
      if (RustAiClassifier.verhoeffValid(digits)) {
        return 'XXXX XXXX ${digits.substring(8)}';
      }
      return raw;
    });
  }

  /// Extracts the first future date (YYYY-MM-DD or DD/MM/YYYY) within 180 days.
  static DateTime? extractFutureDate(String text, {required DateTime now}) {
    final isoRegex = RegExp(r'\b(20\d{2})[-/](\d{1,2})[-/](\d{1,2})\b');
    for (final match in isoRegex.allMatches(text)) {
      final parsed = _tryBuildFutureDate(
        int.parse(match.group(1)!),
        int.parse(match.group(2)!),
        int.parse(match.group(3)!),
        now,
      );
      if (parsed != null) return parsed;
    }

    final dmyRegex = RegExp(r'\b(\d{1,2})[-/](\d{1,2})[-/](20\d{2})\b');
    for (final match in dmyRegex.allMatches(text)) {
      final parsed = _tryBuildFutureDate(
        int.parse(match.group(3)!),
        int.parse(match.group(2)!),
        int.parse(match.group(1)!),
        now,
      );
      if (parsed != null) return parsed;
    }
    return null;
  }

  static DateTime? _tryBuildFutureDate(
    int year,
    int month,
    int day,
    DateTime now,
  ) {
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final candidate = DateTime(year, month, day, 23, 59);
    final maxDate = now.add(const Duration(days: 180));
    if (candidate.isAfter(now) && candidate.isBefore(maxDate)) {
      return candidate;
    }
    return null;
  }

  /// Flags rapid consecutive screenshots of identical dimensions within 5 seconds.
  static bool isBurstDuplicate({
    required DateTime previousCapturedAt,
    required int previousWidth,
    required int previousHeight,
    required DateTime currentCapturedAt,
    required int currentWidth,
    required int currentHeight,
  }) {
    if (previousWidth != currentWidth || previousHeight != currentHeight) {
      return false;
    }
    final diffSeconds =
        currentCapturedAt.difference(previousCapturedAt).inSeconds.abs();
    return diffSeconds <= 5;
  }

  /// Stage 1: Hybrid Photo vs. Screenshot likelihood in [0.0, 1.0].
  static double scoreScreenshotLikelihood({
    String? relativePath,
    String? title,
    int width = 0,
    int height = 0,
    int subtype = 0,
    bool hasCameraExif = false,
    String? onnxScreenLabel,
    double onnxScreenConfidence = 0.0,
    List<String> imageLabels = const [],
    String ocrText = '',
    bool hasUiChrome = false,
    int textLineCount = 0,
  }) {
    var score = 0.0;

    // 1. OS & Path signals.
    if ((subtype & 4) != 0) score += 0.95;

    final pathLower = (relativePath ?? '').toLowerCase();
    final titleLower = (title ?? '').toLowerCase();
    final isScreenshotPath = pathLower.contains('screenshot') ||
        titleLower.contains('screenshot') ||
        titleLower.startsWith('screen_shot') ||
        titleLower.startsWith('screen-shot') ||
        titleLower.startsWith('screencapture');
    if (isScreenshotPath) {
      score += 0.85;
    }

    // Hardware camera EXIF outside Screenshots folders strongly indicates camera photo.
    if (hasCameraExif && !isScreenshotPath) {
      score -= 0.90;
    }

    final isCameraPrefix = titleLower.startsWith('img_') ||
        titleLower.startsWith('dsc_') ||
        titleLower.startsWith('pxl_') ||
        titleLower.startsWith('mvimg_');
    final isCameraExt = titleLower.endsWith('.jpg') ||
        titleLower.endsWith('.jpeg') ||
        titleLower.endsWith('.heic');
    if ((isCameraPrefix && isCameraExt) ||
        (pathLower.contains('dcim/camera') && isCameraExt)) {
      score -= 0.55;
    }

    final isSharedGreetingOrPoster = !hasCameraExif &&
        isWhatsAppGreetingOrPoster(
          ocrText,
          relativePath: relativePath,
          title: title,
        );

    // 2. ONNX visual phone-screen classifier signal (primary visual gate).
    if (onnxScreenLabel != null) {
      final conf = onnxScreenConfidence > 0 ? onnxScreenConfidence : 0.7;
      if (onnxScreenLabel == 'other') {
        if (!isSharedGreetingOrPoster) {
          score -= (0.70 * conf).clamp(0.35, 0.75);
        }
      } else {
        score += (0.65 * conf).clamp(0.45, 0.70);
      }
    }

    // 3. Display resolution & format signals.
    if (width > 0 && height > 0) {
      final minSide = math.min(width, height);
      final maxSide = math.max(width, height);
      if (minSide >= 480 && (maxSide / minSide) >= 1.6) {
        score += 0.25;
      }
      if (_standardScreenWidths.contains(minSide)) {
        score += 0.15;
      }
    }
    if (titleLower.endsWith('.png') || titleLower.endsWith('.webp')) {
      score += 0.20;
    }

    // 4. OCR UI-chrome & text density signals.
    if (hasUiChrome || detectUiChromeText(ocrText)) {
      score += 0.30;
    }
    final trimmedLen = ocrText.trim().length;
    final effectiveLines = textLineCount > 0
        ? textLineCount
        : ocrText.split('\n').where((l) => l.trim().isNotEmpty).length;
    if (effectiveLines >= 4 || trimmedLen >= 35) {
      score += 0.25;
    }

    // 5. WhatsApp non-EXIF greeting wishes & event poster graphics.
    if (isSharedGreetingOrPoster) {
      score += 0.65;
    }

    // Legacy optional label fallback for tests/callers passing labels directly.
    if (imageLabels.any((l) => l.toLowerCase().contains('screenshot'))) {
      score += 0.30;
    }

    // 6. Strict filter: leave simple no-text photos of people or subjects out of the list.
    final alnumCount = ocrText.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').length;
    final hasExplicitQrOrScreenshotLabel = imageLabels.any((l) {
      final lower = l.toLowerCase();
      return lower.contains('qr code') ||
          lower.contains('barcode') ||
          lower.contains('screenshot');
    });
    if (alnumCount < 8 && !hasExplicitQrOrScreenshotLabel) {
      final isUiScreenVisual = onnxScreenLabel != null &&
          !_photoSubjectOnnxLabels.contains(onnxScreenLabel);
      if (!isUiScreenVisual &&
          (onnxScreenLabel != null ||
              (!isScreenshotPath &&
                  (subtype & 4) == 0 &&
                  !titleLower.endsWith('.png')))) {
        return math.min(score.clamp(0.0, 1.0), 0.25);
      }
    }

    return score.clamp(0.0, 1.0);
  }

  /// Returns true when the weighted screenshot likelihood meets the 0.55 threshold.
  static bool isLikelyScreenshot({
    String? relativePath,
    String? title,
    int width = 0,
    int height = 0,
    int subtype = 0,
    bool hasCameraExif = false,
    String? onnxScreenLabel,
    double onnxScreenConfidence = 0.0,
    List<String> imageLabels = const [],
    String ocrText = '',
    bool hasUiChrome = false,
    int textLineCount = 0,
  }) {
    return scoreScreenshotLikelihood(
          relativePath: relativePath,
          title: title,
          width: width,
          height: height,
          subtype: subtype,
          hasCameraExif: hasCameraExif,
          onnxScreenLabel: onnxScreenLabel,
          onnxScreenConfidence: onnxScreenConfidence,
          imageLabels: imageLabels,
          ocrText: ocrText,
          hasUiChrome: hasUiChrome,
          textLineCount: textLineCount,
        ) >=
        0.55;
  }

  /// Extracts currency amount and merchant/payee from payment screenshot OCR text.
  static ({String? amount, String? merchant}) extractPaymentDetails(
    String ocrText,
  ) {
    if (ocrText.trim().isEmpty) return (amount: null, merchant: null);

    final amountMatch = _currencyRegex.firstMatch(ocrText);

    final merchantRegex = RegExp(
      r'(?:paid to|sent to|payment to|merchant|to)\s*[:\-]?\s*\n?\s*([A-Za-z0-9 &._-]{2,32})',
      caseSensitive: false,
    );
    String? merchant;
    for (final match in merchantRegex.allMatches(ocrText)) {
      final candidate = match.group(1)?.split('\n').first.trim();
      if (candidate != null &&
          candidate.length >= 2 &&
          candidate.toLowerCase() != 'pay' &&
          candidate.toLowerCase() != 'your') {
        merchant = candidate;
        break;
      }
    }

    return (amount: amountMatch?.group(0)?.trim(), merchant: merchant);
  }

  /// Extracts GPS coordinates or route ETA/distance from Maps screenshots.
  static ({String? coordinates, String? routeEta}) extractLocationDetails(
    String ocrText,
  ) {
    if (ocrText.trim().isEmpty) return (coordinates: null, routeEta: null);
    final coords = _gpsCoordRegex.firstMatch(ocrText)?.group(0)?.trim();
    final eta = _routeEtaRegex.firstMatch(ocrText)?.group(0)?.trim();
    return (coordinates: coords, routeEta: eta);
  }

  /// Detects non-camera WhatsApp greeting/wish graphics or event posters via OCR/path cues.
  static bool isWhatsAppGreetingOrPoster(
    String ocrText, {
    String? relativePath,
    String? title,
  }) {
    final lowerText = ocrText.toLowerCase();
    final hasGreeting = _greetingRegex.hasMatch(ocrText) ||
        ClassificationKeywords.greetingsKeywords.any(lowerText.contains);
    final hasPoster = _posterRegex.hasMatch(ocrText) ||
        _scoreKeywords(lowerText, ClassificationKeywords.postersKeywords) >= 4;
    if (!hasGreeting && !hasPoster) return false;

    final pathLower = (relativePath ?? '').toLowerCase();
    final titleLower = (title ?? '').toLowerCase();
    final isSharedGraphic = pathLower.contains('whatsapp') ||
        pathLower.contains('telegram') ||
        pathLower.contains('download') ||
        titleLower.contains('-wa') ||
        ocrText.trim().length >= 10;
    return isSharedGraphic;
  }

  /// Extracts a concise 1-line summary for Bills, Medical, Reports, Coupons, Career, Greetings, or Posters.
  static String? extractDocumentHighlight(String category, String ocrText) {
    if (ocrText.trim().isEmpty) return null;
    if (category == ScreenshotCategory.bills.id) {
      final amt = _currencyRegex.firstMatch(ocrText)?.group(0)?.trim();
      final due = _billDueRegex.firstMatch(ocrText)?.group(0)?.trim();
      final parts = [?amt, ?due];
      return parts.isEmpty ? null : parts.join(' • ');
    }
    if (category == ScreenshotCategory.coupons.id) {
      final code = _promoCodeRegex.firstMatch(ocrText)?.group(1)?.trim();
      return code == null ? null : 'Code: $code';
    }
    if (category == ScreenshotCategory.medical.id ||
        category == ScreenshotCategory.reports.id ||
        category == ScreenshotCategory.timetable.id ||
        category == ScreenshotCategory.qr.id ||
        category == ScreenshotCategory.career.id ||
        category == ScreenshotCategory.greetings.id ||
        category == ScreenshotCategory.posters.id) {
      final lines = ocrText
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.length >= 4)
          .take(2)
          .toList();
      return lines.isEmpty ? null : lines.join(' • ');
    }
    return null;
  }

  static int _countMatches(String source, List<String> keywords) {
    var count = 0;
    for (final kw in keywords) {
      if (source.contains(kw)) count++;
    }
    return count;
  }

  /// Groups active screenshots into duplicate clusters in O(N) using 4-band LSH on 64-bit
  /// dHashes (Hamming distance <= 4) plus exact byte-size + OCR fallback for legacy rows.
  static List<DuplicateCluster> findDuplicateClusters(
    List<ScreenshotSummary> items, {
    int maxHammingDistance = 4,
  }) {
    if (items.length < 2) return const [];

    final parsedHashes = <({int hi, int lo})?>[
      for (final item in items) _parseHex64(item.contentHash),
    ];

    // 4-band 16-bit LSH index guarantees zero missed matches for Hamming <= 3
    // and near-100% recall at Hamming <= 4 in linear O(N) time.
    final bands = List.generate(4, (_) => <int, List<int>>{});
    final legacyBuckets = <String, List<int>>{};

    for (var i = 0; i < items.length; i++) {
      final h = parsedHashes[i];
      if (h != null) {
        bands[0].putIfAbsent((h.hi >> 16) & 0xFFFF, () => []).add(i);
        bands[1].putIfAbsent(h.hi & 0xFFFF, () => []).add(i);
        bands[2].putIfAbsent((h.lo >> 16) & 0xFFFF, () => []).add(i);
        bands[3].putIfAbsent(h.lo & 0xFFFF, () => []).add(i);
      } else {
        final item = items[i];
        final previewKey = item.ocrPreview.trim().toLowerCase();
        if (item.fileSizeBytes > 0 && previewKey.length >= 12) {
          final bucketKey = '${item.fileSizeBytes}|$previewKey';
          legacyBuckets.putIfAbsent(bucketKey, () => []).add(i);
        }
      }
    }

    final visited = List<bool>.filled(items.length, false);
    final clusters = <DuplicateCluster>[];

    for (var i = 0; i < items.length; i++) {
      if (visited[i]) continue;
      final hashA = parsedHashes[i];
      final groupIndices = <int>[i];
      var exactHashMatch = false;

      if (hashA != null) {
        final bKeys = [
          (hashA.hi >> 16) & 0xFFFF,
          hashA.hi & 0xFFFF,
          (hashA.lo >> 16) & 0xFFFF,
          hashA.lo & 0xFFFF,
        ];
        final candidates = <int>{};
        for (var b = 0; b < 4; b++) {
          final list = bands[b][bKeys[b]];
          if (list != null) candidates.addAll(list);
        }

        for (final j in candidates) {
          if (j <= i || visited[j]) continue;
          final hashB = parsedHashes[j]!;
          final dist = _hammingDistance64(hashA.hi, hashA.lo, hashB.hi, hashB.lo);
          if (dist <= maxHammingDistance) {
            if (dist == 0) exactHashMatch = true;
            groupIndices.add(j);
          }
        }
      } else {
        final item = items[i];
        final previewKey = item.ocrPreview.trim().toLowerCase();
        if (item.fileSizeBytes > 0 && previewKey.length >= 12) {
          final bucket = legacyBuckets['${item.fileSizeBytes}|$previewKey'];
          if (bucket != null) {
            for (final j in bucket) {
              if (j != i && !visited[j]) {
                groupIndices.add(j);
              }
            }
          }
        }
      }

      if (groupIndices.length < 2) continue;

      for (final idx in groupIndices) {
        visited[idx] = true;
      }

      final members = [for (final idx in groupIndices) items[idx]]
        ..sort((a, b) {
          // Prioritize protected/kept items first, then oldest original capture.
          final aKept = a.status == ScreenshotStatus.kept ? 0 : 1;
          final bKept = b.status == ScreenshotStatus.kept ? 0 : 1;
          if (aKept != bKept) return aKept.compareTo(bKept);
          return b.capturedAt.compareTo(a.capturedAt);
        });

      final reason = hashA != null
          ? (exactHashMatch ? 'Exact visual match' : 'Near-identical screen')
          : 'Same size & OCR text';

      clusters.add(
        DuplicateCluster(
          keeper: members.first,
          copies: members.sublist(1),
          reason: reason,
        ),
      );
    }

    clusters.sort((a, b) => b.reclaimableBytes.compareTo(a.reclaimableBytes));
    return clusters;
  }

  static ({int hi, int lo})? _parseHex64(String hex) {
    if (hex.length != 16) return null;
    final hi = int.tryParse(hex.substring(0, 8), radix: 16);
    final lo = int.tryParse(hex.substring(8, 16), radix: 16);
    if (hi == null || lo == null) return null;
    return (hi: hi, lo: lo);
  }

  static int _hammingDistance64(int hiA, int loA, int hiB, int loB) {
    return _popCount32((hiA ^ hiB) & 0xFFFFFFFF) +
        _popCount32((loA ^ loB) & 0xFFFFFFFF);
  }

  static int _popCount32(int v) {
    var x = v;
    x = x - ((x >> 1) & 0x55555555);
    x = (x & 0x33333333) + ((x >> 2) & 0x33333333);
    x = (x + (x >> 4)) & 0x0F0F0F0F;
    return ((x * 0x01010101) & 0xFFFFFFFF) >> 24;
  }

  void dispose() {
    _textRecognizer?.close();
    _screenClassifier?.dispose();
  }
}
