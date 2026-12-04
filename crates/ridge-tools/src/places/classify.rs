use super::aliases::collect_aliases;
use super::model::{PlaceBase, RawTags};
use super::normalize::{normalize_name, parse_elevation, parse_prominence};
use super::scoring::{
    choose_alt_display_name, choose_polish_display_name, is_mountain_locality,
    is_trailhead_parking, wiki_bonus,
};

pub fn parse_tags<'a>(tags: impl Iterator<Item = (&'a str, &'a str)>) -> RawTags<'a> {
    let mut t = RawTags::default();
    for (k, v) in tags {
        match k {
            "name" => t.name = Some(v),
            "name:pl" => t.name_pl = Some(v),
            "alt_name" => t.alt_name = Some(v),
            "alt_name:pl" => t.alt_name_pl = Some(v),
            "official_name" => t.official_name = Some(v),
            "official_name:pl" => t.official_name_pl = Some(v),
            "short_name" => t.short_name = Some(v),
            "short_name:pl" => t.short_name_pl = Some(v),
            "loc_name" => t.loc_name = Some(v),
            "loc_name:pl" => t.loc_name_pl = Some(v),
            "name:sk" | "name:cs" | "name:de" | "name:en" | "name:uk" | "name:be" | "name:lt"
            | "name:ru" => t.foreign_names.push(v),
            "ele" => t.ele = parse_elevation(v),
            "prominence" => t.prominence = parse_prominence(v),
            "wikipedia" => t.wikipedia = Some(v),
            "wikipedia:pl" => t.wikipedia_pl = Some(v),
            "wikidata" => t.wikidata = Some(v),
            "natural" => t.natural = Some(v),
            "tourism" => t.tourism = Some(v),
            "place" => t.place = Some(v),
            "amenity" => t.amenity = Some(v),
            "water" => t.water = Some(v),
            "mountain_pass" => t.mountain_pass = Some(v),
            "intermittent" => t.intermittent = Some(v),
            _ => {}
        }
    }
    t
}

