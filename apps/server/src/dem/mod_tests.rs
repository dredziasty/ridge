use super::*;

#[test]
fn dem_flag_bits_preserve_water_bit() {
    assert_eq!(DemSourceUsed::Terrarium.to_dem_flag_bits(), 0);
    assert_eq!(DemSourceUsed::Gugik.to_dem_flag_bits(), 0b010);
    assert_eq!(DemSourceUsed::Hybrid.to_dem_flag_bits(), 0b100);

    let flags_with_water = 1 | DemSourceUsed::Hybrid.to_dem_flag_bits();
    assert_eq!(flags_with_water & 1, 1);
    assert_eq!((flags_with_water >> 1) & 0x03, 2);
}

#[test]
fn gugik_elevation_validation_treats_zero_as_nodata() {
    assert!(!is_valid_gugik_elevation(0.0));
    assert!(!is_valid_gugik_elevation(-0.0));
    assert!(!is_valid_gugik_elevation(f64::NAN));
    assert!(!is_valid_gugik_elevation(-9999.0));
    assert!(is_valid_gugik_elevation(-1.8));
    assert!(is_valid_gugik_elevation(2301.4));
}
