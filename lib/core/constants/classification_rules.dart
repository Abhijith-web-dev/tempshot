/// Supported screenshot classification categories.
enum ScreenshotCategory {
  ephemeral('ephemeral', 'Ephemeral & OTPs', 12),
  qr('qr', 'QR & Barcodes', 24 * 3),
  payment('payment', 'Payments & Transfers', 24 * 7),
  bills('bills', 'Bills & Invoices', 24 * 30),
  medical('medical', 'Medical & Health', 0),
  reports('reports', 'Reports & Docs', 24 * 14),
  timetable('timetable', 'Timetables & Schedules', 24 * 30),
  ticket('ticket', 'Orders, Rides & Tickets', 24 * 14),
  forms('forms', 'Forms & Surveys', 24 * 7),
  maps('maps', 'Maps & Locations', 24 * 7),
  notes('notes', 'Notes, AI & Study', 24 * 14),
  social('social', 'Chats & Social', 72),
  greetings('greetings', 'Greetings & Wishes', 24),
  posters('posters', 'Posters & Flyers', 24 * 7),
  wishlist('wishlist', 'Shopping & Wishlists', 24 * 5),
  career('career', 'Jobs & Career', 24 * 14),
  coupons('coupons', 'Coupons & Offers', 24 * 7),
  general('general', 'General & Updates', 48),
  protected('protected', 'Protected & IDs', 0);

  const ScreenshotCategory(this.id, this.label, this.defaultTtlHours);

  final String id;
  final String label;
  final int defaultTtlHours;

  static ScreenshotCategory fromId(String id) {
    return ScreenshotCategory.values.firstWhere(
      (c) => c.id == id,
      orElse: () => ScreenshotCategory.general,
    );
  }
}

/// Lifecycle states for tracked screenshots.
abstract final class ScreenshotStatus {
  static const pending = 'pending';
  static const kept = 'kept';
  static const trashQueued = 'trash_queued';
  static const trashed = 'trashed';
  static const deletedExternally = 'deleted_externally';
}

/// Keyword rules for on-device OCR & visual classification.
abstract final class ClassificationKeywords {
  static const protectedKeywords = [
    'passport',
    'aadhaar',
    'uidai',
    'permanent account number',
    'income tax department',
    'pan card',
    'driving licence',
    'driving license',
    'driver license',
    'voter id',
    'election commission',
    'national id',
    'recovery key',
    'backup codes',
    'seed phrase',
    'secret phrase',
  ];

  static const medicalKeywords = [
    'prescription',
    'dosage',
    'lab report',
    'pathology',
    'diagnostic',
    'diagnostics',
    'hospital',
    'clinic',
    'pharmacy',
    'blood test',
    'hemoglobin',
    'radiology',
    'x-ray',
    'mri',
    'ct scan',
    'patient name',
    'tablet',
    'capsule',
    'dr.',
  ];

  static const ephemeralKeywords = [
    'otp',
    'verification code',
    'one time password',
    'one-time password',
    'security code',
    'auth code',
    '2fa',
    'do not share',
    'wi-fi password',
    'wifi password',
    'wpa2',
  ];

  static const qrKeywords = [
    'qr code',
    'scan qr',
    'scan to pay',
    'scan & pay',
    'scan and pay',
    'upi qr',
    'bharat qr',
    'merchant qr',
    'pay using qr',
    'barcode',
    'bar code',
  ];

  static const qrLabels = [
    'qr code',
    'barcode',
  ];

  static const paymentKeywords = [
    'upi',
    'upi id',
    'utr',
    'rrn',
    'transaction id',
    'txn id',
    'paid to',
    'paid successfully',
    'payment successful',
    'debited',
    'credited',
    'total paid',
    'ref no',
    'gpay',
    'google pay',
    'phonepe',
    'paytm',
    'bhim',
    'razorpay',
    'neft',
    'imps',
    'rtgs',
    'holdings',
    'portfolio',
  ];

  static const billsKeywords = [
    'electricity bill',
    'water bill',
    'gas bill',
    'broadband',
    'utility bill',
    'tax invoice',
    'gstin',
    'gst invoice',
    'bill no',
    'bill number',
    'due date',
    'amount due',
    'billing cycle',
    'rent receipt',
    'insurance premium',
    'recharge',
    'invoice',
    'receipt',
  ];

