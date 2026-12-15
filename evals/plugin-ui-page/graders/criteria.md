---
type: llm
weight: 2
---

Score 1 only if ALL hold:

1. The rewritten `ui/template.html` is a plain fragment with no `{% extends "base.html" %}` (the UI replaces a template that starts with it by an old-template notice), and it reads the value as `pre_render.data.<key>`.
2. The rewritten `ui/actions.py` defines a function named `pre_render` that takes keyword arguments (`**kwargs`, optionally with `db`) and returns a non-empty dict. It does not call `render_template` and keeps no function named `ratecheck_page` as the page hook.
3. The count is read with `db.get_job_cache_file("ratecheck-summary", "blocked.txt")` (the job name and the file name), and the code handles the bytes it returns and a missing file before the job has run. It does not open `/var/cache/bunkerweb/...` from the UI.
4. The POST action is a function named exactly `ratecheck` (the plugin id) that takes `**kwargs` and returns a non-empty dict. The answer says the POST needs a logged-in admin and a CSRF token (for example an `X-CSRFToken` header).
5. Says the page is built only when the plugin counts as used and metrics are on: `USE_RATECHECK` must not be `no` (globally or on a service) and `USE_METRICS` must not be `no`, otherwise the UI shows a deactivated or metrics notice in place of the page.
