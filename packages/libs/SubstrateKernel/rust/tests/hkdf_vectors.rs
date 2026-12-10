use substrate_kernel::hkdf;

#[test]
fn expand_length64_matches_prefix_of_length82() {
    let ikm: Vec<u8> = (0x00..0x50).collect();
    let info: Vec<u8> = (0xb0..=0xff).collect();
    // derive_key takes the salt as UTF-8; 80 ASCII "a" bytes, the same salt
    // the Swift twin passes to extract.
    let salt = "a".repeat(80);
    let exact = hkdf::derive_key(&ikm, &salt, &info, 64);
    let longer = hkdf::derive_key(&ikm, &salt, &info, 82);
    assert_eq!(exact.len(), 64);
    assert_eq!(exact, longer[..64]);
}

#[test]
#[should_panic(expected = "HKDF-SHA256 can produce at most 8160 bytes")]
fn derive_key_over8160_bytes_panics() {
    hkdf::derive_key(b"ikm", "salt", b"info", 8161);
}
