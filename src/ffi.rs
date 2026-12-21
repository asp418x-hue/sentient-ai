//! Unified C-ABI FFI surface for `libsentient_ai`.
//!
//! Exposes both the in-process `cothink-system` runtime primitives (telemetry,
//! thermal sampling, anomaly classification, history, payload execution, and
//! multi-agent dispatch) and `sentient-ai`'s CBT engine and crypto suite
//! through a single shared library for `dart:ffi`.

use crate::services::{
    self, CbtEvaluateRequest, CryptoAnalyzeRequest, CryptoDecryptRequest, CryptoEncryptRequest,
    CryptoHashRequest, DispatchRequest, RecordEventRequest,
};
use cothink_system::ffi::{NativeAnomalyResult, NativeFov, NativeThermalSample};
use serde::Serialize;
use serde::de::DeserializeOwned;
use serde_json::json;
use std::ffi::{CStr, CString};
use std::os::raw::c_char;

fn to_c_json<T: Serialize>(value: &T) -> *mut c_char {
    let text = serde_json::to_string(value)
        .unwrap_or_else(|e| json!({ "error": format!("serialization failed: {e}") }).to_string());
    CString::new(text)
        .map(CString::into_raw)
        .unwrap_or(std::ptr::null_mut())
}

fn error_json(msg: impl Into<String>) -> *mut c_char {
    to_c_json(&json!({ "error": msg.into() }))
}

fn read_c_str(ptr: *const c_char) -> Result<String, String> {
    if ptr.is_null() {
        return Err("null string pointer".to_string());
    }
    Ok(unsafe { CStr::from_ptr(ptr) }.to_string_lossy().into_owned())
}

fn parse_request<T: DeserializeOwned>(ptr: *const c_char) -> Result<T, String> {
    let raw = read_c_str(ptr)?;
    serde_json::from_str(&raw).map_err(|e| format!("invalid request JSON: {e}"))
}

/// Initialize the unified sentient-ai + cothink-system runtime.
#[unsafe(no_mangle)]
pub extern "C" fn sentient_init() -> i32 {
    services::init_runtime();
    0
}

/// Return service health and linked capability info as JSON.
#[unsafe(no_mangle)]
pub extern "C" fn sentient_health() -> *mut c_char {
    to_c_json(&services::health_json())
}

/// Query current Field of View (FOV) telemetry directly into a C struct.
#[unsafe(no_mangle)]
pub extern "C" fn sentient_get_fov(orch_id: u64, out_fov: *mut NativeFov) -> i32 {
    cothink_system::ffi::cothink_get_fov(orch_id, out_fov)
}

/// Record a subagent/orchestrator event directly into native history.
#[unsafe(no_mangle)]
pub extern "C" fn sentient_record_event(
    orch_id: u64,
    subagent_id: usize,
    event: *const c_char,
    success: bool,
    detail: *const c_char,
) -> i32 {
    cothink_system::ffi::cothink_record_event(orch_id, subagent_id, event, success, detail)
}

/// Sample a thermal zone and CPU governor frequency into a C struct.
#[unsafe(no_mangle)]
pub extern "C" fn sentient_thermal_sample(
    zone_id: u32,
    simulated_temp: f64,
    critical_temp: f64,
    out_sample: *mut NativeThermalSample,
) -> i32 {
    cothink_system::ffi::cothink_thermal_sample(zone_id, simulated_temp, critical_temp, out_sample)
}

/// Run in-process sensor frame anomaly classification into a C struct.
#[unsafe(no_mangle)]
pub extern "C" fn sentient_classify(frame_id: u64, out_result: *mut NativeAnomalyResult) -> i32 {
    cothink_system::ffi::cothink_classify(frame_id, out_result)
}

/// Return full dashboard status snapshot (FOV + agents + recent history) as JSON.
#[unsafe(no_mangle)]
pub extern "C" fn sentient_status(orch_id: u64) -> *mut c_char {
    to_c_json(&services::get_status(orch_id))
}

