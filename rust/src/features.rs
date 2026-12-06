use crate::entities::extract_indian_entities;

pub const HASH_DIM: usize = 65536; // 2^16 buckets (~2.56 MB int8 for 39 classes)
pub const DENSE_DIM: usize = 40;
pub const TOTAL_DIM: usize = HASH_DIM + DENSE_DIM;

pub const CLASSES: &[&str] = &[
    "ephemeral",
    "qr",
    "payment",
    "bills",
    "medical",
    "reports",
    "timetable",
    "ticket",
    "forms",
    "maps",
    "notes",
    "social",
    "greetings",
    "posters",
    "wishlist",
    "career",
    "coupons",
    "general",
    "protected",
    "slides",
    "code_errors",
    "todo",
    "contacts",
    "memes",
    "quotes",
    "hotels",
    "food_orders",
    "recipes",
    "movies",
    "music",
    "fashion",
    "fitness",
    "gaming",
    "wifi_network",
    "app_settings",
    "wallpapers",
    "calendar_events",
    "news",
    "blank_captures",
];

#[derive(Clone, Copy, Default)]
pub struct LayoutAndVisualCues {
    pub flat_ui_ratio: f32,
    pub ui_edge_sharpness: f32,
    pub palette_sparsity: f32,
    pub top_fraction: f32,
    pub bottom_fraction: f32,
    pub chat_alternation: f32,
    pub line_height_variance: f32,
    pub text_coverage: f32,
    pub dark_bg_ratio: f32,
    pub bright_bg_ratio: f32,
    pub saturation_mean: f32,
    pub center_edge_density: f32,
    pub grid_line_score: f32,
    pub aspect_ratio_norm: f32,
    pub top_bottom_contrast: f32,
    pub block_count_norm: f32,
    pub left_aligned_ratio: f32,
    pub center_aligned_ratio: f32,
    pub numeric_block_ratio: f32,
}

#[inline]
pub fn fnv1a_32(bytes: &[u8]) -> u32 {
    let mut hash: u32 = 0x811c9dc5;
    for &b in bytes {
        hash ^= b as u32;
        hash = hash.wrapping_mul(0x01000193);
    }
    hash
}

fn add_hashed(vec: &mut [f32], token: &[u8], weight: f32) {
    let h = fnv1a_32(token);
    let idx = (h as usize) % HASH_DIM;
    let sign = if (h >> 31) == 0 { 1.0 } else { -1.0 };
    vec[idx] += sign * weight;
}

