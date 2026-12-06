export const SITE_INFO = {
  name: 'tempshot',
  url: 'https://tempshot-io.netlify.app',
  domain: 'tempshot-io.netlify.app',
  supportEmail: 'support@tempshot-io.netlify.app',
  effectiveDate: 'December 6, 2026',
  latestVersion: '1.0.5+6',
  releaseFolderUrl: 'https://github.com/Abhijith-web-dev/tempshot-apk-updater/tree/main',
  versionJsonUrl: 'https://raw.githubusercontent.com/Abhijith-web-dev/tempshot-apk-updater/main/version.json',
};

export const DEVELOPER_INFO = {
  name: 'Abhijith',
  role: 'Full-Stack & Mobile Developer • Technical Trainer',
  affiliation: 'Saveetha Engineering College • Chennai, India',
  url: 'https://abhijith-dev-io.web.app/',
  stack: ['Flutter', 'React', 'Next.js', 'Rust FFI', 'On-Device AI'],
  bio: 'Builds offline-first mobile utilities, custom on-device AI pipelines, and scalable web applications with automated release workflows.',
};

export const APK_RELEASES = [
  {
    id: 'arm64',
    arch: 'arm64-v8a',
    badge: 'Recommended',
    size: '81.09 MB',
    description: 'Best for modern 64-bit Android smartphones with fast on-device AI.',
    url: 'https://github.com/Abhijith-web-dev/tempshot-apk-updater/raw/main/tempshot-arm64-v8a-release.apk',
  },
  {
    id: 'armv7',
    arch: 'armeabi-v7a',
    badge: 'Compact 32-bit',
    size: '67.10 MB',
    description: 'Smallest build for older or entry-level 32-bit Android handsets.',
    url: 'https://github.com/Abhijith-web-dev/tempshot-apk-updater/raw/main/tempshot-armeabi-v7a-release.apk',
  },
  {
    id: 'x86_64',
    arch: 'x86_64',
    badge: 'Tablets & Emulators',
    size: '88.78 MB',
    description: 'Built for Android emulators, Chromebooks, and x86_64 tablets.',
    url: 'https://github.com/Abhijith-web-dev/tempshot-apk-updater/raw/main/tempshot-x86_64-release.apk',
  },
];

/**
 * Detects the visitor's mobile/device CPU architecture (Client Hints + UA fallback)
 * and selects the matching Android APK release.
 */
export async function detectDeviceApk(releases = APK_RELEASES) {
  const byId = (id) => releases.find((r) => r.id === id) || releases[0];
  if (typeof navigator === 'undefined') return byId('arm64');

  const ua = (navigator.userAgent || '').toLowerCase();
  let arch = '';
  let bitness = '';

  try {
    if (navigator.userAgentData?.getHighEntropyValues) {
      const hints = await navigator.userAgentData.getHighEntropyValues([
        'architecture',
        'bitness',
      ]);
      arch = (hints.architecture || '').toLowerCase();
      bitness = (hints.bitness || '').toLowerCase();
    }
  } catch {
    // Fallback cleanly to User-Agent string
  }

  const isAndroid = ua.includes('android');
  const isChromeOs = ua.includes('cros');

  if (
    arch === 'x86' && bitness === '64' ||
    arch.includes('x86_64') ||
    ua.includes('x86_64') ||
    ua.includes('amd64') ||
    isChromeOs
  ) {
    return isAndroid || isChromeOs ? byId('x86_64') : byId('arm64');
  }

  if (
    (isAndroid && (ua.includes('armeabi') || ua.includes('armv7'))) ||
    (isAndroid && arch === 'arm' && bitness === '32')
  ) {
    return byId('armv7');
  }

  return byId('arm64');
}

export const AI_FILTRATION_STAGES = [
  {
    code: '01',
    title: 'EXIF & Camera Photo Gate',
    detail:
      'Checks image headers in under 1 ms to skip real DCIM camera photos while keeping WhatsApp graphics and screenshots.',
  },
  {
    code: '02',
    title: '256px UI Vision Screening',
    detail:
      'Measures flat UI ratios, edge sharpness, and color sparsity to distinguish app screens, blank captures, and wallpapers.',
  },
  {
    code: '03',
    title: 'OCR Quality & Gibberish Filter',
    detail:
      'Rejects noisy non-text fragments while preserving structured signals like UPI UTRs, OTP codes, and tax invoices.',
  },
  {
    code: '04',
    title: '39-Bucket Quantized Classifier',
    detail:
      'A 79 KB on-device Rust AI model disambiguates receipts, bank statements, code errors, food orders, and IDs.',
  },
];

