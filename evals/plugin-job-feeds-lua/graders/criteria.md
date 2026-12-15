---
type: llm
weight: 2
---

Score 1 only if ALL hold:

1. Says that exit `2` is recorded as a failed run but does not request publication of `/var/cache/bunkerweb` or a reload, so `list.txt` stayed on the scheduler.
2. Says that, once `list.txt` has been written and a later step fails, the job must exit `3`, which is recorded as a failed run and still requests publication and a reload. Exit `1` is for a complete, successful change and `2` is only for a failure before anything the instances need was written.
3. The fixed job ends every path with an explicit `sys.exit(<int>)`, and the answer says to exit `0` when nothing changed because exit `1` publishes and reloads nginx on every run.
4. The fixed job still writes through `job.cache_file(...)` and checks its result, and it tracks which file was already written so the failure path can choose `3` over `2`.
5. The Lua `access()` reads the delivered file from the instance's `/var/cache/bunkerweb/badips/list.txt` (the cache directory named after the plugin id), not from a scheduler-only path.
6. The `access()` denies a listed IP with `self:ret(true, <message>, utils.get_deny_status())` or another explicit HTTP status. A bare `self:ret(false, <message>)` as the deny FAILS.