/// Record an event from JSON (`RecordEventRequest`).
#[unsafe(no_mangle)]
pub extern "C" fn sentient_record_event_json(request_json: *const c_char) -> *mut c_char {
    match parse_request::<RecordEventRequest>(request_json) {
        Ok(req) => {
            services::record_event(&req);
            to_c_json(&json!({ "status": "ok" }))
        }
        Err(err) => error_json(err),
    }
}

/// Execute native payload metrics analysis and return JSON.
#[unsafe(no_mangle)]
pub extern "C" fn sentient_execute_payload(payload_json: *const c_char) -> *mut c_char {
    cothink_system::ffi::cothink_execute_payload(payload_json)
}

/// Dispatch agents from a JSON `DispatchRequest` with full validation.
#[unsafe(no_mangle)]
pub extern "C" fn sentient_dispatch(orch_id: u64, request_json: *const c_char) -> *mut c_char {
    let request = match parse_request::<DispatchRequest>(request_json) {
        Ok(req) => req,
        Err(err) => return error_json(err),
    };
    let (max_concurrent, time_dilation_factor) = match services::validate_dispatch_request(&request)
    {
        Ok(v) => v,
        Err((_code, err)) => return error_json(err),
    };
    let runtime = match tokio::runtime::Builder::new_current_thread()
        .enable_all()
        .build()
    {
        Ok(rt) => rt,
        Err(err) => return error_json(format!("failed to create dispatch runtime: {err}")),
    };
    match runtime.block_on(services::dispatch_in_process(
        orch_id,
        &request.task_ids,
        &request.context,
        max_concurrent,
        time_dilation_factor,
    )) {
        Ok(value) => to_c_json(&value),
        Err(err) => error_json(err),
    }
}

/// Run the 3-stage CBT engine (`examine` -> `process_of_elimination` -> `oem_synopsis`).
#[unsafe(no_mangle)]
pub extern "C" fn sentient_cbt_evaluate(request_json: *const c_char) -> *mut c_char {
    match parse_request::<CbtEvaluateRequest>(request_json) {
        Ok(req) => to_c_json(&services::evaluate_cbt(&req)),
        Err(err) => error_json(err),
    }
}

/// Encrypt plaintext with the legacy cothink AES-256-CTR + InFoldingRhash suite.
#[unsafe(no_mangle)]
pub extern "C" fn sentient_crypto_encrypt(request_json: *const c_char) -> *mut c_char {
    match parse_request::<CryptoEncryptRequest>(request_json)
        .and_then(|req| services::crypto_encrypt(&req))
    {
        Ok(res) => to_c_json(&res),
        Err(err) => error_json(err),
    }
}

/// Decrypt hex ciphertext back to UTF-8 plaintext.
#[unsafe(no_mangle)]
pub extern "C" fn sentient_crypto_decrypt(request_json: *const c_char) -> *mut c_char {
    match parse_request::<CryptoDecryptRequest>(request_json)
        .and_then(|req| services::crypto_decrypt(&req))
    {
        Ok(res) => to_c_json(&res),
        Err(err) => error_json(err),
    }
}

/// Compute an `InFoldingRhash` digest and entropy summary.
#[unsafe(no_mangle)]
pub extern "C" fn sentient_crypto_hash(request_json: *const c_char) -> *mut c_char {
    match parse_request::<CryptoHashRequest>(request_json)
        .and_then(|req| services::crypto_hash(&req))
    {
        Ok(res) => to_c_json(&res),
        Err(err) => error_json(err),
    }
}

/// Analyze Shannon entropy and optional avalanche comparison between two hex buffers.
#[unsafe(no_mangle)]
pub extern "C" fn sentient_crypto_analyze(request_json: *const c_char) -> *mut c_char {
    match parse_request::<CryptoAnalyzeRequest>(request_json)
        .and_then(|req| services::crypto_analyze(&req))
    {
        Ok(res) => to_c_json(&res),
        Err(err) => error_json(err),
    }
}

/// Free a C string allocated by any `sentient_*` FFI call.
#[unsafe(no_mangle)]
pub extern "C" fn sentient_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        unsafe {
            let _ = CString::from_raw(ptr);
        }
    }
}
