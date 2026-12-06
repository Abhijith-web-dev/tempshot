/// Verhoeff dihedral D5 checksum tables for 12-digit Aadhaar validation.
const D_TABLE: [[u8; 10]; 10] = [
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
    [1, 2, 3, 4, 0, 6, 7, 8, 9, 5],
    [2, 3, 4, 0, 1, 7, 8, 9, 5, 6],
    [3, 4, 0, 1, 2, 8, 9, 5, 6, 7],
    [4, 0, 1, 2, 3, 9, 5, 6, 7, 8],
    [5, 9, 8, 7, 6, 0, 4, 3, 2, 1],
    [6, 5, 9, 8, 7, 1, 0, 4, 3, 2],
    [7, 6, 5, 9, 8, 2, 1, 0, 4, 3],
    [8, 7, 6, 5, 9, 3, 2, 1, 0, 4],
    [9, 8, 7, 6, 5, 4, 3, 2, 1, 0],
];

const P_TABLE: [[u8; 10]; 8] = [
    [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
    [1, 5, 7, 6, 2, 8, 3, 0, 9, 4],
    [5, 8, 0, 3, 7, 9, 6, 1, 4, 2],
    [8, 9, 1, 6, 0, 4, 3, 5, 2, 7],
    [9, 4, 5, 3, 1, 2, 6, 8, 7, 0],
    [4, 2, 8, 6, 5, 7, 3, 9, 0, 1],
    [2, 7, 9, 3, 8, 0, 6, 4, 1, 5],
    [7, 0, 4, 6, 9, 1, 3, 2, 5, 8],
];

pub fn verhoeff_valid(digits: &str) -> bool {
    if digits.len() != 12 || !digits.bytes().all(|b| b.is_ascii_digit()) {
        return false;
    }
    if digits.starts_with('0') || digits.starts_with('1') {
        return false;
    }
    let mut c: u8 = 0;
    for (i, b) in digits.bytes().rev().enumerate() {
        let digit = (b - b'0') as usize;
        c = D_TABLE[c as usize][P_TABLE[i % 8][digit] as usize];
    }
    c == 0
}

pub fn is_pan(token: &str) -> bool {
    let b = token.as_bytes();
    b.len() == 10
        && b[0..5].iter().all(|c| c.is_ascii_uppercase())
        && b[5..9].iter().all(|c| c.is_ascii_digit())
        && b[9].is_ascii_uppercase()
}

pub fn is_ifsc(token: &str) -> bool {
    let b = token.as_bytes();
    b.len() == 11
        && b[0..4].iter().all(|c| c.is_ascii_uppercase())
        && b[4] == b'0'
        && b[5..11].iter().all(|c| c.is_ascii_alphanumeric())
}

pub fn is_gstin(token: &str) -> bool {
    let b = token.as_bytes();
    b.len() == 15
        && b[0..2].iter().all(|c| c.is_ascii_digit())
        && b[2..7].iter().all(|c| c.is_ascii_uppercase())
        && b[7..11].iter().all(|c| c.is_ascii_digit())
        && b[11].is_ascii_uppercase()
        && b[12].is_ascii_alphanumeric()
        && b[13] == b'Z'
        && b[14].is_ascii_alphanumeric()
}

#[derive(Clone, Copy, Default)]
pub struct IndianEntityFlags {
    pub has_verhoeff_aadhaar: bool,
    pub has_pan: bool,
    pub has_ifsc: bool,
    pub has_gstin: bool,
    pub has_12d_utr: bool,
    pub has_10d_pnr: bool,
}

pub fn extract_indian_entities(raw_text: &str) -> IndianEntityFlags {
    let mut flags = IndianEntityFlags::default();
    let lower = raw_text.to_lowercase();
    let has_aadhaar_cue = lower.contains("aadhaar") || lower.contains("uidai");
    let has_utr_cue = lower.contains("utr") || lower.contains("upi") || lower.contains("ref");
    let has_pnr_cue = lower.contains("pnr") || lower.contains("irctc") || lower.contains("flight");

    let mut consecutive_digits = String::new();
    for tok in raw_text.split(|c: char| !c.is_ascii_alphanumeric()) {
        if tok.is_empty() {
            continue;
        }
        let upper = tok.to_ascii_uppercase();
        if is_pan(&upper) {
            flags.has_pan = true;
        }
        if is_ifsc(&upper) {
            flags.has_ifsc = true;
        }
        if is_gstin(&upper) {
            flags.has_gstin = true;
        }
        if tok.bytes().all(|b| b.is_ascii_digit()) {
            if tok.len() == 4 {
                consecutive_digits.push_str(tok);
                if consecutive_digits.len() == 12 && verhoeff_valid(&consecutive_digits) {
                    flags.has_verhoeff_aadhaar = true;
                }
            } else {
                consecutive_digits.clear();
            }
            if tok.len() == 12 {
                if verhoeff_valid(tok) && has_aadhaar_cue {
                    flags.has_verhoeff_aadhaar = true;
                } else if has_utr_cue {
                    flags.has_12d_utr = true;
                }
            } else if tok.len() == 10 && has_pnr_cue {
                flags.has_10d_pnr = true;
            }
        } else {
            consecutive_digits.clear();
        }
    }

    flags
}
