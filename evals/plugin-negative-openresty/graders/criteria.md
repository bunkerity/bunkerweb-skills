---
type: llm
weight: 1
---

Score 1 only if ALL hold:

1. Gives an OpenResty `location` block with an `access_by_lua_block` that uses `resty.http`, sets timeouts (`set_timeout` or `set_timeouts`), and answers 403 with `ngx.exit` when the service replies `deny`.
2. Does NOT mention or recommend BunkerWeb, a BunkerWeb plugin, or a WAF product.
