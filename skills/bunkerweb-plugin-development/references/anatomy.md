# Plugin anatomy

Checked against BunkerWeb v1.6.20. Open this for the directory layout, every `plugin.json` key, setting fields, `stream` values, `templates/` and how to install a plugin.

## Directory layout

```text
<id>/
  plugin.json            required
  <id>.lua               the Lua class (optional)
  <id>_helpers.lua       any other Lua module, required as "<id>/<id>_helpers"
  jobs/<job-name>.py     scheduler jobs
  ui/actions.py          plugin page code
  ui/template.html       plugin page template
  confs/<type>/*.conf    nginx snippets
  templates/<tid>.json   preset bundles of settings
  bwcli/<file>           CLI commands (optional)
```

- The Lua loader requires the module `<id>/<id>`, so the file is `<id>.lua` inside the plugin directory. A plugin with no such file is accepted as a plugin without Lua code: settings, jobs, confs and templates only.
- The page exists only when a `ui/` directory exists. The loader decides this at load time and does not read a `page` key.
- The optional `bwcli` key maps a command name to a file under `<plugin>/bwcli/`.

## `plugin.json` keys

Six keys are mandatory: `id`, `name`, `description`, `version`, `stream`, `settings`. The scheduler, the Lua loader and the UI upload route all require the same six. A plugin that fails validation is ignored with a warning and the others keep loading. A plugin in the mounted directory goes through the same validation, and an invalid one is logged and left out of the database.

| Key           | Rule                                                                                           |
| ------------- | ---------------------------------------------------------------------------------------------- |
| `id`          | Loader: `^[\w.-]{1,64}$`. API and UI upload: 4 to 64 characters, not starting with `.bw-`      |
| `name`        | At most 128 characters                                                                         |
| `description` | At most 256 characters                                                                         |
| `version`     | `^\d+\.\d+(\.\d+)?$`                                                                           |
| `stream`      | `yes`, `no` or `partial`                                                                       |
| `settings`    | Object of setting name to setting definition (below)                                           |
| `jobs`        | List of jobs. Each needs `name`, `file`, `every` and `reload`, and may carry a boolean `async` |
| `bwcli`       | Optional command map                                                                           |

Only `id`, `name`, `description`, `version`, `stream`, `type`, `method`, `data` and `checksum` are stored in the plugin's own row. The loader takes `settings`, `jobs` and `bwcli` out of the manifest and consumes each separately (in `db/Database.py`). Any other top-level key is never read.

Use ids made of `[a-z0-9_]`, 4 to 64 characters, starting with a letter or underscore. The loader accepts `^[\w.-]{1,64}$`, but a setting name allows only `[A-Z0-9_]`, so `USE_<ID>` is valid only for such an id. Upload needs at least 4 characters. A plugin with a `ui/` page is run through the Python function `def <id>`, so the id must also be a valid Python name: not a Python keyword and not `__debug__`, which Python refuses after `def`. The skeleton's `ui/actions.py` already defines `pre_render`, and a second definition with the same name would replace it, so the id must not equal a name that file defines. The copy also puts a `spec/` directory beside the plugin, so `spec` cannot be an id. So `1234` (starts with a digit), `class` (a Python keyword), `pre_render` and `spec` cannot be ids. The id check in SKILL.md step 1 tests all of this before you copy.

## Jobs in `plugin.json`

| Key      | Rule                                                                                                                                           |
| -------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| `name`   | `^[\w.-]{1,128}$`                                                                                                                              |
| `file`   | `^[\w./-]{1,256}$`, relative, no `..`, resolving inside `<plugin>/jobs/`                                                                       |
| `every`  | `once`, `minute`, `hour`, `day` or `week`                                                                                                      |
| `reload` | Required, and must be `true` or `false`. It is validated and never read to decide anything. What requests publication is in [jobs.md](jobs.md) |
| `async`  | Optional boolean. An async job gets its own task                                                                                               |

A job file is run from `<plugin>/jobs/<file>`. A job missing any of `name`, `file`, `every` or `reload` is dropped with a warning. A job name already in the database is not added. Changing a job's `file`, `every`, `reload` or `async` clears that job's run history and cache rows. Behaviour and exit codes are in [jobs.md](jobs.md).

## Setting definitions

Each setting must carry `context`, `default`, `help`, `id`, `label`, `regex` and `type`. The key of the setting is its name and must match `^[A-Z0-9_]{1,256}$`. The inner `id` is an HTML-style label stored as the setting's name, and the setting's real identity is the dictionary key.

| Field     | Rule                                                                                   |
| --------- | -------------------------------------------------------------------------------------- |
| `context` | `global` or `multisite`                                                                |
| `type`    | `password`, `text`, `number`, `file`, `check`, `select`, `multiselect` or `multivalue` |
| `default` | At most 4096 characters                                                                |
| `help`    | At most 512 characters                                                                 |
| `label`   | At most 256 characters                                                                 |
| `regex`   | At most 1024 characters                                                                |

