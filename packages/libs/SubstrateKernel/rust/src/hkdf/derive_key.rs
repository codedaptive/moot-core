// hkdf/derive_key.rs: RFC 5869 HKDF-SHA256 entry point (extract, then expand).

use crate::sha256;

use super::{expand, extract};

/// RFC 5869 HKDF-SHA256 public entry point.
///
/// Derives `output_byte_count` bytes of key material from `ikm` (input keying
/// material), a fixed-domain `salt` (UTF-8 string), and a context-binding
/// `info` byte slice. `output_byte_count` must be ≤ 32 × 255 (≤ 8160).
///
/// # Panics
///
/// Panics when `output_byte_count` exceeds 8160 (the RFC 5869 limit of
/// 255 × HashLen), via the assertion in `expand`.
///
/// The returned `Vec` is caller-owned. This function cannot wipe it, because it
/// is handed to the caller; the caller must wipe it when done.
///
/// The named `prk` binding is wiped before return. The `[u8; 32]` PRK is returned
/// by value from `extract`, so compiler-generated moves and return-slot copies of
/// it can remain in dead stack frames; those copies are not wiped. The wipe covers
/// the named binding only.
pub fn derive_key(ikm: &[u8], salt: &str, info: &[u8], output_byte_count: usize) -> Vec<u8> {
    let salt_bytes = salt.as_bytes();
    let mut prk = extract(salt_bytes, ikm);
    let okm = expand(&prk, info, output_byte_count);
    sha256::secure_zero(&mut prk);
    okm
}
