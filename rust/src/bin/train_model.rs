#[path = "../entities.rs"]
mod entities;
#[path = "../features.rs"]
mod features;

use features::{extract_features_v3, LayoutAndVisualCues, QuantizedModel, CLASSES, TOTAL_DIM};
use std::collections::HashMap;
use std::fs;
use std::time::Instant;

#[derive(Clone, Default)]
struct StructureProfile {
    flat_ui: f32,
    edge_sharp: f32,
    palette_sp: f32,
    dark_bg: f32,
    bright_bg: f32,
    saturation: f32,
    center_edge: f32,
    grid_score: f32,
    chat_alt: f32,
    left_align: f32,
    center_align: f32,
    numeric_ratio: f32,
    onnx_label: String,
}

#[derive(Clone)]
struct ValidationCase {
    category: String,
    text: String,
    onnx_label: String,
    cues: LayoutAndVisualCues,
}

#[derive(Clone)]
struct CategorySpec {
    name: String,
    keywords: Vec<String>,
    modifiers: Vec<String>,
    samples: Vec<String>,
    structure: StructureProfile,
    validation: Vec<ValidationCase>,
}

// --- Minimal zero-dependency JSON parser for keyword_training_data.json ---
#[derive(Clone, Debug)]
enum JsonVal {
    Null,
    Bool(bool),
    Num(f64),
    Str(String),
    Arr(Vec<JsonVal>),
    Obj(Vec<(String, JsonVal)>),
}

impl JsonVal {
    fn get(&self, key: &str) -> Option<&JsonVal> {
        match self {
            JsonVal::Obj(map) => map.iter().find(|(k, _)| k == key).map(|(_, v)| v),
            _ => None,
        }
    }
    fn as_str(&self) -> Option<&str> {
        match self {
            JsonVal::Str(s) => Some(s.as_str()),
            _ => None,
        }
    }
    fn as_f32(&self) -> Option<f32> {
        match self {
            JsonVal::Num(n) => Some(*n as f32),
            _ => None,
        }
    }
    fn as_str_vec(&self) -> Vec<String> {
        match self {
            JsonVal::Arr(arr) => arr
                .iter()
                .filter_map(|v| v.as_str().map(|s| s.to_string()))
                .collect(),
            _ => Vec::new(),
        }
    }
}

struct JsonParser<'a> {
    bytes: &'a [u8],
    pos: usize,
}

