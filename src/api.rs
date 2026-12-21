use crate::liblink_struct::CothinkSystem;
use crate::services::{
    self, CbtEvaluateRequest, CryptoAnalyzeRequest, CryptoDecryptRequest, CryptoEncryptRequest,
    CryptoHashRequest, DispatchRequest, RecordEventRequest,
};
use axum::extract::{Query, State};
use axum::http::StatusCode;
use axum::response::{IntoResponse, Response};
use axum::routing::{get, post};
use axum::{Json, Router};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::sync::Arc;
use std::sync::atomic::{AtomicU64, Ordering};

static NEXT_ORCHESTRATOR_ID: AtomicU64 = AtomicU64::new(1);

#[derive(Clone, Default)]
pub struct ApiState {
    /// Optional external `libcothink_system.so` bridge (legacy override when
    /// `COTHINK_SYSTEM_DIR` is set). By default dispatch runs in-process via
    /// the linked `cothink-system` crate.
    pub native: Option<Arc<CothinkSystem>>,
}

#[derive(Debug, Deserialize)]
pub struct StatusQuery {
    pub orchestrator_id: Option<u64>,
}

#[derive(Debug, Deserialize)]
pub struct ThermalQuery {
    pub zone_id: Option<u32>,
    pub simulated_temp: Option<f64>,
    pub critical_temp: Option<f64>,
}

#[derive(Debug, Deserialize)]
pub struct ClassifyQuery {
    pub frame_id: Option<u64>,
}

#[derive(Debug, Deserialize)]
pub struct PayloadRequest {
    #[serde(default = "default_payload_json")]
    pub payload_json: String,
}

fn default_payload_json() -> String {
    "{}".to_string()
}

#[derive(Debug, Serialize)]
struct ApiError {
    error: String,
}

#[derive(Debug)]
struct ApiFailure(StatusCode, String);

impl IntoResponse for ApiFailure {
    fn into_response(self) -> Response {
        (self.0, Json(ApiError { error: self.1 })).into_response()
    }
}

pub fn router(state: ApiState) -> Router {
    Router::new()
        .route("/health", get(health))
        .route("/v1/health", get(health_detailed))
        .route("/v1/status", get(status))
        .route("/v1/thermal", get(thermal))
        .route("/v1/classify", get(classify))
        .route("/v1/events", post(post_event))
        .route("/v1/payload", post(post_payload))
        .route("/v1/dispatch", post(dispatch))
        .route("/v1/cbt/evaluate", post(cbt_evaluate))
        .route("/v1/crypto/encrypt", post(crypto_encrypt))
        .route("/v1/crypto/decrypt", post(crypto_decrypt))
        .route("/v1/crypto/hash", post(crypto_hash))
        .route("/v1/crypto/analyze", post(crypto_analyze))
        .with_state(state)
}

async fn health() -> &'static str {
    "Sentient-AI Core Active"
}

async fn health_detailed() -> Json<Value> {
    Json(services::health_json())
}

async fn status(Query(query): Query<StatusQuery>) -> Json<Value> {
    let orch_id = query.orchestrator_id.unwrap_or(1);
    Json(serde_json::to_value(services::get_status(orch_id)).unwrap_or_default())
}

async fn thermal(Query(query): Query<ThermalQuery>) -> Result<Json<Value>, ApiFailure> {
    let res = services::thermal_sample(
        query.zone_id.unwrap_or(0),
        query.simulated_temp.unwrap_or(45.0),
        query.critical_temp.unwrap_or(75.0),
    )
    .map_err(|e| ApiFailure(StatusCode::INTERNAL_SERVER_ERROR, e))?;
    Ok(Json(serde_json::to_value(res).unwrap_or_default()))
}

async fn classify(Query(query): Query<ClassifyQuery>) -> Result<Json<Value>, ApiFailure> {
    let res = services::classify_frame(query.frame_id.unwrap_or(1))
        .map_err(|e| ApiFailure(StatusCode::INTERNAL_SERVER_ERROR, e))?;
    Ok(Json(serde_json::to_value(res).unwrap_or_default()))
}

async fn post_event(Json(request): Json<RecordEventRequest>) -> Json<Value> {
    services::record_event(&request);
    Json(serde_json::json!({ "status": "ok" }))
}

async fn post_payload(Json(request): Json<PayloadRequest>) -> Result<Json<Value>, ApiFailure> {
    let res = services::execute_payload(&request.payload_json)
        .map_err(|e| ApiFailure(StatusCode::BAD_GATEWAY, e))?;
    Ok(Json(res))
}

