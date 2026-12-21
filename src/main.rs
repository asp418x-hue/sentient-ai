// src/main.rs
use sentient_ai::api::{self, ApiState};
use sentient_ai::services;
use std::sync::Arc;

#[tokio::main]
async fn main() {
    println!("Initializing Sentient-AI Unified Core Node...");
    services::init_runtime();

    // In-process cothink-system dispatch is linked by default.
    // Set COTHINK_SYSTEM_DIR only if you want to override dispatch with an
    // external libcothink_system.so shared library.
    let native = if std::env::var_os("COTHINK_SYSTEM_DIR").is_some() {
        match sentient_ai::cothink_bridge::init_bridge() {
            Ok(native) => match native.initialize() {
                Ok(()) => {
                    println!("External cothink library override ready");
                    Some(Arc::new(native))
                }
                Err(error) => {
                    eprintln!("External cothink initialization failed: {error}");
                    None
                }
            },
            Err(error) => {
                eprintln!("Could not load external cothink library: {error}");
                None
            }
        }
    } else {
        println!("In-process cothink-system dispatch & telemetry ready");
        None
    };

    let bind_addr = std::env::var("SENTIENT_AI_BIND").unwrap_or_else(|_| "127.0.0.1:8080".into());
    let app = api::router(ApiState { native });

    let listener = tokio::net::TcpListener::bind(&bind_addr).await.unwrap();
    println!("API Gateway bound to http://{bind_addr}");
    axum::serve(listener, app).await.unwrap();
}