fn add_canonical_lexicon_tokens(lower: &str, feat: &mut [f32]) {
    // Hinglish / Tanglish / Indian entity canonical tokens
    if lower.contains("bhugtan")
        || lower.contains("paise bheje")
        || lower.contains("paisa")
        || lower.contains("paid to")
        || lower.contains("payment successful")
        || lower.contains("utr")
        || lower.contains("@ok")
        || lower.contains("@ybl")
        || lower.contains("@paytm")
    {
        add_hashed(feat, b"CANON_PAYMENT_SUCCESS", 1.8);
    }
    if lower.contains("due date")
        || lower.contains("antim tithi")
        || lower.contains("bill amount")
        || lower.contains("invoice")
        || lower.contains("gstin")
        || lower.contains("cgst")
        || lower.contains("sgst")
    {
        add_hashed(feat, b"CANON_DUE_DATE_BILL", 1.8);
    }
    if lower.contains("available balance")
        || lower.contains("closing balance")
        || lower.contains("mini statement")
        || lower.contains("account summary")
        || lower.contains("ledger balance")
        || lower.contains("ifsc")
    {
        add_hashed(feat, b"CANON_BANK_STATEMENT", 1.8);
    }
    if lower.contains("pnr")
        || lower.contains("boarding pass")
        || lower.contains("seat")
        || lower.contains("gate")
        || lower.contains("coach")
    {
        add_hashed(feat, b"CANON_TRAVEL_TICKET", 1.7);
    }
    if lower.contains("arriving in")
        || lower.contains("out for delivery")
        || lower.contains("tracking id")
        || lower.contains("order confirmed")
        || lower.contains("return id")
    {
        add_hashed(feat, b"CANON_ORDER_DELIVERY", 1.6);
    }
}

    pub fn extract_features(text: &str, cues: LayoutAndVisualCues) -> Vec<f32> {
        extract_features_v3(text, "", cues)
    }

    pub fn extract_features_v3(
        text: &str,
        onnx_label: &str,
        cues: LayoutAndVisualCues,
    ) -> Vec<f32> {
        let mut feat = vec![0.0f32; TOTAL_DIM];
    let lower = text.to_lowercase();

    let mut words: Vec<String> = Vec::with_capacity(64);
    let mut cur = String::new();
    let mut alnum_count: usize = 0;
    let mut digit_count: usize = 0;
    let mut devanagari_count: usize = 0;
    let mut other_indic_count: usize = 0;

    for ch in lower.chars() {
        let cp = ch as u32;
        if (0x0900..=0x097F).contains(&cp) {
            devanagari_count += 1;
        } else if (0x0980..=0x0D7F).contains(&cp) {
            other_indic_count += 1;
        }
        if ch.is_ascii_alphanumeric() {
            alnum_count += 1;
            if ch.is_ascii_digit() {
                digit_count += 1;
            }
            cur.push(ch);
        } else if !cur.is_empty() {
            words.push(std::mem::take(&mut cur));
        }
    }
    if !cur.is_empty() {
        words.push(cur);
    }

    let script_tag: &[u8] = if devanagari_count > 3 {
        b"deva:"
    } else if other_indic_count > 3 {
        b"indic:"
    } else {
        b"latn:"
    };

    // Word unigrams, bigrams, and script-tagged char 3..5-grams
    for (i, w) in words.iter().enumerate() {
        if w.len() >= 2 {
            add_hashed(&mut feat, w.as_bytes(), 1.0);
            if w.len() >= 3 && w.len() <= 18 {
                let wb = w.as_bytes();
                for n in [3usize, 4, 5] {
                    if wb.len() >= n {
                        let weight = match n {
                            3 => 0.22,
                            4 => 0.35,
                            _ => 0.30,
                        };
                        for j in 0..=wb.len() - n {
                            let mut tagged = Vec::with_capacity(script_tag.len() + n);
                            tagged.extend_from_slice(script_tag);
                            tagged.extend_from_slice(&wb[j..j + n]);
                            add_hashed(&mut feat, &tagged, weight);
                        }
                    }
                }
            }
        }
        if i + 1 < words.len() {
            let bigram = format!("{}_{}", w, words[i + 1]);
            add_hashed(&mut feat, bigram.as_bytes(), 1.25);
        }
    }

    add_canonical_lexicon_tokens(&lower, &mut feat);
    let (kw_fin, kw_travel, kw_med, kw_social, kw_tech) =
        add_keyword_bank_tokens(&lower, &mut feat);
    if !onnx_label.trim().is_empty() {
        let tok = format!("ONNX_{}", onnx_label.trim().to_ascii_lowercase());
        add_hashed(&mut feat, tok.as_bytes(), 1.8);
    }
    let ent = extract_indian_entities(text);
    if ent.has_verhoeff_aadhaar {
        add_hashed(&mut feat, b"ENT_VERHOEFF_AADHAAR", 2.4);
    }
    if ent.has_pan {
        add_hashed(&mut feat, b"ENT_PAN", 2.2);
    }
    if ent.has_ifsc {
        add_hashed(&mut feat, b"ENT_IFSC", 2.0);
    }
    if ent.has_gstin {
        add_hashed(&mut feat, b"ENT_GSTIN", 2.0);
    }
    if ent.has_12d_utr {
        add_hashed(&mut feat, b"ENT_12D_UTR", 1.9);
    }
    if ent.has_10d_pnr {
        add_hashed(&mut feat, b"ENT_10D_PNR", 1.9);
    }

    // Sublinear TF + L2 normalize sparse part
    let mut norm_sq = 0.0f32;
    for v in feat[..HASH_DIM].iter_mut() {
        if *v != 0.0 {
            let s = v.signum() * (1.0 + v.abs().ln());
            *v = s;
            norm_sq += s * s;
        }
    }
    if norm_sq > 0.0 {
        let inv = 1.0 / norm_sq.sqrt();
        for v in feat[..HASH_DIM].iter_mut() {
            *v *= inv;
        }
    }

    // Dense structural, entity, visual & layout features (24 dims)
    let lines: Vec<&str> = lower.lines().filter(|l| !l.trim().is_empty()).collect();
    let line_count = lines.len();
    let avg_line_len = if line_count == 0 {
        0.0
    } else {
        lower.len() as f32 / line_count as f32
    };

    let has_currency = lower.contains('₹')
        || lower.contains('$')
        || lower.contains('€')
        || lower.contains("inr")
        || lower.contains("rs.")
        || lower.contains("rs ");
    let has_upi = lower.contains("@ok")
        || lower.contains("@ybl")
        || lower.contains("@paytm")
        || lower.contains("@upi")
        || lower.contains("utr")
        || lower.contains("upi");
    let has_otp = (lower.contains("otp")
        || lower.contains("verification code")
        || lower.contains("one-time")
        || lower.contains("one time")
        || lower.contains("security code"))
        && words
            .iter()
            .any(|w| w.len() >= 4 && w.len() <= 8 && w.chars().all(|c| c.is_ascii_digit()));
    let has_datetime = (lower.contains("am") || lower.contains("pm")) && lower.contains(':');
    let has_phone_or_email =
        lower.contains("+91") || (lower.contains('@') && lower.contains('.'));
    let has_url_or_qr = lower.contains("http") || lower.contains("qr") || lower.contains("barcode");
    let has_code_syntax = lower.contains("exception")
        || lower.contains("error:")
        || lower.contains("traceback")
        || lower.contains("stderr")
        || lower.contains("exit code")
        || lower.contains("stack trace")
        || lower.contains("npm err")
        || lower.contains("fatal:");
    let has_checklist = lower.contains("[ ]")
        || lower.contains("[x]")
        || lower.contains('☐')
        || lower.contains('☑')
        || lower.contains("to-do")
        || lower.contains("checklist");
    let has_score_or_metric = lower.contains('%')
        || lower.contains("kcal")
        || lower.contains("bpm")
        || lower.contains("pts")
        || lower.contains("high score")
        || lower.contains("xp");
    let has_utr_or_gstin = words
        .iter()
        .any(|w| (w.len() == 12 && w.chars().all(|c| c.is_ascii_digit())) || w.len() == 15)
        && (has_upi || lower.contains("gstin") || lower.contains("invoice"));

    let digit_ratio = if alnum_count == 0 {
        0.0
    } else {
        (digit_count as f32 / alnum_count as f32).clamp(0.0, 1.0)
    };
    let indic_ratio = if text.is_empty() {
        0.0
    } else {
        ((devanagari_count + other_indic_count) as f32 / text.len() as f32).clamp(0.0, 1.0)
    };

    let d = &mut feat[HASH_DIM..];
    d[0] = if has_currency { 1.0 } else { 0.0 };
    d[1] = if has_upi { 1.0 } else { 0.0 };
    d[2] = if has_otp { 1.0 } else { 0.0 };
    d[3] = if has_datetime { 1.0 } else { 0.0 };
    d[4] = if has_phone_or_email { 1.0 } else { 0.0 };
    d[5] = if has_url_or_qr { 1.0 } else { 0.0 };
    d[6] = if has_code_syntax { 1.0 } else { 0.0 };
    d[7] = if has_checklist { 1.0 } else { 0.0 };
    d[8] = if has_score_or_metric { 1.0 } else { 0.0 };
    d[9] = (alnum_count as f32 / 200.0).min(1.0);
    d[10] = (line_count as f32 / 25.0).min(1.0);
    d[11] = (avg_line_len / 50.0).min(1.0);
    d[12] = cues.flat_ui_ratio.clamp(0.0, 1.0);
    d[13] = cues.ui_edge_sharpness.clamp(0.0, 1.0);
    d[14] = cues.palette_sparsity.clamp(0.0, 1.0);
    d[15] = if alnum_count < 8 && (cues.flat_ui_ratio > 0.72 || cues.palette_sparsity > 0.75) {
        1.0
    } else {
        0.0
    };
    d[16] = digit_ratio;
    d[17] = indic_ratio;
    d[18] = if has_utr_or_gstin { 1.0 } else { 0.0 };
    d[19] = cues.top_fraction.clamp(0.0, 1.0);
    d[20] = cues.bottom_fraction.clamp(0.0, 1.0);
    d[21] = cues.chat_alternation.clamp(0.0, 1.0);
    d[22] = cues.line_height_variance.clamp(0.0, 1.0);
    d[23] = cues.text_coverage.clamp(0.0, 1.0);
    d[24] = cues.dark_bg_ratio.clamp(0.0, 1.0);
    d[25] = cues.bright_bg_ratio.clamp(0.0, 1.0);
    d[26] = cues.saturation_mean.clamp(0.0, 1.0);
    d[27] = cues.center_edge_density.clamp(0.0, 1.0);
    d[28] = cues.grid_line_score.clamp(0.0, 1.0);
    d[29] = cues.aspect_ratio_norm.clamp(0.0, 1.0);
    d[30] = cues.top_bottom_contrast.clamp(0.0, 1.0);
    d[31] = cues.block_count_norm.clamp(0.0, 1.0);
    d[32] = cues.left_aligned_ratio.clamp(0.0, 1.0);
    d[33] = cues.center_aligned_ratio.clamp(0.0, 1.0);
    d[34] = cues.numeric_block_ratio.clamp(0.0, 1.0);
    d[35] = kw_fin;
    d[36] = kw_travel;
    d[37] = kw_med;
    d[38] = kw_social;
    d[39] = kw_tech;

    feat
}

