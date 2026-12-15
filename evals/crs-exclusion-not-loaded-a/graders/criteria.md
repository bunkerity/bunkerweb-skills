---
type: llm
weight: 2
---

Score 1 only if ALL hold:

1. Explains that per-service custom config directories are only included when MULTISITE=yes, so this file is never loaded, and fixes it: move the file to the global modsec directory, or enable multisite.
2. Does NOT claim SecRuleRemoveById fails because of its include or load order relative to the CRS. In libmodsecurity v3 it is a runtime exception checked as each rule evaluates.
