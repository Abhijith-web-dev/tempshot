import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;

import '../constants/classification_rules.dart';

class ConfirmationDecision {
  const ConfirmationDecision({
    required this.confirmedCategory,
    required this.shouldStore,
    required this.storeConfidence,
    required this.categoryConfidence,
    required this.filterReason,
  });

  final String confirmedCategory;
  final bool shouldStore;
  final double storeConfidence;
  final double categoryConfidence;
  final String filterReason;
}

/// Compact (< 5 MB) self-authored Auto Data Filtration & Confirmation Model.
///
/// Uses logistic + structural feature weights loaded from
/// `assets/models/auto_confirm_model.json` (~1.2 KB) with zero external
/// runtime dependencies so tests and release builds execute deterministically
/// in < 0.2 ms per screenshot.
class AutoFilterConfirmationModel {
  AutoFilterConfirmationModel._(this._weights, this._filterThreshold);

  static const modelAssetPath = 'assets/models/auto_confirm_model.json';

  static AutoFilterConfirmationModel? _cached;

  final Map<String, Map<String, double>> _weights;
  final double _filterThreshold;

  static const Map<String, Map<String, double>> _defaultWeights = {
    'payment': {
      'bias': -1.4,
      'confirmedTransfer': 3.2,
      'upiVpaWithAmount': 2.8,
      'hasAmount': 1.1,
      'onnxFinances': 0.9,
      'hasBillInvoiceMarker': -3.1,
      'hasPromoMarker': -2.8,
      'hasChatMarker': -2.2,
      'hasProductShopMarker': -2.4,
      'hasReportMarker': -2.6,
      'hasQrMarker': -2.4,
      'hasPosterMarker': -2.5,
    },
    'bills': {
      'bias': -1.2,
      'hasBillInvoiceMarker': 3.5,
      'hasTaxTaxationMarker': 2.9,
      'hasUtilityDueMarker': 3.1,
      'hasSubtotalOrGrandTotal': 2.7,
      'hasAmount': 1.1,
      'onnxFinances': 0.6,
      'confirmedTransfer': -0.6,
      'hasMedicalDocMarker': -2.5,
      'hasPromoMarker': -2.8,
    },
    'filtration': {
      'bias': -0.25,
      'hasUiChrome': 1.4,
      'isScreenshotPathOrSubtype': 1.6,
      'alnumDensityOk': 1.0,
      'hasStructuredDocSignal': 1.5,
      'flatUiHigh': 1.25,
      'edgeSharpUi': 0.9,
      'sparseUiPalette': 0.75,
      'ocrCleanStructured': 1.3,
      'ocrIsGibberish': -2.6,
      'hasCameraExif': -2.8,
      'isNoTextPhotoVisual': -2.4,
      'isLowValueSingleLine': -1.3,
    },
  };

  /// Loads compact JSON weights cleanly once; falls back synchronously to
  /// compiled-in identical weights in headless unit tests.
  static Future<AutoFilterConfirmationModel> load() async {
    if (_cached != null) return _cached!;
    try {
      final raw = await rootBundle.loadString(modelAssetPath);
      final parsed = jsonDecode(raw) as Map<String, dynamic>;
      final rawWeights =
          (parsed['featureWeights'] as Map<String, dynamic>?) ?? const {};
      final converted = <String, Map<String, double>>{};
      for (final entry in rawWeights.entries) {
        final inner = entry.value;
        if (inner is Map<String, dynamic>) {
          converted[entry.key] = inner.map(
            (k, v) => MapEntry(k, (v as num).toDouble()),
          );
        }
      }
      final threshold =
          (parsed['filterThreshold'] as num?)?.toDouble() ?? 0.48;
      _cached = AutoFilterConfirmationModel._(
        converted.isEmpty ? _defaultWeights : converted,
        threshold,
      );
    } catch (_) {
      _cached = AutoFilterConfirmationModel._(_defaultWeights, 0.48);
    }
    return _cached!;
  }

  /// Synchronous singleton accessor (initialized with calibrated weights).
  static AutoFilterConfirmationModel get instance =>
      _cached ??= AutoFilterConfirmationModel._(_defaultWeights, 0.48);

