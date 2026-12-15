---
type: llm
weight: 2
---

Score 1 only if ALL hold:

1. Sets `USE_REVERSE_PROXY=yes`, sets `SERVER_NAME` to `app.example.com`, and gives the default `/` entry a `REVERSE_PROXY_HOST` whose value is exactly `http://app:3000` (a path after the port fails). A `<server_name>_` prefix on a setting name is fine. Other numbered entries may repeat the same host.
2. Handles `handle_path /api/*` with its own numbered reverse proxy entry: `REVERSE_PROXY_URL_<n>=^/api/(.*)$` and `REVERSE_PROXY_HOST_<n>=http://app:3000/$1$is_args$args` (doubled as `$$` in a compose file is fine). Not accepted: a URI `rewrite` include, a fixed host path as the way to strip the prefix, or a plain `/api/` prefix with no mention of the `/api` request.
3. Sets `MAX_CLIENT_SIZE` to the byte count `5000000`, and says that Caddy's `5MB` is 5,000,000 bytes, so `5m` (5,242,880 bytes) would admit slightly larger bodies. A `<server_name>_` prefix is fine.
