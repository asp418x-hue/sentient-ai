//! Shared service layer used identically by the HTTP API (`src/api.rs`)
//! and the C-ABI FFI surface (`src/ffi.rs`).

use crate::cbt::{CandidatePath, CbtEngine, ExaminationResult, OemSynopsis};
use crate::crypto::{
    DeterministicEncryption, EncryptionConfig, HashAlgorithm, InFoldingRhash, analyze_encryption,
    analyze_entropy, compare_outputs,
};
use cothink_system::dispatch::{AgentDispatchConfig, dispatch_agents};
use cothink_system::ffi::{
    NativeAnomalyResult, NativeThermalSample, cothink_classify, cothink_execute_payload,
    cothink_free_string, cothink_thermal_sample,
};
use cothink_system::history::{FOV, get_fov, get_tracker, record};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::collections::BTreeMap;
use std::ffi::{CStr, CString};
use std::time::UNIX_EPOCH;

pub const MAX_TASKS_PER_DISPATCH: usize = 256;
pub const MAX_CONCURRENT_AGENTS: usize = 32;
pub const MAX_CONTEXT_BYTES: usize = 1_048_576;
pub const MAX_KDF_ITERATIONS: u32 = 250_000;
pub const MAX_FOLD_DEPTH: usize = 32;
pub const MAX_HISTORY_RESPONSE: usize = 200;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FovSnapshot {
    pub active_workers: usize,
    pub temp_celsius: f64,
    pub cpu_freq_mhz: u64,
    pub recent_success: usize,
    pub recent_failure: usize,
}

