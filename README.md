# Sentient-AI × Cothink Unified App

Single Flutter application and unified Rust core fusing `sentient-ai` and `cothink-system` (submodule pinned on branch `Cothink-Dart` at `c18826eb`).

## Architecture

- **Unified Rust library & server** (`Cargo.toml`, `src/`):
  - Links `cothink-system` directly as a path dependency (no separate `dlopen` required; `COTHINK_SYSTEM_DIR` remains available as an optional override).
  - Builds both the shared library `libsentient_ai.so` (`cdylib` for `dart:ffi`) and the HTTP server binary `sentient-ai` (`127.0.0.1:8080`, configurable via `SENTIENT_AI_BIND`).
  - Shared service layer in `src/services.rs` backs both `src/ffi.rs` (`sentient_*` C-ABI exports, alongside re-exported `cothink_*` symbols) and `src/api.rs` (Axum REST endpoints).
- **Single root Flutter app** (`pubspec.yaml`, `lib/`, `android/`, `linux/`, `test/`):
  - Replaces the split `cothink_app_android` / `cothink_app_desktop` wrapper apps.
  - Supports **Auto (FFI → HTTP)**, **Direct FFI**, and **HTTP API** modes via `SentientBackend`.
  - Screens: Overview Dashboard (`/`), Agent Dispatch (`/dispatch`), CBT Engine (`/cbt`), Crypto Suite (`/crypto`), Thermal Monitor (`/thermal`), Task Manager (`/tasks`), Instruction Builder (`/instruction`), Configuration (`/config`).
- **Preserved protobuf contract**: `proto/directives.proto` (carried over from `cothink-system` `master` commit `38b96921`).

## REST API (`127.0.0.1:8080`)

| Method | Path | Purpose |
| --- | --- | --- |
| `GET` | `/health`, `/v1/health` | Liveness and linked-runtime metadata |
| `GET` | `/v1/status?orchestrator_id=1` | FOV telemetry, grouped agents, recent history |
| `GET` | `/v1/thermal?zone_id=0&simulated_temp=45&critical_temp=75` | Thermal zone & CPU freq sample |
| `GET` | `/v1/classify?frame_id=1` | Sensor frame anomaly score |
| `POST` | `/v1/events` | Record an event into native history |
| `POST` | `/v1/payload` | Execute host load/memory payload analysis |
| `POST` | `/v1/dispatch` | Multi-agent dispatch with subjective time scaling (set `GEMINI_API_KEY` or `GOOGLE_API_KEY` for `agent.py`) |
| `POST` | `/v1/cbt/evaluate` | 3-stage CBT engine (`examine` → `process_of_elimination` → `oem_synopsis`) |
| `POST` | `/v1/crypto/encrypt` | Legacy AES-256-CTR + HMAC-SHA256 + `InFoldingRhash` encryption |
| `POST` | `/v1/crypto/decrypt` | Decrypt hex ciphertext |
| `POST` | `/v1/crypto/hash` | `InFoldingRhash` digest + entropy summary |
| `POST` | `/v1/crypto/analyze` | Shannon entropy & optional avalanche comparison |

## Build & Verify

```bash
# Rust unit tests + unified cdylib + HTTP server
cargo test
cargo build --lib
cargo build --bin sentient-ai

# Python ctypes FFI smoke test
python3 scripts/verify_ffi.py target/debug/libsentient_ai.so

# Flutter (run in an environment with Flutter/Dart installed)
flutter pub get
flutter analyze
flutter test
flutter build apk --debug   # or: flutter build linux
```
