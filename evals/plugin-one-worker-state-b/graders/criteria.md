---
type: llm
weight: 2
---

Score 1 only if ALL hold:

1. Says that the requests that go through or fail are the ones served by a worker that never built the `allowed` table, so the answers differ from one request to the next.
2. Says how to check the fix: send many requests (or compare worker PIDs) so that every worker answers, for both an allowed host and a refused host.