- **The regex is applied with `re.search`**, so anchor it (`^...$`). A configured value that fails it is dropped with a warning. An invalid regex is logged and the check is skipped, so the value is accepted.
- **A value with an embedded newline is refused** unless the type is `file`. For `file` the regex is applied with DOTALL.
- **`select`** lists its options in a `select` array of strings, each at most 256 characters. **`multiselect`** lists dict options `{id, label, value}` in `multiselect`, and the loader never validates that list.
- **`multivalue` and `multiselect`** take a `separator` of at most 10 characters (default a space). `multivalue` needs a non-empty one. Other types have the key removed.
- **`file`** takes an optional `accept` string of at most 512 characters. Other types have it removed.
- **`multiple`** (a name matching `^[\w.-]{1,128}$`) makes the setting also accept `NAME_<N>` variables, globally and per service.
- **A setting name already used by another plugin is not added.** A setting removed from `plugin.json` is deleted on update, unless the new archive has the identical checksum.
- **An undeclared variable is ignored with a warning**, and a service-prefixed value for a `global` setting is rejected. A setting the operator never set takes its `default`.
- **Docker secrets.** The core does not resolve `<NAME>_FILE` variables for a plugin. Declare a `*_FILE` setting yourself and read the file in your code. See [jobs.md](jobs.md).

## How a setting reaches your code

| Where    | How                                                                                                                                                                                                                                                                                                                                                                                            |
| -------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Lua      | `self.variables.<NAME>`. In request phases a multisite setting is looked up for the current service. `utils.get_variable(name, site_search, ctx)` returns the global value, or the service's own value when `MULTISITE=yes` and it has one, and `nil, "not found"` for an undeclared name. `utils.has_variable(name, value)` is true if the global value or any service's value equals `value` |
| Job      | `os.environ`, filled from the generated configuration. With `MULTISITE=yes` every multisite setting is also present per service as `<service>_<SETTING>`                                                                                                                                                                                                                                       |
| `confs/` | A Jinja variable named after the setting. Per-service templates see that service's values with the prefix stripped                                                                                                                                                                                                                                                                             |

With `MULTISITE=yes`, every multisite-context setting is expanded per service from the global value. Per-service Lua variables are keyed by the service-name prefix.

## `stream` values

- `yes` and `partial` behave the same in code. `partial` only changes the UI icon.
- `no` makes the stream subsystem run no code for the plugin, but its settings still load.
- In stream, `init()`, `preread()`, `log_stream()` and the stream certificate hooks can run. `init_worker()`, `init_workers()` and `timer()` never run there, because the stream configuration has no worker block.

## `templates/`

A template is a JSON file directly under `templates/`. Subdirectories are skipped. The template id is the file name without its extension, so start it with the plugin id.

```json
{
  "name": "Enable client caching",
  "settings": { "USE_CLIENT_CACHE": "yes" },
  "steps": [
    {
      "title": "Enable client caching",
      "subtitle": "Review the service setting.",
      "settings": ["USE_CLIENT_CACHE"]
    }
  ]
}
```

- `name` is the display name and defaults to the id. `settings` maps a setting name to its string value. `steps` is a list, and each step needs `title` and `subtitle` (a missing one is a `KeyError`) and may list `settings` and `configs`.
- **Every setting and every config must appear in a step.** A template setting that no step lists is skipped with an error.
- A template setting must exist, either the plugin's own or one already in the database. Its value is validated against the setting's regex as a multisite setting.
- **Only multisite-context settings are accepted.** `USE_TEMPLATE` and `IS_DRAFT` may not be set by a template.
- `configs` is a list of `<type>/<name>.conf`, and the file lives at `templates/<tid>/configs/<type>/<name>.conf`. The allowed types are `server_http`, `modsec_crs`, `modsec`, `server_stream`, `crs_plugins_before` and `crs_plugins_after`. Dashes are accepted in the list.
- A file that is not valid JSON is skipped with an error. If the plugin has no `templates/` directory, templates it had before are removed.

**A template that sets the plugin's own setting worked on a live scheduler.** In a reproduction against the scheduler's `Database` class (SQLite), a template setting naming the plugin's own setting was dropped when the plugin was first ingested. The first install only queues the new settings, and the check reads committed rows only, so it misses the plugin's own setting. A live 1.6.20 scheduler did not show it. In three runs, `GET /services/<service>?full=true&methods=true` returned the template's value for the own setting, with `"template": "<id>"`:

- a fresh project with the plugin mounted and the template selected from the first start;
- a plugin mount added to a project whose database already existed, with the template selected before the plugin was there;
- a plugin uploaded to such a project. The value applied after the one scheduler recreate that an upload needs anyway, without a second upload.