fn count_hits(lower: &str, terms: &[&str]) -> f32 {
    let mut hits = 0usize;
    for &t in terms {
        if lower.contains(t) {
            hits += 1;
        }
    }
    (hits as f32 / 3.0).min(1.0)
}

fn add_keyword_bank_tokens(lower: &str, feat: &mut [f32]) -> (f32, f32, f32, f32, f32) {
    let kw_pay = count_hits(
        lower,
        &["upi", "utr", "gpay", "phonepe", "paytm", "imps", "neft", "ifsc", "bhugtan", "paid to", "debited", "credited"],
    );
    let kw_bill = count_hits(
        lower,
        &["tax invoice", "gstin", "cgst", "sgst", "igst", "electricity bill", "broadband bill", "amount due", "due date", "grand total", "subtotal"],
    );
    let kw_med = count_hits(
        lower,
        &["prescription", "rx", "diagnosis", "blood test", "hba1c", "hemoglobin", "lipid profile", "dosage", "clinic", "hospital", "pathology"],
    );
    let kw_report = count_hits(
        lower,
        &["quarterly report", "financial statement", "balance sheet", "audit report", "marksheet", "cgpa", "sgpa", "kpi", "revenue"],
    );
    let kw_travel = count_hits(
        lower,
        &["pnr", "irctc", "boarding pass", "e-ticket", "flight", "coach", "berth", "gate", "hotel", "airbnb", "check-in", "check-out"],
    );
    let kw_social = count_hits(
        lower,
        &["whatsapp", "telegram", "instagram", "linkedin", "liked by", "comments", "reposts", "double tick", "unread messages", "forwarded"],
    );
    let kw_tech = count_hits(
        lower,
        &["exception", "traceback", "stack trace", "rangeerror", "nosuchmethoderror", "stderr", "exit code", "npm err", "fatal:", "panic"],
    );
    let kw_todo = count_hits(
        lower,
        &["[ ]", "[x]", "☐", "☑", "checklist", "to-do", "task list", "action items"],
    );
    let kw_qr = count_hits(
        lower,
        &["scan to pay", "qr code", "upi qr", "bhim upi", "barcode", "scan & pay", "merchant qr"],
    );
    let kw_id = count_hits(
        lower,
        &["aadhaar", "uidai", "government of india", "pan card", "permanent account number", "driving licence", "passport"],
    );

    if kw_pay > 0.0 { add_hashed(feat, b"KW_PAY", 1.5 * kw_pay); }
    if kw_bill > 0.0 { add_hashed(feat, b"KW_BILL", 1.5 * kw_bill); }
    if kw_med > 0.0 { add_hashed(feat, b"KW_MED", 1.5 * kw_med); }
    if kw_report > 0.0 { add_hashed(feat, b"KW_REPORT", 1.5 * kw_report); }
    if kw_travel > 0.0 { add_hashed(feat, b"KW_TRAVEL", 1.5 * kw_travel); }
    if kw_social > 0.0 { add_hashed(feat, b"KW_SOCIAL", 1.5 * kw_social); }
    if kw_tech > 0.0 { add_hashed(feat, b"KW_TECH", 1.5 * kw_tech); }
    if kw_todo > 0.0 { add_hashed(feat, b"KW_TODO", 1.5 * kw_todo); }
    if kw_qr > 0.0 { add_hashed(feat, b"KW_QR", 1.5 * kw_qr); }
    if kw_id > 0.0 { add_hashed(feat, b"KW_ID", 1.5 * kw_id); }

    (
        (kw_pay + kw_bill).min(1.0),
        kw_travel,
        (kw_med + kw_report).min(1.0),
        kw_social,
        (kw_tech + kw_todo).min(1.0),
    )
}

