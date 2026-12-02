//! Library search: case- and accent-insensitive word matching over name, tags, category and type, ranked.

use super::preset::Preset;

const FOLDS: &[(char, &str)] = &[
    ('à', "a"), ('á', "a"), ('â', "a"), ('ã', "a"), ('ä', "a"), ('å', "a"), ('ā', "a"), ('ă', "a"), ('ą', "a"),
    ('æ', "ae"), ('ç', "c"), ('ć', "c"), ('č', "c"), ('ď', "d"), ('đ', "d"), ('è', "e"), ('é', "e"), ('ê', "e"),
    ('ë', "e"), ('ē', "e"), ('ė', "e"), ('ę', "e"), ('ě', "e"), ('ğ', "g"), ('ì', "i"), ('í', "i"), ('î', "i"),
    ('ï', "i"), ('ī', "i"), ('į', "i"), ('ı', "i"), ('ł', "l"), ('ľ', "l"), ('ñ', "n"), ('ń', "n"), ('ň', "n"),
    ('ò', "o"), ('ó', "o"), ('ô', "o"), ('õ', "o"), ('ö', "o"), ('ø', "o"), ('ō', "o"), ('ő', "o"), ('œ', "oe"),
    ('ŕ', "r"), ('ř', "r"), ('ś', "s"), ('š', "s"), ('ş', "s"), ('ß', "ss"), ('ť', "t"), ('ţ', "t"), ('ù', "u"),
    ('ú', "u"), ('û', "u"), ('ü', "u"), ('ū', "u"), ('ů', "u"), ('ű', "u"), ('ý', "y"), ('ÿ', "y"), ('ź', "z"),
    ('ż', "z"), ('ž', "z"), ('þ', "th"), ('ð', "d"),
];

/// Lower case without accents; everything that is not a letter or digit becomes a space.
pub(crate) fn fold(s: &str) -> String {
    let mut out = String::with_capacity(s.len());
    for c in s.chars().flat_map(char::to_lowercase) {
        if let Some((_, r)) = FOLDS.iter().find(|(k, _)| *k == c) {
            out.push_str(r);
        } else if ('\u{300}'..='\u{36f}').contains(&c) {
            continue;
        } else if c.is_alphanumeric() {
            out.push(c);
        } else {
            out.push(' ');
        }
    }
    out
}

/// The words of a query, folded.
pub(crate) fn words(query: &str) -> Vec<String> {
    fold(query).split_whitespace().map(str::to_string).collect()
}

fn word_score(w: &str, name: &str, name_words: &[&str], tags: &[String], category: &str, type_id: &str) -> u32 {
    let mut s = 0;
    if name.starts_with(w) {
        s = s.max(100);
    }
    if name_words.iter().any(|n| *n == w) {
        s = s.max(80);
    } else if name_words.iter().any(|n| n.starts_with(w)) {
        s = s.max(60);
    } else if name.contains(w) {
        s = s.max(30);
    }
    if tags.iter().any(|t| t.split_whitespace().any(|p| p == w)) {
        s = s.max(45);
    } else if tags.iter().any(|t| t.split_whitespace().any(|p| p.starts_with(w))) {
        s = s.max(25);
    }
    if category == w || type_id.split_whitespace().any(|p| p == w) {
        s = s.max(40);
    } else if category.starts_with(w) || type_id.split_whitespace().any(|p| p.starts_with(w)) {
        s = s.max(20);
    }
    s
}

/// The rank of a preset for the query words, or `None` when a word matches nothing.
pub(crate) fn score(p: &Preset, words: &[String]) -> Option<u32> {
    let name = fold(&p.name);
    let name_words: Vec<&str> = name.split_whitespace().collect();
    let name_joined = name_words.join(" ");
    let tags: Vec<String> = p.tags.iter().map(|t| fold(t)).collect();
    let category = fold(p.category);
    let type_id = fold(&p.type_id);
    let mut total = 0;
    for w in words {
        let s = word_score(w, &name_joined, &name_words, &tags, &category, &type_id);
        if s == 0 {
            return None;
        }
        total += s;
    }
    Some(total)
}
