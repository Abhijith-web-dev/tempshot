mod entities;
mod features;

use features::{extract_features, extract_features_v3, LayoutAndVisualCues, QuantizedModel, CLASSES};
use std::slice;
use std::str;
use std::sync::OnceLock;

static MODEL_BYTES: &[u8] = include_bytes!("../../assets/models/rust_35class_model.bin");
static MODEL: OnceLock<Option<QuantizedModel>> = OnceLock::new();

fn get_model() -> Option<&'static QuantizedModel> {
    MODEL
        .get_or_init(|| QuantizedModel::from_bytes(MODEL_BYTES))
        .as_ref()
}

/// Backward-compatible C-ABI entrypoint invoked via `dart:ffi`.
#[no_mangle]
pub unsafe extern "C" fn tempshot_classify_ffi(
    text_ptr: *const u8,
    text_len: usize,
    flat_ui_ratio: f32,
    ui_edge_sharpness: f32,
    palette_sparsity: f32,
    out_class_idx: *mut i32,
    out_confidence: *mut f32,
    out_second_idx: *mut i32,
    out_second_conf: *mut f32,
) -> i32 {
    tempshot_classify_v2_ffi(
        text_ptr,
        text_len,
        flat_ui_ratio,
        ui_edge_sharpness,
        palette_sparsity,
        0.0,
        0.0,
        0.0,
        0.0,
        0.0,
        out_class_idx,
        out_confidence,
        out_second_idx,
        out_second_conf,
    )
}

/// Extended C-ABI entrypoint with spatial ML Kit layout features.
#[no_mangle]
pub unsafe extern "C" fn tempshot_classify_v2_ffi(
    text_ptr: *const u8,
    text_len: usize,
    flat_ui_ratio: f32,
    ui_edge_sharpness: f32,
    palette_sparsity: f32,
    top_fraction: f32,
    bottom_fraction: f32,
    chat_alternation: f32,
    line_height_variance: f32,
    text_coverage: f32,
    out_class_idx: *mut i32,
    out_confidence: *mut f32,
    out_second_idx: *mut i32,
    out_second_conf: *mut f32,
) -> i32 {
    tempshot_classify_v3_ffi(
        text_ptr,
        text_len,
        flat_ui_ratio,
        ui_edge_sharpness,
        palette_sparsity,
        top_fraction,
        bottom_fraction,
        chat_alternation,
        line_height_variance,
        text_coverage,
        out_class_idx,
        out_confidence,
        out_second_idx,
        out_second_conf,
        std::ptr::null_mut(),
        std::ptr::null_mut(),
    )
}

/// v3 C-ABI entrypoint returning calibrated probabilities, energy score, and selective keep_state.
#[no_mangle]
pub unsafe extern "C" fn tempshot_classify_v3_ffi(
    text_ptr: *const u8,
    text_len: usize,
    flat_ui_ratio: f32,
    ui_edge_sharpness: f32,
    palette_sparsity: f32,
    top_fraction: f32,
    bottom_fraction: f32,
    chat_alternation: f32,
    line_height_variance: f32,
    text_coverage: f32,
    out_class_idx: *mut i32,
    out_confidence: *mut f32,
    out_second_idx: *mut i32,
    out_second_conf: *mut f32,
    out_energy_score: *mut f32,
    out_keep_state: *mut u8,
) -> i32 {
    let Some(model) = get_model() else {
        return -1;
    };
    let text = if text_ptr.is_null() || text_len == 0 {
        ""
    } else {
        let bytes = slice::from_raw_parts(text_ptr, text_len);
        str::from_utf8(bytes).unwrap_or("")
    };

    let feat = extract_features(
        text,
        LayoutAndVisualCues {
            flat_ui_ratio,
            ui_edge_sharpness,
            palette_sparsity,
            top_fraction,
            bottom_fraction,
            chat_alternation,
            line_height_variance,
            text_coverage,
            ..Default::default()
        },
    );
    let ((best_idx, best_p), (second_idx, second_p), energy) = model.predict_with_energy(&feat);

    if !out_class_idx.is_null() {
        *out_class_idx = best_idx as i32;
    }
    if !out_confidence.is_null() {
        *out_confidence = best_p;
    }
    if !out_second_idx.is_null() {
        *out_second_idx = second_idx as i32;
    }
    if !out_second_conf.is_null() {
        *out_second_conf = second_p;
    }
    if !out_energy_score.is_null() {
        *out_energy_score = energy;
    }
    if !out_keep_state.is_null() {
        let cls = class_id(best_idx);
        let state = if cls == "blank_captures" || cls == "general" {
            2u8 // unsorted / review
        } else if best_p >= 0.28 && energy <= -2.5 {
            1u8 // stored
        } else {
            2u8 // unsorted / review
        };
        *out_keep_state = state;
    }
    0
}

