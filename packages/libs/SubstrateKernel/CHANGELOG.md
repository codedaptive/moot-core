# SubstrateKernel: Changelog

## 2026-10-29: machinery-sweep-3 (K-754, K-766): Specification, interface and changelog histories no longer name team roles or review agents, with the recorded facts unchanged: SubstrateKernel's changelog, SubstrateLib (SPEC and INTERFACE 3.3.2), SubstrateML (SPEC 3.0.1), ARIA_MCP's 9.0.8 to 9.0.11 entries, which now state their version class plainly (SPEC and INTERFACE 9.0.12), and FactExtractionKit's test comments, fixture descriptions and 8.0.0 entry (SPEC and INTERFACE 8.0.1); LocusKit's agent guide states its current SPEC and INTERFACE version, 7.0.0.

## 2026-10-24: avx512-honest-dispatch (MOOT_MATH_SPEEDTEST B-3, S-31, S-43; K-547): on x86_64 machines without AVX-512 VPOPCNTDQ, an explicit AVX-512 kernel request now returns the scalar kernel, so the speed-test benches skip AVX-512 instead of reporting scalar numbers under its name. Where AVX-512 is live, the benches time only the Hamming operations it accelerates. The Swift Metal availability probe now matches the dispatcher, and the speed-test SPEC states the five shared fdc workloads. SubstrateKernel SPEC and INTERFACE 1.7.5; moot-math-speedtest SPEC and INTERFACE 4.0.0.

## 2026-10-24: substratetypes-defects-2 (K-518, R-14): SubstrateTypes and SubstrateKernel twin names; Swift UUID-rejection twin; SPEC/INTERFACE 3.0.1.

## 2026-10-24: substratetypes-defects (K-515, K-516, K-517, K-518, K-544): SubstrateTypes test pairs now share names across Swift and Rust, a Swift test rejects the same seven malformed audit-log UUIDs as Rust, and the specification labels the two remaining known gaps (audit-log constructors keep the last colliding entry; Swift accepts a NUL-suffixed UUID in an audit entry) with their bug ids. SubstrateTypes SPEC and INTERFACE 3.0.2.

## 2026-10-24: kernel-lock-comment: the SubstrateKernel test lock's header comment now describes its own single exclusive mode instead of pointing at other kits' locks, which have since gained a shared mode; comment only.

## 2026-10-24: fdc-load-cost (S-4, K-494): Loading the FDC semantic model and hashing content are much faster in debug builds. The Swift SHA-256 used for audit content IDs and model loading is about 19 times faster, with byte-identical output checked against an independent reference in both ports and its private buffers still wiped. The model file is decoded in one pass that accepts and rejects exactly the layouts it did before. SUBSTRATEKERNEL SPEC and INTERFACE 1.7.4; LATTICELIB SPEC and INTERFACE 1.12.3.

## 2026-10-24: test-migration-SubstrateKernel (no K or R ids): SubstrateKernel's five Rust integration-test files now build as one test program. Every test that triggers or counts kernel-selection telemetry shares one lock, including the AVX-512 dispatcher test. SUBSTRATEKERNEL SPEC and INTERFACE 1.7.3 describe the layout; no contract change.

## 2026-10-19: kernel-spec-gaps (R-125, R-151): SPEC § 9 item 2 and the batch-op caller text corrected; spec and interface at 1.7.2

**Request:** kernel-spec-gaps (findings K-65, K-66; R-125, R-151)

- SUBSTRATEKERNEL_SPEC § 9 item 2: the serial `l2Normalize` loop stays; parallel evaluation only if a measurement shows it pays; tracked on the 1.2 roadmap (R-125).
- SUBSTRATEKERNEL_SPEC § 5.4 and the INTERFACE batch float SimHash row: SubstrateML's `projectBatch` / `project_batch` call the batch op; nothing above SubstrateML calls those yet; provider wiring is measured 1.2 work (R-151). SPEC and INTERFACE at 1.7.2; no code or contract change.

## 2026-10-19: ee-path-citations: SPEC § 9 no longer cites a private path; spec and interface at 1.7.1

**Request:** ee-path-citations (R-137)

- SUBSTRATEKERNEL_SPEC § 9 names "the maintainer lane guide" instead of the lane guide's repository path. SPEC and INTERFACE at 1.7.1; no code or contract change.

## 2026-10-19: kernel-spec-gaps: runtime selection list, batch float SimHash, RFC 6234 / audit / HammingNN CRC vectors; spec at 1.7.0

**Request:** kernel-spec-gaps

- Runtime kernel selection walks a priority list (Swift: Metal > NEON > SIMD > Scalar; Rust: Simd > Scalar), filtered by host availability and admitted per the measured backend decisions. Observable selection is unchanged: arm64 gets SimdKernel, otherwise ScalarKernel. Metal availability is a memoized one-shot probe.
- New `floatSimHashProjectBatch` / `float_simhash_project_batch`: scalar default; SimdKernel override (vertical SIMD across hyperplanes) from 4 vectors up, bit-identical to scalar.
- Conformance vectors added: audit content-ID SHA-256 preimage; RFC 6234 SHA-256 cases 1, 2, 3, 4, 6, 8, 10 and the randomtest (cases 5, 7, 9 are bit-length messages outside the byte API); HammingNN top-K CRC pin over the 32-case harness fixture.
- Fix: the documented HammingNN CRC is 0xf115c6ea (harness little-endian rendering "0xeac615f1"); 0xb1a25c93 was wrong.

