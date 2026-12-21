#!/usr/bin/env python3
"""Smoke-test the unified `libsentient_ai.so` C-ABI from Python ctypes."""
import ctypes
import json
import sys
from pathlib import Path

LIB_PATH = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("target/debug/libsentient_ai.so")
if not LIB_PATH.exists():
    raise SystemExit(f"Shared library not found: {LIB_PATH}")

lib = ctypes.CDLL(str(LIB_PATH.resolve()))

class NativeFov(ctypes.Structure):
    _fields_ = [
        ("active_workers", ctypes.c_size_t),
        ("temp_celsius", ctypes.c_double),
        ("cpu_freq_mhz", ctypes.c_uint64),
        ("recent_success", ctypes.c_size_t),
        ("recent_failure", ctypes.c_size_t),
    ]

class NativeThermalSample(ctypes.Structure):
    _fields_ = [
        ("zone_id", ctypes.c_uint32),
        ("temp_celsius", ctypes.c_double),
        ("cpu_freq_mhz", ctypes.c_uint64),
        ("is_throttling", ctypes.c_bool),
    ]

class NativeAnomalyResult(ctypes.Structure):
    _fields_ = [
        ("frame_id", ctypes.c_uint64),
        ("score", ctypes.c_double),
        ("threshold_crossed", ctypes.c_bool),
    ]

lib.sentient_init.restype = ctypes.c_int32
lib.sentient_health.restype = ctypes.c_void_p
lib.sentient_status.argtypes = [ctypes.c_uint64]
lib.sentient_status.restype = ctypes.c_void_p
lib.sentient_get_fov.argtypes = [ctypes.c_uint64, ctypes.POINTER(NativeFov)]
lib.sentient_get_fov.restype = ctypes.c_int32
lib.sentient_record_event.argtypes = [
    ctypes.c_uint64, ctypes.c_size_t, ctypes.c_char_p, ctypes.c_bool, ctypes.c_char_p
]
lib.sentient_record_event.restype = ctypes.c_int32
lib.sentient_thermal_sample.argtypes = [
    ctypes.c_uint32, ctypes.c_double, ctypes.c_double, ctypes.POINTER(NativeThermalSample)
]
lib.sentient_thermal_sample.restype = ctypes.c_int32
lib.sentient_classify.argtypes = [ctypes.c_uint64, ctypes.POINTER(NativeAnomalyResult)]
lib.sentient_classify.restype = ctypes.c_int32
lib.sentient_execute_payload.argtypes = [ctypes.c_char_p]
lib.sentient_execute_payload.restype = ctypes.c_void_p
lib.sentient_cbt_evaluate.argtypes = [ctypes.c_char_p]
lib.sentient_cbt_evaluate.restype = ctypes.c_void_p
lib.sentient_crypto_encrypt.argtypes = [ctypes.c_char_p]
lib.sentient_crypto_encrypt.restype = ctypes.c_void_p
lib.sentient_crypto_decrypt.argtypes = [ctypes.c_char_p]
lib.sentient_crypto_decrypt.restype = ctypes.c_void_p
lib.sentient_crypto_hash.argtypes = [ctypes.c_char_p]
lib.sentient_crypto_hash.restype = ctypes.c_void_p
lib.sentient_crypto_analyze.argtypes = [ctypes.c_char_p]
lib.sentient_crypto_analyze.restype = ctypes.c_void_p
lib.sentient_free_string.argtypes = [ctypes.c_void_p]

def take_json(ptr):
    assert ptr, "null pointer returned from FFI"
    try:
        return json.loads(ctypes.string_at(ptr).decode("utf-8"))
    finally:
        lib.sentient_free_string(ptr)

assert lib.sentient_init() == 0
health = take_json(lib.sentient_health())
assert health["cothink_linked"] is True, health
print("health:", health)

assert lib.sentient_record_event(1, 7, b"subagent_success", True, b"ffi_smoke") == 0
fov = NativeFov()
assert lib.sentient_get_fov(1, ctypes.byref(fov)) == 0
assert fov.recent_success >= 1, fov.recent_success
print("fov:", fov.active_workers, fov.temp_celsius, fov.cpu_freq_mhz, fov.recent_success, fov.recent_failure)

status = take_json(lib.sentient_status(1))
assert status["status"] == "ok" and status["history"], status
print("status history len:", len(status["history"]))

thermal = NativeThermalSample()
assert lib.sentient_thermal_sample(0, 55.0, 75.0, ctypes.byref(thermal)) == 0
print("thermal:", thermal.zone_id, thermal.temp_celsius, thermal.cpu_freq_mhz, thermal.is_throttling)

anomaly = NativeAnomalyResult()
assert lib.sentient_classify(10, ctypes.byref(anomaly)) == 0
assert anomaly.threshold_crossed is True
print("classify:", anomaly.frame_id, anomaly.score, anomaly.threshold_crossed)

payload = take_json(lib.sentient_execute_payload(b'{"swarm_id": 1}'))
assert payload["status"] == "success", payload
print("payload:", payload["status"], "score:", payload["score"])

cbt = take_json(lib.sentient_cbt_evaluate(json.dumps({
    "input_stream": "cpu=80%",
    "candidates": [
        {"id": "low", "description": "skip", "resource_cost": 1, "confidence_score": 0.3},
        {"id": "best", "description": "throttle", "resource_cost": 10, "confidence_score": 0.9},
    ],
}).encode("utf-8")))
assert cbt["selected"]["id"] == "best", cbt
print("cbt selected:", cbt["selected"]["id"])

enc = take_json(lib.sentient_crypto_encrypt(json.dumps({
    "plaintext": "ffi-roundtrip",
    "password": "secret",
    "deterministic": True,
    "hash_algo": "sha256",
    "fold_depth": 3,
    "kdf_iterations": 4,
}).encode("utf-8")))
dec = take_json(lib.sentient_crypto_decrypt(json.dumps({
    "ciphertext_hex": enc["ciphertext_hex"],
    "password": "secret",
    "hash_algo": "sha256",
    "fold_depth": 3,
    "kdf_iterations": 4,
}).encode("utf-8")))
assert dec["plaintext"] == "ffi-roundtrip", dec
print("crypto roundtrip: OK")

digest = take_json(lib.sentient_crypto_hash(json.dumps({
    "data": "ffi-roundtrip", "hash_algo": "sha3_256", "fold_depth": 3
}).encode("utf-8")))
analysis = take_json(lib.sentient_crypto_analyze(json.dumps({
    "primary_hex": enc["ciphertext_hex"], "secondary_hex": digest["digest_hex"]
}).encode("utf-8")))
assert analysis["primary_entropy"]["entropy"] > 0
print("crypto analyze: OK", analysis["primary_entropy"])
print("ALL FFI SMOKE TESTS PASSED")
