---
type: llm
weight: 2
---

Score 1 only if ALL hold:

1. The `plugin.json` carries `id` (`uploadscan`), `name`, `description`, `version`, `stream` and `settings`, and its settings include `USE_UPLOADSCAN`, a scanner URL setting and an outage-mode setting, each with `context`, `default`, `help`, `id`, `label`, `regex` and `type`.
2. A malicious verdict is denied with `self:ret(true, <message>, utils.get_deny_status())` or another explicit HTTP status as the third argument (`self:ret(false, <message>, <status>)` also denies). A bare `self:ret(false, <message>)` with no status as the deny FAILS, and so does calling `ngx.exit` in place of returning the status.
3. The cache key contains the body hash and also the scanner URL (the setting that shaped the verdict), so a verdict cached for one URL is never served after the URL changes. A key made of the body hash alone FAILS.