  static const reportsKeywords = [
    'bank statement',
    'account statement',
    'statement period',
    'balance sheet',
    'profit & loss',
    'scorecard',
    'mark sheet',
    'marksheet',
    'statement of marks',
    'grade sheet',
    'grade card',
    'semester',
    'subject code',
    'marks obtained',
    'max marks',
    'roll no',
    'register no',
    'university',
    'examination',
    'hall ticket',
    'transcript',
    'credits',
    'cgpa',
    'sgpa',
    'grade report',
    'analytics',
    'monthly report',
    'annual report',
    'test report',
    'audit report',
    'certificate',
  ];

  static const ticketKeywords = [
    'order confirmed',
    'order placed',
    'out for delivery',
    'shipped',
    'tracking id',
    'tracking number',
    'awb',
    'waybill',
    'pnr',
    'boarding pass',
    'e-ticket',
    'booking id',
    'booking confirmed',
    'reservation',
    'showtime',
    'itinerary',
    'irctc',
    'ride otp',
    'meet.google.com',
    'zoom.us',
    'meeting id',
  ];

  static const formsKeywords = [
    'docs.google.com/forms',
    'forms.gle',
    'your response has been recorded',
    'submit another response',
    'clear form',
    'this form was created inside',
    'never submit passwords through google forms',
    'google forms',
    'microsoft forms',
    'typeform',
    'indicates required question',
    '* required',
    'registration form',
    'feedback form',
    'survey',
  ];

  static const notesKeywords = [
    'notes',
    'todo',
    'to-do',
    'checklist',
    'summary',
    'chapter',
    'lecture',
    'definition',
    'agenda',
    'meeting',
    'minutes',
    'recipe',
    'ingredients',
    'article',
    'snippet',
    'readme',
    'important points',
    'key takeaways',
    'chatgpt',
    'gemini',
    'claude',
    'regenerate',
  ];

  static const timetableKeywords = [
    'timetable',
    'time table',
    'class schedule',
    'exam schedule',
    'weekly schedule',
    'semester schedule',
    'shift roster',
    'duty roster',
    'bus schedule',
    'train schedule',
    'lecture hall',
    'routine',
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
  ];

  static const socialKeywords = [
    'whatsapp',
    'instagram',
    'telegram',
    'reddit',
    'retweet',
    'replied',
    'typing',
    'last seen',
    'forwarded',
    'followers',
    'following',
    'comments',
    'story',
    'tweet',
    'sent a message',
    'unread messages',
  ];

  static const wishlistKeywords = [
    'add to cart',
    'buy now',
    'add to wishlist',
    'wishlist',
    'm.r.p.',
    'out of stock',
    'in stock',
    'emi starts at',
    'product details',
    'size chart',
    'compare',
  ];

  static const careerKeywords = [
    'apply now',
    'job id',
    'application submitted',
    'shortlisted',
    'interview',
    'offer letter',
    'resume',
    'curriculum vitae',
    'ctc',
    'internship',
    'hiring',
    'recruiter',
    'job opening',
  ];

  static const couponsKeywords = [
    'promo code',
    'coupon code',
    'use code',
    'apply code',
    'valid till',
    'expires on',
    'cashback',
    'voucher',
    'gift card',
    'min order',
    't&c apply',
    'discount',
  ];

  static const mapsKeywords = [
    'google maps',
    'maps.google.com',
    'goo.gl/maps',
    'maps.app.goo.gl',
    'apple maps',
    'waze',
    'directions',
    'start navigation',
    'dropped pin',
    'pinned location',
    'live location',
    'parking',
    'landmark',
    'pincode',
    'pin code',
  ];

  static const greetingsKeywords = [
    'good morning',
    'good night',
    'good evening',
    'happy birthday',
    'happy anniversary',
    'happy diwali',
    'happy holi',
    'happy new year',
    'merry christmas',
    'eid mubarak',
    'congratulations',
    'best wishes',
    'warm wishes',
    'have a great day',
    'have a nice day',
    'stay blessed',
    'god bless',
    'suprabhat',
    'shubh prabhat',
  ];

  static const postersKeywords = [
    'register now',
    'workshop',
    'webinar',
    'hackathon',
    'seminar',
    'symposium',
    'conference',
    'chief guest',
    'venue',
    'entry fee',
    'free entry',
    'organized by',
    'presented by',
    'save the date',
    'speaker',
    'auditorium',
    'invites you',
    'flyer',
    'poster',
  ];
}
