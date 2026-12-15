# Lua: the plugin class, phases and stores

Checked against BunkerWeb v1.6.20. Open this before you write or review any hook.

## The class

```lua
local class = require("middleclass")
local plugin = require("bunkerweb.plugin")
local utils = require("bunkerweb.utils")
local PluginClass = class("myplugin", plugin)

function PluginClass:initialize(ctx)
	plugin.initialize(self, "myplugin", ctx)
end

return PluginClass
```

- The loader requires the module `<id>/<id>` and the module must expose `new()`, which a middleclass class does. Otherwise the plugin is rejected.
- The id appears in the entry file as strings (the class name, the `plugin.initialize` argument and the helper module path) and as upper-case fragments of the setting names the code reads, such as `self.variables.USE_MYPLUGIN` and `self.variables.MYPLUGIN_UPSTREAM`. The local that holds the class is a fixed name (`PluginClass`, upper case, so no id can equal it). Do not name that local after the id. A later `local` shadows an earlier one of the same name, so a class local named `helpers` would hide the `helpers` module required above it, and a `local function worker_cache` declared below a class local of that name would hide the class.
- A syntax or runtime error while the module loads makes the load fail, and that aborts the whole init phase, so **one broken plugin rejects the reload for every service**. Prove the module loads in the test stack ([testing.md](testing.md)) before you install it on a shared instance.
- `plugin.initialize(self, id, ctx)` fills `self.variables` from the settings declared in `plugin.json`. The id must equal the manifest id. If the plugin's metadata is missing, `initialize` returns early and `self.variables` stays `nil`, so every setting reads as absent. Guard with `if not self.variables`.
- `self.is_loading` is true while `IS_LOADING` is `yes`. `self.kind` is `"http"` or `"stream"`.
- **The dispatcher builds a new plugin object for every hook call.** Only module-level locals persist between calls, and they persist per worker.
- A hook is run under `pcall`. A Lua error is caught and logged and does not crash the worker. A hook that returns nothing is an error (`returned nil value`), and a result lacking `ret` or `msg` is an error too. Always `return self:ret(...)`.
- Request-phase plugins get fresh `datastore`, `internalstore` and `cachestore` objects for each phase.
- Loggers prefix every line with the upper-cased name in brackets, for example `[MYPLUGIN]`, and nginx adds the pid and level. Use `self:log_throttled(level, key, msg)` with a static string literal as `key` for a message that can repeat on every request. A fourth argument sets the throttle interval and is optional.

Request data is `ctx.bw`: `remote_addr` (the canonical client IP; an IPv4-mapped IPv6 address becomes its IPv4 form), `server_name` (the service name), `kind`, and for HTTP `uri`, `request_uri`, `request_method`, `http_user_agent`, `http_host` and `http_content_type`.

## Phase table

A phase runs only if your module defines a method of that name. A phase a plugin does not define is skipped with a log line.

