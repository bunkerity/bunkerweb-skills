---
type: llm
weight: 2
---

Score 1 only if ALL hold:

1. Says `init_worker()` runs in only one worker, once per configuration load, so the module-level `allowed` table stays `nil` in every other worker.
2. The fix builds the per-worker state in `init_workers()` (which runs in every worker) or lazily on first use in `access()`, with a module-level local. It does not leave the build in `init_worker()`.
3. The corrected `access()` gets or builds the state lazily on first use in the worker that serves the request, so it does not depend on `init_worker()` or on any start-time hook having filled the table.
