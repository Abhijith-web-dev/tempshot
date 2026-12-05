mod features;

use features::{extract_features, QuantizedModel, CLASSES};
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

/// C-ABI entrypoint invoked via `dart:ffi` from Flutter.
/// Returns 0 on success, -1 on invalid pointer/model.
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
    let Some(model) = get_model() else {
        return -1;
    };
    let text = if text_ptr.is_null() || text_len == 0 {
        ""
    } else {
        let bytes = slice::from_raw_parts(text_ptr, text_len);
        str::from_utf8(bytes).unwrap_or("")
    };

    let feat = extract_features(text, flat_ui_ratio, ui_edge_sharpness, palette_sparsity);
    let ((best_idx, best_p), (second_idx, second_p)) = model.predict(&feat);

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
            0.78,
            0.32,
            0.62,
        );
        let ((idx_pay, conf_pay), _) = model.predict(&f_pay);
        assert_eq!(class_id(idx_pay), "payment");
        assert!(conf_pay > 0.5);

        let f_blank = extract_features("", 0.96, 0.04, 0.94);
        let ((idx_blank, conf_blank), _) = model.predict(&f_blank);
        assert_eq!(class_id(idx_blank), "blank_captures");
        assert!(conf_blank > 0.5);
    }
}
