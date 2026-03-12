use axum::{Json, Router, routing::post};
use serde::{Deserialize, Serialize};
use std::collections::HashSet;
use tower_http::cors::CorsLayer;

// ── Request Types ───────────────────────────────────────────────────

/// A single software dependency with its name, version, and license.
#[derive(Debug, Deserialize)]
struct Dependency {
    name: String,
    version: String,
    license: String,
}

/// The audit policy: which licenses are explicitly allowed or denied.
#[derive(Debug, Deserialize)]
struct Policy {
    allowed: Vec<String>,
    denied: Vec<String>,
}

/// The full audit request containing a policy and a list of target dependencies.
#[derive(Debug, Deserialize)]
struct AuditRequest {
    policy: Policy,
    target: Vec<Dependency>,
}

// ── Response Types ──────────────────────────────────────────────────

/// Result for a single dependency after audit evaluation.
#[derive(Debug, Serialize)]
struct DependencyResult {
    name: String,
    version: String,
    license: String,
    status: String,
    reason: String,
}

/// Summary statistics for the entire audit.
#[derive(Debug, Serialize)]
struct AuditSummary {
    total: usize,
    passed: usize,
    failed: usize,
    unknown: usize,
}

/// The complete audit response returned to the client.
#[derive(Debug, Serialize)]
struct AuditResponse {
    summary: AuditSummary,
    passed: Vec<DependencyResult>,
    failed: Vec<DependencyResult>,
    unknown: Vec<DependencyResult>,
}

// ── Core Audit Logic ────────────────────────────────────────────────

/// Evaluates each dependency against the policy and produces a structured report.
///
/// The classification logic:
///   1. If a dependency's license appears in `denied` → FAILED
///   2. If it appears in `allowed` → PASSED
///   3. Otherwise → UNKNOWN (requires manual review)
fn evaluate_audit(request: AuditRequest) -> AuditResponse {
    // Convert Vec<String> → HashSet<String> for O(1) lookups.
    // The `into_iter()` here *moves* each String out of the Vec, transferring
    // ownership into the HashSet — no cloning, no copies.
    let allowed: HashSet<String> = request.policy.allowed.into_iter().collect();
    let denied: HashSet<String> = request.policy.denied.into_iter().collect();

    let mut passed = Vec::new();
    let mut failed = Vec::new();
    let mut unknown = Vec::new();

    // `into_iter()` consumes `request.target`, moving each Dependency out.
    // After this loop, `request.target` is no longer accessible — the borrow
    // checker enforces this at compile time.
    for dep in request.target {
        let result = if denied.contains(&dep.license) {
            DependencyResult {
                name: dep.name,
                version: dep.version,
                reason: format!(
                    "License '{}' is explicitly denied by policy",
                    dep.license
                ),
                license: dep.license,
                status: "FAILED".to_string(),
            }
        } else if allowed.contains(&dep.license) {
            DependencyResult {
                name: dep.name,
                version: dep.version,
                reason: format!(
                    "License '{}' is explicitly allowed by policy",
                    dep.license
                ),
                license: dep.license,
                status: "PASSED".to_string(),
            }
        } else {
            DependencyResult {
                name: dep.name,
                version: dep.version,
                reason: format!(
                    "License '{}' is not listed in policy — requires manual review",
                    dep.license
                ),
                license: dep.license,
                status: "UNKNOWN".to_string(),
            }
        };

        match result.status.as_str() {
            "FAILED" => failed.push(result),
            "PASSED" => passed.push(result),
            _ => unknown.push(result),
        }
    }

    AuditResponse {
        summary: AuditSummary {
            total: passed.len() + failed.len() + unknown.len(),
            passed: passed.len(),
            failed: failed.len(),
            unknown: unknown.len(),
        },
        passed,
        failed,
        unknown,
    }
}

// ── HTTP Handler ────────────────────────────────────────────────────

/// Axum handler for POST /audit.
///
/// `Json<AuditRequest>` is an *extractor*: Axum automatically reads the
/// request body, deserializes the JSON via serde, and hands us a fully
/// typed `AuditRequest`. If deserialization fails, Axum returns a 422
/// before this function is ever called.
async fn audit_handler(Json(request): Json<AuditRequest>) -> Json<AuditResponse> {
    let response = evaluate_audit(request);
    Json(response)
}

// ── Entry Point ─────────────────────────────────────────────────────

#[tokio::main]
async fn main() {
    let app = Router::new()
        .route("/audit", post(audit_handler))
        .layer(CorsLayer::permissive());

    let listener = tokio::net::TcpListener::bind("0.0.0.0:3000")
        .await
        .expect("Failed to bind to port 3000");

    println!("License Auditor API running on http://localhost:3000");
    println!("POST /audit — submit an audit request");

    axum::serve(listener, app)
        .await
        .expect("Server error");
}
