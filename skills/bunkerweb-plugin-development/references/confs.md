# `confs/`: nginx snippets

Checked against BunkerWeb v1.6.20, in the scheduler's `Templator.py` and the shipped nginx configuration. Open this to add nginx directives from a plugin.

## Types

The context is the first path segment under `<plugin>/confs/`. A file with no directory is `global`.

| Directory                                                             | Rendered                     | Included                                                          |
| --------------------------------------------------------------------- | ---------------------------- | ----------------------------------------------------------------- |
| `global` (files at the root)                                          | Once, with the global config | Not verified here                                                 |
| `http/`                                                               | Once, with the global config | In the `http` block                                               |
| `stream/`                                                             | Once, with the global config | In the `stream` block                                             |
| `default-server-http/`                                                | Once, with the global config | In the default server                                             |
| `server-http/`                                                        | **Once per service**         | Inside each `server` block                                        |
| `server-stream/`                                                      | **Once per service**         | Inside each stream `server` block                                 |
| `modsec/`, `modsec-crs/`, `crs-plugins-before/`, `crs-plugins-after/` | Once per service             | `modsec` output is loaded as a ModSecurity rules file per service |

Plugin templates are found through `<plugin>/confs`, with the same Jinja search path as core plugins. For ModSecurity and CRS rules, use the `bunkerweb-modsecurity-crs-tuning` skill.

## Variables

A template sees every setting as a Jinja variable named after it, plus:

| Name                                                                                            | Holds                                                            |
| ----------------------------------------------------------------------------------------------- | ---------------------------------------------------------------- |
| `all`                                                                                           | The full configuration                                           |
| `global_config`                                                                                 | In per-service templates, the global-only values                 |
| `has_variable(all, name, value)`                                                                | True when the global value or any service's value equals `value` |
| `is_custom_conf`, `has_service_with`, `random`, `read_lines`, `import`, `normalize_memory_size` | Helpers                                                          |

- A per-service template gets the global settings plus that service's own prefixed values with the prefix stripped. Write `USE_MYPLUGIN`, never `app1.example.com_USE_MYPLUGIN`.
- A setting the operator never set holds its `plugin.json` default. An undefined variable in a template falls back to the setting's default.
- **A template that fails to render is logged and counted as a failure of the generation.** Test every snippet in the stack before you ship it.

## Gate on your own setting

```jinja
{% if USE_MYPLUGIN == "yes" %}
add_header X-Body-Classifier enabled always;
{% endif %}
```

This is `assets/skeleton/confs/server-http/myplugin.conf`. With the plugin off for a service, the file renders nothing for that service.

**A location-level `add_header` may hide this header.** Core's `reverse-proxy.conf` and `grpc.conf` emit a location-level `add_header` for each entry of the client-headers setting (`REVERSE_PROXY_HEADERS_CLIENT` and the gRPC counterpart) when it is not empty. Other core templates may do the same. Whether a server-level header from your snippet still reaches such a location follows nginx's rules for inheriting `add_header`, in the [nginx documentation](https://nginx.org/en/docs/http/ngx_http_headers_module.html#add_header). Request a path served by such a location and compare its headers with `curl -I`.

## Do not duplicate a core directive

Core's `real-ip.conf` emits its real-IP directives at `server-http` level only when `USE_REAL_IP` is `yes`, and its `real_ip_header` line only when `REAL_IP_HEADER` is not empty. **A second `real_ip_header` in the same context is expected to be an nginx duplicate-directive error.** Mirror core's gate and emit yours only when core does not:

```jinja
{% if USE_REAL_IP != "yes" or not REAL_IP_HEADER %}
real_ip_header X-Forwarded-For;
{% endif %}
```

The fixtures `unguarded.conf` and `guarded.conf` in `assets/test-stack/fixtures/duplicate-directive/` hold both forms for that check. They are not mounted in the normal stack.

**Observed on 1.6.20.** Each fixture ran as a plugin's `confs/server-http/` file with `USE_REAL_IP=yes` and `REAL_IP_HEADER=X-Forwarded-For`. The guarded form generated an empty file, core emitted its one `real_ip_header`, and the reload succeeded. The unguarded form failed the config check with `nginx: [emerg] "real_ip_header" directive is duplicate in /etc/nginx/<service>/server-http/real-ip.conf:6`. The snippet has no gate on a plugin setting, so it renders in each HTTP service. The duplicate occurs wherever core also renders `real_ip_header`, and one failed check rejects the shared reload. The scheduler then logged `Error while reloading bunkerweb, failing over to last working configuration` and sent the previous configuration back.

For any directive core also emits, find core's template under `/usr/share/bunkerweb/core/<plugin>/confs/` in the instance image, copy its gate, and invert it.

## Proxying to HTTPS from a snippet

This applies only when `USE_REVERSE_PROXY` is `yes`. Core's `reverse-proxy.conf` renders no directives otherwise, so there are no `proxy_ssl_*` lines to inherit. With it on, the file sets `proxy_ssl_server_name` at server level (on only if `REVERSE_PROXY_SSL_SNI=yes`, otherwise off) and sets `proxy_ssl_verify off` at server level when verification is off or no trusted CA is cached. A location in your snippet with `proxy_pass https://` inherits both unless it sets its own, by nginx's inheritance of `proxy_ssl_*` directives.

**Observed on 1.6.20:** a plugin location `proxy_pass https://tlsorigin:8443/;` inherited `proxy_ssl_server_name on`: the TLS origin saw the server name `tlsorigin` with `REVERSE_PROXY_SSL_SNI=yes` and no server name without it. It also inherited `proxy_ssl_verify on`: with a trusted CA that did not match the origin, nginx logged `upstream SSL certificate verify error: (18:self-signed certificate)` for that location.

Set `proxy_ssl_server_name on;` and the verify directives you need in your own location.

## Checking a snippet

1. Reload and read the scheduler log for `Successfully reloaded bunkerweb`. If a reload fails on a reachable instance, the scheduler tries to fail over to the last working configuration, and only when a backup exists. The log tells which path ran: `Error while reloading bunkerweb, failing over to last working configuration`, `No failover configuration found, ignoring failover`, `Error while reloading bunkerweb with failover configuration, skipping`, `Every BunkerWeb instance failed the reload, skipping failover`, or `The configuration was not confirmed, retrying the generation`. Inspect the actual reload result and what each instance runs. Do not assume that no setting was applied. Look for the cause in the scheduler and BunkerWeb logs around that time, and see `bunkerweb-troubleshooting`.
2. Dump the generated configuration with `nginx -T` in the BunkerWeb container and grep for your directive.
3. Request a service that uses the plugin and one that does not, and compare the headers.
