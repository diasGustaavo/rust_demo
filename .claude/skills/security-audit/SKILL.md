---
name: security-audit
description: Runs cargo-audit for known vulnerability scanning and sends malformed JSON payloads to the Axum API to test error handling and input validation.
allowed-tools: Bash, Read
---

# Security Audit

Run the security audit script and report findings:

```
bash ${CLAUDE_SKILL_DIR}/scripts/security-audit.sh
```

## After the script finishes

1. Read and analyze the output carefully.
2. Summarize the results in two sections:
   - **Dependency Vulnerabilities**: List any CVEs found by `cargo audit`, or confirm a clean bill of health.
   - **API Error Handling**: For each malformed payload test, report whether the server responded correctly (4xx status) or if there is an issue (5xx, panic, hang).
3. If any vulnerabilities or error-handling gaps are found, suggest concrete fixes with code snippets.
