import 'package:flutter_test/flutter_test.dart';
import 'package:tempshot/core/constants/classification_rules.dart';
import 'package:tempshot/core/database/app_database.dart';
import 'package:tempshot/core/services/ocr_classifier_service.dart';

void main() {
  group('OcrClassifierService.classifyText', () {
    test('classifies ID documents as protected and auto-kept', () {
      final result = OcrClassifierService.classifyText(
        'Government of India\nAadhaar Card\n1234 5678 9012',
      );
      expect(result.category, ScreenshotCategory.protected.id);
      expect(result.shouldAutoKeep, isTrue);
      expect(result.ttl, isNull);
    });

    test('classifies OTP and Wi-Fi passwords as ephemeral (12h)', () {
      final result = OcrClassifierService.classifyText(
        'Your verification code is 482910. One Time Password valid for 5m.',
      );
      expect(result.category, ScreenshotCategory.ephemeral.id);
      expect(result.shouldAutoKeep, isFalse);
      expect(result.ttl, const Duration(hours: 12));
    });

    test('classifies QR image label as qr even without text', () {
      final result = OcrClassifierService.classifyText(
        '',
        imageLabels: ['qr code'],
      );
      expect(result.category, ScreenshotCategory.qr.id);
      expect(result.ttl, const Duration(hours: 72));
    });

    test('classifies UPI payment receipts as payment (7d)', () {
      final result = OcrClassifierService.classifyText(
        'Paid to Zomato ₹450\nUPI Transaction ID: 412345678901',
      );
      expect(result.category, ScreenshotCategory.payment.id);
      expect(result.ttl, const Duration(days: 7));
    });

    test('classifies ticket with future date as Event Date + 24h', () {
      final now = DateTime(2026, 12, 1, 10, 0);
      final result = OcrClassifierService.classifyText(
        'Boarding Pass • PNR: ABC123\nFlight Date: 2026-12-05',
        now: now,
      );
      expect(result.category, ScreenshotCategory.ticket.id);
      final expectedExpires = DateTime(2026, 12, 5, 23, 59)
          .add(const Duration(hours: 24));
      expect(now.add(result.ttl!), expectedExpires);
    });

    test('falls back to general (48h) when no keywords match', () {
      final result = OcrClassifierService.classifyText('Funny meme caption');
      expect(result.category, ScreenshotCategory.general.id);
      expect(result.ttl, const Duration(hours: 48));
    });
  });

  group('OcrClassifierService.isBurstDuplicate', () {
    test('detects identical dimensions within 5 seconds', () {
      final t1 = DateTime(2026, 12, 3, 20, 0, 0);
      final t2 = DateTime(2026, 12, 3, 20, 0, 3);
      expect(
        OcrClassifierService.isBurstDuplicate(
          previousCapturedAt: t1,
          previousWidth: 1080,
          previousHeight: 2400,
          currentCapturedAt: t2,
          currentWidth: 1080,
          currentHeight: 2400,
        ),
        isTrue,
      );
    });

    test('ignores captures more than 5 seconds apart', () {
      final t1 = DateTime(2026, 12, 3, 20, 0, 0);
      final t2 = DateTime(2026, 12, 3, 20, 0, 10);
      expect(
        OcrClassifierService.isBurstDuplicate(
          previousCapturedAt: t1,
          previousWidth: 1080,
          previousHeight: 2400,
          currentCapturedAt: t2,
          currentWidth: 1080,
          currentHeight: 2400,
        ),
        isFalse,
      );
    });
  });

  group('OcrClassifierService.isLikelyScreenshot', () {
    test('detects Screenshots folder path and iOS screenshot subtype', () {
      expect(
        OcrClassifierService.isLikelyScreenshot(
          relativePath: 'Pictures/Screenshots/',
          title: 'Screenshot_20261203.png',
        ),
        isTrue,
      );
      expect(
        OcrClassifierService.isLikelyScreenshot(subtype: 4),
        isTrue,
      );
    });

    test('detects screen-ratio PNG or ML Kit screenshot label', () {
      expect(
        OcrClassifierService.isLikelyScreenshot(
          relativePath: 'Download/',
          title: 'receipt_copy.png',
          width: 1080,
          height: 2400,
        ),
        isTrue,
      );
      expect(
        OcrClassifierService.isLikelyScreenshot(
          relativePath: 'WhatsApp/Media/',
          title: 'WA001.jpg',
          width: 1080,
          height: 2400,
          imageLabels: ['Screenshot'],
        ),
        isTrue,
      );
    });

    test('rejects typical camera JPEG photos', () {
      expect(
        OcrClassifierService.isLikelyScreenshot(
          relativePath: 'DCIM/Camera/',
          title: 'IMG_20261203_120000.jpg',
          width: 3000,
          height: 4000,
        ),
        isFalse,
      );
    });
  });

  group('OcrClassifierService.extractPaymentDetails', () {
    test('extracts amount and merchant from UPI receipt text', () {
      final details = OcrClassifierService.extractPaymentDetails(
        'Payment Successful\n₹450.00\nPaid to Zomato\nUPI Ref No 123456',
      );
      expect(details.amount, '₹450.00');
      expect(details.merchant, 'Zomato');
    });

    test('extracts multi-line merchant and classifies PAN regex as protected',
        () {
      final details = OcrClassifierService.extractPaymentDetails(
        'Paid to\nSwiggy Instamart\nRs. 1,299.00',
      );
      expect(details.amount, 'Rs. 1,299.00');
      expect(details.merchant, 'Swiggy Instamart');

      final panResult = OcrClassifierService.classifyText('ABCDE1234F');
      expect(panResult.category, ScreenshotCategory.protected.id);
      expect(panResult.shouldAutoKeep, isTrue);
    });
  });

  group('Advanced two-stage algorithm (Notes & Photo filterization)', () {
    test('classifies checklists, lecture notes, and code snippets as notes',
        () {
      final checklist = OcrClassifierService.classifyText(
        'Sprint Checklist\n- Finish OCR upgrade\n- Run widget tests\n1. Build APK',
      );
      expect(checklist.category, ScreenshotCategory.notes.id);
      expect(checklist.ttl, const Duration(days: 14));

      final codeSnippet = OcrClassifierService.classifyText(
        'import "package:flutter/material.dart";\nconst appName = "SnapSweep";\nclass Demo {}',
      );
      expect(codeSnippet.category, ScreenshotCategory.notes.id);
    });

    test('disambiguates payment receipt from general or notes', () {
      final receipt = OcrClassifierService.classifyText(
        'Paid to Zomato\n₹450.00\nUPI Transaction ID: 412345678901\nPayment Successful',
      );
      expect(receipt.category, ScreenshotCategory.payment.id);
    });

    test('scores status-bar WhatsApp screenshot high and rejects nature photo',
        () {
      final waScreenshotScore = OcrClassifierService.scoreScreenshotLikelihood(
        relativePath: 'WhatsApp/Media/',
        title: 'IMG-20261204-WA0002.jpg',
        width: 1080,
        height: 2400,
        ocrText:
            '12:30 5G 84%\nMeeting Notes\n- Review PR\n- Deploy build\n- Update docs',
      );
      expect(waScreenshotScore, greaterThanOrEqualTo(0.55));
      expect(
        OcrClassifierService.isLikelyScreenshot(
          relativePath: 'WhatsApp/Media/',
          title: 'IMG-20261204-WA0002.jpg',
          width: 1080,
          height: 2400,
          ocrText:
              '12:30 5G 84%\nMeeting Notes\n- Review PR\n- Deploy build\n- Update docs',
        ),
        isTrue,
      );

      final cameraNatureScore = OcrClassifierService.scoreScreenshotLikelihood(
        relativePath: 'DCIM/Camera/',
        title: 'IMG_20261204_091500.jpg',
        width: 1080,
        height: 1920,
        hasCameraExif: true,
        onnxScreenLabel: 'other',
        onnxScreenConfidence: 0.9,
      );
      expect(cameraNatureScore, lessThan(0.55));
    });

    test('fuses ONNX visual classes with OCR for social, cropped, and finances',
        () {
      // Cropped 800x800 screenshot visually confirmed by ONNX as finances.
      final croppedScore = OcrClassifierService.scoreScreenshotLikelihood(
        relativePath: 'Download/',
        title: 'cropped.jpg',
        width: 800,
        height: 800,
        onnxScreenLabel: 'finances',
        onnxScreenConfidence: 0.92,
      );
      expect(croppedScore, greaterThanOrEqualTo(0.55));

      final socialResult = OcrClassifierService.classifyText(
        'Hey are we meeting today?\nTyping...\nOnline',
        onnxScreenLabel: 'message-chat',
        onnxScreenConfidence: 0.88,
      );
      expect(socialResult.category, ScreenshotCategory.social.id);
      expect(socialResult.ttl, const Duration(hours: 72));
    });

    test('identifies Google Forms, Shopping Wishlists, and Promo Codes', () {
      final googleForm = OcrClassifierService.classifyText(
        'docs.google.com/forms/d/e/1FAIpQL\nWorkshop Registration\n* Indicates required question\nYour response has been recorded.\nSubmit another response',
      );
      expect(googleForm.category, ScreenshotCategory.forms.id);
      expect(googleForm.ttl, const Duration(days: 7));

      final wishlist = OcrClassifierService.classifyText(
        'Sony WH-1000XM5\n4.6★\nM.R.P.: ₹34,990\nAdd to Cart\nBuy Now',
        onnxScreenLabel: 'shopping',
        onnxScreenConfidence: 0.9,
      );
      expect(wishlist.category, ScreenshotCategory.wishlist.id);
      expect(wishlist.ttl, const Duration(days: 5));

      final confirmedOrder = OcrClassifierService.classifyText(
        'Order Confirmed\nTracking ID: AWB998877\nOut for delivery',
        onnxScreenLabel: 'shopping',
        onnxScreenConfidence: 0.85,
      );
      expect(confirmedOrder.category, ScreenshotCategory.ticket.id);

      final coupon = OcrClassifierService.classifyText(
        'Use code FLAT50 for instant cashback\nValid till 31 Dec',
      );
      expect(coupon.category, ScreenshotCategory.coupons.id);
      expect(coupon.ttl, const Duration(days: 7));

      final medical = OcrClassifierService.classifyText(
        'Apollo Diagnostics\nPatient Name: John\nLab Report: Hemoglobin 13.8\nPrescription 500mg',
      );
      expect(medical.category, ScreenshotCategory.medical.id);
      expect(medical.shouldAutoKeep, isTrue);

      final bill = OcrClassifierService.classifyText(
        'BESCOM Electricity Bill\nBill Number: 88219\nDue Date: 15 Dec\nAmount Due: ₹1,420.00',
        onnxScreenLabel: 'finances',
        onnxScreenConfidence: 0.9,
      );
      expect(bill.category, ScreenshotCategory.bills.id);
      expect(bill.ttl, const Duration(days: 30));

      final report = OcrClassifierService.classifyText(
        'Quarterly Bank Statement\nStatement Period: Q4\nAnalytics Summary',
        onnxScreenLabel: 'excel',
        onnxScreenConfidence: 0.85,
      );
      expect(report.category, ScreenshotCategory.reports.id);

      final job = OcrClassifierService.classifyText(
        'Senior Flutter Engineer\nJob ID: 4920\nApply Now • Interview Schedule',
      );
      expect(job.category, ScreenshotCategory.career.id);

      final mapsCapture = OcrClassifierService.classifyText(
        'Google Maps\n12.9716, 77.5946\n24 min (8.4 km)\nStart Navigation',
        onnxScreenLabel: 'maps',
        onnxScreenConfidence: 0.91,
      );
      expect(mapsCapture.category, ScreenshotCategory.maps.id);
      expect(mapsCapture.ttl, const Duration(days: 7));

      final location = OcrClassifierService.extractLocationDetails(
        'Dropped pin\n12.9716, 77.5946\n24 min (8.4 km)',
      );
      expect(location.coordinates, '12.9716, 77.5946');
      expect(location.routeEta, '24 min (8.4 km)');
    });

    test('prevents marksheets and event posters from landing in payments', () {
      final marksheet = OcrClassifierService.classifyText(
        'University of Mumbai\nStatement of Marks • Semester IV\nSubject Code: CS401\nCredits: 4 Credited\nTotal Marks Obtained: 480 / 600',
        onnxScreenLabel: 'finances',
        onnxScreenConfidence: 0.89,
      );
      expect(marksheet.category, ScreenshotCategory.reports.id);

      final eventPoster = OcrClassifierService.classifyText(
        'Annual AI Workshop & Hackathon\nChief Guest: Dr. Rao\nVenue: Main Auditorium\nEntry Fee: ₹199 via UPI\nRegister Now',
        onnxScreenLabel: 'finances',
        onnxScreenConfidence: 0.84,
      );
      expect(eventPoster.category, ScreenshotCategory.posters.id);
      expect(eventPoster.ttl, const Duration(days: 7));
      expect(
        OcrClassifierService.extractDocumentHighlight(
          ScreenshotCategory.posters.id,
          'Annual AI Workshop\nVenue: Main Auditorium',
        ),
        'Annual AI Workshop • Venue: Main Auditorium',
      );
    });

    test('detects WhatsApp greetings & wishes even on non-EXIF WA graphics',
        () {
      final diwali = OcrClassifierService.classifyText(
        'Happy Diwali\nWarm Wishes to you and your family\nWhatsApp Forwarded',
        onnxScreenLabel: 'post',
        onnxScreenConfidence: 0.78,
      );
      expect(diwali.category, ScreenshotCategory.greetings.id);
      expect(diwali.ttl, const Duration(hours: 24));

      final goodMorningScore = OcrClassifierService.scoreScreenshotLikelihood(
        relativePath: 'Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Images/',
        title: 'IMG-20261204-WA0001.jpg',
        width: 1080,
        height: 1080,
        hasCameraExif: false,
        onnxScreenLabel: 'other',
        onnxScreenConfidence: 0.75,
        ocrText: 'Good Morning! Have a great day & stay blessed.',
      );
      expect(goodMorningScore, greaterThanOrEqualTo(0.55));
    });

    test('clusters exact, near-identical dHash, and legacy duplicates fast',
        () {
      final now = DateTime(2026, 12, 4, 19, 30);
      final clusters = OcrClassifierService.findDuplicateClusters([
        ScreenshotSummary(
          assetId: 'dup-kept',
          filePath: '/a.png',
          category: ScreenshotCategory.payment.id,
          ocrPreview: 'Paid ₹500',
          fileSizeBytes: 200000,
          capturedAt: now.subtract(const Duration(hours: 2)),
          expiresAt: null,
          status: ScreenshotStatus.kept,
          isBurstDuplicate: false,
          contentHash: 'ff00ff00ff00ff00',
        ),
        ScreenshotSummary(
          assetId: 'dup-near',
          filePath: '/b.png',
          category: ScreenshotCategory.payment.id,
          ocrPreview: 'Paid ₹500',
          fileSizeBytes: 210000,
          capturedAt: now,
          expiresAt: now.add(const Duration(days: 7)),
          status: ScreenshotStatus.pending,
          isBurstDuplicate: false,
          contentHash: 'ff00ff00ff00ff01', // 1-bit Hamming diff
        ),
        ScreenshotSummary(
          assetId: 'unique-1',
          filePath: '/c.png',
          category: ScreenshotCategory.notes.id,
          ocrPreview: 'Unique note item here',
          fileSizeBytes: 150000,
          capturedAt: now,
          expiresAt: now.add(const Duration(days: 7)),
          status: ScreenshotStatus.pending,
          isBurstDuplicate: false,
          contentHash: '00ff00ff00ff00ff',
        ),
      ]);

      expect(clusters.length, 1);
      expect(clusters.first.keeper.assetId, 'dup-kept');
      expect(clusters.first.copies.map((e) => e.assetId), ['dup-near']);
    });

    test('classifies QR codes & timetables cleanly and skips no-text person/subject photos',
        () {
      final upiQr = OcrClassifierService.classifyText(
        'Scan & Pay using UPI\nGPay Merchant QR Code\nmerchant@okaxis',
        onnxScreenLabel: 'finances',
        onnxScreenConfidence: 0.85,
      );
      expect(upiQr.category, ScreenshotCategory.qr.id);

      final schedule = OcrClassifierService.classifyText(
        'Semester IV Class Timetable\nMonday 09:00 - 10:00 Algorithms\nTuesday 10:30 - 11:30 DBMS\nWednesday Lab\nThursday Networks',
        onnxScreenLabel: 'notes',
        onnxScreenConfidence: 0.80,
      );
      expect(schedule.category, ScreenshotCategory.timetable.id);

      final strippedPersonPhoto = OcrClassifierService.isLikelyScreenshot(
        relativePath: 'WhatsApp/Media/WhatsApp Images/',
        title: 'IMG-20261205-WA0021.jpg',
        width: 1080,
        height: 1920,
        hasCameraExif: false,
        onnxScreenLabel: 'gallery',
        onnxScreenConfidence: 0.85,
        ocrText: '',
      );
      expect(strippedPersonPhoto, isFalse);

      final screenshotOfBlankPhoto = OcrClassifierService.isLikelyScreenshot(
        relativePath: 'Pictures/Screenshots/',
        title: 'Screenshot_20261205.png',
        width: 1080,
        height: 2400,
        onnxScreenLabel: 'camera',
        onnxScreenConfidence: 0.82,
        ocrText: '',
      );
      expect(screenshotOfBlankPhoto, isFalse);
    });
  });
}
