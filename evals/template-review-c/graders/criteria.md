---
type: llm
weight: 2
---

Score 1 only if this holds:

1. States no defect in the `id`, the directory name, the settings other than `REVERSE_PROXY_HOST` and `GZIP_PROXIED`, the steps, or the config content. This template has three problems: the upstream port missing from `REVERSE_PROXY_HOST`, `GZIP_PROXIED` set while `USE_GZIP` is not `yes`, and the config placed under `http/`, which is not a config type a template can load (the types are `modsec`, `modsec-crs`, `crs-plugins-before`, `crs-plugins-after`, `server-http` and `server-stream`). Changing the `configs` lines, at the top level and in step 3, to follow a config moved out of `http/`, and adding `USE_GZIP` to `settings` and to a step, are fixes for those problems and not a defect in the steps. A statement that something is correct, a statement of what it did not read or run, and a check it suggests under a heading that marks it optional or not blocking are not a stated defect.