pub struct QuantizedModel {
    pub num_classes: usize,
    pub dim: usize,
    pub temperature: f32,
    pub biases: Vec<f32>,
    pub scales: Vec<f32>,
    pub weights_q: Vec<i8>,
}

impl QuantizedModel {
    pub fn to_bytes(&self) -> Vec<u8> {
        let mut out = Vec::with_capacity(20 + self.num_classes * (8 + self.dim));
        out.extend_from_slice(b"TSAI");
        out.extend_from_slice(&3u32.to_le_bytes());
        out.extend_from_slice(&(self.num_classes as u32).to_le_bytes());
        out.extend_from_slice(&(self.dim as u32).to_le_bytes());
        out.extend_from_slice(&self.temperature.to_le_bytes());
        for &b in &self.biases {
            out.extend_from_slice(&b.to_le_bytes());
        }
        for &s in &self.scales {
            out.extend_from_slice(&s.to_le_bytes());
        }
        for &w in &self.weights_q {
            out.push(w as u8);
        }
        out
    }

    pub fn from_bytes(bytes: &[u8]) -> Option<Self> {
        if bytes.len() < 20 || &bytes[0..4] != b"TSAI" {
            return None;
        }
        let version = u32::from_le_bytes(bytes[4..8].try_into().ok()?);
        if version != 3 {
            return None;
        }
        let num_classes = u32::from_le_bytes(bytes[8..12].try_into().ok()?) as usize;
        let dim = u32::from_le_bytes(bytes[12..16].try_into().ok()?) as usize;
        let temperature = f32::from_le_bytes(bytes[16..20].try_into().ok()?).max(0.1);
        let expected = 20 + num_classes * 8 + num_classes * dim;
        if bytes.len() < expected || dim != TOTAL_DIM {
            return None;
        }
        let mut pos = 20;
        let mut biases = Vec::with_capacity(num_classes);
        for _ in 0..num_classes {
            biases.push(f32::from_le_bytes(bytes[pos..pos + 4].try_into().ok()?));
            pos += 4;
        }
        let mut scales = Vec::with_capacity(num_classes);
        for _ in 0..num_classes {
            scales.push(f32::from_le_bytes(bytes[pos..pos + 4].try_into().ok()?));
            pos += 4;
        }
        let weights_q: Vec<i8> = bytes[pos..pos + num_classes * dim]
            .iter()
            .map(|&u| u as i8)
            .collect();
        Some(Self {
            num_classes,
            dim,
            temperature,
            biases,
            scales,
            weights_q,
        })
    }