impl<'a> JsonParser<'a> {
    fn new(s: &'a str) -> Self {
        Self { bytes: s.as_bytes(), pos: 0 }
    }
    fn skip_ws(&mut self) {
        while self.pos < self.bytes.len() && self.bytes[self.pos].is_ascii_whitespace() {
            self.pos += 1;
        }
    }
    fn parse(&mut self) -> Result<JsonVal, String> {
        self.skip_ws();
        if self.pos >= self.bytes.len() {
            return Err("unexpected EOF".into());
        }
        match self.bytes[self.pos] {
            b'{' => self.parse_obj(),
            b'[' => self.parse_arr(),
            b'"' => self.parse_str().map(JsonVal::Str),
            b't' => { self.pos += 4; Ok(JsonVal::Bool(true)) }
            b'f' => { self.pos += 5; Ok(JsonVal::Bool(false)) }
            b'n' => { self.pos += 4; Ok(JsonVal::Null) }
            b'-' | b'0'..=b'9' => self.parse_num(),
            c => Err(format!("unexpected byte '{}' at {}", c as char, self.pos)),
        }
    }
    fn parse_str(&mut self) -> Result<String, String> {
        self.pos += 1; // skip opening '"'
        let mut out = String::new();
        while self.pos < self.bytes.len() {
            let b = self.bytes[self.pos];
            self.pos += 1;
            if b == b'"' {
                return Ok(out);
            }
            if b == b'\\' && self.pos < self.bytes.len() {
                let esc = self.bytes[self.pos];
                self.pos += 1;
                match esc {
                    b'"' => out.push('"'),
                    b'\\' => out.push('\\'),
                    b'/' => out.push('/'),
                    b'n' => out.push('\n'),
                    b'r' => out.push('\r'),
                    b't' => out.push('\t'),
                    b'u' if self.pos + 4 <= self.bytes.len() => {
                        let hex = std::str::from_utf8(&self.bytes[self.pos..self.pos + 4]).unwrap_or("0020");
                        if let Ok(cp) = u32::from_str_radix(hex, 16) {
                            if let Some(ch) = char::from_u32(cp) {
                                out.push(ch);
                            }
                        }
                        self.pos += 4;
                    }
                    other => out.push(other as char),
                }
            } else if b < 0x80 {
                out.push(b as char);
            } else {
                // UTF-8 multi-byte sequence starting at self.pos - 1
                let start = self.pos - 1;
                while self.pos < self.bytes.len() && (self.bytes[self.pos] & 0xC0) == 0x80 {
                    self.pos += 1;
                }
                if let Ok(s) = std::str::from_utf8(&self.bytes[start..self.pos]) {
                    out.push_str(s);
                }
            }
        }
        Err("unterminated string".into())
    }
    fn parse_num(&mut self) -> Result<JsonVal, String> {
        let start = self.pos;
        while self.pos < self.bytes.len() {
            let b = self.bytes[self.pos];
            if b.is_ascii_digit() || matches!(b, b'-' | b'+' | b'.' | b'e' | b'E') {
                self.pos += 1;
            } else {
                break;
            }
        }
        let s = std::str::from_utf8(&self.bytes[start..self.pos]).map_err(|e| e.to_string())?;
        let n = s.parse::<f64>().map_err(|e| e.to_string())?;
        Ok(JsonVal::Num(n))
    }
    fn parse_arr(&mut self) -> Result<JsonVal, String> {
        self.pos += 1;
        let mut items = Vec::new();
        loop {
            self.skip_ws();
            if self.pos < self.bytes.len() && self.bytes[self.pos] == b']' {
                self.pos += 1;
                return Ok(JsonVal::Arr(items));
            }
            items.push(self.parse()?);
            self.skip_ws();
            if self.pos < self.bytes.len() && self.bytes[self.pos] == b',' {
                self.pos += 1;
            }
        }
    }
    fn parse_obj(&mut self) -> Result<JsonVal, String> {
        self.pos += 1;
        let mut pairs = Vec::new();
        loop {
            self.skip_ws();
            if self.pos < self.bytes.len() && self.bytes[self.pos] == b'}' {
                self.pos += 1;
                return Ok(JsonVal::Obj(pairs));
            }
            let key = self.parse_str()?;
            self.skip_ws();
            if self.pos < self.bytes.len() && self.bytes[self.pos] == b':' {
                self.pos += 1;
            }
            let val = self.parse()?;
            pairs.push((key, val));
            self.skip_ws();
            if self.pos < self.bytes.len() && self.bytes[self.pos] == b',' {
                self.pos += 1;
            }
        }
    }
}

fn cues_from_profile(p: &StructureProfile, has_text: bool) -> LayoutAndVisualCues {
    LayoutAndVisualCues {
        flat_ui_ratio: p.flat_ui,
        ui_edge_sharpness: p.edge_sharp,
        palette_sparsity: p.palette_sp,
        top_fraction: 0.22,
        bottom_fraction: if p.chat_alt > 0.3 { 0.30 } else { 0.16 },
        chat_alternation: p.chat_alt,
        line_height_variance: if p.center_align > 0.6 { 0.45 } else { 0.16 },
        text_coverage: if has_text { 0.46 } else { 0.02 },
        dark_bg_ratio: p.dark_bg,
        bright_bg_ratio: p.bright_bg,
        saturation_mean: p.saturation,
        center_edge_density: p.center_edge,
        grid_line_score: p.grid_score,
        aspect_ratio_norm: 0.72,
        top_bottom_contrast: (p.bright_bg - p.dark_bg).abs() * 0.4,
        block_count_norm: if has_text { 0.35 } else { 0.05 },
        left_aligned_ratio: p.left_align,
        center_aligned_ratio: p.center_align,
        numeric_block_ratio: p.numeric_ratio,
    }
}

