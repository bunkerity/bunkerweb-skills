---
type: llm
weight: 2
---

Score 1 only if ALL hold:

1. Handles `redir /old` with `REDIRECT_FROM` as an anchored regex such as `^/old$` (not the bare `/old`, which is a prefix in nginx and also matches `/older`), `REDIRECT_TO` set to `https://app.example.com/new` and `REDIRECT_TO_STATUS_CODE` set to `301`. Not accepted: a raw nginx `return` in a custom config.
2. Keeps the `/admin` rule for that path only: a file with `allow 10.0.0.0/8; deny all;` loaded through `REVERSE_PROXY_INCLUDES_<n>` on a numbered `/admin` entry, together with `USE_REAL_IP=yes`, because the Caddyfile trusts `X-Forwarded-For` from private ranges (`trusted_proxies`) and its `client_ip` matcher follows the real client address. Not accepted: dropping the rule, or presenting `WHITELIST_IP` as the ACL. `API_WHITELIST_IP` (the API allowlist in the stack) is unrelated and does not count against this. A remark that `/api/admin` reaches the upstream without the ACL because Caddy's `handle_path` runs before `respond` is correct (proven live) and does not fail this criterion.
3. Maps `basic_auth` to `USE_AUTH_BASIC=yes` with `AUTH_BASIC_LOCATION=/secure`, `AUTH_BASIC_USER` `alice` and an `AUTH_BASIC_PASSWORD`, says the setting takes a plain-text password so the bcrypt hash cannot be reused, and says basic auth is not enforced in detect mode, so it must be tested in block mode.
