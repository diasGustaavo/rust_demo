#!/usr/bin/env bash
set -euo pipefail

# ── Colors ───────────────────────────────────────────────────────────
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

PROJECT_DIR="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
API_URL="http://localhost:3000"

echo -e "${CYAN}═══════════════════════════════════════════════════${NC}"
echo -e "${CYAN}  License Auditor — Security Audit Suite${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════${NC}"
echo ""

# ── Phase 1: cargo audit ─────────────────────────────────────────────
echo -e "${YELLOW}[Phase 1] Dependency vulnerability scan (cargo audit)${NC}"
echo "────────────────────────────────────────────────────"

source "$HOME/.cargo/env" 2>/dev/null || true

if ! command -v cargo-audit &>/dev/null; then
    echo "Installing cargo-audit..."
    cargo install cargo-audit --quiet
fi

echo "Running: cargo audit"
cd "$PROJECT_DIR"
cargo audit 2>&1 || true
echo ""

# ── Phase 2: API error handling tests ────────────────────────────────
echo -e "${YELLOW}[Phase 2] API error handling — malformed payload tests${NC}"
echo "────────────────────────────────────────────────────"

# Check if server is reachable
if ! curl -s -o /dev/null -w "" "$API_URL" 2>/dev/null; then
    echo -e "${RED}ERROR: Server is not running at $API_URL${NC}"
    echo "Start it with: cargo run"
    exit 1
fi

PASS=0
FAIL=0

run_test() {
    local test_name="$1"
    local payload="$2"
    local expected_pattern="$3"

    local status
    status=$(curl -s -o /dev/null -w "%{http_code}" \
        -X POST "$API_URL/audit" \
        -H "Content-Type: application/json" \
        -d "$payload" 2>/dev/null)

    if [[ "$status" =~ $expected_pattern ]]; then
        echo -e "  ${GREEN}PASS${NC} [$status] $test_name"
        ((PASS++))
    else
        echo -e "  ${RED}FAIL${NC} [$status] $test_name (expected $expected_pattern)"
        ((FAIL++))
    fi
}

echo ""
echo "Testing malformed and adversarial payloads..."
echo ""

# Test 1: Completely empty body
run_test "Empty body" \
    "" \
    "4[0-9]{2}"

# Test 2: Invalid JSON syntax
run_test "Invalid JSON syntax" \
    '{not valid json!!}' \
    "4[0-9]{2}"

# Test 3: Missing required field (no policy)
run_test "Missing 'policy' field" \
    '{"target":[{"name":"a","version":"1","license":"MIT"}]}' \
    "4[0-9]{2}"

# Test 4: Missing required field (no target)
run_test "Missing 'target' field" \
    '{"policy":{"allowed":["MIT"],"denied":["GPL-3.0"]}}' \
    "4[0-9]{2}"

# Test 5: Wrong types — license as number instead of string
run_test "Wrong type (license as number)" \
    '{"policy":{"allowed":["MIT"],"denied":["GPL-3.0"]},"target":[{"name":"x","version":"1","license":123}]}' \
    "4[0-9]{2}"

# Test 6: Extremely large payload (100KB of junk in a field)
LARGE_STRING=$(python3 -c "print('A' * 100000)")
run_test "Oversized string field (100KB name)" \
    "{\"policy\":{\"allowed\":[\"MIT\"],\"denied\":[\"GPL-3.0\"]},\"target\":[{\"name\":\"$LARGE_STRING\",\"version\":\"1\",\"license\":\"MIT\"}]}" \
    "2[0-9]{2}|4[0-9]{2}"

# Test 7: Empty arrays (valid edge case — should return 200)
run_test "Empty target array (edge case)" \
    '{"policy":{"allowed":[],"denied":[]},"target":[]}' \
    "2[0-9]{2}"

# Test 8: SQL injection attempt in license string
run_test "SQL injection in license field" \
    '{"policy":{"allowed":["MIT"],"denied":["GPL-3.0"]},"target":[{"name":"evil","version":"1","license":"MIT; DROP TABLE licenses;--"}]}' \
    "2[0-9]{2}"

# Test 9: XSS payload in name field
run_test "XSS payload in name field" \
    '{"policy":{"allowed":["MIT"],"denied":["GPL-3.0"]},"target":[{"name":"<script>alert(1)</script>","version":"1","license":"MIT"}]}' \
    "2[0-9]{2}"

# Test 10: Wrong HTTP method (GET instead of POST)
GET_STATUS=$(curl -s -o /dev/null -w "%{http_code}" -X GET "$API_URL/audit" 2>/dev/null)
if [[ "$GET_STATUS" =~ 4[0-9]{2} ]]; then
    echo -e "  ${GREEN}PASS${NC} [$GET_STATUS] GET /audit rejected (POST only)"
    ((PASS++))
else
    echo -e "  ${RED}FAIL${NC} [$GET_STATUS] GET /audit should be rejected"
    ((FAIL++))
fi

# ── Summary ──────────────────────────────────────────────────────────
echo ""
echo "────────────────────────────────────────────────────"
TOTAL=$((PASS + FAIL))
echo -e "Results: ${GREEN}$PASS passed${NC}, ${RED}$FAIL failed${NC}, $TOTAL total"

if [ "$FAIL" -eq 0 ]; then
    echo -e "${GREEN}All error handling tests passed.${NC}"
else
    echo -e "${RED}Some tests failed — review error handling in the API.${NC}"
fi

echo ""
echo -e "${CYAN}═══════════════════════════════════════════════════${NC}"
echo -e "${CYAN}  Security audit complete.${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════${NC}"
