// GrantHKDF+DeriveKey.swift: the public HKDF-SHA256 key derivation.

extension GrantHKDF {
    // MARK: - Public API

    /// Derive `outputByteCount` bytes of key material from `inputKeyMaterial`,
    /// a fixed `salt`, and a context-binding `info` string.
    ///
    /// - Parameters:
    ///   - inputKeyMaterial: the raw input keying material (e.g. Ed25519 raw
    ///     private key bytes). High-entropy; the salt does not need to be secret.
    ///   - salt: a fixed-domain salt string (e.g. "mootx01.grant.scope-key.v1").
    ///     Encoded to UTF-8 bytes; treated as a HMAC key by RFC 5869 §2.2.
    ///   - info: context-binding bytes (e.g. scope|grantID|granteeID). Must be
    ///     unique per derived key; encoded directly as the info parameter in expand.
    ///   - outputByteCount: number of output bytes; must be ≤ 32 × 255 (≤ 8160).
    ///     A larger request traps (`expand` precondition).
    ///     Typical usage is 32 (AES-256 key width).
    /// - Returns: exactly `outputByteCount` bytes of derived key material. The
    ///   returned array is caller-owned and this function cannot wipe it; the
    ///   caller must wipe it when done. The intermediate PRK is wiped before return.
    public static func deriveKey(
        inputKeyMaterial: [UInt8],
        salt: String,
        info: [UInt8],
        outputByteCount: Int
    ) -> [UInt8] {
        let saltBytes = Array(salt.utf8)
        var prk = extract(salt: saltBytes, ikm: inputKeyMaterial)
        let okm = expand(prk: prk, info: info, length: outputByteCount)
        secureZero(&prk)
        return okm
    }
}
