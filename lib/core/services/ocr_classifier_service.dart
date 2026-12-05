import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:exif/exif.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../constants/classification_rules.dart';
import '../database/app_database.dart';
import 'onnx_screen_classifier.dart';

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
    r'\b(?:upi(?:\s*id)?|utr|rrn|transaction\s*id|txn\s*id|debited|paid\s+(?:to|successfully)|payment\s+successful|gpay|google\s*pay|phonepe|paytm|bhim|razorpay|neft|imps|rtgs)\b',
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

  /// Runs ML Kit OCR and ONNX MobileNetV4 phone-screen classifier in parallel.
  Future<ClassificationResult> classifyImage(
    File imageFile, {
    Map<String, CategoryRule>? customRules,
    DateTime? now,
    Uint8List? preloadedBytes,
  }) async {
    final inputImage = InputImage.fromFile(imageFile);

    final ocrFuture = _recognizer.processImage(inputImage);
    final onnxFuture = preloadedBytes != null
        ? _onnx.predictBytes(preloadedBytes)
        : _onnx.predictFile(imageFile);

    final results = await Future.wait<dynamic>([ocrFuture, onnxFuture]);
    final recognizedText = results[0] as RecognizedText;
    final onnxPred = results[1] as OnnxScreenPrediction?;

    final rawText = recognizedText.text;
    final hasUiChrome = _detectSpatialUiChrome(recognizedText);
    final lineCount = rawText
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .length;

    final classified = classifyText(
      rawText,
      onnxScreenLabel: onnxPred?.screenLabel,
      onnxScreenConfidence: onnxPred?.screenConfidence ?? 0.0,
      customRules: customRules,
      now: now,
    );

    final hash = onnxPred?.dHash ?? '';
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

  /// Stage 2: Fuses visual ONNX screen labels with OCR keywords & regexes.
  static ClassificationResult classifyText(
    String rawText, {
    String? onnxScreenLabel,
    double onnxScreenConfidence = 0.0,
    List<String> imageLabels = const [],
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
    if (_aadhaarRegex.hasMatch(rawText)) protectedScore += 6;
    if (_panRegex.hasMatch(rawText)) protectedScore += 6;

    if (protectedScore >= 4) {
      return _buildResult(
        ScreenshotCategory.protected,
        rawText,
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
        'payment successful',
        'paid to',
        'paid successfully',
      ],
    );
    if (_currencyRegex.hasMatch(rawText) &&
        (lowerText.contains('paid') ||
            lowerText.contains('upi') ||
            lowerText.contains('debited') ||
            lowerText.contains('credited') ||
            lowerText.contains('total') ||
            lowerText.contains('bank'))) {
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
        'gstin',
        'due date',
        'amount due',
        'utility bill',
      ],
    );
    if (_billDueRegex.hasMatch(rawText)) billsScore += 3;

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
          } else {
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

    if (maxScore < 2) {
      return _buildResult(
        ScreenshotCategory.general,
        rawText,
        customRules: customRules,
        confidence: 0.5,
      );
    }

    final confidence = (maxScore / 8).clamp(0.5, 1.0);

    if (medicalScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.medical,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    if (qrScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.qr,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    if (ephemeralScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.ephemeral,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    if (timetableScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.timetable,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    if (billsScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.bills,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    if (reportsScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.reports,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    if (postersScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.posters,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    if (paymentScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.payment,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    if (formsScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.forms,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    if (mapsScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.maps,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    if (couponsScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.coupons,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    if (careerScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.career,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    if (ticketScore == maxScore) {
      final referenceNow = now ?? DateTime.now();
      final eventDate = extractFutureDate(rawText, now: referenceNow);
      final eventTtl =
          eventDate?.add(const Duration(hours: 24)).difference(referenceNow);
      return _buildResult(
        ScreenshotCategory.ticket,
        rawText,
        customRules: customRules,
        overrideTtl: eventTtl,
        confidence: confidence,
      );
    }

    if (greetingsScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.greetings,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    if (wishlistScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.wishlist,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    if (notesScore == maxScore) {
      return _buildResult(
        ScreenshotCategory.notes,
        rawText,
        customRules: customRules,
        confidence: confidence,
      );
    }

    return _buildResult(
      ScreenshotCategory.social,
      rawText,
      customRules: customRules,
      confidence: confidence,
    );
  }

  static int _scoreKeywords(
    String lowerText,
    List<String> keywords, {
    List<String> strongPhrases = const [],
  }) {
    var score = 0;
    for (final kw in keywords) {
      if (lowerText.contains(kw)) {
        score += strongPhrases.contains(kw) ? 3 : 2;
      }
    }
    return score;
  }

  static ClassificationResult _buildResult(
    ScreenshotCategory category,
    String rawText, {
    Map<String, CategoryRule>? customRules,
    Duration? overrideTtl,
    bool forceAutoKeep = false,
    double confidence = 0.7,
  }) {
    final rule = customRules?[category.id];
    final autoKeep = forceAutoKeep ||
        (rule?.autoKeep ?? (category == ScreenshotCategory.medical));
    if (autoKeep) {
      return ClassificationResult(
        category: category.id,
        extractedText: rawText,
        ttl: null,
        shouldAutoKeep: true,
        confidence: confidence,
      );
    }

    final ttlHours = rule?.defaultTtlHours ?? category.defaultTtlHours;
    final ttl = overrideTtl ??
        (ttlHours > 0 ? Duration(hours: ttlHours) : const Duration(hours: 48));

    return ClassificationResult(
      category: category.id,
      extractedText: rawText,
      ttl: ttl,
      shouldAutoKeep: false,
      confidence: confidence,
    );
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