async fn dispatch(
    State(state): State<ApiState>,
    Json(request): Json<DispatchRequest>,
) -> Result<Json<Value>, ApiFailure> {
    let (max_concurrent, time_dilation_factor) = services::validate_dispatch_request(&request)
        .map_err(|(code, msg)| {
            let status = StatusCode::from_u16(code).unwrap_or(StatusCode::BAD_REQUEST);
            ApiFailure(status, msg)
        })?;
    let orchestrator_id = NEXT_ORCHESTRATOR_ID.fetch_add(1, Ordering::Relaxed);
    let task_ids = request.task_ids;
    let context = request.context;

    if let Some(native) = state.native {
        let response = tokio::task::spawn_blocking(move || {
            native.dispatch_agents(
                orchestrator_id,
                &task_ids,
                &context,
                max_concurrent,
                time_dilation_factor,
            )
        })
        .await
        .map_err(|error| {
            ApiFailure(
                StatusCode::INTERNAL_SERVER_ERROR,
                format!("dispatch worker failed: {error}"),
            )
        })?
        .map_err(|error| ApiFailure(StatusCode::BAD_GATEWAY, error))?;
        return Ok(Json(response));
    }

    let response = services::dispatch_in_process(
        orchestrator_id,
        &task_ids,
        &context,
        max_concurrent,
        time_dilation_factor,
    )
    .await
    .map_err(|error| ApiFailure(StatusCode::BAD_GATEWAY, error))?;
    Ok(Json(response))
}

async fn cbt_evaluate(Json(request): Json<CbtEvaluateRequest>) -> Json<Value> {
    Json(serde_json::to_value(services::evaluate_cbt(&request)).unwrap_or_default())
}

async fn crypto_encrypt(
    Json(request): Json<CryptoEncryptRequest>,
) -> Result<Json<Value>, ApiFailure> {
    let res =
        services::crypto_encrypt(&request).map_err(|e| ApiFailure(StatusCode::BAD_REQUEST, e))?;
    Ok(Json(serde_json::to_value(res).unwrap_or_default()))
}

async fn crypto_decrypt(
    Json(request): Json<CryptoDecryptRequest>,
) -> Result<Json<Value>, ApiFailure> {
    let res =
        services::crypto_decrypt(&request).map_err(|e| ApiFailure(StatusCode::BAD_REQUEST, e))?;
    Ok(Json(serde_json::to_value(res).unwrap_or_default()))
}

async fn crypto_hash(Json(request): Json<CryptoHashRequest>) -> Result<Json<Value>, ApiFailure> {
    let res =
        services::crypto_hash(&request).map_err(|e| ApiFailure(StatusCode::BAD_REQUEST, e))?;
    Ok(Json(serde_json::to_value(res).unwrap_or_default()))
}

async fn crypto_analyze(
    Json(request): Json<CryptoAnalyzeRequest>,
) -> Result<Json<Value>, ApiFailure> {
    let res =
        services::crypto_analyze(&request).map_err(|e| ApiFailure(StatusCode::BAD_REQUEST, e))?;
    Ok(Json(serde_json::to_value(res).unwrap_or_default()))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn request() -> DispatchRequest {
        DispatchRequest {
            task_ids: vec![1, 2],
            context: "inspect the requested input".to_string(),
            max_concurrent: None,
            time_dilation_factor: None,
        }
    }

    #[test]
    fn accepts_dispatch_with_default_limits_and_normal_time() {
        assert_eq!(
            services::validate_dispatch_request(&request()).unwrap(),
            (8, 1.0)
        );
    }

    #[test]
    fn accepts_contracted_and_dilated_macro_time() {
        let mut contracted = request();
        contracted.time_dilation_factor = Some(0.5);
        assert_eq!(
            services::validate_dispatch_request(&contracted).unwrap().1,
            0.5
        );

        let mut dilated = request();
        dilated.time_dilation_factor = Some(4.0);
        assert_eq!(services::validate_dispatch_request(&dilated).unwrap().1, 4.0);
    }

    #[test]
    fn rejects_empty_duplicate_and_oversized_dispatches() {
        let mut empty = request();
        empty.task_ids.clear();
        assert_eq!(
            services::validate_dispatch_request(&empty).unwrap_err().0,
            400
        );

        let mut duplicate = request();
        duplicate.task_ids = vec![1, 1];
        assert_eq!(
            services::validate_dispatch_request(&duplicate)
                .unwrap_err()
                .0,
            400
        );

        let mut oversized = request();
        oversized.context = "x".repeat(services::MAX_CONTEXT_BYTES + 1);
        assert_eq!(
            services::validate_dispatch_request(&oversized)
                .unwrap_err()
                .0,
            413
        );
    }
}
