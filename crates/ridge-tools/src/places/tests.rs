use super::classify::classify_element;

#[test]
fn prefers_polish_name_and_extracts_diablak_alias_for_babia_gora() {
    let tags = [
        ("natural", "peak"),
        ("name", "Babia Góra / Babia hora"),
        ("name:pl", "Babia Góra"),
        ("name:sk", "Babia hora"),
        ("alt_name:pl", "Diablak"),
        ("ele", "1723"),
        ("prominence", "1073"),
        ("wikidata", "Q595780"),
        ("wikipedia", "sk:Babia hora"),
    ];

    let base = classify_element("node", 477984782, tags.into_iter(), true).unwrap();
    assert_eq!(base.name, "Babia Góra");
    assert_eq!(base.name_norm, "babia gora");
    assert_eq!(base.alt_name.as_deref(), Some("Diablak"));
    assert!(base.is_polish);
    assert!(base.has_wiki);
    assert!(base.importance >= 190);

    let has_alias = |norm: &str, primary: bool, polish: bool| {
        base.aliases
            .iter()
            .any(|a| a.alias_norm == norm && a.is_primary == primary && a.is_polish == polish)
    };
    assert!(has_alias("babia gora", true, true));
    assert!(has_alias("diablak", true, true));
    assert!(has_alias("babia hora", false, false));
}

#[test]
fn extracts_polish_name_from_bilingual_slash_when_name_pl_missing() {
    let tags = [
        ("natural", "peak"),
        ("name", "Volovec / Wołowiec"),
        ("ele", "2064"),
        ("prominence", "154"),
        ("wikidata", "Q2783579"),
    ];

    let base = classify_element("node", 2302916813, tags.into_iter(), true).unwrap();
    assert_eq!(base.name, "Wołowiec");
    assert!(base.is_polish);
    assert!(
        base.aliases
            .iter()
            .any(|a| a.alias_norm == "wolowiec" && a.is_primary && a.is_polish)
    );
    assert!(base.aliases.iter().any(|a| a.alias_norm == "volovec"));
}

#[test]
fn handles_biskupia_kopa_giewont_and_trzy_korony() {
    let biskupia = classify_element(
        "node",
        991934327,
        [
            ("natural", "peak"),
            ("name", "Biskupská kupa"),
            ("name:pl", "Biskupia Kopa"),
            ("ele", "889"),
            ("prominence", "182"),
            ("wikidata", "Q494558"),
        ]
        .into_iter(),
        true,
    )
    .unwrap();
    assert_eq!(biskupia.name, "Biskupia Kopa");
    assert!(biskupia.is_polish);

    let giewont = classify_element(
        "node",
        1295278143,
        [
            ("natural", "peak"),
            ("name", "Wielki Giewont"),
            ("official_name", "Giewont"),
            ("ele", "1894.5"),
            ("prominence", "170"),
            ("wikipedia", "pl:Wielki Giewont"),
        ]
        .into_iter(),
        true,
    )
    .unwrap();
    assert!(
        giewont
            .aliases
            .iter()
            .any(|a| a.alias_norm == "giewont" && a.is_primary && a.is_polish)
    );

    let trzy_korony = classify_element(
        "node",
        253737989,
        [
            ("natural", "peak"),
            ("name", "Trzy Korony (Okrąglica)"),
            ("ele", "982"),
            ("prominence", "329"),
            ("wikipedia", "pl:Trzy Korony (szczyt)"),
        ]
        .into_iter(),
        true,
    )
    .unwrap();
    assert!(
        trzy_korony
            .aliases
            .iter()
            .any(|a| a.alias_norm == "trzy korony" && a.is_primary && a.is_polish)
    );
}

#[test]
fn strips_hut_prefixes_for_direct_search() {
    let hut = classify_element(
        "way",
        12345,
        [
            ("tourism", "alpine_hut"),
            ("name", "Schronisko PTTK „Murowaniec”"),
            ("ele", "1500"),
            ("wikipedia", "pl:Schronisko PTTK „Murowaniec”"),
        ]
        .into_iter(),
        false,
    )
    .unwrap();
    assert_eq!(hut.kind, "hut");
    assert!(
        hut.aliases
            .iter()
            .any(|a| a.alias_norm == "murowaniec" && a.is_primary && a.is_polish)
    );
}

#[test]
fn indexes_cross_border_sk_cz_peaks_and_saddles_with_polish_and_native_aliases() {
    let gerlach = classify_element(
        "node",
        26863578,
        [
            ("natural", "peak"),
            ("name", "Gerlachovský štít"),
            ("name:pl", "Gerlach"),
            ("ele", "2655"),
            ("prominence", "2355"),
            ("wikipedia", "sk:Gerlachovský štít"),
            ("wikipedia:pl", "Gerlach"),
        ]
        .into_iter(),
        true,
    )
    .unwrap();
    assert_eq!(gerlach.kind, "peak");
    assert_eq!(gerlach.name, "Gerlach");
    assert!(gerlach.aliases.iter().any(|a| a.alias_norm == "gerlach"));
    assert!(
        gerlach
            .aliases
            .iter()
            .any(|a| a.alias_norm == "gerlachovsky stit")
    );

    let lawka = classify_element(
        "node",
        26863999,
        [
            ("natural", "saddle"),
            ("name", "Priečne sedlo"),
            ("name:pl", "Czerwona Ławka"),
            ("ele", "2352"),
        ]
        .into_iter(),
        true,
    )
    .unwrap();
    assert_eq!(lawka.kind, "saddle");
    assert_eq!(lawka.name, "Czerwona Ławka");
    assert!(
        lawka
            .aliases
            .iter()
            .any(|a| a.alias_norm == "czerwona lawka")
    );
    assert!(lawka.aliases.iter().any(|a| a.alias_norm == "priecne sedlo"));
}
