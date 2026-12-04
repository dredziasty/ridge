use super::model::RawTags;
use super::normalize::{
    has_foreign_diacritics_or_script, has_polish_diacritics, normalize_name,
};

pub fn score_polish_segment(seg: &str, foreign_names: &[&str]) -> i32 {
    let trimmed = seg.trim();
    if trimmed.is_empty() {
        return -1000;
    }

    let mut score = 0;

    if trimmed
        .chars()
        .any(|c| ('\u{0400}'..='\u{04FF}').contains(&c))
    {
        return -500;
    }

    if foreign_names
        .iter()
        .any(|f| f.trim().eq_ignore_ascii_case(trimmed))
    {
        score -= 70;
    }

    if has_polish_diacritics(trimmed) {
        score += 40;
    }

    if has_foreign_diacritics_or_script(trimmed) {
        score -= 55;
    }

    let lower = trimmed.to_lowercase();
    for kw in [
        "góra",
        "gora",
        "wierch",
        "szczyt",
        "turnia",
        "kopa",
        "przełęcz",
        "przelecz",
        "polana",
        "połonina",
        "polonina",
        "schronisko",
        "staw",
        "jezioro",
        "wielki",
        "wielka",
        "mały",
        "mała",
        "czarny",
        "czarna",
        "biały",
        "biała",
        "niżni",
        "niżnia",
        "wyżni",
        "wyżnia",
        "zadni",
        "zadnia",
        "skrajny",
        "skrajna",
        "pośredni",
        "pośrednia",
    ] {
        if lower.contains(kw) {
            score += 22;
        }
    }

    for kw in [
        "vrch", "štít", "stit", "veža", "veza", "sedlo", "kopec", "skalky", "kupa", "hora", "berg",
        "spitze", "hütte", "hutte", "pleso", "chata", "bouda", "veľk", "velk", "malý", "malá",
        "východn", "západn", "predn", "zadná", "prostredn",
    ] {
        if lower.contains(kw) {
            score -= 22;
        }
    }

    score
}

pub fn looks_polish_name(raw: &str, foreign_names: &[&str]) -> bool {
    let trimmed = raw.trim();
    if trimmed.is_empty() || has_foreign_diacritics_or_script(trimmed) {
        return false;
    }
    let lower = trimmed.to_lowercase();
    for kw in [
        "vrch", "sedlo", "kopec", "skalky", "hora", "berg", "spitze", "pleso", "bouda",
    ] {
        if lower.split_whitespace().any(|w| w == kw) {
            return false;
        }
    }
    if !has_polish_diacritics(trimmed)
        && foreign_names
            .iter()
            .any(|f| f.trim().eq_ignore_ascii_case(trimmed))
    {
        return false;
    }
    true
}

pub fn choose_polish_display_name(tags: &RawTags<'_>) -> Option<(String, bool)> {
    if let Some(pl) = tags.name_pl.map(str::trim).filter(|s| !s.is_empty()) {
        return Some((pl.to_string(), true));
    }

    let raw = tags.name.map(str::trim).filter(|s| !s.is_empty())?;

    if raw.contains('/') {
        let parts: Vec<&str> = raw
            .split('/')
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .collect();
        if parts.len() >= 2 {
            let best = parts
                .iter()
                .copied()
                .max_by_key(|part| score_polish_segment(part, &tags.foreign_names))?;
            let best_score = score_polish_segment(best, &tags.foreign_names);
            let is_pl = best_score >= 0 && !has_foreign_diacritics_or_script(best);
            return Some((best.to_string(), is_pl));
        }
    }

    let is_pl = looks_polish_name(raw, &tags.foreign_names);
    Some((raw.to_string(), is_pl))
}

pub fn choose_alt_display_name(tags: &RawTags<'_>, display_norm: &str) -> Option<String> {
    let candidates = [
        tags.alt_name_pl,
        tags.official_name_pl,
        tags.official_name,
        tags.short_name_pl,
        tags.alt_name,
    ];

    for raw in candidates.into_iter().flatten() {
        for part in raw.split([';', '/']) {
            let trimmed = part.trim();
            if trimmed.is_empty() || trimmed.len() > 48 {
                continue;
            }
            if has_foreign_diacritics_or_script(trimmed) {
                continue;
            }
            let norm = normalize_name(trimmed);
            if norm.len() >= 2 && norm != display_norm {
                return Some(trimmed.to_string());
            }
        }
    }

    None
}

pub fn wiki_bonus(tags: &RawTags<'_>, is_polish_display: bool) -> (bool, i16) {
    let has_pl_wiki = tags.wikipedia_pl.is_some()
        || tags
            .wikipedia
            .is_some_and(|w| w.trim().to_ascii_lowercase().starts_with("pl:"));
    let has_any_wiki = tags.wikipedia.is_some() || tags.wikipedia_pl.is_some();
    let has_wikidata = tags.wikidata.is_some();

    let mut bonus = 0i16;
    if has_pl_wiki {
        bonus += 28;
    } else if has_any_wiki {
        bonus += if is_polish_display { 22 } else { 10 };
    }

    if has_wikidata {
        bonus += if has_any_wiki { 10 } else { 16 };
    }

    (has_any_wiki || has_wikidata, bonus)
}

pub fn is_trailhead_parking(norm: &str, ele: Option<i32>) -> bool {
    ele.is_some_and(|e| e >= 400)
        || [
            "przelecz",
            "polana",
            "palenica",
            "szlak",
            "kuznic",
            "kiry",
            "dolina",
            "schronisk",
            "kolej",
            "wyciag",
            "krowiarki",
            "brzegi",
            "lysa polana",
            "zazadnia",
            "siwa polana",
            "wolosate",
            "ustrzyki",
            "wetlina",
            "zawoja",
            "karpacz",
            "szklarska",
            "brenna",
            "szczyrk",
            "wisla",
            "miedzygorz",
            "szczawnic",
            "kroscienk",
            "morskie oko",
            "tatrzansk",
            "strbske",
            "smokovec",
            "tatranska",
            "spindler",
            "pec pod",
            "harrachov",
            "sedlo",
            "chata",
            "bouda",
            "pleso",
            "skalnate",
        ]
        .iter()
        .any(|kw| norm.contains(kw))
}

pub fn is_mountain_locality(norm: &str, ele: Option<i32>) -> bool {
    ele.is_some_and(|e| e >= 600)
        || [
            "hala ",
            "polana",
            "palenica",
            "kuznic",
            "kiry",
            "wierch ",
            "dolina ",
            "kotlina ",
            "przelecz ",
            "połonina",
            "polonina",
            "sedlo ",
            "pleso",
            "chata ",
            "bouda",
        ]
        .iter()
        .any(|kw| norm.contains(kw))
}