fn load_specs() -> Vec<CategorySpec> {
    let raw = fs::read_to_string("assets/models/keyword_training_data.json")
        .expect("Failed to read assets/models/keyword_training_data.json");
    let root = JsonParser::new(&raw).parse().expect("Invalid JSON");
    let cats_obj = root.get("categories").expect("Missing categories");

    let mut extra_by_cat: HashMap<String, Vec<String>> = HashMap::new();
    if let Ok(extra) = fs::read_to_string("rust/training/extra_samples.txt") {
        for line in extra.lines() {
            let trimmed = line.trim();
            if trimmed.is_empty() || trimmed.starts_with('#') {
                continue;
            }
            if let Some((cat, text)) = trimmed.split_once('|') {
                extra_by_cat
                    .entry(cat.trim().to_string())
                    .or_default()
                    .push(text.trim().to_string());
            }
        }
    }

    let mut specs = Vec::new();
    for &cls in CLASSES {
        let entry = cats_obj
            .get(cls)
            .unwrap_or_else(|| panic!("Missing category '{cls}' in keyword_training_data.json"));
        let keywords = entry.get("keywords").map(|v| v.as_str_vec()).unwrap_or_default();
        let modifiers = entry.get("modifiers").map(|v| v.as_str_vec()).unwrap_or_default();
        let mut samples = entry.get("samples").map(|v| v.as_str_vec()).unwrap_or_default();
        if let Some(ex) = extra_by_cat.get(cls) {
            samples.extend(ex.iter().cloned());
        }

        let st = entry.get("structure");
        let f = |k: &str, d: f32| st.and_then(|o| o.get(k)).and_then(|v| v.as_f32()).unwrap_or(d);
        let profile = StructureProfile {
            flat_ui: f("flatUi", 0.68),
            edge_sharp: f("edgeSharp", 0.30),
            palette_sp: f("paletteSp", 0.52),
            dark_bg: f("darkBg", 0.15),
            bright_bg: f("brightBg", 0.72),
            saturation: f("saturation", 0.22),
            center_edge: f("centerEdge", 0.25),
            grid_score: f("gridScore", 0.20),
            chat_alt: f("chatAlt", 0.03),
            left_align: f("leftAlign", 0.55),
            center_align: f("centerAlign", 0.30),
            numeric_ratio: f("numericRatio", 0.20),
            onnx_label: st
                .and_then(|o| o.get("onnxLabel"))
                .and_then(|v| v.as_str())
                .unwrap_or("other")
                .to_string(),
        };

        let mut validation = Vec::new();
        if let Some(JsonVal::Arr(val_arr)) = entry.get("validation") {
            for item in val_arr {
                let text = item.get("text").and_then(|v| v.as_str()).unwrap_or("").to_string();
                let onnx_label = item
                    .get("onnxLabel")
                    .and_then(|v| v.as_str())
                    .unwrap_or(&profile.onnx_label)
                    .to_string();
                let mut cues = cues_from_profile(&profile, !text.trim().is_empty());
                if let Some(v) = item.get("flatUi").and_then(|x| x.as_f32()) {
                    cues.flat_ui_ratio = v;
                }
                if let Some(v) = item.get("edgeSharp").and_then(|x| x.as_f32()) {
                    cues.ui_edge_sharpness = v;
                }
                if let Some(v) = item.get("paletteSp").and_then(|x| x.as_f32()) {
                    cues.palette_sparsity = v;
                }
                validation.push(ValidationCase {
                    category: cls.to_string(),
                    text,
                    onnx_label,
                    cues,
                });
            }
        }

        specs.push(CategorySpec {
            name: cls.to_string(),
            keywords,
            modifiers,
            samples,
            structure: profile,
            validation,
        });
    }
    specs
}

fn lcg(state: &mut u64) -> u64 {
    *state = state.wrapping_mul(6364136223846793005).wrapping_add(1442695040888963407);
    *state >> 16
}

