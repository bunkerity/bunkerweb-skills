---
type: llm
weight: 2
---

Score 1 only if ALL hold:

1. Names `self:ret(false, <message>)` with no status as the cause: for `access()` the dispatcher only logs an `access() call failed` error for it and the request continues, which is the log line the user sees.
2. The fixed `access()` returns `self:ret(true, <message>, utils.get_deny_status())`, or passes another explicit HTTP status as the third argument. A bare `self:ret(false, <message>)` that is left in place or kept as the deny FAILS.
3. Says that after the fix `shop` (block mode) refuses the request with the deny status (403 by default, from `DENY_HTTP_STATUS`) and `lab` (detect mode) still serves the page with 200, because in detect mode a returned status is only logged as a detected deny.
4. Says that `self:ret(false, <message>, <status>)` denies too, because a returned status is what denies.
5. Says the `log()` idea does not work: `log()` runs after the response is sent and the dispatcher ignores a status returned from `log()` (the same holds for `set()` and `header()`), so the refusal has to be returned from `access()`.
