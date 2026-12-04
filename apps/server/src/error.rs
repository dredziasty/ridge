use axum::{
    Json,
    http::{HeaderValue, StatusCode, header},
    response::{IntoResponse, Response},
};
use ridge_core::error::RidgeError;
use serde::Serialize;

#[derive(Debug, Serialize)]
pub struct ErrorDto {
    pub code: &'static str,
    pub message: String,
}

#[derive(Debug)]
pub struct ApiError {
    status: StatusCode,
    code: &'static str,
    message: String,
    retry_after_secs: Option<u64>,
}

impl ApiError {
    pub fn new(status: StatusCode, code: &'static str, message: impl Into<String>) -> Self {
        Self {
            status,
            code,
            message: message.into(),
            retry_after_secs: None,
        }
    }

    pub fn bad_request(code: &'static str, message: impl Into<String>) -> Self {
        Self::new(StatusCode::BAD_REQUEST, code, message)
    }

    pub fn unauthorized(code: &'static str, message: impl Into<String>) -> Self {
        Self::new(StatusCode::UNAUTHORIZED, code, message)
    }

    pub fn forbidden(code: &'static str, message: impl Into<String>) -> Self {
        Self::new(StatusCode::FORBIDDEN, code, message)
    }

    pub fn not_found(code: &'static str, message: impl Into<String>) -> Self {
        Self::new(StatusCode::NOT_FOUND, code, message)
    }

    pub fn too_many_requests(
        code: &'static str,
        message: impl Into<String>,
        retry_after_secs: u64,
    ) -> Self {
        Self {
            status: StatusCode::TOO_MANY_REQUESTS,
            code,
            message: message.into(),
            retry_after_secs: Some(retry_after_secs),
        }
    }

    pub fn bad_gateway(code: &'static str, message: impl Into<String>) -> Self {
        Self::new(StatusCode::BAD_GATEWAY, code, message)
    }

    pub fn upstream(status: u16, code: &'static str, message: impl Into<String>) -> Self {
        let http_status = StatusCode::from_u16(status).unwrap_or(StatusCode::BAD_GATEWAY);
        Self::new(http_status, code, message)
    }

    pub fn internal() -> Self {
        Self::new(
            StatusCode::INTERNAL_SERVER_ERROR,
            "internal_error",
            "Internal server error",
        )
    }

    pub fn from_db(err: sqlx::Error, context: &'static str) -> Self {
        match err {
            sqlx::Error::RowNotFound => Self::not_found("not_found", "Resource not found"),
            other => {
                tracing::error!(error = %other, context, "PostgreSQL error");
                Self::internal()
            }
        }
    }
}

impl IntoResponse for ApiError {
    fn into_response(self) -> Response {
        let body = Json(ErrorDto {
            code: self.code,
            message: self.message,
        });
        let mut resp = (self.status, body).into_response();
        if let Some(secs) = self.retry_after_secs
            && let Ok(val) = HeaderValue::from_str(&secs.to_string())
        {
            resp.headers_mut().insert(header::RETRY_AFTER, val);
        }
        resp
    }
}

impl From<RidgeError> for ApiError {
    fn from(err: RidgeError) -> Self {
        match err {
            RidgeError::NotFound(msg) => Self::not_found("not_found", msg),
            RidgeError::InvalidInput(msg) => Self::bad_request("invalid_input", msg),
            RidgeError::Forbidden(msg) => Self::forbidden("forbidden", msg),
            RidgeError::Http(msg) => {
                tracing::warn!(error = %msg, "Upstream HTTP error");
                Self::bad_gateway("upstream_error", "Upstream service unavailable")
            }
            RidgeError::Upstream { status, message } => {
                Self::upstream(status, "upstream_error", message)
            }
            RidgeError::Routing(err) => {
                tracing::error!(error = %err, "Routing engine error");
                Self::internal()
            }
            RidgeError::Internal(msg) => {
                tracing::error!(error = %msg, "Internal server error");
                Self::internal()
            }
        }
    }
}