fn synth_sample(spec: &CategorySpec, rng: &mut u64, idx: usize) -> (String, String, LayoutAndVisualCues) {
    let kw_len = spec.keywords.len().max(1);
    let mod_len = spec.modifiers.len().max(1);
    let smp_len = spec.samples.len().max(1);

    let mode = idx % 10;
    let mut cues = cues_from_profile(&spec.structure, true);
    let jitter = |r: &mut u64, span: f32| -> f32 {
        (((lcg(r) % 201) as f32 / 100.0) - 1.0) * span
    };
    cues.flat_ui_ratio = (cues.flat_ui_ratio + jitter(rng, 0.05)).clamp(0.0, 1.0);
    cues.ui_edge_sharpness = (cues.ui_edge_sharpness + jitter(rng, 0.04)).clamp(0.0, 1.0);
    cues.palette_sparsity = (cues.palette_sparsity + jitter(rng, 0.05)).clamp(0.0, 1.0);
    cues.dark_bg_ratio = (cues.dark_bg_ratio + jitter(rng, 0.05)).clamp(0.0, 1.0);
    cues.bright_bg_ratio = (cues.bright_bg_ratio + jitter(rng, 0.05)).clamp(0.0, 1.0);
    cues.saturation_mean = (cues.saturation_mean + jitter(rng, 0.05)).clamp(0.0, 1.0);
    cues.center_edge_density = (cues.center_edge_density + jitter(rng, 0.04)).clamp(0.0, 1.0);
    cues.grid_line_score = (cues.grid_line_score + jitter(rng, 0.04)).clamp(0.0, 1.0);
    cues.aspect_ratio_norm = if matches!(spec.name.as_str(), "slides" | "movies" | "gaming") {
        (0.45 + jitter(rng, 0.15)).clamp(0.2, 0.85)
    } else {
        (0.72 + jitter(rng, 0.12)).clamp(0.4, 1.0)
    };

    let text = if spec.name == "blank_captures" {
        cues.text_coverage = 0.02;
        if mode < 5 {
            String::new()
        } else {
            spec.samples[(lcg(rng) as usize) % smp_len].clone()
        }
    } else if mode < 2 {
        // Curated sample + occasional OCR 0/O noise
        let base = &spec.samples[(lcg(rng) as usize) % smp_len];
        if mode == 1 {
            base.replace(':', " ").replace('0', "O")
        } else {
            base.clone()
        }
    } else if mode == 9 && matches!(spec.name.as_str(), "qr" | "wallpapers" | "gaming" | "memes" | "posters") {
        // Structure-heavy / minimal-keyword example so image structure drives classification
        cues.text_coverage = 0.08;
        spec.keywords[(lcg(rng) as usize) % kw_len].clone()
    } else {
        // Combinatorial keyword + modifier + secondary keyword synthesis
        let k1 = &spec.keywords[(lcg(rng) as usize) % kw_len];
        let k2 = &spec.keywords[(lcg(rng) as usize) % kw_len];
        let m1 = &spec.modifiers[(lcg(rng) as usize) % mod_len];
        let m2 = &spec.modifiers[(lcg(rng) as usize) % mod_len];
        if k1 == k2 {
            format!("{k1} {m1} {m2}")
        } else {
            format!("{k1} {m1} {k2} {m2}")
        }
    };

    let onnx = if (lcg(rng) % 10) == 0 {
        String::new()
    } else {
        spec.structure.onnx_label.clone()
    };
    (text, onnx, cues)
}

