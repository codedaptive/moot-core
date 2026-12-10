
use super::bigram_matches::bigram_matches;
use super::lexicons::{MARKER_BIGRAMS, MARKER_TOKENS};

pub(super) fn has_marker(tokens: &[String]) -> bool {
    let mut i = 0;
    while i < tokens.len() {
        if bigram_matches(tokens, i, MARKER_BIGRAMS) {
            return true;
        }
        if MARKER_TOKENS.contains(&tokens[i].as_str()) {
            return true;
        }
        i += 1;
    }
    false
}