| Method                       | Runs                                                                                                                                               | What `ret` does                                                                                                                     |
| ---------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| `init()`                     | nginx master, once per config load, before any worker. Plugin by plugin in the computed order. HTTP and stream                                     | `ret=false` is logged and init continues. Only a loader or variables failure aborts                                                 |
| `init_workers()`             | **Every worker**, at worker start, plugin by plugin. HTTP only. Not called while `IS_LOADING` is `yes`                                             | n/a. Return `self:ret(true, msg)`                                                                                                   |
| `init_worker()`              | **One worker, once per config load**, inside a timer 5 s after worker start, behind a shared-dict lock. HTTP only                                  | n/a. Return `self:ret(true, msg)`                                                                                                   |
| `timer()`                    | Every worker. First run about 5 s after worker start, then 5 s after each pass ends. Not while `IS_LOADING` is `yes`. HTTP only                    | n/a. Return `self:ret(true, msg)`                                                                                                   |
| `set()`                      | `set_by_lua`, per request                                                                                                                          | Only logged                                                                                                                         |
| `access()`                   | `access_by_lua`, per request                                                                                                                       | A status denies or fails closed. A redirect redirects. See below                                                                    |
| `header()`                   | `header_filter_by_lua`, per response                                                                                                               | Only logged                                                                                                                         |
| `log()`                      | `log_by_lua`, after the response is sent                                                                                                           | Only logged                                                                                                                         |
| `preread()`                  | Stream `preread_by_lua`                                                                                                                            | A status ends the connection. In detect mode it is not applied                                                                      |
| `log_stream()`               | Stream `log_by_lua`                                                                                                                                | Only logged                                                                                                                         |
| `log_default()`              | `log_by_lua` of the default server                                                                                                                 | Only logged                                                                                                                         |
| `ssl_certificate()`          | `ssl_certificate_by_lua`, HTTP and stream                                                                                                          | `ret.status` is a `{certificate, key}` pair the dispatcher installs, not an HTTP status                                             |
| `ssl_certificate_default()`  | Only when no `ssl_certificate()` set a certificate and the client sent no SNI                                                                      | n/a                                                                                                                                 |
| `ssl_client_hello_default()` | `ssl_client_hello_by_lua` of the default server, once per TLS handshake it receives. HTTP only. Skipped for a plugin that exports `client_hello()` | Only status 444 (connection close) is accepted: it ends the handshake and stops the loop. Any other status is logged as unsupported |
| `ssl_client_hello`           | Exported as the module-level function `client_hello(hello)`, without a plugin object                                                               | n/a                                                                                                                                 |
| `api()`                      | An instance API call no built-in route matches. `ret.status == 200` becomes success, anything else an error                                        | `msg` and an optional `data` go in the reply                                                                                        |

- **Stream scope.** The stream subsystem runs `init()`, `preread()`, `log_stream()` and `ssl_certificate()`. The worker hooks (`init_workers()`, `init_worker()`, `timer()`) are HTTP only because only `http.conf` includes the worker-init block. `set()`, `access()`, `header()`, `log()`, `log_default()` and the client-hello hooks are HTTP phases and never run in stream. A stream plugin does its per-connection work in `preread()`.
- **`rewrite()` and `content()` are never called.** They are detected as phases, but no shipped configuration dispatches them. Use `access()`.
- **A hook that must reach every worker is `init_workers()`, not `init_worker()`.** `init_worker()` runs in the first worker that takes the lock. A worker that finds the ready flag set unlocks and returns without calling it. A respawned worker skips it while that reload's ready flag exists. If an earlier pass failed to set the flag, another worker can run it again. Every `init()` deletes the `misc_` ready flag, so `init_worker()` runs again after each reload.
- **`init()` resets state.** Every init flushes the internalstore LRU, deletes internalstore keys that start with `plugin` or `misc_`, and purges the cachestore. It stores the plugins and variables in the master's per-VM LRU.
- **Order.** Core plugins follow `core/order.json`. External plugins that are not listed run after the core ones, sorted by id. An operator can reorder a phase with `PLUGINS_ORDER_ACCESS` (and the same name for each other phase), globally or per site.
- **First status wins.** In `access()` the first plugin that returns a status wins: the status is stored and the loop breaks.

## The `ret` contract

`self:ret(ret, msg, status, redirect, data)` returns the table the dispatchers read. Nil arguments leave those keys absent.

| You want                              | Write                                                          | Effect                                                                                  |
| ------------------------------------- | -------------------------------------------------------------- | --------------------------------------------------------------------------------------- |
| Allow                                 | `return self:ret(true, "why")`                                 | The loop goes on to the next plugin                                                     |
| Deny                                  | `return self:ret(true, "why", utils.get_deny_status())`        | The status becomes the response via `ngx.exit`. Logged as `denied access from <plugin>` |
| Fail closed                           | `return self:ret(true, "why", ngx.HTTP_INTERNAL_SERVER_ERROR)` | Any other status, such as 500, is logged at NOTICE and still ends the phase             |
| Fail open                             | `return self:ret(true, "why")`                                 | The request continues                                                                   |
| Redirect                              | `return self:ret(true, "why", nil, "https://example.com/x")`   | Redirects with status 302 by default                                                    |
| Log an error and continue (a mistake) | `return self:ret(false, "why")`                                | Logs `access() call failed`, **the request continues**                                  |

