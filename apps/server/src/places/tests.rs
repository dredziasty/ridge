use super::{
    dto::RecordRecentPlacePayload,
    geometry::match_and_deduplicate_places,
    repo::PlaceCandidateRow,
    service::sanitize_recent_place,
};
use uuid::Uuid;

#[test]
fn matches_and_deduplicates_places_along_polyline() {
    // ~1.4 km segment heading east at 49.25N
    let coords = vec![[19.90_f32, 49.25], [19.91, 49.25], [19.92, 49.25]];
    let candidates = vec![
        PlaceCandidateRow {
            id: Uuid::new_v4(),
            name: "Szczyt Główny".into(),
            kind: "peak".into(),
            elevation_m: Some(1987),
            lon: 19.91,
            lat: 49.2502, // ~22 m off route
            importance: 90,
        },
        PlaceCandidateRow {
            id: Uuid::new_v4(),
            name: "Mały Czubek".into(),
            kind: "peak".into(),
            elevation_m: Some(1920),
            lon: 19.9105, // ~36 m further east -> deduplicated against Szczyt Główny
            lat: 49.2501,
            importance: 40,
        },
        PlaceCandidateRow {
            id: Uuid::new_v4(),
            name: "Schronisko".into(),
            kind: "hut".into(),
            elevation_m: Some(1650),
            lon: 19.918,
            lat: 49.25,
            importance: 75,
        },
        PlaceCandidateRow {
            id: Uuid::new_v4(),
            name: "Daleki Szczyt".into(),
            kind: "peak".into(),
            elevation_m: Some(2100),
            lon: 19.91,
            lat: 49.26, // >1 km off route -> filtered out
            importance: 100,
        },
    ];

    let result = match_and_deduplicate_places(&coords, candidates, 100.0, 10);
    assert_eq!(result.len(), 2);
    assert_eq!(result[0].name, "Szczyt Główny");
    assert_eq!(result[0].priority_rank, 0);
    assert_eq!(result[1].name, "Schronisko");
    assert!(result[0].route_distance_m < result[1].route_distance_m);
    assert!(result[0].distance_to_route_m <= 30.0);
}

#[test]
fn sanitizes_recent_place_payload() {
    let ok = sanitize_recent_place(RecordRecentPlacePayload {
        id: " place-1 ".into(),
        name: " Babia Góra ".into(),
        alt_name: Some("  ".into()),
        kind: " peak ".into(),
        elevation_m: Some(1725),
        lon: 19.529,
        lat: 49.573,
    })
    .expect("valid place");
    assert_eq!(ok.id, "place-1");
    assert_eq!(ok.name, "Babia Góra");
    assert_eq!(ok.alt_name, None);
    assert_eq!(ok.kind, "peak");

    assert!(
        sanitize_recent_place(RecordRecentPlacePayload {
            id: " ".into(),
            name: "Test".into(),
            alt_name: None,
            kind: "peak".into(),
            elevation_m: None,
            lon: 19.0,
            lat: 49.0,
        })
        .is_err()
    );

    assert!(
        sanitize_recent_place(RecordRecentPlacePayload {
            id: "1".into(),
            name: "Test".into(),
            alt_name: None,
            kind: "peak".into(),
            elevation_m: None,
            lon: 200.0,
            lat: 49.0,
        })
        .is_err()
    );
}
