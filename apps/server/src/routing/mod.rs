pub mod dto;
pub mod error;
mod handler;
pub mod service;

use crate::state::AppState;
use axum::{Router, routing::post};

pub fn router() -> Router<AppState> {
    Router::new().route("/route", post(handler::handle_route))
}
