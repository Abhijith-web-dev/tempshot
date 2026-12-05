pub const HASH_DIM: usize = 2048;
pub const DENSE_DIM: usize = 16;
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

#[inline]
pub fn fnv1a_32(bytes: &[u8]) -> u32 {
    let mut hash: u32 = 0x811c9dc5;
    for &b in bytes {
        hash ^= b as u32;
        hash = hash.wrapping_mul(0x01000193);
    }
    hash
}

fn add_hashed(vec: &mut [f32; TOTAL_DIM], token: &[u8], weight: f32) {
    let h = fnv1a_32(token);
    let idx = (h as usize) % HASH_DIM;
    let sign = if (h >> 31) == 0 { 1.0 } else { -1.0 };
    vec[idx] += sign * weight;
}

pub fn extract_features(
    text: &str,
    flat_ui_ratio: f32,
    ui_edge_sharpness: f32,
    palette_sparsity: f32,
) -> [f32; TOTAL_DIM] {
    let mut feat = [0.0f32; TOTAL_DIM];
    let lower = text.to_lowercase();

    // Tokenize alphanumeric + key symbol tokens
    let mut words: Vec<String> = Vec::with_capacity(64);
    let mut cur = String::new();
    let mut alnum_count: usize = 0;

    for ch in lower.chars() {
        if ch.is_ascii_alphanumeric() {
            alnum_count += 1;
            cur.push(ch);
        } else {
            if !cur.is_empty() {
                words.push(std::mem::take(&mut cur));
            }
        }
    }
    if !cur.is_empty() {
        words.push(cur);
    }

    // Word unigrams + bigrams + char 3/4-grams
    for (i, w) in words.iter().enumerate() {
        if w.len() >= 2 {
            add_hashed(&mut feat, w.as_bytes(), 1.0);
            if w.len() >= 4 && w.len() <= 16 {
                let wb = w.as_bytes();
                for j in 0..=wb.len().saturating_sub(4) {
                    add_hashed(&mut feat, &wb[j..j + 4], 0.35);
                }
            }
        }
        if i + 1 < words.len() {
            let bigram = format!("{}_{}", w, words[i + 1]);
            add_hashed(&mut feat, bigram.as_bytes(), 1.25);
        }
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

    // Dense structural & visual features (16 dims)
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
        && words.iter().any(|w| w.len() >= 4 && w.len() <= 8 && w.chars().all(|c| c.is_ascii_digit()));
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
    d[12] = flat_ui_ratio.clamp(0.0, 1.0);
    d[13] = ui_edge_sharpness.clamp(0.0, 1.0);
    d[14] = palette_sparsity.clamp(0.0, 1.0);
    d[15] = if alnum_count < 8 && (flat_ui_ratio > 0.72 || palette_sparsity > 0.75) {
        1.0
    } else {
        0.0
    };

    feat
}

pub struct QuantizedModel {
    pub num_classes: usize,
    pub dim: usize,
    pub biases: Vec<f32>,
    pub scales: Vec<f32>,
    pub weights_q: Vec<i8>,
}

impl QuantizedModel {
    pub fn to_bytes(&self) -> Vec<u8> {
        let mut out = Vec::with_capacity(16 + self.num_classes * (8 + self.dim));
        out.extend_from_slice(b"TSAI");
        out.extend_from_slice(&1u32.to_le_bytes());
        out.extend_from_slice(&(self.num_classes as u32).to_le_bytes());
        out.extend_from_slice(&(self.dim as u32).to_le_bytes());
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
        if bytes.len() < 16 || &bytes[0..4] != b"TSAI" {
            return None;
        }
        let num_classes = u32::from_le_bytes(bytes[8..12].try_into().ok()?) as usize;
        let dim = u32::from_le_bytes(bytes[12..16].try_into().ok()?) as usize;
        let expected = 16 + num_classes * 8 + num_classes * dim;
        if bytes.len() < expected || dim != TOTAL_DIM {
            return None;
        }
        let mut pos = 16;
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
            biases,
            scales,
            weights_q,
        })
    }

    pub fn predict(
        &self,
        feat: &[f32; TOTAL_DIM],
    ) -> ((usize, f32), (usize, f32)) {
        let mut logits = vec![0.0f32; self.num_classes];
        let mut max_logit = f32::NEG_INFINITY;

        for c in 0..self.num_classes {
            let row = &self.weights_q[c * self.dim..(c + 1) * self.dim];
            let mut dot = 0.0f32;
            for i in 0..self.dim {
                dot += (row[i] as f32) * feat[i];
            }
            let logit = self.biases[c] + self.scales[c] * dot;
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
        ((best_idx, best_p), (second_idx, second_p))
    }
}