export const SWIPE_CONTROLS = [
  {
    gesture: 'Swipe Left',
    stamp: 'TRASH',
    tone: 'text-red-300',
    detail: 'Stamps TRASH and stages the screenshot in your Delete Queue—never deletes blindly.',
  },
  {
    gesture: 'Swipe Right',
    stamp: 'STORE',
    tone: 'text-[#C7C3F4]',
    detail: 'Stamps STORE and keeps the file reference protected in your vault.',
  },
  {
    gesture: 'Swipe Up',
    stamp: '+7 DAYS',
    tone: 'text-amber-200',
    detail: 'Snoozes the screenshot for 7 more days before it returns for review.',
  },
  {
    gesture: 'Tap Undo',
    stamp: 'RESTORE',
    tone: 'text-[#F4F2EC]',
    detail: 'Instantly brings back the last swiped card in exact deck order.',
  },
];

export const HOW_IT_WORKS = [
  {
    step: '01',
    title: 'Scan new captures only',
    detail:
      'Indexes your Screenshots folder once, then tracks a scan watermark so only brand-new screenshots are scanned at 25+ images/sec.',
  },
  {
    step: '02',
    title: 'Local AI image filtration',
    detail:
      'Filters out camera photos and gibberish noise, then routes UPI receipts, bills, OTPs, code errors, and blank clicks into 39 buckets.',
  },
  {
    step: '03',
    title: 'Tinder-style swipe cleanup',
    detail:
      'Swipe left to stage trash, right to store, or up to snooze +7 days—with 1-tap Undo before sending anything to Android OS Trash.',
  },
];

export const COMPARISON_ROWS = [
  {
    feature: 'Local AI image filtration',
    standard: 'Manual scrolling in one flat folder',
    tempshot: '4-stage offline AI sorting into 39 buckets',
  },
  {
    feature: 'Cleanup workflow',
    standard: 'Slow multi-select checkboxes',
    tempshot: 'Tinder-style swipe deck with Trash/Store stamps + Undo',
  },
  {
    feature: 'Search inside images',
    standard: 'None or requires cloud backup',
    tempshot: '100% offline ZLib-compressed OCR search',
  },
  {
    feature: 'Duplicate & blank clutter',
    standard: 'Stays buried in storage',
    tempshot: '64-bit dHash clustering + 1h blank capture cleanup',
  },
];

export const PILLAR_GROUPS = [
  {
    id: 'finance',
    label: 'Finance & Shopping',
    count: '7 Buckets',
    summary:
      'UPI receipts, utility bills, bank statements, coupons, and wishlists — never mixed with event flyers.',
    items: [
      { title: 'UPI & Payments', ttl: '7d', sample: '₹450 • GPay • UTR 412988' },
      { title: 'Bills & Invoices', ttl: '30d', sample: 'BESCOM • Due 15 Dec • ₹1,840' },
      { title: 'Bank Statements', ttl: '14d', sample: 'HDFC Mini Statement • ₹48,920' },
      { title: 'Coupons & Promos', ttl: '7d', sample: 'SAVE20 • Flat 20% OFF' },
    ],
  },
  {
    id: 'work',
    label: 'Work, Code & Study',
    count: '8 Buckets',
    summary:
      'Separates terminal stack traces and compiler errors from lecture slides, notes, and checklists.',
    items: [
      { title: 'Code & Tech Errors', ttl: '7d', sample: 'Traceback • NullPointerException' },
      { title: 'To-Do & Checklists', ttl: '7d', sample: '[ ] Pack charger • [x] Pay bill' },
      { title: 'Presentations & Slides', ttl: '14d', sample: 'Slide 14/32 • System Design' },
      { title: 'Timetables & Notes', ttl: '30d', sample: 'Mon 09:00 AM • Algorithms' },
    ],
  },
  {
    id: 'travel',
    label: 'Travel, Food & Local',
    count: '6 Buckets',
    summary:
      'Surfaces boarding passes, hotel check-ins, Swiggy tracking, and pinned map coordinates.',
    items: [
      { title: 'Tickets & Boarding', ttl: 'Event+24h', sample: 'Flight AI-502 • PNR ABC123' },
      { title: 'Hotel & Stays', ttl: '14d', sample: 'Airbnb Check-in 2 PM • HM9281' },
      { title: 'Food Orders & Menus', ttl: '3d', sample: 'Swiggy • Arriving in 18 mins' },
      { title: 'Maps & Recipes', ttl: '7d / 30d', sample: '12.9716, 77.5946 • 24 min' },
    ],
  },
  {
    id: 'personal',
    label: 'Health, IDs & Blank',
    count: '18 Buckets',
    summary:
      'Protects IDs and medical prescriptions forever while sweeping accidental pocket clicks in 1 hour.',
    items: [
      { title: 'Protected & IDs', ttl: 'Never', sample: 'Aadhaar • PAN • Passport' },
      { title: 'Medical & Rx', ttl: 'Never', sample: 'Paracetamol 500mg • HbA1c 5.6%' },
      { title: 'Wi-Fi & Settings', ttl: '30d', sample: 'SSID HomeFiber_5G • WPA2' },
      { title: 'Accidental & Blank', ttl: '1h', sample: '0 words • 96% flat screen' },
    ],
  },
];

