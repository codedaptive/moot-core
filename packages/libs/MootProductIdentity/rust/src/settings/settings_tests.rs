// settings/settings_tests.rs — unit tests of `parse_settings`.
//
// This file is the body of the `tests` module of settings.rs, wired by
// `#[cfg(test)] #[path = "settings/settings_tests.rs"] mod tests;`, so `super` is `settings`.

use super::*;

// These tests touch no disk. They sit inside the crate because `parse_settings` is
// pub(crate); the integration tests in tests/ are a separate crate and cannot call it.

#[test]
fn parse_settings_empty_release_catalog_reads_the_default() {
    assert_eq!(parse_settings(r#"{"models":{"release_catalog":""}}"#).models_release_catalog,
        DEFAULT_MODELS_RELEASE_CATALOG);
}

#[test]
fn parse_settings_extracts_daemon_stats_store() {
    let json = r#"{"daemon":{"stats_store":"/tmp/test.sqlite"}}"#;
    let s = parse_settings(json);
    assert_eq!(s.daemon_stats_store.as_deref(), Some("/tmp/test.sqlite"));
}

#[test]
fn parse_settings_absent_key_returns_none() {
    let json = r#"{"daemon":{}}"#;
    let s = parse_settings(json);
    assert!(s.daemon_stats_store.is_none());
}

#[test]
fn parse_settings_empty_string_is_absent() {
    let json = r#"{"daemon":{"stats_store":""}}"#;
    let s = parse_settings(json);
    assert!(s.daemon_stats_store.is_none());
}

// ---- fact_extraction block tests ----

/// All four `fact_extraction` fields are populated beside ignored keys.
#[test]
fn fact_extraction_keys_all_present_return_values() {
    let json = r#"{
                "fact_extraction": {
                    "coreai_asset": "/swift-only.aimodel",
                    "coreai_tokenizer": "/swift-only-tok",
                    "worker_executable": "/opt/legacy/extract-worker",
                    "native_package": "/pkg",
                    "gguf": "/models/nuextract.gguf",
                    "tokenizer": "/models/tokenizer.json",
                    "model_version": "q8-2026-09-14"
                }
            }"#;
    let s = parse_settings(json);
    assert_eq!(
        s.fact_extraction_native_package.as_deref(),
        Some("/pkg"),
        "native_package must be parsed"
    );
    assert_eq!(
        s.fact_extraction_gguf.as_deref(),
        Some("/models/nuextract.gguf"),
        "gguf must be parsed"
    );
    assert_eq!(
        s.fact_extraction_tokenizer.as_deref(),
        Some("/models/tokenizer.json"),
        "tokenizer must be parsed"
    );
    assert_eq!(
        s.fact_extraction_model_version.as_deref(),
        Some("q8-2026-09-14"),
        "model_version must be parsed"
    );
    // The fixture has no `daemon` block, so no stats store is read.
    assert!(s.daemon_stats_store.is_none());
}

/// Absent `fact_extraction` block: the four fields this test checks are `None`.
#[test]
fn fact_extraction_keys_absent_return_nil() {
    let json = r#"{"daemon":{"stats_store":"/s"}}"#;
    let s = parse_settings(json);
    assert!(s.fact_extraction_native_package.is_none(), "absent block → None");
    assert!(s.fact_extraction_gguf.is_none(), "absent block → None");
    assert!(s.fact_extraction_tokenizer.is_none(), "absent block → None");
    assert!(s.fact_extraction_model_version.is_none(), "absent block → None");
}

/// Empty string for any path value is treated as absent (`None`),
/// matching the fail-quiet contract of `daemon_stats_store`.
#[test]
fn fact_extraction_keys_empty_string_treated_as_absent() {
    let json = r#"{
                "fact_extraction": {
                    "worker_executable": "/x",
                    "native_package": "",
                    "gguf": "/models/nuextract.gguf",
                    "tokenizer": "/models/tokenizer.json",
                    "model_version": "q8-2026-09-14"
                }
            }"#;
    let s = parse_settings(json);
    assert!(
        s.fact_extraction_native_package.is_none(),
        "empty native_package must be None"
    );
    // The other three are still present.
    assert!(s.fact_extraction_gguf.is_some());
    assert!(s.fact_extraction_tokenizer.is_some());
    assert!(s.fact_extraction_model_version.is_some());
}
