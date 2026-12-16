# Changelog

All notable updates to the skill collection live here. Keep the newest entries at the top.

## Unreleased

## 0.2.0 - 2026-12-16

- [@TheophileDiot] Teach the ModSecurity and CRS tuning skill the rule id ranges (your own rules in 1 to 99,999, BunkerWeb's in 9,800,000 to 9,899,999 from 1.6.18, old and new ids side by side), that a rule without `phase:` runs in phase 1 in libmodsecurity v3, and that `ctl:` exclusions go in `modsec-crs` as `phase:1,pass,t:none,nolog` (`modsec` still reaches phase 2 targets). Move the example ids in the skill and the 14 app notes that declare rules into the local range.

- [@TheophileDiot] Add to the CRS tuning skill the three CRS 4.30.0 false positives seen live on BunkerWeb 1.6.20: `932260` on a `whoami` path segment, `920440` on a path ending in `.com`, and `950140` on pages that show code (its PHP counterpart `953120` was not seen live and is excluded with it), with links to the app notes that scope each exclusion.

- [@TheophileDiot] Move the evals from BunkerWeb 1.6.15 to 1.6.20 (Helm chart `1.6.0`, CRS 4.30.0, rule ID `9800200`): re-derive the `932180` word match, the CRS 3 case for the `vnd.api+json` rule, the `skipForeignClasses` default and the unchanged `changeme` scope, split `troubleshooting-banned` into three parts and `crs-exclusion-not-loaded` and `migrate-caddy-caddyfile-part-1` into two each with every condition kept word for word, and state in the migration, SWAG and troubleshooting skills that BunkerWeb has no upstream retry setting, who issues the certificate and that `DENY_HTTP_STATUS=444` drops the connection.

- [@TheophileDiot] Re-run all 21 per-app notes live on BunkerWeb 1.6.20 with CRS 4.30.0 and update them from the results: BunkerWeb's own rule ID `9800200` for an oversized request body, new scoped exclusions for `932260` on the Matrix `whoami` path, for `950140` and `953120` on Forgejo pages that show code, a Forgejo text-field exclusion that now covers the web forms and all four attack tags it needs, for `920440` on Pi-hole paths ending in `.com` and for `942360` on Grafana data-source queries, and a rewritten NetBird note now that the template loads as shipped from 1.6.16.

- [@TheophileDiot] Add the `bunkerweb-plugin-development` skill for writing BunkerWeb 1.6.20 external plugins: `plugin.json`, the Lua phases and which ones run once or per worker, scheduler jobs and when a run publishes its cache, the UI page, `confs/` snippets and templates, with an MIT skeleton plugin, busted specs and a Docker test stack under `assets/`. Route plugin work to it from the `bunkerweb` skill.

- [@TheophileDiot] Move the skill text, image pins and `BUNKERWEB_REF` from BunkerWeb 1.6.15 to 1.6.20 with Helm chart `1.6.0`: renumber the ModSecurity rule IDs BunkerWeb owns (`9800000`, `9800010`, `9800200` to `9800204`, `9802100` to `9802399`, `9803100` to `9803104`), choose the allowlist entry and the JSON parser rule for an extra JSON type separately now that CRS 4.30.0 allows `application/*+json` and the two AWS JSON types, update the Linux support list and the installer's backup and upgrade behaviour, the chart's `skipForeignClasses` default and UI admin bootstrap, the per-service scope of `CLIENT_BODY_TIMEOUT`, `CLIENT_HEADER_TIMEOUT` and `DNSBL_LIST`, and the `1d` and `1m` time defaults. Dated live-run records keep their release.

- [@TheophileDiot] Extend the scan-hygiene check to runnable files under `skills/*/assets/`, add pinned Luacheck and StyLua hooks for Lua examples, and widen the Compose exclusion of `check-yaml` to nested asset folders.

- [@TheophileDiot] Add the `bunkerweb-template` skill: write, review and update a BunkerWeb template for the community templates hub or for your own instance, with the config types that load, the rule id block, the 1.6.20 import traps and a live check on a clean pinned image.

- [@TheophileDiot] Start the `bunkerweb-mcp` 0.8.0 MCP server from the Claude Code plugin with `uvx`, read-only by default (`BUNKERWEB_MCP_READ_ONLY=false` turns on the write tools), with the bundled skills and the remote search service left off, and bump the plugin to 0.2.0.

- [@TheophileDiot] Make every `SKILL.md` frontmatter strict YAML so the `skills` CLI no longer skips three skills (reword the `: ` in the `bunkerweb`, ingress-nginx and ModSecurity migration descriptions), and make `scripts/validate.py` reject an unquoted frontmatter value holding `: ` or ` #`.

- [@TheophileDiot] Name the JSON-body target the log shows instead of a wildcard in the Vaultwarden note, ask its answers for a one-line exclusion scope, and move the certificate condition of the Vaultwarden eval into its own case.
- [@TheophileDiot] Point the nginx migration skill at the per-app notes, give the authentik and Vaultwarden notes answer checklists (error bodies, methods, the `413` limit, the detect-first order with the ban reason), and require ModSecurity custom configs to be written out with their path and full text.

- [@TheophileDiot] Correct migration guidance for private-key permissions, gRPC TLS and WAF coverage, CRS rule placement, and eval-case splitting.

- [@TheophileDiot] Split five strict eval cases into parts of at most three conditions, name the scheduler's real `Generating and sending the configuration before running jobs ...` log line in the troubleshooting skill, add the nginx fixed-host-path and Nextcloud detect-first sentences, and record the `claude plugin eval --case` limits in `evals/README.md`.

- [@TheophileDiot] Tighten skill text after the 13-skill eval gates: label every block in the 1.7 branch, state the 413 upload limit for authentik, the fixed-host-path rule for NPM and nginx, the detect-first order for Vaultwarden and the Nextcloud trust settings, and route "setting added, nothing changed" to troubleshooting.

- [@TheophileDiot] Verify the regex prefix-strip form live for Caddy, nginx, NPM and SWAG, and the rewrite bypass matrix; correct the NPM prefix regex and document the bare-path, lookalike and encoded-slash limits.

- [@TheophileDiot] Replace URI rewrite migration includes with regex-and-capture proxy mappings, explain the Lua access-check bypass, preserve live-test caveats, and update migration graders and troubleshooting.

- [@TheophileDiot] Split migration guidance into 13 operator skills, record live parity tests for every migration source, split long eval cases into groups of at most six conditions, and clarify single-site ModSecurity paths, Kubernetes reload traps and authentik uploads.

- [@TheophileDiot] Initial public release: `bunkerweb`, `bunkerweb-troubleshooting`, `bunkerweb-modsecurity-crs-tuning`, `bunkerweb-migrate`, verified against BunkerWeb v1.6.15, with live-tested notes for 21 self-hosted apps, migration from nginx, Nginx Proxy Manager, Traefik, Caddy, Apache httpd, HAProxy and standalone ModSecurity, CI gates for manifests, scanner hygiene and setting names, and a `claude plugin eval` suite.
