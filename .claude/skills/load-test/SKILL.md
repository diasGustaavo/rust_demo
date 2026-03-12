---
name: load-test
description: Runs a load test against the local License Auditor API using oha, sending 10,000 requests and reporting the latency distribution and throughput.
allowed-tools: Bash, Read
---

# Load Test

Run the load test script and analyze the results:

```
bash ${CLAUDE_SKILL_DIR}/scripts/load-test.sh
```

## After the script finishes

1. Read the full output from `oha`.
2. Summarize the results focusing on:
   - **Throughput**: Requests per second achieved.
   - **Latency distribution**: p50, p90, p95, p99 values and whether they are acceptable for a production API.
   - **Error rate**: Any non-2xx responses.
3. Compare the results against common API SLA benchmarks (e.g., p99 < 100ms for internal microservices).
4. If performance is poor, suggest optimizations (e.g., release mode build, connection pooling, async improvements).