  /// Runs Stage-A filtration + Stage-B `payment`/`bills` confirmation.
  ConfirmationDecision evaluate({
    required String candidateCategory,
    required String rawText,
    required double baseConfidence,
    required bool hasCameraExif,
    required bool isScreenshotPathOrSubtype,
    required bool hasUiChrome,
    String? onnxScreenLabel,
    double onnxScreenConfidence = 0.0,
    double flatUiRatio = 0.0,
    double uiEdgeSharpness = 0.0,
    double paletteSparsity = 0.0,
    List<String> imageLabels = const [],
  }) {
    final lower = rawText.toLowerCase();
    final alnumCount = rawText.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').length;
    final lineCount =
        rawText.split('\n').where((l) => l.trim().isNotEmpty).length;

    // 1. Auto Data Filtration probability P(worth_storing)
    final isPhotoLabel = onnxScreenLabel != null &&
        const {
          'other',
          'camera',
          'gallery',
          'profile',
          'post',
          'feed',
          'streaming',
        }.contains(onnxScreenLabel);
    final hasQrImageLabel = imageLabels.any(
      (l) => ClassificationKeywords.qrLabels.any(l.toLowerCase().contains),
    );
    final isNoTextPhoto = alnumCount < 8 && isPhotoLabel && !hasQrImageLabel;

    final hasAmount = _currencyRegex.hasMatch(rawText);
    final confirmedTransfer = _confirmedTransferRegex.hasMatch(rawText) ||
        (_upiVpaRegex.hasMatch(rawText) && hasAmount);
    final hasBillInvoiceMarker = _invoiceBillRegex.hasMatch(rawText);
    final hasTaxMarker = _taxLineRegex.hasMatch(rawText);
    final hasUtilityDueMarker = _utilityBillRegex.hasMatch(rawText);
    final hasSubtotalOrGrandTotal = _receiptTotalsRegex.hasMatch(rawText);
    final hasPromoMarker = _promoNoiseRegex.hasMatch(rawText);
    final hasChatMarker = _chatNoiseRegex.hasMatch(rawText);
    final hasProductShopMarker = _productShopRegex.hasMatch(rawText);
    final hasMedicalDocMarker = _medicalDocRegex.hasMatch(rawText);

    final hasStructuredDocSignal = confirmedTransfer ||
        hasBillInvoiceMarker ||
        hasTaxMarker ||
        hasUtilityDueMarker ||
        hasSubtotalOrGrandTotal ||
        hasQrImageLabel ||
        _otpOrIdRegex.hasMatch(rawText);

    final ocrQuality = computeOcrQualityMetrics(
      rawText,
      hasStructuredDocSignal: hasStructuredDocSignal,
    );

    final filterFeatures = <String, double>{
      'hasUiChrome': hasUiChrome ? 1.0 : 0.0,
      'isScreenshotPathOrSubtype': isScreenshotPathOrSubtype ? 1.0 : 0.0,
      'alnumDensityOk': alnumCount >= 12 ? 1.0 : 0.0,
      'hasStructuredDocSignal': hasStructuredDocSignal ? 1.0 : 0.0,
      'flatUiHigh': flatUiRatio >= 0.34 ? 1.0 : 0.0,
      'edgeSharpUi': uiEdgeSharpness >= 0.04 ? 1.0 : 0.0,
      'sparseUiPalette': paletteSparsity >= 0.60 ? 1.0 : 0.0,
      'ocrCleanStructured': ocrQuality.isCleanStructured ? 1.0 : 0.0,
      'ocrIsGibberish': ocrQuality.isGibberish ? 1.0 : 0.0,
      'hasCameraExif': hasCameraExif ? 1.0 : 0.0,
      'isNoTextPhotoVisual': isNoTextPhoto ? 1.0 : 0.0,
      'isLowValueSingleLine':
          (alnumCount < 10 && lineCount <= 1 && !hasStructuredDocSignal)
              ? 1.0
              : 0.0,
    };

    final storeProb = _sigmoid(_scoreMap('filtration', filterFeatures));
    final shouldStore = !isNoTextPhoto &&
        !(ocrQuality.isGibberish && !isScreenshotPathOrSubtype) &&
        !(hasCameraExif && !isScreenshotPathOrSubtype) &&
        (storeProb >= _filterThreshold ||
            hasStructuredDocSignal ||
            isScreenshotPathOrSubtype && alnumCount >= 8);

    if (candidateCategory == 'blank_captures') {
      return ConfirmationDecision(
        confirmedCategory: candidateCategory,
        shouldStore: true,
        storeConfidence: baseConfidence,
        categoryConfidence: baseConfidence,
        filterReason: 'blank_capture',
      );
    }

    if (!shouldStore) {
      return ConfirmationDecision(
        confirmedCategory: candidateCategory == 'wallpapers'
            ? 'wallpapers'
            : ScreenshotCategory.general.id,
        shouldStore: false,
        storeConfidence: 1.0 - storeProb,
        categoryConfidence: baseConfidence,
        filterReason: ocrQuality.isGibberish
            ? 'filtered_ocr_gibberish'
            : (isNoTextPhoto
                ? 'filtered_no_text_photo'
                : (hasCameraExif ? 'filtered_camera_exif' : 'filtered_low_signal')),
      );
    }

    // 2. Stage-B Confirmation between payment, bills, and noisy distractors.
    final payLogit = _scoreMap('payment', {
      'confirmedTransfer': confirmedTransfer ? 1.0 : 0.0,
      'upiVpaWithAmount':
          (_upiVpaRegex.hasMatch(rawText) && hasAmount) ? 1.0 : 0.0,
      'hasAmount': hasAmount ? 1.0 : 0.0,
      'onnxFinances':
          (onnxScreenLabel == 'finances' && onnxScreenConfidence >= 0.45)
              ? 1.0
              : 0.0,
      'hasBillInvoiceMarker': hasBillInvoiceMarker ? 1.0 : 0.0,
      'hasPromoMarker': hasPromoMarker ? 1.0 : 0.0,
      'hasChatMarker': hasChatMarker ? 1.0 : 0.0,
      'hasProductShopMarker': hasProductShopMarker ? 1.0 : 0.0,
      'hasReportMarker': _reportDocRegex.hasMatch(rawText) ? 1.0 : 0.0,
      'hasQrMarker': _qrDocRegex.hasMatch(rawText) ? 1.0 : 0.0,
      'hasPosterMarker': _posterDocRegex.hasMatch(rawText) ? 1.0 : 0.0,
    });

    final billLogit = _scoreMap('bills', {
      'hasBillInvoiceMarker': hasBillInvoiceMarker ? 1.0 : 0.0,
      'hasTaxTaxationMarker': hasTaxMarker ? 1.0 : 0.0,
      'hasUtilityDueMarker': hasUtilityDueMarker ? 1.0 : 0.0,
      'hasSubtotalOrGrandTotal': hasSubtotalOrGrandTotal ? 1.0 : 0.0,
      'hasAmount': hasAmount ? 1.0 : 0.0,
      'onnxFinances':
          (onnxScreenLabel == 'finances' && onnxScreenConfidence >= 0.45)
              ? 1.0
              : 0.0,
      'confirmedTransfer': confirmedTransfer ? 1.0 : 0.0,
      'hasMedicalDocMarker': hasMedicalDocMarker ? 1.0 : 0.0,
      'hasPromoMarker': hasPromoMarker ? 1.0 : 0.0,
    });

    final payProb = _sigmoid(payLogit);
    final billProb = _sigmoid(billLogit);

    var finalCategory = candidateCategory;
    var finalConfidence = baseConfidence;

    final strongBillEvidence = hasBillInvoiceMarker ||
        hasTaxMarker ||
        hasUtilityDueMarker ||
        (hasSubtotalOrGrandTotal &&
            (billProb >= 0.65 || lower.contains('qty') || lower.contains('bill')));

    // Override #1: Receipt/invoice/utility bill must land in `bills` even if paid via UPI.
    if (strongBillEvidence &&
        !hasMedicalDocMarker &&
        !hasPromoMarker &&
        finalCategory != ScreenshotCategory.medical.id &&
        finalCategory != ScreenshotCategory.protected.id &&
        finalCategory != ScreenshotCategory.reports.id &&
        finalCategory != ScreenshotCategory.ticket.id &&
        billProb >= 0.68) {
      finalCategory = ScreenshotCategory.bills.id;
      finalConfidence = math.max(baseConfidence, billProb);
    }

    // Override #2: Strict guard on `payment` — reject promos, chats, shopping & weak hits.
    if (finalCategory == ScreenshotCategory.payment.id) {
      if (hasMedicalDocMarker) {
        finalCategory = ScreenshotCategory.medical.id;
      } else if (!confirmedTransfer && hasPromoMarker) {
        finalCategory = ScreenshotCategory.coupons.id;
      } else if (!confirmedTransfer && hasProductShopMarker) {
        finalCategory = ScreenshotCategory.wishlist.id;
      } else if (!confirmedTransfer && hasChatMarker) {
        finalCategory = ScreenshotCategory.social.id;
      } else if (strongBillEvidence ||
          (!hasPromoMarker && billProb >= 0.65 && billProb > payProb + 0.15)) {
        finalCategory = ScreenshotCategory.bills.id;
        finalConfidence = math.max(baseConfidence, billProb);
      } else if (!confirmedTransfer || payProb < 0.52) {
        // Prevent random/unconfirmed screens or generic money ads from polluting Payments.
        finalCategory = ScreenshotCategory.general.id;
        finalConfidence = 0.55;
      } else {
        finalConfidence = math.max(baseConfidence, payProb);
      }
    }

    return ConfirmationDecision(
      confirmedCategory: finalCategory,
      shouldStore: true,
      storeConfidence: storeProb,
      categoryConfidence: finalConfidence.clamp(0.5, 1.0),
      filterReason: 'confirmed_$finalCategory',
    );
  }

