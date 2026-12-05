#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum RouteAccess {
    Owner,
    Editor,
    Viewer,
}

impl RouteAccess {
    pub fn from_db(raw: &str) -> Self {
        match raw {
            "owner" => Self::Owner,
            "editor" => Self::Editor,
            _ => Self::Viewer,
        }
    }

    pub fn can_edit(self) -> bool {
        matches!(self, Self::Owner | Self::Editor)
    }

    pub fn can_delete(self) -> bool {
        self == Self::Owner
    }

    pub fn can_manage_shares(self) -> bool {
        self == Self::Owner
    }
}

#[derive(Debug, Clone)]
pub struct RouteTrackMatchData {
    pub coords: Vec<[f32; 2]>,
    pub timestamps: Option<Vec<Option<i64>>>,
    pub access: RouteAccess,
}

#[cfg(test)]
#[path = "model_tests.rs"]
mod tests;
