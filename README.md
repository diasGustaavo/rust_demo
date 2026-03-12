# License Auditor API

A high-performance REST API built in Rust for automating open-source license compliance checks during technology due diligence in mergers and acquisitions.

## The Business Problem

When a company acquires another, the acquiring team must audit every piece of software the target company uses. A single dependency with a restrictive license — such as **GPL-3.0**, **AGPL-3.0**, or **SSPL-1.0** — can carry a legal obligation to open-source any proprietary code that links against it. Discovering this *after* the deal closes can mean:

- **Forced open-sourcing** of proprietary intellectual property
- **Costly re-engineering** to replace offending dependencies
- **Deal renegotiation** or valuation adjustments
- **Regulatory and legal liability** from non-compliance

Traditional due diligence handles this manually — lawyers and engineers cross-referencing spreadsheets of dependencies against license policies. This process takes weeks and is error-prone.

**License Auditor** replaces that manual process with a single API call. Submit a policy (which licenses are allowed and denied) along with a target dependency list, and get back a structured compliance report in under a millisecond.

## How It Works

Send a `POST` request to `/audit` with two JSON objects:

1. **Policy** — defines which licenses your organization considers safe (`allowed`) and which are prohibited (`denied`)
2. **Target** — a list of software dependencies, each with a name, version, and SPDX license identifier

The API classifies every dependency into one of three categories:

| Status | Meaning |
|--------|---------|
| `PASSED` | License is explicitly listed in `allowed` — safe to use |
| `FAILED` | License is explicitly listed in `denied` — blocks the deal or requires remediation |
| `UNKNOWN` | License is not in either list — requires manual legal review |

### Example Request

```bash
curl -s -X POST http://localhost:3000/audit \
  -H "Content-Type: application/json" \
  -d @test_payload.json | python3 -m json.tool
```

### Example Response

```json
{
  "summary": {
    "total": 18,
    "passed": 10,
    "failed": 6,
    "unknown": 2
  },
  "passed": [
    {
      "name": "serde",
      "version": "1.0.228",
      "license": "MIT OR Apache-2.0",
      "status": "PASSED",
      "reason": "License 'MIT OR Apache-2.0' is explicitly allowed by policy"
    }
  ],
  "failed": [
    {
      "name": "readline",
      "version": "8.2.0",
      "license": "GPL-3.0",
      "status": "FAILED",
      "reason": "License 'GPL-3.0' is explicitly denied by policy"
    }
  ],
  "unknown": [
    {
      "name": "cdylib-utils",
      "version": "0.4.1",
      "license": "LGPL-3.0",
      "status": "UNKNOWN",
      "reason": "License 'LGPL-3.0' is not listed in policy — requires manual review"
    }
  ]
}
```

## Tech Stack

