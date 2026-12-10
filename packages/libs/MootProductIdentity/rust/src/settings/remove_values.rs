// settings/remove_values.rs — remove keys from one section of `config.json`.

use super::{readable_root, resolve_write_path, write_atomically, FILE_NAME, UNREADABLE};
use std::path::Path;

/// Remove every key of `keys` from `section` of `config.json` in one atomic
/// write, through any symbolic links (see `resolve_write_path`), preserving every
/// other key; a section left empty is removed. A missing file, section or key is
/// a no-op that writes nothing, and so is a dangling link: its destination is not
/// created. An unsearchable directory or a non-directory path component fails
/// with `config.json could not be written: ...`. A file is refused and left unchanged
/// as `write_values` refuses it: text that fails `config_json::is_readable`, a root
/// that is not a JSON object, or a `section` that is not one. `mootx01 upgrade`
/// removes the preferences it moved into the estate preferences table through it.
pub fn remove_values(config_dir: &Path, section: &str, keys: &[&str]) -> Result<(), String> {
    let path = config_dir.join(FILE_NAME);
    // Resolved before the read. A dangling link resolves to a missing file, which is a no-op.
    let resolved = resolve_write_path(&path)
        .map_err(|error| format!("config.json could not be written: {error}"))?;
    let mut root = match std::fs::read(&resolved) {
        Ok(bytes) => readable_root(&bytes).map_err(String::from)?,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => return Ok(()),
        Err(_) => return Err(UNREADABLE.into()),
    };
    let Some(object) = root.get_mut(section) else { return Ok(()) };
    let serde_json::Value::Object(object) = object else {
        return Err(format!("config.json {section} is not a JSON object"));
    };
    if !keys.iter().any(|key| object.contains_key(*key)) {
        return Ok(());
    }
    for key in keys { object.remove(*key); }
    if object.is_empty() { root.remove(section); }
    let text = serde_json::to_string_pretty(&serde_json::Value::Object(root))
        .map_err(|_| "config.json could not be encoded".to_string())?;
    write_atomically(&resolved, text.as_bytes())
        .map_err(|error| format!("config.json could not be written: {error}"))
}