## 2026-10-18: Kernel review defects fixed in both ports; HKDF/SHA-256 wiping; spec sync to 1.6.0

**Request:** kernel-defects (comment-review-1017 findings C1-C14, S1)

- NeonKernel: a 256-bit Hamming distance of 256 no longer wraps to 0 (lanes widen to UInt16 before the sum). The fingerprint load is unaligned, because Fingerprint256 is only 8-byte aligned.
- MetalKernel: concurrent calls on one instance are serialised by a MetalBufferPool lock held across the whole pooled dispatch.
- MetalShaderDriftTests compares the embedded shader with the canonical glref .metal file, declaration by declaration.
- The dead `canImport(simd)` arms are removed.
- Rust PackedFamily: a short plane panics, naming the plane, the mask, and the expected and actual word counts.
- Rust SimdKernel: top-K and batched SimHash are compared with ScalarKernel in the crate's own tests.
- AVX-512: one conformance test proves scalar fallback on every host. The hardware test is `#[ignore]`d and asserts VPOPCNTDQ is present. AVX-512 is used only on an explicit `of_kind(Avx512)` request.
- Crate version 1.0.0; `VERSION = env!("CARGO_PKG_VERSION")`; `rust-version` 1.89.
- Rename: `PortableKernel.assertEqual` is now `topKAgrees` (Swift) and `PortableKernel::assert_equal` is now `top_k_agrees` (Rust). Both return Bool and do not assert.
- HKDF, HMAC and SHA-256 wipe their internal secret buffers in both ports (memset_s in Swift; write_volatile + compiler_fence in Rust). Caller-owned inputs and the returned key are not wiped by the callee.
- Tests: the real RFC 5869 A.2 and RFC 4231 TC6 vectors, in both ports.
- Test typo fixed: `l2NormalizeCanonicalThreeFour`. GlobalTestLock: needless `await` warnings fixed.
- SUBSTRATEKERNEL_SPEC and SUBSTRATEKERNEL_INTERFACE are at 1.6.0.

## 2026-06-28: Security: CPUID guard verification and explicit test coverage

**Branch:** `secfix/punt-kernel`
**Finding:** Security audit against the dark AVX-512 VPOPCNTQ Hamming-NN backend
shipped 2026-06-27. The concern: `kernel_avx512.rs` compiles and links on x86_64
and is reachable via `PortableKernel::of_kind(KernelKind::Avx512)`. Any path
invoking the `unsafe` AVX-512 intrinsics without a runtime CPUID check is
undefined behaviour (SIGILL) on CPUs without `avx512f` + `avx512vpopcntdq`.

**Verification: guard was present from the initial commit:**

The `Avx512HammingKernel` struct carries a dedicated runtime feature-check method:

```rust
pub fn has_avx512_vpopcntdq() -> bool {
    is_x86_feature_detected!("avx512f")
        && is_x86_feature_detected!("avx512vpopcntdq")
}
```

Both entry points into the unsafe intrinsics check this guard before the `unsafe`
call and fall back to scalar when the feature is absent:

- `hamming_distance_256`: line 326 of `kernel_avx512.rs`
- `hamming_distance_batch`: line 352 of `kernel_avx512.rs`
- `hamming_top_k`: delegates to `hamming_distance_batch` (already guarded)
- All other trait methods (`popcount64`, `or_reduce_256`, `simhash_block`) do not
  call AVX-512 intrinsics.

**Hardening applied in this commit:**

1. **`kernel_avx512.rs`**, Added "CPUID Safety Invariant" section to the module
   header explaining: (a) `#[target_feature]` is a compile-time emission directive
   only, it does not guard runtime execution; (b) `is_x86_feature_detected!` is the
   runtime precondition; (c) the invariant that no unsafe AVX-512 call may occur
   without a preceding positive `has_avx512_vpopcntdq()` check.

2. **`kernel.rs`**: Replaced the brief comment above `KernelKind::Avx512` in
   `PortableKernel::of_kind` with an explicit CPUID safety contract note explaining
   what the guard guarantees and why omitting it would be UB / SIGILL.

3. **`tests/avx512_hamming_conformance.rs`**: Added cross-platform test
   `cpuid_guard_prevents_intrinsics_without_feature`:
   - Runs on aarch64 and x86_64.
   - On aarch64: proves `of_kind(Avx512)` returns scalar (module absent).
   - On x86_64 without AVX-512: proves `of_kind(Avx512)` returns scalar-identical
     results without SIGILL (the combined proof of correct fallback AND absence of
     intrinsic execution: a SIGILL would crash the test before the assertion).
   - On x86_64 WITH AVX-512: proves the fast path is also bit-identical to scalar.
   - Exercises 20 candidates (2 × 8-element main-loop groups + 4-element tail).
   - Seed: 0xCAFEBABEDEADBEEF (canonical conformance seed, cookbook § 18.1).

**Dark-path posture unchanged:**

`PortableKernel::for_current_platform()` never selects `Avx512HammingKernel`.
Scalar remains the live oracle. Gate-enable requires MatrixSprint perf proof on real
AVX-512 VPOPCNTDQ hardware (P11-VAL-015).
