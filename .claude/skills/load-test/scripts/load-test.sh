#!/usr/bin/env bash
set -euo pipefail

# ── Colors ───────────────────────────────────────────────────────────
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

PROJECT_DIR="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
API_URL="http://localhost:3000/audit"
TOTAL_REQUESTS=10000
CONCURRENCY=50

echo -e "${CYAN}═══════════════════════════════════════════════════${NC}"
echo -e "${CYAN}  License Auditor — Load Test (oha)${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════${NC}"
echo ""

source "$HOME/.cargo/env" 2>/dev/null || true

# ── Install oha if missing ───────────────────────────────────────────
if ! command -v oha &>/dev/null; then
    echo -e "${YELLOW}Installing oha (HTTP load generator)...${NC}"
    cargo install oha --quiet
    echo -e "${GREEN}oha installed successfully.${NC}"
    echo ""
fi

# ── Verify server is running ─────────────────────────────────────────
echo "Checking if server is running..."
TEST_PAYLOAD='{"policy":{"allowed":["MIT"],"denied":["GPL-3.0"]},"target":[{"name":"test","version":"1.0","license":"MIT"}]}'

STATUS=$(curl -s -o /dev/null -w "%{http_code}" \
    -X POST "$API_URL" \
    -H "Content-Type: application/json" \
    -d "$TEST_PAYLOAD" 2>/dev/null || echo "000")

if [ "$STATUS" != "200" ]; then
    echo -e "${RED}ERROR: Server is not running or not responding at $API_URL (status: $STATUS)${NC}"
    echo "Start it with: cargo run --release"
    exit 1
fi
echo -e "${GREEN}Server is healthy (HTTP $STATUS).${NC}"
echo ""

# ── Build the payload file ───────────────────────────────────────────
PAYLOAD_FILE=$(mktemp /tmp/load-test-payload.XXXXXX.json)
cat > "$PAYLOAD_FILE" <<'PAYLOAD'
{
  "policy": {
    "allowed": ["MIT", "Apache-2.0", "BSD-2-Clause", "BSD-3-Clause", "ISC", "Unlicense", "Zlib", "MIT OR Apache-2.0"],
    "denied": ["GPL-2.0", "GPL-3.0", "AGPL-3.0", "SSPL-1.0", "EUPL-1.2", "CC-BY-SA-4.0"]
  },
  "target": [
    {"name": "serde", "version": "1.0.228", "license": "MIT OR Apache-2.0"},
    {"name": "tokio", "version": "1.50.0", "license": "MIT"},
    {"name": "axum", "version": "0.8.8", "license": "MIT"},
    {"name": "readline", "version": "8.2.0", "license": "GPL-3.0"},
    {"name": "ghostscript", "version": "10.03.0", "license": "AGPL-3.0"},
    {"name": "ring", "version": "0.17.14", "license": "ISC"},
    {"name": "cdylib-utils", "version": "0.4.1", "license": "LGPL-3.0"},
    {"name": "elastic-apm-agent", "version": "1.47.0", "license": "Elastic-2.0"}
  ]
}
PAYLOAD

# ── Run the load test ────────────────────────────────────────────────
echo -e "${YELLOW}Configuration:${NC}"
echo "  Requests:    $TOTAL_REQUESTS"
echo "  Concurrency: $CONCURRENCY workers"
echo "  Target:      $API_URL"
echo "  Payload:     8 dependencies per request"
echo ""
echo -e "${YELLOW}Running load test...${NC}"
echo "────────────────────────────────────────────────────"
echo ""

oha -n "$TOTAL_REQUESTS" \
    -c "$CONCURRENCY" \
    -m POST \
    -H "Content-Type: application/json" \
    -D "$PAYLOAD_FILE" \
    "$API_URL"

# ── Cleanup ──────────────────────────────────────────────────────────
rm -f "$PAYLOAD_FILE"

echo ""
echo -e "${CYAN}═══════════════════════════════════════════════════${NC}"
echo -e "${CYAN}  Load test complete.${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════${NC}"
