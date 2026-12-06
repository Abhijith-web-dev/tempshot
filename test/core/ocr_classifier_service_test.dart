import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:tempshot/core/constants/classification_rules.dart';
import 'package:tempshot/core/database/app_database.dart';
import 'package:tempshot/core/services/auto_filter_confirm_model.dart';
import 'package:tempshot/core/services/ocr_classifier_service.dart';
import 'package:tempshot/core/services/onnx_screen_classifier.dart';
import 'package:tempshot/core/services/rust_ai_classifier.dart';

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

  group('AutoFilterConfirmationModel (<5MB) & Payment/Bills precision', () {
    test('model asset is strictly under 5MB and loads cleanly', () async {
      final assetFile = File('assets/models/auto_confirm_model.json');
      expect(await assetFile.exists(), isTrue);
      expect(await assetFile.length(), lessThan(5 * 1024 * 1024));

      final model = await AutoFilterConfirmationModel.load();
      final rejectedPhoto = model.evaluate(
        candidateCategory: ScreenshotCategory.general.id,
        rawText: '',
        baseConfidence: 0.5,
        hasCameraExif: false,
        isScreenshotPathOrSubtype: false,
        hasUiChrome: false,
        onnxScreenLabel: 'other',
        onnxScreenConfidence: 0.9,
      );
      expect(rejectedPhoto.shouldStore, isFalse);
    });

    test('prevents promos, chats, portfolios & blank finances screens from payment',
        () {
      final promoAd = OcrClassifierService.classifyText(
        'Get flat ₹100 cashback on Paytm! Use code PAY100 today',
        onnxScreenLabel: 'finances',
        onnxScreenConfidence: 0.78,
      );
      expect(promoAd.category, isNot(ScreenshotCategory.payment.id));
      expect(promoAd.category, ScreenshotCategory.coupons.id);

      final chatMoney = OcrClassifierService.classifyText(
        'WhatsApp • Last seen today\nHey bro send ₹500 on gpay later\nTyping...',
        onnxScreenLabel: 'message-chat',
        onnxScreenConfidence: 0.88,
      );
      expect(chatMoney.category, ScreenshotCategory.social.id);

      final blankFinancesScreen = OcrClassifierService.classifyText(
        'Welcome back\nAccount settings',
        onnxScreenLabel: 'finances',
        onnxScreenConfidence: 0.72,
      );
      expect(blankFinancesScreen.category, isNot(ScreenshotCategory.payment.id));

      final stockPortfolio = OcrClassifierService.classifyText(
        'Equity Holdings Summary\nPortfolio Value: ₹1,25,000\nAnalytics Statement Period',
        onnxScreenLabel: 'finances',
        onnxScreenConfidence: 0.81,
      );
      expect(stockPortfolio.category, ScreenshotCategory.reports.id);
    });

    test('routes GST invoices, restaurant bills & utility receipts to bills',
        () {
      final restaurantReceipt = OcrClassifierService.classifyText(
        'Domino Pizza Tax Invoice\nBill No: 4412\nSubtotal: ₹600\nCGST 2.5%: ₹15\nSGST 2.5%: ₹15\nGrand Total: ₹630\nPaid via GPay',
        onnxScreenLabel: 'finances',
        onnxScreenConfidence: 0.85,
      );
      expect(restaurantReceipt.category, ScreenshotCategory.bills.id);
      expect(restaurantReceipt.ttl, const Duration(days: 30));

      final fiberBill = OcrClassifierService.classifyText(
        'JioFiber Postpaid Bill\nInvoice No: JF-9921\nBilling Period: Nov 2026\nDue Date: 20 Dec\nAmount Payable: ₹999',
        onnxScreenLabel: 'finances',
        onnxScreenConfidence: 0.79,
      );
      expect(fiberBill.category, ScreenshotCategory.bills.id);
    });

    test('v3 local OCR filtration rejects gibberish noise while keeping valid OTPs',
        () {
      final gibberish = AutoFilterConfirmationModel.instance.evaluate(
        candidateCategory: ScreenshotCategory.general.id,
        rawText: 'xk#9! qz@ / m%2 &^ ~|z',
        baseConfidence: 0.5,
        hasCameraExif: false,
        isScreenshotPathOrSubtype: false,
        hasUiChrome: false,
        onnxScreenLabel: 'other',
        onnxScreenConfidence: 0.85,
      );
      expect(gibberish.shouldStore, isFalse);
      expect(gibberish.filterReason, 'filtered_ocr_gibberish');

      final validOtp = AutoFilterConfirmationModel.instance.evaluate(
        candidateCategory: ScreenshotCategory.ephemeral.id,
        rawText: 'Your verification code is 482910',
        baseConfidence: 0.8,
        hasCameraExif: false,
        isScreenshotPathOrSubtype: false,
        hasUiChrome: false,
      );
      expect(validOtp.shouldStore, isTrue);
    });

    test('custom Rust 39-class AI model classifies all new smartphone categories & stays < 5 MB',
        () {
      final modelFile = File('assets/models/rust_35class_model.bin');
      expect(modelFile.existsSync(), isTrue);
      expect(modelFile.lengthSync(), lessThan(5 * 1024 * 1024));

      final cases = <String, String>{
        'Traceback (most recent call last): File main.py line 42 NullPointerException Error: connection refused':
            ScreenshotCategory.codeErrors.id,
        'To-Do List [ ] Buy milk and eggs [x] Pay internet bill [ ] Pack charger Grocery List':
            ScreenshotCategory.todo.id,
        'Contact Card Rahul Verma Mobile +91 98450 12345 Email rahul.verma@acme.io':
            ScreenshotCategory.contacts.id,
        'POV: When the code compiles on the first try Nobody: Me at 3am LOL meme':
            ScreenshotCategory.memes.id,
        'The only way to do great work is to love what you do. — Steve Jobs Quote of the Day':
            ScreenshotCategory.quotes.id,
        'Airbnb Booking Confirmed Check-in 18 Nov 2:00 PM Check-out 21 Nov Reservation Code HM9281':
            ScreenshotCategory.hotels.id,
        'Swiggy Order Tracking Your food is being prepared Arriving in 22 mins Paneer Butter Masala':
            ScreenshotCategory.foodOrders.id,
        'Recipe Ingredients 2 cups flour 1 tsp baking powder Prep Time 15 mins Cook Time 25 mins Bake at 180C':
            ScreenshotCategory.recipes.id,
        'IMDb 8.7/10 Watchlist Netflix Season 2 Episode 4 Sci-Fi Thriller Trailer':
            ScreenshotCategory.movies.id,
        'Spotify Now Playing Blinding Lights The Weeknd Add to Playlist Liked Songs 3:20':
            ScreenshotCategory.music.id,
        'Outfit Inspiration Oversized Linen Shirt Beige Trousers Size Chart M L XL Styling':
            ScreenshotCategory.fashion.id,
        'Workout Routine Push Day Bench Press 4 sets x 10 reps Squats Deadlift Calories 420 kcal':
            ScreenshotCategory.fitness.id,
        'Victory Royale! Match Stats 12 Kills K/D 4.2 High Score 28,450 XP Rank Diamond':
            ScreenshotCategory.gaming.id,
        'Wi-Fi Network SSID HomeFiber_5G Password: SunnyDay#2026 Security WPA2 IP 192.168.1.1':
            ScreenshotCategory.wifiNetwork.id,
        'Settings Developer Options USB Debugging Enable Toggle Tutorial Step 1 Open Privacy':
            ScreenshotCategory.appSettings.id,
        'Google Calendar Event Reminder Product Launch Webinar Thu 3:00 PM Join Meet':
            ScreenshotCategory.calendarEvents.id,
        'Breaking News Reserve Bank Announces Repo Rate Decision Read Full Article 10 mins ago':
            ScreenshotCategory.news.id,
        'Slide 14 of 32 System Architecture Microservices Overview Q&A Webinar Deck':
            ScreenshotCategory.slides.id,
      };

      for (final entry in cases.entries) {
        final res = OcrClassifierService.classifyText(
          entry.key,
          flatUiRatio: 0.72,
          uiEdgeSharpness: 0.34,
          paletteSparsity: 0.56,
        );
        expect(
          res.category,
          entry.value,
          reason:
              'Expected ${entry.value} for "${entry.key}", got ${res.category} (conf=${res.confidence.toStringAsFixed(3)})',
        );
      }

      final blankRes = OcrClassifierService.classifyText(
        '',
        flatUiRatio: 0.96,
        uiEdgeSharpness: 0.04,
        paletteSparsity: 0.94,
      );
      expect(blankRes.category, ScreenshotCategory.blankCaptures.id);
      expect(blankRes.ttl, const Duration(hours: 1));

      // Verify upgraded 64K-bucket TSAI v3 model stays < 3 MB and handles OCR 0/O noise + layout cues.
      expect(modelFile.lengthSync(), lessThan(3 * 1024 * 1024));
      final noisyChat = OcrClassifierService.classifyText(
        'WhatsApp Chat Today 9 41 PM Hey are we meeting at 6 Yes see you soon',
        flatUiRatio: 0.71,
        uiEdgeSharpness: 0.30,
        paletteSparsity: 0.52,
        chatAlternation: 0.75,
        bottomFraction: 0.30,
      );
      expect(noisyChat.category, ScreenshotCategory.social.id);
    });

    test('disambiguates Verhoeff Aadhaar vs 12d UTR, IFSC vs GSTIN, energy OOD, and masks Aadhaar', () {
      // Find a real Verhoeff-valid 12-digit number deterministically
      String validAadhaar12 = '';
      for (var d = 0; d <= 9; d++) {
        final cand = '79927398713$d';
        if (RustAiClassifier.verhoeffValid(cand)) {
          validAadhaar12 = cand;
          break;
        }
      }
      expect(validAadhaar12.length, 12);
      expect(RustAiClassifier.verhoeffValid('429103847192'), isFalse);

      final spacedAadhaar =
          '${validAadhaar12.substring(0, 4)} ${validAadhaar12.substring(4, 8)} ${validAadhaar12.substring(8)}';
      final aadhaarRes = OcrClassifierService.classifyText(
        'UIDAI Card $spacedAadhaar DOB 14/08/1996',
      );
      expect(aadhaarRes.category, ScreenshotCategory.protected.id);
      expect(aadhaarRes.extractedText, contains('XXXX XXXX ${validAadhaar12.substring(8)}'));
      expect(aadhaarRes.extractedText, isNot(contains(validAadhaar12.substring(0, 4))));

      final upiRes = OcrClassifierService.classifyText(
        'UPI Bhugtan Successful ₹500 Paid to Ramesh Kumar UTR 429103847192 GPay',
      );
      expect(upiRes.category, ScreenshotCategory.payment.id);

      final ifscRes = OcrClassifierService.classifyText(
        'HDFC Bank Mini Statement IMPS Ref 412098341234 IFSC HDFC0001234 Available Balance ₹18,420',
      );
      expect(ifscRes.category, ScreenshotCategory.payment.id);

      final gstRes = OcrClassifierService.classifyText(
        'Tax Invoice GSTIN 29ABCDE1234F1Z5 CGST 9% SGST 9% Total Payable ₹2,480.00',
      );
      expect(gstRes.category, ScreenshotCategory.bills.id);

      final rustPred = RustAiClassifier.instance.predict(
        text: 'IRCTC Indian Railways E-Ticket PNR 4829103847 Train 12628 Coach B2 Seat 41',
      );
      expect(rustPred, isNotNull);
      expect(rustPred!.categoryId, ScreenshotCategory.ticket.id);
      expect(rustPred.energyScore.isFinite, isTrue);
      expect(rustPred.shouldStore, isTrue);
    });

    test('computeContentDHash masks top 8% status bar and bottom 8% nav bar', () {
      img.Image makeScreen(int statusBarGray) {
        final im = img.Image(width: 100, height: 100);
        for (var y = 0; y < 100; y++) {
          for (var x = 0; x < 100; x++) {
            final v = (y < 8 || y >= 92) ? statusBarGray : ((x * 2 + y) % 255);
            im.setPixelRgb(x, y, v, v, v);
          }
        }
        return im;
      }

      final screenA = makeScreen(20);
      final screenB = makeScreen(240);
      expect(
        OnnxScreenClassifier.computeContentDHash(screenA),
        OnnxScreenClassifier.computeContentDHash(screenB),
      );
    });

    test('validates all 39 keyword+image-structure prediction cases from keyword_training_data.json', () {
      final raw = File('assets/models/keyword_training_data.json').readAsStringSync();
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final categories = decoded['categories'] as Map<String, dynamic>;
      expect(categories.length, 39);

      for (final entry in categories.entries) {
        final expectedCat = entry.key;
        final spec = entry.value as Map<String, dynamic>;
        final st = (spec['structure'] as Map<String, dynamic>?) ?? const {};
        final valList = (spec['validation'] as List<dynamic>?) ?? const [];
        expect(valList, isNotEmpty, reason: 'Missing validation case for $expectedCat');

        for (final item in valList) {
          final v = item as Map<String, dynamic>;
          final text = (v['text'] as String?) ?? '';
          final onnxLabel =
              (v['onnxLabel'] as String?) ?? (st['onnxLabel'] as String?) ?? 'other';
          final flatUi =
              ((v['flatUi'] ?? st['flatUi'] ?? 0.68) as num).toDouble();
          final edgeSharp =
              ((v['edgeSharp'] ?? st['edgeSharp'] ?? 0.30) as num).toDouble();
          final paletteSp =
              ((v['paletteSp'] ?? st['paletteSp'] ?? 0.52) as num).toDouble();
          final darkBg = ((st['darkBg'] ?? 0.15) as num).toDouble();
          final brightBg = ((st['brightBg'] ?? 0.72) as num).toDouble();
          final saturation = ((st['saturation'] ?? 0.22) as num).toDouble();
          final centerEdge = ((st['centerEdge'] ?? 0.25) as num).toDouble();
          final gridScore = ((st['gridScore'] ?? 0.20) as num).toDouble();
          final chatAlt = ((st['chatAlt'] ?? 0.03) as num).toDouble();
          final leftAlign = ((st['leftAlign'] ?? 0.55) as num).toDouble();
          final centerAlign = ((st['centerAlign'] ?? 0.30) as num).toDouble();
          final numericRatio = ((st['numericRatio'] ?? 0.20) as num).toDouble();

          final rustPred = RustAiClassifier.instance.predict(
            text: text,
            onnxLabel: onnxLabel,
            flatUiRatio: flatUi,
            uiEdgeSharpness: edgeSharp,
            paletteSparsity: paletteSp,
            chatAlternation: chatAlt,
            darkBgRatio: darkBg,
            brightBgRatio: brightBg,
            saturationMean: saturation,
            centerEdgeDensity: centerEdge,
            gridLineScore: gridScore,
            leftAlignedRatio: leftAlign,
            centerAlignedRatio: centerAlign,
            numericBlockRatio: numericRatio,
            textCoverage: text.trim().isEmpty ? 0.02 : 0.46,
          );
          expect(rustPred, isNotNull);
          expect(
            rustPred!.categoryId,
            expectedCat,
            reason:
                'RustAiClassifier mismatch for "$text" (expected=$expectedCat got=${rustPred.categoryId})',
          );

          final fullRes = OcrClassifierService.classifyText(
            text,
            onnxScreenLabel: onnxLabel,
            onnxScreenConfidence: 0.85,
            flatUiRatio: flatUi,
            uiEdgeSharpness: edgeSharp,
            paletteSparsity: paletteSp,
            chatAlternation: chatAlt,
            darkBgRatio: darkBg,
            brightBgRatio: brightBg,
            saturationMean: saturation,
            centerEdgeDensity: centerEdge,
            gridLineScore: gridScore,
            leftAlignedRatio: leftAlign,
            centerAlignedRatio: centerAlign,
            numericBlockRatio: numericRatio,
            textCoverage: text.trim().isEmpty ? 0.02 : 0.46,
          );
          expect(
            fullRes.category,
            expectedCat,
            reason:
                'OcrClassifierService mismatch for "$text" (expected=$expectedCat got=${fullRes.category})',
          );
        }
      }
    });

    test('extracts darkBgRatio, brightBgRatio, centerEdgeDensity, and gridLineScore from image structure', () {
      // Dark terminal image
      final darkImg = img.Image(width: 80, height: 120);
      img.fill(darkImg, color: img.ColorRgb8(18, 20, 26));
      final darkPre = OnnxScreenClassifier.preprocessImageBytes(
        img.encodePng(darkImg),
      );
      expect(darkPre, isNotNull);
      expect(darkPre!.darkBgRatio, greaterThan(0.9));
      expect(darkPre.brightBgRatio, lessThan(0.05));
      expect(darkPre.gridLineScore, greaterThan(0.8));

      // White image with centered high-contrast QR-like checkerboard
      final qrImg = img.Image(width: 100, height: 100);
      img.fill(qrImg, color: img.ColorRgb8(250, 250, 250));
      for (var y = 35; y < 65; y++) {
        for (var x = 35; x < 65; x++) {
          final isBlack = ((x ~/ 3) + (y ~/ 3)) % 2 == 0;
          qrImg.setPixelRgb(
            x,
            y,
            isBlack ? 10 : 250,
            isBlack ? 10 : 250,
            isBlack ? 10 : 250,
          );
        }
      }
      final qrPre = OnnxScreenClassifier.preprocessImageBytes(
        img.encodePng(qrImg),
      );
      expect(qrPre, isNotNull);
      expect(qrPre!.brightBgRatio, greaterThan(0.7));
      expect(qrPre.centerEdgeDensity, greaterThan(0.2));
    });
  });
}
