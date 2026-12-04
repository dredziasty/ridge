use crate::auth::error::AuthError;
use serde_json::Value;

#[derive(Debug, Clone)]
pub struct OidcIdentity {
    pub issuer: String,
    pub subject: String,
    pub username: String,
    pub display_name: String,
    pub groups: Vec<String>,
}

pub(super) fn extract_identity(
    issuer: &str,
    id_claims: &Value,
    userinfo: Option<&Value>,
    groups_claim: &str,
) -> Result<OidcIdentity, AuthError> {
    let subject = id_claims
        .get("sub")
        .and_then(Value::as_str)
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .ok_or(AuthError::Unauthorized("ID token missing sub claim"))?
        .to_string();

    if let Some(ui_sub) = userinfo
        .and_then(|u| u.get("sub"))
        .and_then(Value::as_str)
        .map(str::trim)
        && ui_sub != subject
    {
        return Err(AuthError::Unauthorized("UserInfo sub mismatch"));
    }

    let get_str = |key: &str| -> Option<String> {
        id_claims
            .get(key)
            .and_then(Value::as_str)
            .or_else(|| userinfo.and_then(|u| u.get(key)).and_then(Value::as_str))
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(str::to_string)
    };

    let username = get_str("preferred_username")
        .or_else(|| get_str("nickname"))
        .or_else(|| {
            get_str("email").map(|email| {
                email
                    .split('@')
                    .next()
                    .filter(|p| !p.is_empty())
                    .unwrap_or(&email)
                    .to_string()
            })
        })
        .unwrap_or_else(|| subject.chars().take(32).collect());

    let display_name = get_str("name")
        .or_else(|| match (get_str("given_name"), get_str("family_name")) {
            (Some(g), Some(f)) => Some(format!("{g} {f}")),
            (Some(g), None) => Some(g),
            (None, Some(f)) => Some(f),
            (None, None) => None,
        })
        .unwrap_or_else(|| username.clone());

    let groups = extract_groups(id_claims, groups_claim)
        .or_else(|| userinfo.and_then(|u| extract_groups(u, groups_claim)))
        .unwrap_or_default();

    Ok(OidcIdentity {
        issuer: issuer.to_string(),
        subject,
        username,
        display_name,
        groups,
    })
}

fn extract_groups(claims: &Value, key: &str) -> Option<Vec<String>> {
    let val = claims.get(key)?;
    if let Some(arr) = val.as_array() {
        let items: Vec<String> = arr
            .iter()
            .filter_map(Value::as_str)
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(str::to_string)
            .collect();
        return Some(items);
    }
    if let Some(single) = val.as_str() {
        let items: Vec<String> = single
            .split([',', ' '])
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(str::to_string)
            .collect();
        return Some(items);
    }
    None
}
