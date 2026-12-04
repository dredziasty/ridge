pub fn normalize_name(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    let mut prev_space = false;

    for ch in input.trim().chars() {
        let mapped = match ch {
            'ą' | 'Ą' => 'a',
            'ć' | 'Ć' => 'c',
            'ę' | 'Ę' => 'e',
            'ł' | 'Ł' => 'l',
            'ń' | 'Ń' => 'n',
            'ó' | 'Ó' => 'o',
            'ś' | 'Ś' => 's',
            'ź' | 'Ź' | 'ż' | 'Ż' => 'z',
            'á' | 'Á' | 'ä' | 'Ä' | 'à' | 'À' => 'a',
            'č' | 'Č' => 'c',
            'ď' | 'Ď' => 'd',
            'é' | 'É' | 'ě' | 'Ě' => 'e',
            'í' | 'Í' => 'i',
            'ľ' | 'Ľ' | 'ĺ' | 'Ĺ' => 'l',
            'ň' | 'Ň' => 'n',
            'ô' | 'Ô' | 'ö' | 'Ö' | 'ő' | 'Ő' => 'o',
            'ř' | 'Ř' | 'ŕ' | 'Ŕ' => 'r',
            'š' | 'Š' => 's',
            'ť' | 'Ť' => 't',
            'ú' | 'Ú' | 'ů' | 'Ů' | 'ü' | 'Ü' | 'ű' | 'Ű' => 'u',
            'ý' | 'Ý' => 'y',
            'ž' | 'Ž' => 'z',
            c if c.is_ascii_alphanumeric() => c.to_ascii_lowercase(),
            c if c.is_whitespace() || matches!(c, '-' | '/' | '–' | '—' | ',' | '.') => ' ',
            _ => continue,
        };

        if mapped == ' ' {
            if !prev_space && !out.is_empty() {
                out.push(' ');
                prev_space = true;
            }
        } else {
            out.push(mapped);
            prev_space = false;
        }
    }

    out.trim_end().to_string()
}

pub fn parse_elevation(raw: &str) -> Option<i32> {
    let cleaned = raw
        .trim()
        .replace(',', ".")
        .split_whitespace()
        .next()?
        .trim_end_matches('m')
        .to_string();
    let val: f64 = cleaned.parse().ok()?;
    if val.is_finite() && (-500.0..=9000.0).contains(&val) {
        Some(val.round() as i32)
    } else {
        None
    }
}

pub fn parse_prominence(raw: &str) -> Option<i32> {
    let cleaned = raw
        .trim()
        .replace(',', ".")
        .split_whitespace()
        .next()?
        .trim_end_matches('m')
        .to_string();
    let val: f64 = cleaned.parse().ok()?;
    if val.is_finite() && (0.0..=5000.0).contains(&val) {
        Some(val.round() as i32)
    } else {
        None
    }
}

pub fn has_polish_diacritics(s: &str) -> bool {
    s.chars().any(|c| {
        matches!(
            c,
            'ą' | 'Ą'
                | 'ć'
                | 'Ć'
                | 'ę'
                | 'Ę'
                | 'ł'
                | 'Ł'
                | 'ń'
                | 'Ń'
                | 'ś'
                | 'Ś'
                | 'ź'
                | 'Ź'
                | 'ż'
                | 'Ż'
                | 'ó'
                | 'Ó'
        )
    })
}

pub fn has_foreign_diacritics_or_script(s: &str) -> bool {
    s.chars().any(|c| {
        ('\u{0400}'..='\u{04FF}').contains(&c)
            || matches!(
                c,
                'á' | 'Á'
                    | 'ä'
                    | 'Ä'
                    | 'à'
                    | 'À'
                    | 'č'
                    | 'Č'
                    | 'ď'
                    | 'Ď'
                    | 'é'
                    | 'É'
                    | 'ě'
                    | 'Ě'
                    | 'í'
                    | 'Í'
                    | 'ľ'
                    | 'Ľ'
                    | 'ĺ'
                    | 'Ĺ'
                    | 'ň'
                    | 'Ň'
                    | 'ô'
                    | 'Ô'
                    | 'ö'
                    | 'Ö'
                    | 'ő'
                    | 'Ő'
                    | 'ř'
                    | 'Ř'
                    | 'ŕ'
                    | 'Ŕ'
                    | 'š'
                    | 'Š'
                    | 'ť'
                    | 'Ť'
                    | 'ú'
                    | 'Ú'
                    | 'ů'
                    | 'Ů'
                    | 'ü'
                    | 'Ü'
                    | 'ű'
                    | 'Ű'
                    | 'ý'
                    | 'Ý'
                    | 'ž'
                    | 'Ž'
                    | 'ß'
            )
    })
}
