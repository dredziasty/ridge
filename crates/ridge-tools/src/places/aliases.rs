use super::model::{AliasEntry, RawTags};
use super::normalize::{has_foreign_diacritics_or_script, normalize_name};
use super::scoring::{looks_polish_name, score_polish_segment};
use std::collections::HashMap;

fn add_alias(
    map: &mut HashMap<String, (bool, bool)>,
    raw: &str,
    is_primary: bool,
    is_polish: bool,
) {
    let norm = normalize_name(raw);
    if norm.len() < 2 {
        return;
    }
    map.entry(norm)
        .and_modify(|(p, pl)| {
            *p |= is_primary;
            *pl |= is_polish;
        })
        .or_insert((is_primary, is_polish));
}

fn add_parenthetical_variants(
    map: &mut HashMap<String, (bool, bool)>,
    raw: &str,
    is_primary: bool,
    is_polish: bool,
) {
    if let (Some(open), Some(close)) = (raw.find('('), raw.rfind(')'))
        && open < close
    {
        let outside = format!("{} {}", &raw[..open], &raw[close + 1..]);
        add_alias(map, &outside, is_primary, is_polish);
        let inside = &raw[open + 1..close];
        add_alias(map, inside, false, is_polish);
    }
}

fn add_hut_short_variants(map: &mut HashMap<String, (bool, bool)>, raw: &str, is_polish: bool) {
    let norm = normalize_name(raw);
    let prefixes = [
        "schronisko gorskie pttk ",
        "schronisko turystyczne pttk ",
        "schronisko pttk ",
        "schronisko gorskie ",
        "schronisko turystyczne ",
        "schronisko ",
        "bacowka pttk ",
        "bacowka ",
        "chatka studencka ",
        "studencka baza namiotowa ",
        "chata ",
    ];

    for prefix in prefixes {
        if let Some(rest) = norm.strip_prefix(prefix) {
            let rest = rest.trim();
            if rest.len() >= 3 {
                // Direct name like "murowaniec", "samotnia", "markowe szczawiny"
                let mut has_prep = false;
                for prep in ["na ", "nad ", "pod ", "w ", "przy ", "u "] {
                    if let Some(after_prep) = rest.strip_prefix(prep) {
                        has_prep = true;
                        let after_prep = after_prep.trim();
                        if after_prep.len() >= 4 {
                            add_alias(map, after_prep, false, is_polish);
                        }
                    }
                }
                add_alias(map, rest, !has_prep, is_polish);
            }
            break;
        }
    }
}

pub fn collect_aliases(
    tags: &RawTags<'_>,
    display_name: &str,
    is_polish_display: bool,
    kind: &str,
) -> Vec<AliasEntry> {
    let mut map: HashMap<String, (bool, bool)> = HashMap::new();

    add_alias(&mut map, display_name, true, is_polish_display);
    add_parenthetical_variants(&mut map, display_name, true, is_polish_display);

    if kind == "hut" {
        add_hut_short_variants(&mut map, display_name, is_polish_display);
    }

    if let Some(pl) = tags.name_pl {
        add_alias(&mut map, pl, true, true);
        add_parenthetical_variants(&mut map, pl, true, true);
        if kind == "hut" {
            add_hut_short_variants(&mut map, pl, true);
        }
    }

    for (raw, primary, force_polish) in [
        (tags.official_name_pl, true, true),
        (tags.short_name_pl, true, true),
        (tags.alt_name_pl, true, true),
        (tags.loc_name_pl, false, true),
        (tags.official_name, true, false),
        (tags.short_name, true, false),
        (tags.alt_name, false, false),
        (tags.loc_name, false, false),
    ] {
        if let Some(val) = raw {
            for part in val.split([';', '/']) {
                let trimmed = part.trim();
                if trimmed.is_empty() {
                    continue;
                }
                let is_pl = force_polish || looks_polish_name(trimmed, &tags.foreign_names);
                add_alias(&mut map, trimmed, primary && is_pl, is_pl);
                add_parenthetical_variants(&mut map, trimmed, primary && is_pl, is_pl);
                if kind == "hut" {
                    add_hut_short_variants(&mut map, trimmed, is_pl);
                }
            }
        }
    }

    if let Some(raw_name) = tags.name {
        let raw_is_pl = looks_polish_name(raw_name, &tags.foreign_names);
        add_alias(&mut map, raw_name, false, raw_is_pl);
        if raw_name.contains('/') {
            for part in raw_name.split('/') {
                let trimmed = part.trim();
                if trimmed.is_empty() {
                    continue;
                }
                let part_pl = score_polish_segment(trimmed, &tags.foreign_names) >= 0
                    && !has_foreign_diacritics_or_script(trimmed);
                add_alias(&mut map, trimmed, part_pl, part_pl);
                add_parenthetical_variants(&mut map, trimmed, part_pl, part_pl);
            }
        }
    }

    for foreign in &tags.foreign_names {
        for part in foreign.split([';', '/']) {
            add_alias(&mut map, part, false, false);
        }
    }

    let mut aliases: Vec<AliasEntry> = map
        .into_iter()
        .map(|(alias_norm, (is_primary, is_polish))| AliasEntry {
            alias_norm,
            is_primary,
            is_polish,
        })
        .collect();
    aliases.sort_by(|a, b| a.alias_norm.cmp(&b.alias_norm));
    aliases
}