pub fn classify_element<'a>(
    osm_type: &'static str,
    osm_id: i64,
    tags_iter: impl Iterator<Item = (&'a str, &'a str)>,
    is_node: bool,
) -> Option<PlaceBase> {
    let tags = parse_tags(tags_iter);
    if tags.name.is_none() && tags.name_pl.is_none() {
        return None;
    }

    let (display_name, is_polish) = choose_polish_display_name(&tags)?;
    let name_norm = normalize_name(&display_name);
    if name_norm.len() < 2 {
        return None;
    }

    let (has_wiki, wiki_score) = wiki_bonus(&tags, is_polish);
    let polish_bonus: i16 = if is_polish { 14 } else { 0 };
    let ele = tags.ele;
    let prom = tags.prominence;

    let (kind, importance): (&'static str, i16) = match (
        tags.natural,
        tags.tourism,
        tags.place,
        tags.amenity,
        tags.mountain_pass,
    ) {
        (Some("peak"), _, _, _, _) if is_node => {
            let base = match ele {
                Some(e) if e >= 2000 => 132,
                Some(e) if e >= 1500 => 120,
                Some(e) if e >= 1200 => 108,
                Some(e) if e >= 900 => 96,
                Some(e) if e >= 600 => 84,
                Some(e) if e >= 400 => 66,
                _ => 46,
            };
            let prom_bonus = match prom {
                Some(p) if p >= 500 => 36,
                Some(p) if p >= 200 => 26,
                Some(p) if p >= 100 => 16,
                Some(p) if p >= 40 => 8,
                _ => 0,
            };
            ("peak", base + prom_bonus + wiki_score + polish_bonus)
        }
        (Some("saddle"), _, _, _, _) | (_, _, _, _, Some("yes")) if is_node => {
            let ele_bonus = match ele {
                Some(e) if e >= 1500 => 26,
                Some(e) if e >= 1000 => 18,
                Some(e) if e >= 600 => 10,
                _ => 0,
            };
            ("saddle", 66 + ele_bonus + (wiki_score * 3 / 4) + polish_bonus)
        }
        (_, Some("alpine_hut") | Some("wilderness_hut"), _, _, _) => {
            let ele_bonus = if ele.is_some_and(|e| e >= 900) {
                12
            } else {
                0
            };
            ("hut", 102 + ele_bonus + (wiki_score * 3 / 4) + polish_bonus)
        }
        (Some("ridge") | Some("mountain_range") | Some("massif") | Some("arete"), _, _, _, _) => {
            let notable = has_wiki
                || ele.is_some_and(|e| e >= 500)
                || name_norm.contains("polonina")
                || name_norm.contains("wierch")
                || name_norm.contains("gran ")
                || name_norm.contains("pasmo ");
            if !notable {
                return None;
            }
            let ele_bonus = if ele.is_some_and(|e| e >= 1000) {
                16
            } else if ele.is_some_and(|e| e >= 600) {
                8
            } else {
                0
            };
            ("ridge", 88 + ele_bonus + wiki_score + polish_bonus)
        }
        (Some("valley"), _, _, _, _) => {
            let notable = has_wiki
                || ele.is_some_and(|e| e >= 400)
                || name_norm.starts_with("dolina ");
            if !notable {
                return None;
            }
            let ele_bonus = if ele.is_some_and(|e| e >= 800) {
                14
            } else {
                0
            };
            ("valley", 76 + ele_bonus + (wiki_score * 3 / 4) + polish_bonus)
        }
        (Some("water"), _, _, _, _) if tags.intermittent != Some("yes") => {
            let excluded_water = matches!(
                tags.water,
                Some("river") | Some("canal") | Some("stream") | Some("wastewater") | Some("ditch")
            );
            if excluded_water {
                return None;
            }
            let notable = has_wiki || ele.is_some_and(|e| e >= 500);
            if !notable {
                return None;
            }
            let ele_bonus = match ele {
                Some(e) if e >= 1000 => 24,
                Some(e) if e >= 500 => 14,
                _ => 0,
            };
            ("lake", 78 + ele_bonus + (wiki_score * 3 / 4) + polish_bonus)
        }
        (_, _, Some("city"), _, _) if is_node => {
            ("town", 84 + (wiki_score / 2) + if is_polish { 10 } else { 0 })
        }
        (_, _, Some("town"), _, _) if is_node => {
            let mountain_town = if ele.is_some_and(|e| e >= 400) { 12 } else { 0 };
            (
                "town",
                62 + mountain_town + (wiki_score / 2) + if is_polish { 8 } else { 0 },
            )
        }
        (_, _, Some("village"), _, _) if is_node => {
            let mountain_village = if ele.is_some_and(|e| e >= 500) { 10 } else { 0 };
            (
                "village",
                30 + mountain_village + (wiki_score / 4) + if is_polish { 6 } else { 0 },
            )
        }
        (_, _, Some("locality"), _, _)
            if is_node && has_wiki && is_mountain_locality(&name_norm, ele) =>
        {
            let ele_bonus = if ele.is_some_and(|e| e >= 900) { 14 } else { 6 };
            ("locality", 72 + ele_bonus + (wiki_score / 2) + polish_bonus)
        }
        (_, _, _, Some("parking"), _) => {
            if !is_trailhead_parking(&name_norm, ele) {
                return None;
            }
            let ele_bonus = if ele.is_some_and(|e| e >= 600) { 10 } else { 0 };
            ("parking", 54 + ele_bonus + if is_polish { 8 } else { 0 })
        }
        _ => return None,
    };

    let alt_name = choose_alt_display_name(&tags, &name_norm);
    let aliases = collect_aliases(&tags, &display_name, is_polish, kind);
    if aliases.is_empty() {
        return None;
    }

    Some(PlaceBase {
        osm_type,
        osm_id,
        name: display_name,
        name_norm,
        alt_name,
        kind,
        elevation_m: ele,
        prominence_m: prom,
        has_wiki,
        is_polish,
        importance,
        aliases,
    })
}
