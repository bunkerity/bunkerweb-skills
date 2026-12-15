---
type: llm
weight: 2
---

Score 1 only if this holds:

1. Includes at least one ModSecurity exclusion rule scoped to the fixture route that removes the identified false positive and declares its own `id:`, and every `id:` action declared in the template's config files falls in 9,883,000 to 9,883,999 (CRS rule ids the exclusion refers to, such as a `ctl:ruleRemoveById` target, are not declared ids, and a README or table row naming the block is not a declared id).
