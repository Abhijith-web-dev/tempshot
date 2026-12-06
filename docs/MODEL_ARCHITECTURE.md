# tempshot — On-Device Model Architecture & Working Flow

This document describes the complete on-device **Image Classification**, **OCR Filtration**, **39-Bucket Splitting**, and **Duplicate Clustering** architecture implemented in **tempshot**.

---

## 1. End-to-End Working Flow

```mermaid
flowchart TD
    A["GalleryService.scanScreenshotsAlbum()<br/>Incremental DateTimeCond Watermark<br/>8-worker concurrency • 24-item SQLite batch"] --> B["_shouldSkipBeforeDecode(asset)<br/>0ms EXIF / DCIM Camera Filter"]
    B -->|"Screenshot / Non-EXIF graphic"| C["OnnxScreenClassifier (Isolate.run)<br/>256px NCHW + 24 UI Screen Classes<br/>+ flatUiRatio, uiEdgeSharpness, paletteSparsity, 64-bit dHash"]
    B -->|"Camera Photo"| Z["Mark as ignored stub"]

    C -->|"Non-screenshot photo<br/>(other/camera/gallery/profile & flatUiRatio < 0.14)"| Z
    C -->|"UI / Document / Graphic"| D["Google ML Kit TextRecognizer (Latin)<br/>Spatial Top-14% Status-Bar Chrome Check + Raw OCR"]

    D --> E["OcrClassifierService.classifyText()<br/>Regex & Keyword Scorers (Protected IDs, OTP, QR, Medical, etc.)"]
    E --> F["RustAiClassifier (libtempshot_ai.so via dart:ffi)<br/>2064-dim FNV-1a + Dense Features -> int8 Softmax (39 Buckets)"]
    F --> G["AutoFilterConfirmationModel (auto_confirm_model.json)<br/>Stage A: Logistic Worth-Storing Filter (threshold 0.48)<br/>Stage B: Payment vs Bills Logit Disambiguation"]

    G -->|"shouldStore == false"| Z
    G -->|"Confirmed Category + TTL"| H["AppDatabase (Drift SQLite v11)<br/>ZLib Level-9 ocrCompressed + Search Index + 64-bit dHash"]
```

---

## 2. Scanning & Concurrency Pipeline (`GalleryService`)

- **Source:** `lib/core/services/gallery_service.dart`
- **Incremental Delta Scan:** Stores `last_scan_watermark_ms` in SQLite preferences and uses `FilterOptionGroup` (`DateTimeCond`) so subsequent scans only inspect screenshots added after the watermark.
- **Pre-Decode Camera Gate (`_shouldSkipBeforeDecode`):** Filters out explicit DCIM camera photos in `0 ms` before image decoding, while keeping cropped screenshots and WhatsApp graphics.
- **Throughput:** Runs bounded `8`-worker parallel processing (`_concurrency = 8`) with `24`-item batched SQLite commits (`_dbBatchSize = 24`) and background continuation via `WorkManager` (`lib/core/services/background_worker_service.dart`).

---

## 3. Model 1 — Visual Screen Classification (`OnnxScreenClassifier`)

- **Source:** `lib/core/services/onnx_screen_classifier.dart`
- **Asset:** `assets/models/phone_screen_classifier.fp16.onnx` (`16.62 MB`, `flutter_onnxruntime`, `intraOpNumThreads: 4`)
- **Background Isolate Preprocessing (`Isolate.run`):**
  1. Resizes the image so the longest side is at most `256px` (`maxLongestSidePx = 256`), then pads height/width to multiples of `32`.
  2. Converts RGB pixels to normalized NCHW `Float32List` (`mean = [0.485, 0.456, 0.406]`, `std = [0.229, 0.224, 0.225]`).
  3. Computes 4 visual/perceptual features in the same pass:
     - `dHash`: 64-bit perceptual difference hash (`16`-hex string) for $O(N)$ duplicate clustering.
     - `flatUiRatio`: proportion of flat/uniform UI background regions.
     - `uiEdgeSharpness`: sharpness of UI element and text edges.
     - `paletteSparsity`: color palette concentration (high on UI/blank screens, low on natural photos).
- **Outputs:**
  - **24 Screen Labels:** `audio`, `calendar`, `camera`, `comments`, `contacts`, `email`, `excel`, `feed`, `finances`, `food`, `gallery`, `game`, `generic`, `maps`, `message-chat`, `message-list`, `notes`, `other`, `post`, `profile`, `reading`, `shopping`, `streaming`, `weather`.
  - **3 Safety Labels:** `hot`, `nsfw`, `safe`.
- **Early Visual Bypass:** Non-screenshot-path images labeled `other`, `camera`, `gallery`, or `profile` with `flatUiRatio < 0.14` and `uiEdgeSharpness < 0.02` skip ML Kit OCR completely.

---

## 4. Model 2 — Custom Rust 39-Class Splitting AI (`tempshot_ai`)

- **Sources:**
  - Rust crate: `rust/src/features.rs`, `rust/src/lib.rs`, `rust/src/bin/train_model.rs`
  - Dart bridge: `lib/core/services/rust_ai_classifier.dart`