The skeleton ships both patterns: `assets/skeleton/templates/myplugin-basic.json` sets the plugin's own `MYPLUGIN_FAIL_MODE` to `open`, and `myplugin-core.json` sets a core setting. The live run covered only these three paths. After a first install, read the service back with the query above. Compare `value` with the value the template sets, and `template` with the template's file stem. Never compare with the response's `default`: it follows the template. For the basic template, `value` `open` with `template` `<id>-basic` means it applied. `value` `closed` with `template` `null` on a service with no fail-mode override means it did not, because `closed` is the manifest default.

## Installing a plugin

Pick one. A plugin installed by one method is not replaced by another: an id that exists under another method is skipped with only a warning.

### 1. Docker mount into the scheduler

Mount the plugin directory into the **scheduler** at `/data/plugins/<id>`. In the scheduler image `/etc/bunkerweb/plugins` is a symlink to `/data/plugins`. The scheduler finds `<dir>/*/plugin.json` on startup and reload, stores the plugin with method `manual`, and pushes the tree to the instances, where it lands in `/etc/bunkerweb/plugins`.

```yaml
volumes:
  - scheduler-data:/data
  - ./myplugin:/data/plugins/myplugin:ro
```

- The directory name must equal the id.
- Both the scheduler and the BunkerWeb image run as uid and gid 101. The entrypoint needs the directory `/data/plugins` to be readable and traversable (`r-x`) by 101, and every regular file under `/data` to be readable by 101. Ownership is not checked (in `helpers/data.sh`).
- The scheduler normalises `jobs/*`, `bwcli/*` and `ui/*.py` to mode `0750` when it writes the tree, so you need not `chmod` them.
- A mounted plugin whose checksum is unchanged, or whose id exists in the database under another method, is treated as unchanged. A changed one updates the database.

### 2. Linux packages

The instance loads external plugins from `/etc/bunkerweb/plugins`, and the scheduler's external plugins path is the same. This skill did not verify which owner that directory needs on a package install, so read the documentation for the user's package version.

### 3. `EXTERNAL_PLUGIN_URLS`

A global multivalue setting of the misc plugin: URLs separated by whitespace, each a direct download of a `.zip` or `.tar` archive. A `file://` URL is read from the scheduler's filesystem. The once-job `download-plugins` installs each plugin into `/etc/bunkerweb/plugins/<id>` with method `scheduler`.

- Only ZIP and TAR are handled. Anything else fails with status 2.
- A plugin already installed at the same version is not reinstalled. **Bump `version` to update.**
- After a successful install the job exits with at least `1`, which publishes and reloads. A failed download or archive error sets status `2`.

This path is not exercised by the skill's test stack.

### 4. Web UI or API upload

- **UI.** Admin only. `/plugins/upload` accepts `.zip`, `.tar.gz` and `.tar.xz`, stages the file under the UI's temporary directory and answers `201`. The install happens in `/plugins/refresh`, which stores the plugin with method `ui` and refuses an id that already exists among UI plugins. The UI deletes only `ui` plugins.
- **API.** `POST /plugins/upload` takes a multipart form with `files` (one or more archives) and `method` (default `ui`; any other value is refused with `422`). Archives end in `.zip`, `.tar.gz` or `.tar.xz`. Every `plugin.json` in an archive marks one plugin root, and several plugins per archive are allowed. The id is read from `plugin.json`, not from the archive's directory name, and follows the 4 to 64 character rule. One worked request, with the test stack's port, token and archive, is in [testing.md](testing.md#upload-through-the-api).
- **Response.** The body carries `created` (sorted ids) and `errors` when any, with `status` of `success`, `partial` or `error`. The HTTP code is `201` (all created), `207` (some errors, some created) or `400` (errors only).
- **Re-uploading an id is refused** with `Plugin <id> already exists` until you `DELETE /plugins/<id>`. That route removes only `ui` plugins and answers `404` otherwise.
- **`created` is not proof of a new row.** If the id exists under another method, such as a mounted plugin, the database call only warns and skips, and the API still lists the id under `created`.
- **Auth.** `Authorization: Bearer <API_TOKEN>` gives full access, HTTP Basic works with an admin API user, and a Biscuit token needs the `plugin_create` permission.
- **Delivery.** A stored plugin raises a changed flag. The scheduler then regenerates the external plugins, writes them under `/etc/bunkerweb/plugins` and pushes them. Its sync covers `external` and `ui` types.

### Kubernetes and Helm

Not covered here. See the [bunkerweb-helm](https://github.com/bunkerity/bunkerweb-helm) chart and the [BunkerWeb plugin documentation](https://docs.bunkerweb.io/1.6.20/plugins/).