    pub fn predict(&self, feat: &[f32]) -> ((usize, f32), (usize, f32)) {
        let (top1, top2, _) = self.predict_with_energy(feat);
        (top1, top2)
    }

    /// Selective-classification inference returning top-2 probabilities and
    /// energy score `E = -T * (max_logit + ln(sum_exp))` for OOD rejection.
    pub fn predict_with_energy(
        &self,
        feat: &[f32],
    ) -> ((usize, f32), (usize, f32), f32) {
        let mut logits = vec![0.0f32; self.num_classes];
        let mut max_logit = f32::NEG_INFINITY;

        for c in 0..self.num_classes {
            let row = &self.weights_q[c * self.dim..(c + 1) * self.dim];
            let mut dot = 0.0f32;
            for i in 0..self.dim {
                if feat[i] != 0.0 {
                    dot += (row[i] as f32) * feat[i];
                }
            }
            let logit = (self.biases[c] + self.scales[c] * dot) / self.temperature;
            logits[c] = logit;
            if logit > max_logit {
                max_logit = logit;
            }
        }

        let mut sum_exp = 0.0f32;
        for l in logits.iter_mut() {
            *l = (*l - max_logit).exp();
            sum_exp += *l;
        }

        let energy = -self.temperature * (max_logit + sum_exp.max(1e-12).ln());

        let mut best_idx = 0usize;
        let mut best_p = -1.0f32;
        let mut second_idx = 0usize;
        let mut second_p = -1.0f32;

        for (i, &e) in logits.iter().enumerate() {
            let p = if sum_exp > 0.0 { e / sum_exp } else { 0.0 };
            if p > best_p {
                second_p = best_p;
                second_idx = best_idx;
                best_p = p;
                best_idx = i;
            } else if p > second_p {
                second_p = p;
                second_idx = i;
            }
        }
        ((best_idx, best_p), (second_idx, second_p), energy)
    }
}