/// v4 C-ABI entrypoint accepting full 40-dim image-structure + layout cues + ONNX screen label.
#[no_mangle]
pub unsafe extern "C" fn tempshot_classify_v4_ffi(
    text_ptr: *const u8,
    text_len: usize,
    onnx_label_ptr: *const u8,
    onnx_label_len: usize,
    cues_ptr: *const f32,
    cues_len: usize,
    out_class_idx: *mut i32,
    out_confidence: *mut f32,
    out_second_idx: *mut i32,
    out_second_conf: *mut f32,
    out_energy_score: *mut f32,
    out_keep_state: *mut u8,
) -> i32 {
    let Some(model) = get_model() else {
        return -1;
    };
    let text = if text_ptr.is_null() || text_len == 0 {
        ""
    } else {
        let bytes = slice::from_raw_parts(text_ptr, text_len);
        str::from_utf8(bytes).unwrap_or("")
    };
    let onnx_label = if onnx_label_ptr.is_null() || onnx_label_len == 0 {
        ""
    } else {
        let bytes = slice::from_raw_parts(onnx_label_ptr, onnx_label_len);
        str::from_utf8(bytes).unwrap_or("")
    };
    let c = if cues_ptr.is_null() || cues_len == 0 {
        &[][..]
    } else {
        slice::from_raw_parts(cues_ptr, cues_len)
    };
    let get = |i: usize| -> f32 { c.get(i).copied().unwrap_or(0.0) };
    let feat = extract_features_v3(
        text,
        onnx_label,
        LayoutAndVisualCues {
            flat_ui_ratio: get(0),
            ui_edge_sharpness: get(1),
            palette_sparsity: get(2),
            top_fraction: get(3),
            bottom_fraction: get(4),
            chat_alternation: get(5),
            line_height_variance: get(6),
            text_coverage: get(7),
            dark_bg_ratio: get(8),
            bright_bg_ratio: get(9),
            saturation_mean: get(10),
            center_edge_density: get(11),
            grid_line_score: get(12),
            aspect_ratio_norm: get(13),
            top_bottom_contrast: get(14),
            block_count_norm: get(15),
            left_aligned_ratio: get(16),
            center_aligned_ratio: get(17),
            numeric_block_ratio: get(18),
        },
    );
    let ((best_idx, best_p), (second_idx, second_p), energy) = model.predict_with_energy(&feat);

    if !out_class_idx.is_null() {
        *out_class_idx = best_idx as i32;
    }
    if !out_confidence.is_null() {
        *out_confidence = best_p;
    }
    if !out_second_idx.is_null() {
        *out_second_idx = second_idx as i32;
    }
    if !out_second_conf.is_null() {
        *out_second_conf = second_p;
    }
    if !out_energy_score.is_null() {
        *out_energy_score = energy;
    }
    if !out_keep_state.is_null() {
        let cls = class_id(best_idx);
        let state = if cls == "blank_captures" || cls == "general" {
            2u8
        } else if best_p >= 0.28 && energy <= -2.5 {
            1u8
        } else {
            2u8
        };
        *out_keep_state = state;
    }
    0
}

pub fn class_id(idx: usize) -> &'static str {
    CLASSES.get(idx).copied().unwrap_or("general")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn predicts_payment_and_blank_captures() {
        let model = get_model().expect("embedded model");
        let f_pay = extract_features(
            "Google Pay Paid ₹450 to Rahul UPI ID rahul@okaxis UTR 412988310299",
            LayoutAndVisualCues {
                flat_ui_ratio: 0.78,
                ui_edge_sharpness: 0.32,
                palette_sparsity: 0.62,
                ..Default::default()
            },
        );
        let ((idx_pay, conf_pay), _) = model.predict(&f_pay);
        assert_eq!(class_id(idx_pay), "payment");
        assert!(conf_pay > 0.5);

        let f_blank = extract_features(
            "",
            LayoutAndVisualCues {
                flat_ui_ratio: 0.96,
                ui_edge_sharpness: 0.04,
                palette_sparsity: 0.94,
                ..Default::default()
            },
        );
        let ((idx_blank, conf_blank), _) = model.predict(&f_blank);
        assert_eq!(class_id(idx_blank), "blank_captures");
        assert!(conf_blank > 0.5);
    }
}