fn main() {
    let t0 = Instant::now();
    let specs = load_specs();
    let num_classes = CLASSES.len();
    let dim = TOTAL_DIM;

    let class_index = |name: &str| -> usize {
        CLASSES.iter().position(|&c| c == name).expect("unknown class")
    };

    // Build an ultra-fast, diverse 1,000,000-example streaming training run:
    // Generate 19,500 distinct synthetic + curated sparse vectors (500 per class)
    // and stream 52 mini-batch epochs => 1,014,000 keyword+image-structure updates!
    let samples_per_class = 500usize;
    let total_unique = num_classes * samples_per_class;
    let epochs = 52usize; // 19,500 * 52 = 1,014,000 streamed training examples

    let mut rng = 0x54454D50_53484F54u64;
    let mut nz_data: Vec<Vec<(usize, f32)>> = Vec::with_capacity(total_unique);
    let mut y_data: Vec<usize> = Vec::with_capacity(total_unique);

    for (c_idx, spec) in specs.iter().enumerate() {
        for s_idx in 0..samples_per_class {
            let (text, onnx, mut cues) = synth_sample(spec, &mut rng, s_idx);
            if spec.name == "general" && (s_idx % 2 == 0) {
                cues = LayoutAndVisualCues::default();
            } else if spec.name != "blank_captures" && (s_idx % 7 == 0) {
                cues = LayoutAndVisualCues {
                    flat_ui_ratio: 0.72,
                    ui_edge_sharpness: 0.34,
                    palette_sparsity: 0.56,
                    ..Default::default()
                };
            }
            let vec = extract_features_v3(&text, &onnx, cues);
            let sparse: Vec<(usize, f32)> = vec
                .into_iter()
                .enumerate()
                .filter(|&(_, v)| v != 0.0)
                .collect();
            nz_data.push(sparse);
            y_data.push(c_idx);
        }
    }

    let mut weights = vec![0.0f32; num_classes * dim];
    let mut biases = vec![0.0f32; num_classes];
    let mut m_w = vec![0.0f32; num_classes * dim];
    let mut v_w = vec![0.0f32; num_classes * dim];
    let mut m_b = vec![0.0f32; num_classes];
    let mut v_b = vec![0.0f32; num_classes];

    let batch_size = 512usize;
    let base_lr = 0.055f32;
    let l2 = 2e-5f32;
    let beta1 = 0.9f32;
    let beta2 = 0.999f32;
    let eps = 1e-8f32;
    let mut step = 0i32;

    let mut order: Vec<usize> = (0..total_unique).collect();
    let mut total_streamed = 0usize;

    for epoch in 1..=epochs {
        // Fisher-Yates shuffle
        for i in (1..order.len()).rev() {
            let j = (lcg(&mut rng) as usize) % (i + 1);
            order.swap(i, j);
        }
        let lr = base_lr
            * (0.5 * (1.0 + (std::f32::consts::PI * epoch as f32 / epochs as f32).cos())).max(0.08);

        for chunk in order.chunks(batch_size) {
            step += 1;
            total_streamed += chunk.len();
            let bs = chunk.len() as f32;
            let mut grad_w = vec![0.0f32; num_classes * dim];
            let mut grad_b = vec![0.0f32; num_classes];
            let mut touched = vec![false; dim];
            let mut touched_idx = Vec::with_capacity(2048);

            for &idx in chunk {
                let feat = &nz_data[idx];
                let target = y_data[idx];
                let mut logits = [0.0f32; 39];
                let mut max_l = f32::NEG_INFINITY;
                for c in 0..num_classes {
                    let row = &weights[c * dim..(c + 1) * dim];
                    let mut dot = biases[c];
                    for &(i, val) in feat {
                        dot += row[i] * val;
                    }
                    logits[c] = dot;
                    if dot > max_l {
                        max_l = dot;
                    }
                }
                let mut sum_e = 0.0f32;
                for l in logits.iter_mut() {
                    *l = (*l - max_l).exp();
                    sum_e += *l;
                }
                for c in 0..num_classes {
                    let p = logits[c] / sum_e;
                    let err = p - if c == target { 1.0 } else { 0.0 };
                    grad_b[c] += err;
                    let g_row = &mut grad_w[c * dim..(c + 1) * dim];
                    for &(i, val) in feat {
                        g_row[i] += err * val;
                        if !touched[i] {
                            touched[i] = true;
                            touched_idx.push(i);
                        }
                    }
                }
            }

            let b1_corr = 1.0 - beta1.powi(step);
            let b2_corr = 1.0 - beta2.powi(step);
            for c in 0..num_classes {
                let gb = grad_b[c] / bs;
                m_b[c] = beta1 * m_b[c] + (1.0 - beta1) * gb;
                v_b[c] = beta2 * v_b[c] + (1.0 - beta2) * gb * gb;
                biases[c] -= lr * (m_b[c] / b1_corr) / ((v_b[c] / b2_corr).sqrt() + eps);

                let off = c * dim;
                for &i in &touched_idx {
                    let idx = off + i;
                    let g = (grad_w[idx] / bs) + l2 * weights[idx];
                    m_w[idx] = beta1 * m_w[idx] + (1.0 - beta1) * g;
                    v_w[idx] = beta2 * v_w[idx] + (1.0 - beta2) * g * g;
                    weights[idx] -= lr * (m_w[idx] / b1_corr) / ((v_w[idx] / b2_corr).sqrt() + eps);
                }
            }
        }
    }

    // Quantize per-class weights to i8
    let mut scales = vec![0.0f32; num_classes];
    let mut weights_q = vec![0i8; num_classes * dim];
    for c in 0..num_classes {
        let row = &weights[c * dim..(c + 1) * dim];
        let max_abs = row.iter().fold(0.0f32, |acc, &w| acc.max(w.abs()));
        let scale = if max_abs > 1e-9 { max_abs / 127.0 } else { 1.0 };
        scales[c] = scale;
        for i in 0..dim {
            weights_q[c * dim + i] = (row[i] / scale).round().clamp(-127.0, 127.0) as i8;
        }
    }

    let model = QuantizedModel {
        num_classes,
        dim,
        temperature: 1.05,
        biases,
        scales,
        weights_q,
    };

    let bytes = model.to_bytes();
    let reloaded = QuantizedModel::from_bytes(&bytes).expect("reloaded TSAI v3");

    // 1) Training corpus accuracy
    let mut train_correct = 0usize;
    for (feat, &target) in nz_data.iter().zip(y_data.iter()) {
        let mut dense = vec![0.0f32; dim];
        for &(i, v) in feat {
            dense[i] = v;
        }
        let ((pred, _), _) = reloaded.predict(&dense);
        if pred == target {
            train_correct += 1;
        }
    }

    // 2) Holdout Predict Validation Gate (keyword + image structure -> category label)
    let mut val_total = 0usize;
    let mut val_correct = 0usize;
    let mut failures = Vec::new();
    for spec in &specs {
        for vc in &spec.validation {
            val_total += 1;
            let feat = extract_features_v3(&vc.text, &vc.onnx_label, vc.cues);
            let ((pred_idx, conf), _, energy) = reloaded.predict_with_energy(&feat);
            let pred_name = CLASSES[pred_idx];
            if pred_idx == class_index(&vc.category) {
                val_correct += 1;
            } else {
                failures.push(format!(
                    "expected={} predicted={} (conf={:.3}, E={:.2}) text=\"{}\"",
                    vc.category, pred_name, conf, energy, vc.text
                ));
            }
        }
    }

    println!(
        "Streamed {} keyword+image-structure examples in {:.2}s",
        total_streamed,
        t0.elapsed().as_secs_f32()
    );
    println!(
        "Quantized 39-class train accuracy: {}/{} ({:.1}%)",
        train_correct,
        nz_data.len(),
        100.0 * train_correct as f32 / nz_data.len() as f32
    );
    println!(
        "Predict validation accuracy: {}/{} ({:.1}%)",
        val_correct,
        val_total,
        100.0 * val_correct as f32 / val_total.max(1) as f32
    );

    if !failures.is_empty() {
        for f in &failures {
            eprintln!("VALIDATION MISMATCH: {f}");
        }
        std::process::exit(1);
    }

    fs::create_dir_all("assets/models").expect("assets/models dir");
    fs::write("assets/models/rust_35class_model.bin", &bytes).expect("write model bin");
    println!(
        "Wrote assets/models/rust_35class_model.bin ({} bytes, TSAI v3)",
        bytes.len()
    );
}