impl From<FOV> for FovSnapshot {
    fn from(fov: FOV) -> Self {
        Self {
            active_workers: fov.active_workers,
            temp_celsius: fov.temp_celsius,
            cpu_freq_mhz: fov.cpu_freq_mhz,
            recent_success: fov.recent_success,
            recent_failure: fov.recent_failure,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct HistoryRecord {
    pub timestamp_ms: u64,
    pub orchestrator_id: u64,
    pub subagent_id: usize,
    pub event: String,
    pub success: bool,
    pub detail: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AgentStatus {
    pub id: usize,
    pub metadata: BTreeMap<String, String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct StatusSnapshot {
    pub status: String,
    pub orchestrator_id: u64,
    pub active_workers: usize,
    pub fov: FovSnapshot,
    pub agents: Vec<AgentStatus>,
    pub history: Vec<HistoryRecord>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ThermalSnapshot {
    pub zone_id: u32,
    pub temp_celsius: f64,
    pub cpu_freq_mhz: u64,
    pub is_throttling: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AnomalySnapshot {
    pub frame_id: u64,
    pub score: f64,
    pub threshold_crossed: bool,
}

#[derive(Debug, Clone, Deserialize)]
pub struct RecordEventRequest {
    #[serde(default = "default_orch_id")]
    pub orchestrator_id: u64,
    #[serde(default)]
    pub subagent_id: usize,
    pub event: String,
    #[serde(default = "default_true")]
    pub success: bool,
    #[serde(default)]
    pub detail: String,
}

fn default_orch_id() -> u64 {
    1
}

fn default_true() -> bool {
    true
}

#[derive(Debug, Clone, Deserialize)]
pub struct DispatchRequest {
    pub task_ids: Vec<usize>,
    pub context: String,
    pub max_concurrent: Option<usize>,
    pub time_dilation_factor: Option<f64>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct CbtEvaluateRequest {
    pub input_stream: String,
    pub candidates: Vec<CandidatePath>,
}

#[derive(Debug, Clone, Serialize)]
pub struct CbtEvaluateResponse {
    pub examination: ExaminationResult,
    pub selected: Option<CandidatePath>,
    pub synopsis: Option<OemSynopsis>,
    pub error: Option<String>,
}

#[derive(Debug, Clone, Deserialize, Default)]
pub struct CryptoConfigInput {
    pub hash_algo: Option<String>,
    pub fold_depth: Option<usize>,
    pub kdf_iterations: Option<u32>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct CryptoEncryptRequest {
    pub plaintext: String,
    pub password: String,
    #[serde(default)]
    pub deterministic: bool,
    pub salt_hex: Option<String>,
    #[serde(flatten)]
    pub config: CryptoConfigInput,
}

#[derive(Debug, Clone, Serialize)]
pub struct CryptoEncryptResponse {
    pub ciphertext_hex: String,
    pub plaintext_size: usize,
    pub ciphertext_size: usize,
    pub expansion_ratio: f64,
    pub hash_algo: String,
    pub fold_depth: usize,
    pub kdf_iterations: u32,
    pub deterministic: bool,
    pub entropy_bits_per_byte: f64,
    pub unique_bytes: usize,
}

#[derive(Debug, Clone, Deserialize)]
pub struct CryptoDecryptRequest {
    pub ciphertext_hex: String,
    pub password: String,
    #[serde(flatten)]
    pub config: CryptoConfigInput,
}

#[derive(Debug, Clone, Serialize)]
pub struct CryptoDecryptResponse {
    pub plaintext: String,
    pub plaintext_size: usize,
}

#[derive(Debug, Clone, Deserialize)]
pub struct CryptoHashRequest {
    pub data: String,
    pub salt_hex: Option<String>,
    pub counter: Option<u32>,
    #[serde(flatten)]
    pub config: CryptoConfigInput,
}

#[derive(Debug, Clone, Serialize)]
pub struct CryptoHashResponse {
    pub digest_hex: String,
    pub hash_algo: String,
    pub fold_depth: usize,
    pub entropy_bits_per_byte: f64,
    pub unique_bytes: usize,
}

#[derive(Debug, Clone, Deserialize)]
pub struct CryptoAnalyzeRequest {
    pub primary_hex: String,
    pub secondary_hex: Option<String>,
}

#[derive(Debug, Clone, Serialize)]
pub struct CryptoEntropySummary {
    pub total_bytes: usize,
    pub unique_bytes: usize,
    pub entropy: f64,
}

#[derive(Debug, Clone, Serialize)]
pub struct CryptoComparisonSummary {
    pub length_match: bool,
    pub identical: Option<bool>,
    pub different_bits: usize,
    pub bit_difference_ratio: Option<f64>,
    pub avalanche_effect: Option<String>,
}

#[derive(Debug, Clone, Serialize)]
pub struct CryptoAnalyzeResponse {
    pub primary_entropy: Option<CryptoEntropySummary>,
    pub comparison: Option<CryptoComparisonSummary>,
}

pub fn init_runtime() {
    let _ = get_tracker();
}

pub fn get_status(orchestrator_id: u64) -> StatusSnapshot {
    let fov = FovSnapshot::from(get_fov(orchestrator_id, "default"));
    let entries = get_tracker().get_history();
    let skip = entries.len().saturating_sub(MAX_HISTORY_RESPONSE);
    let mut history = Vec::with_capacity(entries.len() - skip);
    let mut agent_map: BTreeMap<usize, BTreeMap<String, String>> = BTreeMap::new();

    for entry in entries.into_iter().skip(skip) {
        let timestamp_ms = entry
            .timestamp
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_millis() as u64;
        let meta = agent_map.entry(entry.subagent_id).or_default();
        meta.insert("event".to_string(), entry.event.clone());
        meta.insert("success".to_string(), entry.success.to_string());
        if !entry.detail.is_empty() {
            meta.insert("output".to_string(), entry.detail.clone());
        }
        history.push(HistoryRecord {
            timestamp_ms,
            orchestrator_id: entry.orchestrator_id,
            subagent_id: entry.subagent_id,
            event: entry.event,
            success: entry.success,
            detail: entry.detail,
        });
    }

    let agents = agent_map
        .into_iter()
        .map(|(id, metadata)| AgentStatus { id, metadata })
        .collect();

    StatusSnapshot {
        status: "ok".to_string(),
        orchestrator_id,
        active_workers: fov.active_workers,
        fov,
        agents,
        history,
    }
}

pub fn record_event(req: &RecordEventRequest) {
    record(
        req.orchestrator_id,
        req.subagent_id,
        &req.event,
        req.success,
        req.detail.clone(),
    );
}

pub fn thermal_sample(
    zone_id: u32,
    simulated_temp: f64,
    critical_temp: f64,
) -> Result<ThermalSnapshot, String> {
    let mut sample = NativeThermalSample {
        zone_id,
        temp_celsius: 0.0,
        cpu_freq_mhz: 0,
        is_throttling: false,
    };
    let rc = cothink_thermal_sample(zone_id, simulated_temp, critical_temp, &mut sample);
    if rc != 0 {
        return Err(format!("thermal sample failed with status {rc}"));
    }
    Ok(ThermalSnapshot {
        zone_id: sample.zone_id,
        temp_celsius: sample.temp_celsius,
        cpu_freq_mhz: sample.cpu_freq_mhz,
        is_throttling: sample.is_throttling,
    })
}

pub fn classify_frame(frame_id: u64) -> Result<AnomalySnapshot, String> {
    let mut out = NativeAnomalyResult {
        frame_id,
        score: 0.0,
        threshold_crossed: false,
    };
    let rc = cothink_classify(frame_id, &mut out);
    if rc != 0 {
        return Err(format!("classify failed with status {rc}"));
    }
    Ok(AnomalySnapshot {
        frame_id: out.frame_id,
        score: out.score,
        threshold_crossed: out.threshold_crossed,
    })
}

pub fn execute_payload(payload_json: &str) -> Result<Value, String> {
    let c_payload = CString::new(payload_json).map_err(|e| e.to_string())?;
    let raw = cothink_execute_payload(c_payload.as_ptr());
    if raw.is_null() {
        return Err("payload execution returned null".to_string());
    }
    let output = unsafe { CStr::from_ptr(raw) }
        .to_string_lossy()
        .into_owned();
    cothink_free_string(raw);
    serde_json::from_str(&output).map_err(|e| format!("invalid payload JSON response: {e}"))
}

pub fn validate_dispatch_request(request: &DispatchRequest) -> Result<(usize, f64), (u16, String)> {
    if request.task_ids.is_empty() {
        return Err((400, "task_ids must contain at least one task".to_string()));
    }
    if request.task_ids.len() > MAX_TASKS_PER_DISPATCH {
        return Err((
            413,
            format!("task_ids may contain at most {MAX_TASKS_PER_DISPATCH} entries"),
        ));
    }
    if request.context.len() > MAX_CONTEXT_BYTES {
        return Err((
            413,
            format!("context may not exceed {MAX_CONTEXT_BYTES} bytes"),
        ));
    }

    let max_concurrent = request.max_concurrent.unwrap_or(8);
    if !(1..=MAX_CONCURRENT_AGENTS).contains(&max_concurrent) {
        return Err((
            400,
            format!("max_concurrent must be between 1 and {MAX_CONCURRENT_AGENTS}"),
        ));
    }

    let time_dilation_factor = request.time_dilation_factor.unwrap_or(1.0);
    if !time_dilation_factor.is_finite() || !(0.01..=100.0).contains(&time_dilation_factor) {
        return Err((
            400,
            "time_dilation_factor must be between 0.01 and 100".to_string(),
        ));
    }

    let mut task_ids = request.task_ids.clone();
    task_ids.sort_unstable();
    task_ids.dedup();
    if task_ids.len() != request.task_ids.len() {
        return Err((400, "task_ids must be unique".to_string()));
    }

    Ok((max_concurrent, time_dilation_factor))
}

pub async fn dispatch_in_process(
    orchestrator_id: u64,
    task_ids: &[usize],
    context: &str,
    max_concurrent: usize,
    time_dilation_factor: f64,
) -> Result<Value, String> {
    let mut config = AgentDispatchConfig::python_agent(max_concurrent);
    config.time_dilation_factor = time_dilation_factor;
    let results = dispatch_agents(orchestrator_id, task_ids, context, config).await?;
    serde_json::to_value(results).map_err(|e| e.to_string())
}

pub fn evaluate_cbt(request: &CbtEvaluateRequest) -> CbtEvaluateResponse {
    let engine = CbtEngine::new();
    let examination = engine.examine(&request.input_stream);
    match engine.process_of_elimination(request.candidates.clone()) {
        Ok(selected) => {
            let synopsis = engine.oem_synopsis(&examination, &request.candidates, &selected);
            CbtEvaluateResponse {
                examination,
                selected: Some(selected),
                synopsis: Some(synopsis),
                error: None,
            }
        }
        Err(err) => CbtEvaluateResponse {
            examination,
            selected: None,
            synopsis: None,
            error: Some(err),
        },
    }
}

fn build_crypto_config(input: &CryptoConfigInput) -> Result<EncryptionConfig, String> {
    let mut cfg = EncryptionConfig::default();
    if let Some(ref algo) = input.hash_algo {
        cfg.hash_algo = match algo.to_ascii_lowercase().as_str() {
            "sha256" => HashAlgorithm::Sha256,
            "sha512" => HashAlgorithm::Sha512,
            "sha3_256" | "sha3-256" => HashAlgorithm::Sha3_256,
            "sha3_512" | "sha3-512" => HashAlgorithm::Sha3_512,
            other => return Err(format!("unsupported hash_algo: {other}")),
        };
    }
    if let Some(depth) = input.fold_depth {
        if !(1..=MAX_FOLD_DEPTH).contains(&depth) {
            return Err(format!("fold_depth must be between 1 and {MAX_FOLD_DEPTH}"));
        }
        cfg.fold_depth = depth;
    }
    if let Some(iters) = input.kdf_iterations {
        if !(1..=MAX_KDF_ITERATIONS).contains(&iters) {
            return Err(format!(
                "kdf_iterations must be between 1 and {MAX_KDF_ITERATIONS}"
            ));
        }
        cfg.kdf_iterations = iters;
    }
    Ok(cfg)
}

pub fn crypto_encrypt(req: &CryptoEncryptRequest) -> Result<CryptoEncryptResponse, String> {
    let cfg = build_crypto_config(&req.config)?;
    let enc = DeterministicEncryption::new(cfg.clone());
    let plain = req.plaintext.as_bytes();
    let password = req.password.as_bytes();

    let ciphertext = if let Some(ref salt_hex) = req.salt_hex {
        let salt = decode_hex(salt_hex)?;
        enc.encrypt(plain, password, Some(&salt))?
    } else if req.deterministic {
        enc.encrypt_deterministic(plain, password)?
    } else {
        enc.encrypt(plain, password, None)?
    };

    let stats = analyze_encryption(plain, &ciphertext, &cfg);
    let entropy = analyze_entropy(&ciphertext);

    Ok(CryptoEncryptResponse {
        ciphertext_hex: encode_hex(&ciphertext),
        plaintext_size: stats.plaintext_size,
        ciphertext_size: stats.ciphertext_size,
        expansion_ratio: stats.expansion_ratio,
        hash_algo: stats.hash_algo,
        fold_depth: stats.fold_depth,
        kdf_iterations: stats.kdf_iterations,
        deterministic: req.deterministic || req.salt_hex.is_some(),
        entropy_bits_per_byte: entropy.as_ref().map_or(0.0, |e| e.entropy),
        unique_bytes: entropy.as_ref().map_or(0, |e| e.unique_bytes),
    })
}

pub fn crypto_decrypt(req: &CryptoDecryptRequest) -> Result<CryptoDecryptResponse, String> {
    let cfg = build_crypto_config(&req.config)?;
    let enc = DeterministicEncryption::new(cfg);
    let cipher = decode_hex(&req.ciphertext_hex)?;
    let plain = enc.decrypt(&cipher, req.password.as_bytes())?;
    let plaintext = String::from_utf8(plain.to_vec())
        .map_err(|_| "decrypted bytes are not valid UTF-8".to_string())?;
    let plaintext_size = plaintext.len();
    Ok(CryptoDecryptResponse {
        plaintext,
        plaintext_size,
    })
}

pub fn crypto_hash(req: &CryptoHashRequest) -> Result<CryptoHashResponse, String> {
    let cfg = build_crypto_config(&req.config)?;
    let rhash = InFoldingRhash::new(cfg.clone());
    let data = req.data.as_bytes();
    let salt_owned = match req.salt_hex {
        Some(ref s) if !s.trim().is_empty() => Some(decode_hex(s)?),
        _ => None,
    };
    let digest = match (salt_owned.as_deref(), req.counter) {
        (Some(salt), Some(counter)) => rhash.refactorize_with_counter(data, salt, counter),
        (salt, _) => rhash.refactorize(data, salt),
    };
    let entropy = analyze_entropy(&digest);
    Ok(CryptoHashResponse {
        digest_hex: encode_hex(&digest),
        hash_algo: cfg.hash_algo.name().to_string(),
        fold_depth: cfg.fold_depth,
        entropy_bits_per_byte: entropy.as_ref().map_or(0.0, |e| e.entropy),
        unique_bytes: entropy.as_ref().map_or(0, |e| e.unique_bytes),
    })
}

pub fn crypto_analyze(req: &CryptoAnalyzeRequest) -> Result<CryptoAnalyzeResponse, String> {
    let primary = decode_hex(&req.primary_hex)?;
    let primary_entropy = analyze_entropy(&primary).map(|e| CryptoEntropySummary {
        total_bytes: e.total_bytes,
        unique_bytes: e.unique_bytes,
        entropy: e.entropy,
    });
    let comparison = match req.secondary_hex {
        Some(ref sec_hex) if !sec_hex.trim().is_empty() => {
            let secondary = decode_hex(sec_hex)?;
            let cmp = compare_outputs(&primary, &secondary);
            Some(CryptoComparisonSummary {
                length_match: cmp.length_match,
                identical: cmp.identical,
                different_bits: cmp.different_bits,
                bit_difference_ratio: cmp.bit_difference_ratio,
                avalanche_effect: cmp.avalanche_effect.map(str::to_string),
            })
        }
        _ => None,
    };
    Ok(CryptoAnalyzeResponse {
        primary_entropy,
        comparison,
    })
}

pub fn health_json() -> Value {
    json!({
        "status": "active",
        "service": "sentient-ai",
        "version": env!("CARGO_PKG_VERSION"),
        "cothink_linked": true,
    })
}

pub fn encode_hex(bytes: &[u8]) -> String {
    const HEX: &[u8] = b"0123456789abcdef";
    let mut out = String::with_capacity(bytes.len() * 2);
    for &b in bytes {
        out.push(HEX[(b >> 4) as usize] as char);
        out.push(HEX[(b & 0x0f) as usize] as char);
    }
    out
}

pub fn decode_hex(input: &str) -> Result<Vec<u8>, String> {
    let cleaned: String = input.chars().filter(|c| !c.is_whitespace()).collect();
    if cleaned.len() % 2 != 0 {
        return Err("hex string must have an even length".to_string());
    }
    let mut out = Vec::with_capacity(cleaned.len() / 2);
    let bytes = cleaned.as_bytes();
    for pair in bytes.chunks_exact(2) {
        let hi = hex_val(pair[0])?;
        let lo = hex_val(pair[1])?;
        out.push((hi << 4) | lo);
    }
    Ok(out)
}

fn hex_val(b: u8) -> Result<u8, String> {
    match b {
        b'0'..=b'9' => Ok(b - b'0'),
        b'a'..=b'f' => Ok(b - b'a' + 10),
        b'A'..=b'F' => Ok(b - b'A' + 10),
        _ => Err(format!("invalid hex character: '{}'", b as char)),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hex_roundtrip_and_errors() {
        let sample = b"sentient-ai+cothink";
        let h = encode_hex(sample);
        assert_eq!(decode_hex(&h).unwrap(), sample);
        assert!(decode_hex("abc").is_err());
        assert!(decode_hex("zz").is_err());
    }

    #[test]
    fn cbt_evaluate_selects_lowest_cost_viable_path() {
        let res = evaluate_cbt(&CbtEvaluateRequest {
            input_stream: "cpu=91% mem=60%".to_string(),
            candidates: vec![
                CandidatePath {
                    id: "low_conf".into(),
                    description: "drop all".into(),
                    resource_cost: 1,
                    confidence_score: 0.4,
                },
                CandidatePath {
                    id: "heavy".into(),
                    description: "restart cluster".into(),
                    resource_cost: 80,
                    confidence_score: 0.9,
                },
                CandidatePath {
                    id: "optimal".into(),
                    description: "throttle workers".into(),
                    resource_cost: 15,
                    confidence_score: 0.85,
                },
            ],
        });
        assert!(res.error.is_none());
        assert_eq!(res.selected.unwrap().id, "optimal");
        assert_eq!(res.synopsis.unwrap().eliminated_vectors.len(), 2);
    }

    #[test]
    fn crypto_service_encrypt_decrypt_hash_analyze_roundtrip() {
        let enc = crypto_encrypt(&CryptoEncryptRequest {
            plaintext: "hello fusion".into(),
            password: "secret".into(),
            deterministic: true,
            salt_hex: None,
            config: CryptoConfigInput {
                hash_algo: Some("sha256".into()),
                fold_depth: Some(3),
                kdf_iterations: Some(4),
            },
        })
        .unwrap();
        let dec = crypto_decrypt(&CryptoDecryptRequest {
            ciphertext_hex: enc.ciphertext_hex.clone(),
            password: "secret".into(),
            config: CryptoConfigInput {
                hash_algo: Some("sha256".into()),
                fold_depth: Some(3),
                kdf_iterations: Some(4),
            },
        })
        .unwrap();
        assert_eq!(dec.plaintext, "hello fusion");

        let hash = crypto_hash(&CryptoHashRequest {
            data: "hello fusion".into(),
            salt_hex: None,
            counter: None,
            config: CryptoConfigInput {
                hash_algo: Some("sha3_256".into()),
                fold_depth: Some(3),
                kdf_iterations: None,
            },
        })
        .unwrap();
        assert_eq!(hash.digest_hex.len(), 64);

        let analyzed = crypto_analyze(&CryptoAnalyzeRequest {
            primary_hex: enc.ciphertext_hex,
            secondary_hex: Some(hash.digest_hex),
        })
        .unwrap();
        assert!(analyzed.primary_entropy.is_some());
        assert!(analyzed.comparison.is_some());
    }
}
