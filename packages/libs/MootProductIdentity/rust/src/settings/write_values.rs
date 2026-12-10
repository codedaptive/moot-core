// settings/write_values.rs — merge values into one section of `config.json`.

use super::{readable_root, resolve_write_path, write_atomically, FILE_NAME, UNREADABLE};
use std::path::Path;

/// Merge every `<section>.<key> = value` of `values` into `config.json` in
/// one write, preserving every other key, and write the file atomically through
/// any symbolic links (see `resolve_write_path`), so either every value is written
/// or the file it leads to is unchanged. A missing file starts as `{}`, and a
/// dangling link's destination is created the same way. A link chain that loops,
/// or is longer than the bound, fails the write with the write-failure reason.
///
/// A file the readers refuse is left unchanged and the call returns `Err`.
/// That covers text the readability rule refuses (`config_json::is_readable`),
/// a root that is not a JSON object, and a `section` that is not one. The
/// readers read a non-object root as `{}` and a non-object section as absent,
/// so a write must never discard what the operator wrote. `mootx01 models
/// install` writes the `fact_extraction.*` package keys through it. The error
/// names why the file was left unchanged (SPEC B-19): `config.json is unreadable`,
/// `config.json is not a JSON object`, or `config.json <section> is not a JSON object`.
pub fn write_values(config_dir: &Path, section: &str, values: &[(String, String)]) -> Result<(), String> {
    let path = config_dir.join(FILE_NAME);
    // Resolved before the read, so the read and the write name the file the chain ends at.
    let resolved = resolve_write_path(&path)
        .map_err(|error| format!("config.json could not be written: {error}"))?;
    let mut root = match std::fs::read(&resolved) {
        Ok(bytes) => readable_root(&bytes).map_err(String::from)?,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => serde_json::Map::new(),
        Err(_) => return Err(UNREADABLE.into()),
    };
    let object = root.entry(section.to_owned()).or_insert_with(|| serde_json::Value::Object(serde_json::Map::new()));
    let serde_json::Value::Object(object) = object else {
        return Err(format!("config.json {section} is not a JSON object"));
    };
    for (key, value) in values { object.insert(key.clone(), serde_json::Value::String(value.clone())); }
    let text = serde_json::to_string_pretty(&serde_json::Value::Object(root))
        .map_err(|_| "config.json could not be encoded".to_string())?;
    std::fs::create_dir_all(config_dir).map_err(|e| format!("config.json could not be written: {e}"))?;
    write_atomically(&resolved, text.as_bytes())
        .map_err(|error| format!("config.json could not be written: {error}"))
}