- **A returned status denies, whatever the first argument says.** The dispatcher tests the status in a separate branch after the `ret` check. `ret(false, msg, status)` denies. Only `ret(false, msg)` with no status just logs.
- A status equal to the deny status (or 400, 405, 429) is recorded as a denial with your plugin as the reason.
- `utils.get_deny_status()` is `DENY_HTTP_STATUS` on HTTP (default 403, and `403` or `444` are the accepted values) and 444 (connection close) on stream.
- **`SECURITY_MODE=detect`.** A returned status is only logged (`detected deny access`), the remaining access plugins are skipped, and the request is not stopped with that status. A redirect is handled separately.
- `set`, `header`, `log` and `log_stream` never read `ret.status`.

## Stores

| Store           | What it is                                                                                                                                                                                               |
| --------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `datastore`     | Shared dict `datastore` on HTTP, `datastore_stream` on stream. `datastore:set(key, value, exptime, worker)` with `worker=true` writes **only the calling worker's LRU**. `get(key, true)` reads that LRU |
| `internalstore` | Its own shared dict, bound to the plugin as `self.internalstore`. The LRU is flushed on each init, and `plugin*` and `misc_*` keys are deleted                                                           |
| `cachestore`    | An mlcache over the `cachestore` shared dict. Default TTL 30 s. `cachestore:set(key, value, ex)` takes an explicit TTL in seconds                                                                        |

- **The worker LRU is one module-level `resty.lrucache` created when `datastore.lua` loads**, so it is per Lua VM: each worker has its own. Without `worker=true`, `set` is a shared-dict write.
- `datastore` and `internalstore` have no `purge()`. Their bulk operations are `delete_all(pattern, worker)` and `flush_lru()`, and `flush_lru()` empties only the LRU, never the shared dict.
- **Redis.** `cachestore:set` writes Redis only when `use_redis` is on and a cosocket phase is running, so never from `log()` or `set()`. The write is `SET key value EX <ttl>` (30 s when none is given). Redis keys are removed only by `cachestore:delete(key)`. **`cachestore:purge()` is an mlcache purge: it clears this instance's cache and issues no Redis command.**
- Without cosockets (`set`, `log`), `cachestore:get` skips the lock and the Redis path and reads only the worker LRU and the shared dict.
- Cache keys may carry untrusted text. In Redis cluster mode a `{tag}` would pick the hash slot, so the store escapes keys.
- The shared dicts on HTTP are `internalstore`, `datastore`, `cachestore`, plus `ipc`, `miss` and `locks`.

## Per-worker state

The pattern the skeleton uses. A module-level local survives between requests in one worker, and the lazy build covers a worker where `init_workers()` was skipped.

```lua
local decisions

local function worker_cache()
	if not decisions then
		decisions = assert(require("resty.lrucache").new(256))
	end
	return decisions
end

function PluginClass:init_workers()
	worker_cache()
	return self:ret(true, "worker cache ready")
end
```

- `init_workers()` is called in every worker at start. It is not called while `IS_LOADING` is `yes`, so `access()` must also call `worker_cache()`.
- Core's metrics plugin uses `init_workers()` for the same reason: `init_worker()` is gated behind the shared ready flag.
- **Do not build per-worker state in `init_worker()`.** Only one worker runs it per config load, and every other worker stays empty. A sequential curl test can pass, because it may keep hitting the one worker that is built.

## Sockets and HTTP