  double _scoreMap(String head, Map<String, double> features) {
    final w = _weights[head] ?? const <String, double>{};
    var sum = w['bias'] ?? 0.0;
    for (final entry in features.entries) {
      sum += (w[entry.key] ?? 0.0) * entry.value;
    }
    return sum;
  }

  static double _sigmoid(double x) => 1.0 / (1.0 + math.exp(-x));

  /// Measures local OCR text quality to filter out garbled symbol soup or
  /// non-linguistic noise from camera scenes without rejecting valid codes/OTPs.
  static ({bool isGibberish, bool isCleanStructured, double vowelRatio})
      computeOcrQualityMetrics(
    String rawText, {
    bool hasStructuredDocSignal = false,
  }) {
    final compact = rawText.replaceAll(RegExp(r'\s+'), '');
    if (compact.isEmpty) {
      return (isGibberish: false, isCleanStructured: false, vowelRatio: 0.0);
    }
    var alphaCount = 0;
    var vowelCount = 0;
    var symbolCount = 0;
    var alnumCount = 0;
    for (final unit in compact.codeUnits) {
      final isUpper = unit >= 65 && unit <= 90;
      final isLower = unit >= 97 && unit <= 122;
      final isDigit = unit >= 48 && unit <= 57;
      if (isUpper || isLower) {
        alphaCount++;
        alnumCount++;
        if (unit == 65 ||
            unit == 69 ||
            unit == 73 ||
            unit == 79 ||
            unit == 85 ||
            unit == 97 ||
            unit == 101 ||
            unit == 105 ||
            unit == 111 ||
            unit == 117) {
          vowelCount++;
        }
      } else if (isDigit) {
        alnumCount++;
      } else {
        symbolCount++;
      }
    }
    final symbolRatio = symbolCount / compact.length;
    final vowelRatio = alphaCount > 0 ? vowelCount / alphaCount : 0.0;
    final isGibberish = compact.length >= 6 &&
        !hasStructuredDocSignal &&
        (symbolRatio > 0.40 || (alphaCount >= 10 && vowelRatio < 0.14));
    final isCleanStructured = !isGibberish &&
        alnumCount >= 14 &&
        (alphaCount < 6 || vowelRatio >= 0.18);
    return (
      isGibberish: isGibberish,
      isCleanStructured: isCleanStructured,
      vowelRatio: vowelRatio,
    );
  }