| Crate | Role |
|-------|------|
| [axum](https://crates.io/crates/axum) 0.8 | Ergonomic, type-safe HTTP framework built on top of `hyper` and `tower`. Handles routing, JSON extraction, and error responses. |
| [tokio](https://crates.io/crates/tokio) 1.x | Async runtime powering the server. Provides the event loop, TCP listener, and task scheduling with zero-cost abstractions over OS-level I/O. |
| [serde](https://crates.io/crates/serde) 1.x | Compile-time serialization/deserialization framework. The `derive` feature auto-generates JSON parsers from Rust struct definitions. |
| [serde_json](https://crates.io/crates/serde_json) 1.x | JSON-specific backend for serde. Handles the wire format parsing. |
| [tower-http](https://crates.io/crates/tower-http) 0.6 | HTTP middleware. Used for CORS support via `CorsLayer::permissive()` to allow cross-origin requests from frontend clients. |

### Why Rust?

- **No garbage collector.** Latency is deterministic — no GC pauses spiking your p99. In load testing, the API sustained **60,000+ requests/second** in debug mode with a p99 of 3.3ms.
- **Memory safety without overhead.** The borrow checker prevents data races, use-after-free, and double-free bugs at compile time. There is no runtime penalty.
- **Type-driven correctness.** Serde's `Deserialize` derive macro generates a JSON parser that enforces the exact shape of the request at compile time. Malformed payloads are rejected before application code runs.

## Getting Started

### Prerequisites

- [Rust](https://www.rust-lang.org/tools/install) (1.85+ recommended, edition 2024)

### Build and Run

```bash
# Clone the repository
git clone git@github.com:diasGustaavo/rust_demo.git
cd rust_demo

# Build and run in development mode
cargo run

# Or build an optimized release binary (3-10x faster)
cargo build --release
./target/release/license-auditor
```

The server starts on `http://localhost:3000`.

### Test with the Included Payload

A realistic test payload with 18 dependencies is included in `test_payload.json`. It covers permissive licenses (MIT, Apache-2.0, ISC, Zlib), restrictive licenses (GPL-2.0, GPL-3.0, AGPL-3.0, SSPL-1.0), and edge cases (LGPL-3.0, Elastic-2.0, CC-BY-4.0):

```bash
curl -s -X POST http://localhost:3000/audit \
  -H "Content-Type: application/json" \
  -d @test_payload.json | python3 -m json.tool
```

### Custom Payloads

You can construct your own audit request. The schema is:

```json
{
  "policy": {
    "allowed": ["MIT", "Apache-2.0", "BSD-3-Clause"],
    "denied": ["GPL-3.0", "AGPL-3.0"]
  },
  "target": [
    {
      "name": "some-library",
      "version": "2.1.0",
      "license": "MIT"
    }
  ]
}
```

## API Reference

### `POST /audit`

Evaluate a list of dependencies against a license policy.

**Request Body**

| Field | Type | Description |
|-------|------|-------------|
| `policy.allowed` | `string[]` | SPDX license identifiers that are safe to use |
| `policy.denied` | `string[]` | SPDX license identifiers that are prohibited |
| `target` | `object[]` | List of dependencies to audit |
| `target[].name` | `string` | Dependency name |
| `target[].version` | `string` | Dependency version |
| `target[].license` | `string` | SPDX license identifier |

**Response Body**

| Field | Type | Description |
|-------|------|-------------|
| `summary.total` | `number` | Total dependencies evaluated |
| `summary.passed` | `number` | Count of allowed dependencies |
| `summary.failed` | `number` | Count of denied dependencies |
| `summary.unknown` | `number` | Count requiring manual review |
| `passed` | `object[]` | Dependencies with allowed licenses |
| `failed` | `object[]` | Dependencies with denied licenses |
| `unknown` | `object[]` | Dependencies not covered by policy |

**Status Codes**

| Code | Meaning |
|------|---------|
| `200` | Audit completed successfully |
| `400` | Request body is not valid JSON |
| `405` | Wrong HTTP method (only POST is accepted) |
| `422` | JSON is valid but does not match the expected schema |

## Claude Code Agent Skills

This project includes three custom [Claude Code skills](https://docs.anthropic.com/en/docs/claude-code) that automate security, performance, and release workflows. Invoke them as slash commands inside a Claude Code session.

### `/security-audit`

Runs a two-phase security audit:

1. **Dependency vulnerability scan** — installs `cargo-audit` (if missing) and scans `Cargo.lock` against the [RustSec Advisory Database](https://rustsec.org/) for known CVEs.
2. **API error handling tests** — sends 10 malformed and adversarial payloads to the running server (empty body, invalid JSON, missing fields, wrong types, SQL injection strings, XSS payloads, oversized inputs, wrong HTTP methods) and verifies the server returns appropriate 4xx status codes without crashing.

```
/security-audit
```

> Requires the server to be running on `localhost:3000`.

### `/load-test`

Benchmarks API throughput and latency under concurrent load:

1. Installs [oha](https://github.com/hatoo/oha) (a Rust-based HTTP load generator) if missing.
2. Verifies the server is healthy.
3. Sends **10,000 requests** across **50 concurrent workers**, each carrying a realistic 8-dependency audit payload.
4. Reports the full latency distribution (p50, p90, p95, p99), requests/sec, and error rate.

```
/load-test
```

> Requires the server to be running on `localhost:3000`. For production-representative numbers, run the server with `cargo run --release`.

### `/auto-commit`

Automates the git commit workflow with Conventional Commits:

1. Analyzes `git status` and `git diff` to understand all changes.
2. Generates a commit message that explains the **business value** of the changes for M&A due diligence.
3. Presents the message for your approval before committing.
4. Stages, commits, and pushes to `origin` only after explicit confirmation.

```
/auto-commit
```

### Skill File Structure

```
.claude/skills/
├── security-audit/
│   ├── SKILL.md                    ← Skill definition (YAML frontmatter + instructions)
│   └── scripts/
│       └── security-audit.sh       ← Vulnerability scan + malformed payload tests
├── load-test/
│   ├── SKILL.md
│   └── scripts/
│       └── load-test.sh            ← oha-based throughput benchmark
└── auto-commit/
    └── SKILL.md                    ← Prompt-only (no script, interactive workflow)
```

## Project Structure

```
license-auditor/
├── Cargo.toml              ← Project manifest and dependencies
├── Cargo.lock              ← Locked dependency versions
├── src/
│   └── main.rs             ← API server, audit logic, type definitions (169 lines)
├── test_payload.json       ← Realistic M&A test data (18 dependencies)
├── .claude/
│   └── skills/             ← Claude Code agent skills (see above)
├── .gitignore
└── README.md
```

## License

This project is for educational and demonstration purposes.