- BunkerWeb's own check lists the phases that allow cosockets: `timer`, `rewrite`, `server_rewrite`, `access`, `content`, `ssl_cert`, `ssl_client_hello`, `ssl_session_fetch` and `preread`. **`log`, `header_filter`, `set`, `init` and `init_worker_by_lua` are absent.** Do network I/O in `access()`, in a timer, or in `preread()`.
- **Raw sockets.** For `ngx.socket.tcp()` or `ngx.socket.udp()`, call `sock:settimeout(ms)` or `sock:settimeouts(connect, send, read)` before `connect`, and `close()` the socket on every path, as core's reverse scan does. BunkerWeb sets `lua_socket_log_errors off` on HTTP and stream, so nginx logs no socket error: log the `err` the call returns yourself.
- The instance image ships `resty.http`, `resty.upload`, `resty.sha256`, `resty.sha512`, `resty.lock` and `resty.lrucache`. For `resty.upload`, read its upstream documentation: this skill did not verify its chunked-read behaviour.
- **Set every timeout yourself.** The skeleton uses `client:set_timeouts(500, 500, 1000)` (connect, send, read, in milliseconds). BunkerWeb's configuration does not set the Lua socket timeouts, so the lua-nginx-module defaults apply, and this skill did not resolve those defaults.
- **HTTPS upstreams.** HTTP Lua TLS connections that verify the peer use the root bundle `/usr/share/bunkerweb/misc/root-ca.pem` at verification depth 2. Core's Lua passes both `ssl_server_name` and `ssl_verify = true` when it calls an HTTPS upstream through `resty.http`. Do the same. This skill did not verify what `resty.http` does when either is absent.
- **Reading the body.** Core's CrowdSec plugin calls `ngx.req.read_body()`, then `ngx.req.get_body_data()`, and when that returns nothing and `ngx.req.get_body_file()` gives a path, it opens that path. The skeleton calls `read_body()`, and when `get_body_file()` returns a path it sends the request to the failure mode, because its classifier needs the bytes in memory. This skill did not verify the size at which nginx spools a body to a file. If your plugin reads the spooled file instead, a failed `io.open` or a `nil` from `file:read("*a")` is an outage: send it to the failure mode. Only a nil `get_body_data()` with no `get_body_file()` means there is no body, and a failed read must never fall into that allow path.

## Caching a verdict

The skeleton hashes the body with `resty.sha256` (`new()`, `update()`, `final()`, then `resty.string.to_hex`, the calls core's CrowdSec plugin makes) and keys the worker LRU on the hash plus everything that shaped the verdict:

```lua
function M.cache_key(body_hash, settings_identity)
	local url = settings_identity.MYPLUGIN_UPSTREAM
	return body_hash .. ":" .. #url .. ":" .. url .. ":" .. settings_identity.MYPLUGIN_FAIL_MODE
end
```

- Include the upstream, the failure mode and any other setting that changes the answer. Length-prefix a field that can contain your separator.
- **Cache only a real allow or deny.** Never cache an error, or one outage becomes a stored verdict.
- Keep the TTL short. The skeleton's capacity (256) and TTL (5 s) are its own choices.
- A test must change a setting and prove the old verdict is not served. See [testing.md](testing.md).

## Async work from `log()`

`log()` cannot use sockets, but a timer callback can. Schedule the call from `log()` with `ngx.timer.at(0, function(premature) ... end)`, the form core's CrowdSec bouncer uses, and skip the work when `premature` is true. Read every request value the callback needs into a local before you schedule it, and use the locals inside the callback. This skill did not verify the timer's other argument rules: read the OpenResty `ngx.timer.at` documentation before you pass data to a callback.

## Fail-closed and fail-open

Expose the choice as a setting (the skeleton's `MYPLUGIN_FAIL_MODE` is `open` or `closed`). Closed returns `self:ret(true, msg, ngx.HTTP_INTERNAL_SERVER_ERROR)`. Open returns `self:ret(true, msg)`. Default to closed for a security check, check the required settings before you read or hash the request body, and log why you failed.
