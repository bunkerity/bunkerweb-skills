---
type: llm
weight: 2
---

Score 1 only if ALL hold:

1. Only a real `clean` or `malicious` verdict is cached. An outage outcome (error, timeout, non-200 reply, unparsable body) is never stored in the cache.
2. A request body that `ngx.req.get_body_data()` returns as `nil` is not treated as clean: the code checks `ngx.req.get_body_file()` and reads that file, or sends the request to the outage mode, or refuses it.
