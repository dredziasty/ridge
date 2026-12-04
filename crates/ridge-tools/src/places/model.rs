#[derive(Clone, Debug)]
pub struct AliasEntry {
    pub alias_norm: String,
    pub is_primary: bool,
    pub is_polish: bool,
}

#[derive(Clone, Debug)]
pub struct PlaceBase {
    pub osm_type: &'static str,
    pub osm_id: i64,
    pub name: String,
    pub name_norm: String,
    pub alt_name: Option<String>,
    pub kind: &'static str,
    pub elevation_m: Option<i32>,
    pub prominence_m: Option<i32>,
    pub has_wiki: bool,
    pub is_polish: bool,
    pub importance: i16,
    pub aliases: Vec<AliasEntry>,
}

#[derive(Clone, Debug)]
pub struct PlaceRecord {
    pub base: PlaceBase,
    pub lon: f64,
    pub lat: f64,
}

pub struct PendingWay {
    pub base: PlaceBase,
    pub node_refs: Vec<i64>,
}

pub struct PendingRelation {
    pub base: PlaceBase,
    pub member_nodes: Vec<i64>,
    pub member_ways: Vec<i64>,
}

#[derive(Default)]
pub struct RawTags<'a> {
    pub name: Option<&'a str>,
    pub name_pl: Option<&'a str>,
    pub alt_name: Option<&'a str>,
    pub alt_name_pl: Option<&'a str>,
    pub official_name: Option<&'a str>,
    pub official_name_pl: Option<&'a str>,
    pub short_name: Option<&'a str>,
    pub short_name_pl: Option<&'a str>,
    pub loc_name: Option<&'a str>,
    pub loc_name_pl: Option<&'a str>,
    pub foreign_names: Vec<&'a str>,
    pub ele: Option<i32>,
    pub prominence: Option<i32>,
    pub wikipedia: Option<&'a str>,
    pub wikipedia_pl: Option<&'a str>,
    pub wikidata: Option<&'a str>,
    pub natural: Option<&'a str>,
    pub tourism: Option<&'a str>,
    pub place: Option<&'a str>,
    pub amenity: Option<&'a str>,
    pub water: Option<&'a str>,
    pub mountain_pass: Option<&'a str>,
    pub intermittent: Option<&'a str>,
}
