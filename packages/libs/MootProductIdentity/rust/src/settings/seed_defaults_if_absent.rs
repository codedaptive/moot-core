// settings/seed_defaults_if_absent.rs — seed the default `daemon.stats_store`.

use super::{readable_root, resolve_write_path, write_atomically, FILE_NAME, UNREADABLE};
use std::path::Path;

/// Write the default `config.json` when `daemon.stats_store` is absent.
///
/// Idempotent: when `daemon.stats_store` is already set to a non-empty value,
/// a second call leaves the file untouched and returns `Ok(true)`. A missing
/// file is created holding only the seeded key, and so is the destination of a
/// dangling symbolic link at `config.json`. A dangling link whose destination's
/// directory is missing fails the write: that directory is not created.
///
/// An existing file is refused, with `Err` and its bytes unchanged, when it
/// cannot be read (an I/O error, or bytes that are not UTF-8), when the
/// readability rule refuses its text (`config_json::is_readable`), when its
/// root is not a JSON object, or when its `daemon` value is present but is not
/// an object. Writing over any of these would discard content the seeder cannot
/// see or cannot keep beside `stats_store`. The rule runs before the "already
/// set" check, so an unreadable file is refused even when its `stats_store` is
/// set.
///
/// The write is atomic (SPEC I-8) and goes through symbolic links: the new content
/// is written to a temporary sibling of the file that `config.json` resolves to,
/// and renamed over that file, so a failed write leaves it unchanged and no
/// temporary file behind. Each link stays a link, and the file keeps its permission
/// bits (see `write_atomically`).
///
/// Called by `mootx01 install`, and by `mootx01 upgrade` through
/// `install_convergence::run`, whose first step seeds the settings.
///
/// Returns `Ok(true)` when `daemon.stats_store` is already set (no-op),
/// `Ok(false)` when the file was written, and `Err` when the file is refused as
/// above or the write fails.
pub fn seed_defaults_if_absent(
    config_dir: &Path,
    default_stats_store_path: &str,
) -> std::io::Result<bool> {
    let path = config_dir.join(FILE_NAME);
    // A write failure gets the writers' reason, with the OS detail after the colon.
    let write_failed = |error: std::io::Error| {
        std::io::Error::new(error.kind(), format!("config.json could not be written: {error}"))
    };
    // The read and the write both name the file the link chain ends at, resolved once.
    let resolved = resolve_write_path(&path).map_err(write_failed)?;
    let mut root = match std::fs::read(&resolved) {
        Ok(bytes) => readable_root(&bytes).map_err(|reason| {
            std::io::Error::new(std::io::ErrorKind::InvalidData, reason)
        })?,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => serde_json::Map::new(),
        // A file that cannot be read gets the writers' reason; the OS error kind is kept.
        Err(error) => return Err(std::io::Error::new(error.kind(), UNREADABLE)),
    };
    // A `daemon` value that is not an object cannot hold `stats_store`, and
    // overwriting it would discard what the operator wrote, so it is refused.
    let mut daemon = match root.get("daemon") {
        None => serde_json::Map::new(),
        Some(serde_json::Value::Object(map)) => map.clone(),
        Some(_) => {
            return Err(std::io::Error::new(
                std::io::ErrorKind::InvalidData,
                "config.json daemon is not a JSON object",
            ))
        }
    };
    // Already set to a non-empty value: leave the file untouched.
    let existing = daemon
        .get("stats_store")
        .and_then(|v| v.as_str())
        .filter(|s| !s.is_empty());
    if existing.is_some() {
        return Ok(true);
    }
    daemon.insert(
        "stats_store".to_owned(),
        serde_json::Value::String(default_stats_store_path.to_owned()),
    );
    root.insert("daemon".to_owned(), serde_json::Value::Object(daemon));
    if let Some(parent) = path.parent() {
        std::fs::create_dir_all(parent).map_err(write_failed)?;
    }
    let text = serde_json::to_string_pretty(&serde_json::Value::Object(root)).map_err(|_| {
        std::io::Error::new(std::io::ErrorKind::InvalidData, "config.json could not be encoded")
    })?;
    write_atomically(&resolved, text.as_bytes()).map_err(write_failed)?;
    Ok(false)
}