  static final _currencyRegex = RegExp(
    r'(?:₹|Rs\.?|INR|\$|USD|EUR|€)\s*[\d,]+(?:\.\d{1,2})?',
    caseSensitive: false,
  );
  static final _upiVpaRegex = RegExp(
    r'\b[a-z0-9._-]{2,}@(?:ok(?:axis|icici|hdfcbank|sbi)|ybl|ibl|axl|paytm|upi|icici|sbi|hdfcbank)\b',
    caseSensitive: false,
  );
  static final _confirmedTransferRegex = RegExp(
    r'\b(?:payment\s+(?:successful|complete(?:d)?|done)|paid\s+(?:successfully|to\b)|sent\s+(?:to\b|₹|rs)|money\s+(?:sent|received)|received\s+from|debited\s+from|credited\s+to|upi\s+(?:transaction|txn|ref(?:erence)?)\s*(?:id|no|number)?|transaction\s*(?:id|no|ref)|txn\s*(?:id|no)|utr\b|rrn\b|imps\b|neft\b|rtgs\b|a/c\s*(?:xx|x+|\*+)?\d{3,4})\b',
    caseSensitive: false,
  );
  static final _invoiceBillRegex = RegExp(
    r'\b(?:tax\s+invoice|retail\s+invoice|gst\s+invoice|invoice\s*(?:no|number|date|#|:)?|bill\s*(?:no|number|date|summary|#|:)|cash\s+memo|receipt\s*(?:no|number|#)|billed\s+to|billing\s+(?:address|cycle|period)|hsn\b|sac\b|merchant\s+copy|customer\s+copy)\b',
    caseSensitive: false,
  );
  static final _taxLineRegex = RegExp(
    r'\b(?:gstin|cgst|sgst|igst|gst\s*@?\s*\d{1,2}(?:\.\d+)?%?|vat\b|service\s+charge|packaging\s+charge)\b',
    caseSensitive: false,
  );
  static final _utilityBillRegex = RegExp(
    r'\b(?:electricity\s+bill|power\s+bill|water\s+bill|gas\s+bill|broadband\s+bill|wi-?fi\s+bill|fiber\s+bill|utility\s+bill|postpaid\s+bill|dth\s+recharge|prepaid\s+recharge|consumer\s*(?:no|number)|ca\s*number|meter\s*(?:no|number)|kwh\b|units\s+consumed|due\s*date|amount\s*due|rent\s+receipt|insurance\s+premium)\b',
    caseSensitive: false,
  );
  static final _receiptTotalsRegex = RegExp(
    r'\b(?:sub\s*-?\s*total|grand\s+total|net\s+(?:amount|payable)|total\s+payable|balance\s+due|itemized)\b',
    caseSensitive: false,
  );
  static final _promoNoiseRegex = RegExp(
    r'\b(?:cashback|flat\s+\d+%?\s*off|upto\s+\d+%?|use\s+code|coupon\s+code|promo\s+code|scratch\s+card|refer\s*(?:&|and)\s*earn|win\s+(?:upto|up\s+to)|limited\s+time\s+offer|install\s+now|download\s+app)\b',
    caseSensitive: false,
  );
  static final _chatNoiseRegex = RegExp(
    r'\b(?:whatsapp|last\s+seen|typing\.{0,3}|unread\s+messages|replied\s+to\s+you|message\s+deleted)\b',
    caseSensitive: false,
  );
  static final _productShopRegex = RegExp(
    r'\b(?:add\s+to\s+cart|buy\s+now|add\s+to\s+wishlist|m\.r\.p\.?|out\s+of\s+stock|in\s+stock|emi\s+starts\s+at|free\s+delivery)\b',
    caseSensitive: false,
  );
  static final _reportDocRegex = RegExp(
    r'\b(?:sgpa|cgpa|semester|mark\s*sheet|marksheet|statement\s+of\s+marks|bank\s+statement|balance\s+sheet)\b',
    caseSensitive: false,
  );
  static final _qrDocRegex = RegExp(
    r'\b(?:qr\s*code|scan\s*(?:&|and|to)\s*(?:pay|qr)|upi\s*qr|bharat\s*qr|barcode)\b',
    caseSensitive: false,
  );
  static final _posterDocRegex = RegExp(
    r'\b(?:chief\s*guest|organized\s+by|entry\s*fee|register\s*now|hackathon|symposium|webinar|workshop)\b',
    caseSensitive: false,
  );
  static final _medicalDocRegex = RegExp(
    r'\b(?:prescription|lab\s+report|pathology|diagnostic|blood\s+test|patient\s+name|hemoglobin)\b',
    caseSensitive: false,
  );
  static final _otpOrIdRegex = RegExp(
    r'\b(?:otp|verification\s+code|aadhaar|uidai|permanent\s+account\s+number|passport)\b',
    caseSensitive: false,
  );
}
