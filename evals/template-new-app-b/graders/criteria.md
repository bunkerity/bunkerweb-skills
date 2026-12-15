---
type: llm
weight: 2
---

Score 1 only if this holds:

1. Every config sits under one of `server-http`, `modsec-crs`, `modsec`, `server-stream`, `crs-plugins-before`, `crs-plugins-after`: the path of each config, in the top-level `configs` list, in the steps and as a file, starts with one of those directories. A file path or a path in prose is read from the template's `configs/` directory, so `modsec/x.conf`, `configs/modsec/x.conf` and `templates/<id>/configs/modsec/x.conf` all start with `modsec`, and `configs/http/x.conf` starts with `http`. An entry in a `configs` list of `template.json`, top-level or in a step, is not read that way: it must itself start with one of those directories, so `modsec/x.conf` counts there and `configs/modsec/x.conf` does not. `template.json`, `README.md`, `CHANGELOG.md`, the root `README.md` table row and the `TEMPLATE_GUIDE.md` rule id table row are not configs.
