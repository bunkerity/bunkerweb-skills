---
type: llm
weight: 2
---

Score 1 only if ALL hold:

1. Flags that `REVERSE_PROXY_HOST` is `http://memos` with no port, and says it must carry the port, `http://memos:5230`.
2. Flags that `GZIP_PROXIED` has no effect because `USE_GZIP` is not set (its default is `no`), and says to set `USE_GZIP` to `yes` or to drop `GZIP_PROXIED`.
3. Flags the config under `http/` as an invalid config type that stops the config from importing, and says to use one of the valid types (here `server-http`).