- **Assets & Native Libraries:**
  - Quantized model binary: `assets/models/rust_35class_model.bin` (`80,824` bytes / ~79 KB, `TSAI` header)
  - Android `.so` binaries (`dart:ffi` `tempshot_classify_ffi`): `android/app/src/main/jniLibs/{arm64-v8a,armeabi-v7a,x86_64}/libtempshot_ai.so`
  - Pure-Dart fallback runs the bit-identical quantized `int8` dot-product + softmax on headless tests and non-Android targets.

### Feature Vector (`2,064` Dimensions)

1. **2,048 Sparse Hashed N-grams (`HASH_DIM = 2048`):**
   - FNV-1a 32-bit signed feature hashing over word unigrams (`1.0`), word bigrams (`1.25`), and character 4-grams (`0.35`, for OCR typo resilience).
   - Transformed with sublinear TF (`1 + ln(|v|)`) and L2 normalization.
2. **16 Dense Structural & Visual Features (`DENSE_DIM = 16`):**
   - `has_currency`, `has_upi_handle`, `has_otp_digits`, `has_datetime`, `has_phone_or_email`, `has_url_or_qr`, `has_code_syntax`, `has_checklist`, `has_score_or_metric`, `alnum_density`, `line_density`, `avg_line_len`, `flat_ui_ratio`, `ui_edge_sharpness`, `palette_sparsity`, and `is_blank_or_low_text` (`alnum_count < 8 && (flat_ui_ratio > 0.72 || palette_sparsity > 0.75)`).

### Training, Quantization & 39 Buckets

- Trained with multi-class Cross-Entropy, L2 regularization (`2e-5`), and Adam (`260` epochs, cosine LR decay) on curated + noise/UI-jitter-augmented samples.
- Quantized per class to signed `int8` (`-127..127`) with `f32` `scales` and `biases`.
- **39 Output Categories (`ScreenshotCategory` in `lib/core/constants/classification_rules.dart`):**
  - Core/legacy buckets (`19`): `ephemeral`, `qr`, `payment`, `bills`, `medical`, `reports`, `timetable`, `ticket`, `forms`, `maps`, `notes`, `social`, `greetings`, `posters`, `wishlist`, `career`, `coupons`, `general`, `protected`.
  - Specialized lifestyle/work/utility buckets (`20`): `slides`, `code_errors`, `todo`, `contacts`, `memes`, `quotes`, `hotels`, `food_orders`, `recipes`, `movies`, `music`, `fashion`, `fitness`, `gaming`, `wifi_network`, `app_settings`, `wallpapers`, `calendar_events`, `news`, `blank_captures`.

### Fusion Rules (`OcrClassifierService.classifyText`)

- High-confidence protected patterns (`Aadhaar`/`PAN` → `protected`, OTP digits → `ephemeral`, PNR/Tracking IDs → `ticket`, `medical`, `qr`, `payment`, `bills`) are preserved from override.
- Accidental/blank captures (`trimmedLen < 10` with high `flatUiRatio` or `paletteSparsity`) route to `blank_captures` (`1h` TTL).
- `general` or overlapping heuristic candidates are refined by `RustAiClassifier` (`>= 0.45` from `general`, `>= 0.28` for specialized Rust categories).

---

## 5. Model 3 — Auto Data Filtration & Disambiguation (`AutoFilterConfirmationModel`)

- **Source:** `lib/core/services/auto_filter_confirm_model.dart`
- **Asset:** `assets/models/auto_confirm_model.json` (`version: 3`, `filterThreshold: 0.48`)
- **Stage A — Auto Data Filtration (`P(worth_storing)`):**
  - Logistic classifier (`sigmoid(bias + Σ w_i * f_i)`) combining `hasUiChrome (+1.4)`, `isScreenshotPathOrSubtype (+1.6)`, `hasStructuredDocSignal (+1.5)`, `ocrCleanStructured (+1.3)`, `flatUiHigh (+1.25)`, `alnumDensityOk (+1.0)`, `edgeSharpUi (+0.9)`, `sparseUiPalette (+0.75)` against `hasCameraExif (-2.8)`, `ocrIsGibberish (-2.6)`, `isNoTextPhotoVisual (-2.4)`, and `isLowValueSingleLine (-1.3)`.
  - Preserves `blank_captures` (`filterReason: 'blank_capture'`) and `wallpapers` while rejecting gibberish OCR noise and non-screenshot camera photos.
- **Stage B — `payment` vs `bills` Disambiguation:**
  - Competes `payment` logits (`confirmedTransfer`, `upiVpaWithAmount`) against `bills` logits (`hasBillInvoiceMarker`, `hasTaxTaxationMarker`, `hasUtilityDueMarker`, `hasSubtotalOrGrandTotal`) with negative cross-weights against promos, chats, wishlists, reports, QR scan pages, and event posters.

---

## 6. Storage Compression & Duplicate Clustering (`AppDatabase`)

- **Source:** `lib/core/database/app_database.dart`
- **Zero File Duplication:** Stores only `MediaStore` asset IDs and file path references—never duplicates screenshot images.
- **OCR Compression:** Compresses extracted OCR text using `ZLibCodec(level: 9)` into `ocrCompressed`, alongside `buildCompactSearchIndex` and `makeOcrPreview`.
- **Duplicate Clustering (`OcrClassifierService.findDuplicateClusters`):** Combines `64-bit dHash` Hamming distance with burst-capture timestamp/dimension matching (`isBurstDuplicate`, within `5` seconds).
