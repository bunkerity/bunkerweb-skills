# Plugin UI page

Checked against BunkerWeb v1.6.20, in the web UI's `routes/plugins.py`. Open this to add or debug a page under `ui/`.

## Files

- `ui/actions.py` holds the page code. `ui/template.html` holds the page template.
- A plugin has a page only when a `ui/` directory exists. A `ui/` with neither `template.html` nor `actions.py` redirects to a blueprint page when an endpoint named `<id>.<id>_page` or `<id>` resolves. If neither resolves, the UI shows a "no page" notice instead.
- The UI looks for `actions.py` under `<plugin>/ui/` on the filesystem first, then in the database copy of the `ui/` folder. The test stack mounts no plugin into the UI container, so a page check there exercises the database copy. On 1.6.20 that check passed (see Checking it).

## GET: render the page

`GET /plugins/<id>` calls the plugin's `pre_render` function and renders `ui/template.html` with the result passed in as the template variable `pre_render`.

```python
def pre_render(*, db, **kwargs):
    count = db.get_job_cache_file("myplugin-refresh", "enabled-count.txt")
    return {"enabled_count": count.decode("ascii").strip() if count else "pending"}
```

```html
<p>Enabled services: {{ pre_render.data.enabled_count }}</p>
```

- **The template reads `pre_render.data`.** A successful result is wrapped as `{"status": "ok", "code": 200, "data": <result>}`.
- **Do not extend `base.html`.** A template that starts with `{% extends "base.html" %}` is replaced by a "uses old template" notice. Write a fragment.
- **Return a non-empty dict.** An action that returns a falsy non-dict (`None`, empty) is reported as an error, "did not return a valid response".
- **GET and POST treat a Flask `Response` differently.** On POST the UI returns a `Response` from your action to the client unchanged. On GET the `pre_render` result goes into the template context as `pre_render`, so a `Response` returned there is not sent to the browser. Return a dict from `pre_render`.
- A plugin with no `pre_render` function is not an error: the UI answers `ok` with the message "does not have a pre_render method" and no `data`.
- To show a job's output, read it from the database with `db.get_job_cache_file(job_name, file_name)`. Use the job name, which equals the job file stem, and expect the bytes, or nothing before the job has run. See [jobs.md](jobs.md).

### The render gate

The page is built **only when the plugin counts as used and metrics are on**. When it does not, the wrapper page shows a notice in place of your page: "Plugin is deactivated" when the plugin is unused, "Metrics plugin isn't activated" when metrics are off.

A plugin counts as used when any of these holds:

- Its id is in the UI's always-used list (`general`, `errors`, `headers`, `misc`, `pro`, `sessions`, `ssl`).
- Its type is `ui` (an archive installed through the UI or API upload) or `pro`. These are eligible without a setting, as long as metrics are on.
- Its id has special-setting rules in the UI (a fixed list of core plugins), and one of those settings is not at its default.
- `USE_<PLUGINID>` is anything but `no`, globally or, when the plugin still counts as unused and metrics are on, on a service. When `USE_<PLUGINID>` is absent the check falls back to `USE_<NAME>`, built from the plugin's display name in upper case with spaces turned into underscores.

`USE_METRICS` must not be `no` (default `yes`).

- A plugin that is none of the cases above, such as a mounted plugin, has no automatic eligibility. Without a matching `USE_` setting it never counts as used, so its page shows the deactivated notice. Name your enable setting `USE_<ID>`.
- **Enable the plugin before you test the page, unless it is automatically eligible.** A plugin that is not automatically eligible shows the deactivation notice while its enable setting is `no` or unset, globally and on every service. A type `ui` or `pro` plugin, an always-used plugin, or one whose special settings are not at their defaults renders with metrics on even when its own enable setting is `no`, so the setting does not switch its page off.

## POST: run the named action

`POST /plugins/<id>` runs the function **named after the plugin id** in `actions.py`.

```python
def myplugin(**kwargs):
    return {"action": "myplugin-ready"}
```

- It needs a logged-in **admin** and a CSRF token (see Checking it). A non-admin user gets `403`. POST does not go through the GET render gate.
- A JSON POST answers `{"message": "ok", "data": <result>}`. A form-encoded POST redirects with `303` back to the plugin page.
- If the function is missing, the UI answers that the plugin does not have that method. The same message appears when your function itself raises `AttributeError`, because the UI wraps the lookup and the call in one `try`. The id, the function name and the manifest must agree. See the rename list in `SKILL.md`.

## Arguments

An action is called with exactly these keyword arguments: `app`, `db`, `bw_instances_utils`, `args` and `data`. Declare `**kwargs` and name only what you use, as the skeleton does.

| Argument             | Holds                                                                                                                        |
| -------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| `app`                | The UI's application object                                                                                                  |
| `db`                 | The database object. `db.get_job_cache_file(job_name, file_name, ...)` reads a job's cache file                              |
| `bw_instances_utils` | The UI's `InstancesUtils`. `get_ping(plugin_id, *, instances=None)` pings the plugin's endpoint on the instances that are up |
| `args`               | The query string as a dict                                                                                                   |
| `data`               | The JSON body, an empty dict when none                                                                                       |

The UI reaches a plugin on an instance through `POST /<plugin id>/ping` on the instance API. A plugin answers it by defining `api()`. See [lua.md](lua.md).

## Checking it

- Enable the plugin on a service, log in as admin, and open `/plugins/<id>`. Expect the value your `pre_render` returned.
- Send a JSON `POST` to the same URL as an admin, with the CSRF token in an `X-CSRFToken` header, and expect `{"message": "ok", "data": ...}` with your action's result. Read the token from the `csrf_token` input of the plugin's own page, `GET /plugins/<id>`, in the same session.
- Keep credentials and cookie jars out of your transcript, and shred the cookie jar when you are done.

**Observed on 1.6.20:**

- The plugin was enabled on one service. The admin's `GET /plugins/<id>` showed `Enabled services: 1`. The UI container had no plugin mount, so this read the database copy.
- A JSON `POST` with the token in `X-CSRFToken` returned `200` with `{"data":{"action":"<id>-ready"},"message":"ok"}`. The token came from the plugin page of the same session.
- A JSON `POST` with no CSRF header returned `303` to `/login?reason=session_expired`. The session ended, and the next call in it failed too. Send one variant per session when you test.
- A form `POST` with the token in a `csrf_token` field returned `303` to the plugin page.
- The run did not try other invalid-token cases.

The skeleton's UI check is part of the live gate. See [testing.md](testing.md).