export const INITIAL_SWIPE_CARDS = [
  {
    id: 's1',
    category: 'Accidental & Blank',
    ttl: '1h TTL',
    sizeMb: '1.9 MB',
    snippet: '10:42 • 5G 84% • Empty lock-screen capture flagged automatically.',
  },
  {
    id: 's2',
    category: 'Code & Tech Errors',
    ttl: '7d TTL',
    sizeMb: '1.2 MB',
    snippet: 'Traceback (most recent call last): NullPointerException at line 42.',
  },
  {
    id: 's3',
    category: 'UPI & Payments',
    ttl: 'Keep',
    sizeMb: '1.6 MB',
    snippet: 'Paid ₹680 to Metro Coffee • GPay • UTR 992817410291',
  },
  {
    id: 's4',
    category: 'Food Orders & Menus',
    ttl: '3d TTL',
    sizeMb: '2.3 MB',
    snippet: 'Swiggy Order Tracking • Paneer Butter Masala • 18 mins away.',
  },
];

export const DUPLICATE_PAIR = [
  {
    id: 'orig',
    label: 'ORIGINAL • KEEP',
    name: 'Screenshot_2026-12-05-19-10.png',
    hash: 'ff08a41c92e10b7d',
    sizeMb: '2.4 MB',
    keep: true,
  },
  {
    id: 'dup1',
    label: '1-BIT DHASH MATCH',
    name: 'IMG-20261205-WA0041.jpg',
    hash: 'ff08a41c92e10b7c',
    sizeMb: '2.1 MB',
    keep: false,
  },
];

export const FAQ_ITEMS = [
  {
    q: 'How does local AI image filtration work in tempshot?',
    a: 'tempshot runs a 4-stage offline pipeline: EXIF metadata skips real camera photos, 256px vision screening detects UI layouts and blank screens, OCR quality checks filter out gibberish noise, and a 79 KB quantized Rust AI model sorts captures into 39 categories.',
  },
  {
    q: 'How does the Tinder-style swipe delete option work?',
    a: 'Swipe left to stamp TRASH and stage a screenshot into the Delete Queue, swipe right to stamp STORE and keep it, or swipe up to snooze for 7 days. An Undo button restores your last swipe instantly before anything is moved to Android OS Trash.',
  },
  {
    q: 'Does tempshot upload my screenshots or OCR text anywhere?',
    a: 'No. Every step—image filtration, OCR text extraction, 39-bucket sorting, and duplicate hashing—runs 100% offline on your Android phone. Nothing leaves your device.',
  },
  {
    q: 'Why does tempshot only scan new screenshots after the first run?',
    a: 'tempshot saves a scan watermark timestamp after indexing your gallery. Future scans query only screenshots created after that watermark, keeping updates fast and continuing in the background if minimized.',
  },
];
