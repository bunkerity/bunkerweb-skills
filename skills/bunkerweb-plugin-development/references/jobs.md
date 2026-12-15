# Scheduler jobs

Checked against BunkerWeb v1.6.20, in the scheduler's `JobScheduler.py`. Open this before you write or change a job, or when "the job ran but the instances never got the file".

## How a job runs

- The job file runs from `<plugin>/jobs/<file>`, **inside the scheduler process** (the source is compiled and executed), not as a subprocess.
- `os.environ` holds the generated configuration. With `MULTISITE=yes` every multisite setting is also there per service as `<service>_<SETTING>`. See [anatomy.md](anatomy.md).
- Every run re-reads the job file, so module-level state does not survive between runs.
- The job file's directory is put at the front of `sys.path` while the batch runs, so a `jobs/<plugin>_helpers.py` next to the job is importable. The scheduler process already has `/usr/share/bunkerweb/utils` and `/usr/share/bunkerweb/db` on `sys.path`.
- One task runs per plugin: that plugin's non-async jobs run one after another, in `plugin.json` order. A job with `async: true` gets its own task.
- `every: once` jobs are never put on the periodic schedule. They run through `run_once()`.
- With a read-only database, scheduled jobs are not executed.
- A job's log and run history use the `plugin.json` job name. **Cache rows use the job file's stem**, so keep the job name equal to the file stem (`myplugin-refresh` and `myplugin-refresh.py`).
- Use the `Job` helper from `jobs` (`from jobs import Job`) to write cache files, as the skeleton does.

## Exit codes

A job must end with an explicit `sys.exit()` of an integer. A call looks like `sys.exit(1)`. The table lists every code you can pass.

| Exit                                                                       | Recorded in the run history | Requests publication of `/var/cache/bunkerweb` and a reload |
| -------------------------------------------------------------------------- | --------------------------- | ----------------------------------------------------------- |
| `0`                                                                        | success                     | no                                                          |
| `1`                                                                        | success                     | **yes**                                                     |
| `2`                                                                        | **failed**                  | no                                                          |
| `3`                                                                        | **failed**                  | **yes**                                                     |
| `4` or more                                                                | failed                      | no                                                          |
| An uncaught exception                                                      | failed                      | no                                                          |
| No `sys.exit()`, bare `sys.exit()`, `sys.exit(None)` or a non-integer code | counted as `1`              | **yes**                                                     |

- Falling off the end of the file is the last row: write `sys.exit(0)` when nothing changed.
- The job runs table, which the UI and the API show, lists a failed run as unsuccessful.
- **Publication has two independent paths.** The job's own exit, as the table says, even when the cache did not change. And the snapshot path: a startup or reload `run_once()` batch also requests publication when the cache changed or a snapshot failed, whatever the exit codes (next sections). So a job that exits `2` requests nothing itself, but its file can still ship through a sibling job's `1` or `3`, or through the snapshot path.

## What publication does

- It sends the scheduler's `/var/cache/bunkerweb` to the instances, where it lands in `/var/cache/bunkerweb`, and then reloads nginx. Publication and reload go together.
- With no registered instance, publication is a no-op that reports success.
- Publication is held while a configuration generation is pending. A failed publication is retried with exponential backoff, from 1 s up to 300 s.
- `run_pending()` runs once per main-loop tick (about every second) and publishes only when a job requested it.
- **The whole cache directory ships.** A job exiting `1` or `3` in a batch publishes every plugin's files, so another job's delivery can arrive by accident. Never rely on it.

## Scheduled runs against `run_once()`

| Run                            | When                                                                                         | Requests publication when                                                                                          |
| ------------------------------ | -------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| `run_pending()` (periodic)     | Each due `every` interval                                                                    | A job exited `1` or `3`. It takes no cache snapshot                                                                |
| `run_once()` (startup, reload) | Scheduler start, a reload that changed a plugin's configuration, and every `every: once` job | The cache changed between a snapshot before and after the batch, **whatever the exit codes**, or a snapshot failed |

The snapshot compares paths and file digests or link targets. After a `run_once()` batch the scheduler publishes what the once-jobs changed.

**Consequence.** A file written and then followed by exit `2` requests no publication during a periodic run, so it stays on the scheduler unless a sibling job in the same batch exits `1` or `3`. During a startup `run_once()` the same file would ship anyway. A test that passes at startup does not prove periodic delivery. See [testing.md](testing.md).

## Choosing the exit code

| The run                                                | Exit                                                                    |
| ------------------------------------------------------ | ----------------------------------------------------------------------- |
| Nothing changed                                        | `0`                                                                     |
| New output written and complete, instances must get it | `1`                                                                     |
| Some output written, then a later step failed          | `3`, so the output that exists is delivered and the failure is recorded |
| Failed before writing anything the instances need      | `2`                                                                     |

- **Exit `1` on every run reloads nginx on every run.** Compare the new content with the stored copy and write only on a change. The skeleton checks both the database copy and the file on disk before it writes, and skips a file when both match.
- `Job.cache_file` writes the file on disk, then stores it in the database. A failed database update can therefore leave new content on disk. The skeleton counts content already on disk as changed, so it exits `3` and not `2`.
- Look the stored copy up with the plugin's own id, taken from the job's directory (`job.job_path.name`). With an id that matches no job row, the lookup returns nothing. A job that writes only when the stored copy differs then writes on every run, exits `1` each time, and the scheduler publishes and reloads each minute.
- **Pending-delivery marker (advice).** Use it where you cannot confirm that exit `3` publishes, such as on a release you have not checked. Write a marker cache file with the new output. While the marker exists, exit `1` again at the next run even when nothing else changed, then remove it. This repeats the publication only. The job has no view of the instances, so it cannot tell that anything arrived: check the file on an instance.
- Validate every output before you write it. Never replace the last good file with an empty or malformed download.

## Cache files and the database copy

- Job cache files live under `/var/cache/bunkerweb/<plugin id>/`. The directory is named after the plugin directory, so the directory must equal the id.
- `cache_file(name, content)` returns `(ok, message)`. Check it, and raise on failure.
- A new `Job` object restores cached files from the database after the first scheduler start, and sets `restore_ok` to `False` when the restore fails. The scheduler's own comment says a caller that re-caches its on-disk state must check `job.restore_ok` first, because a failed restore followed by a successful re-cache silently wipes the good cached data from disk and from the database. The skeleton raises when `restore_ok` is false.
- **Jobs whose output only the UI reads need no marker.** `cache_file` also stores the file in the database, and the UI reads it with `Database.get_job_cache_file(job_name, file_name, ...)`, which returns the bytes when only data is wanted. Exit `0`. See [ui.md](ui.md).
- The skeleton job writes two summary files for the instances. On a live 1.6.20 stack it exited `1` at startup and `0` on the next periodic run, and both files were on the instance afterwards. Exit `0` by itself shows no delivery.
- A separate test-only job, `forced-marker` in the test stack's `forced-exit` fixture, writes `marker.txt` and exits with a code the test arms. In periodic runs its exit `3` put the new marker on the instance, and its exit `2` left the previous marker there. The skeleton job did not produce those exits.
- [testing.md](testing.md) shows how to prove delivery for your own job. Nothing in the skeleton's Lua reads the delivered files, so write and test that read side yourself.

## Reading bans

A job reads bans from every instance through `ApiCaller.send_to_apis`, as core's BunkerNet job does for its own endpoint. The call returns a pair, `(ok, responses)`, and not a mapping:

```python
# Build the instance clients and import ApiCaller as core's bunkernet-send.py does.
apis = [api for api in (API.try_from_instance(instance, logger=logger) for instance in job.db.get_instances()) if api is not None]
ok, responses = ApiCaller(apis).send_to_apis("GET", "/bans", response=True)
if not ok:
    logger.warning("at least one instance did not answer the bans request")
for host, body in (responses or {}).items():
    if body.get("status") != "success":
        continue  # this instance answered with an error body
    bans = body.get("data", [])  # one instance's bans, see the shapes below
```

- `ok` is `False` when any instance could not be reached or answered with a status other than `200`. Decide what the job does then. An unreachable instance has no entry in `responses`, so a loop over `responses` alone reports no bans for it. An instance that answered with an error status can still have a body there, which the `status` check skips.
- `responses` is `None` unless you pass `response=True`, then a dict from each instance's hostname to its JSON body. Calling `.get` on the returned pair fails.
- Each instance answers `GET /bans` with one of two shapes:

```json
{"status": "success", "msg": "success", "data": [ ... ]}
```

```json
{ "status": "success", "msg": "" }
```

With no bans there is **no `data` key**. `body["data"]` raises `KeyError`, so read `body.get("data", [])`, as core's own UI consumer does.

The control-plane HTTP API wraps these bodies. Its `GET /bans` returns the host-keyed dict from `responses`, with HTTP status `502` when `ok` is false. When `responses` is empty, it returns an error envelope instead: `{"status": "error", "msg": "internal error"}`. That happens when no instance answered, and also with status `200` when no client is configured, because `ok` stays true over an empty list. Handle the envelope before you treat the body as a host map, or you call `.get` on a string:

```python
body = response.json()  # an HTTP client of the control-plane API, any status
if isinstance(body.get("status"), str):  # the envelope: its values are strings
    raise RuntimeError(body.get("msg"))  # no instance body was collected
for host, host_body in body.items():  # a host map: every value is a dict
    if host_body.get("status") != "success":
        continue  # this instance answered with an error body
    bans = host_body.get("data", [])  # one instance's bans, as above
```

## Secrets

The core does not resolve `<NAME>_FILE` variables for a plugin. An undeclared variable is ignored with a warning. To support Docker secrets, declare a `MYPLUGIN_API_KEY_FILE` setting in `plugin.json`, read the file yourself in the job or in Lua, and never log its contents.

## Skeleton job, step by step

`assets/skeleton/jobs/myplugin-refresh.py` writes two files, `enabled-count.txt` and `enabled-services.txt`, from the environment:

1. It builds a `Job` and stops if `restore_ok` is false.
2. It computes the enabled services from `SERVER_NAME` and the per-service `<site>_USE_MYPLUGIN` values.
3. For each file it compares the database copy and the disk copy with the new content, and skips an unchanged file.
4. It calls `cache_file`, tracks whether anything changed, and raises on a failed write.
5. On any exception it logs and exits `3` if something changed, `2` if not. Otherwise it exits `1` on a change and `0` on none.

Its `every: minute` interval exists so a test sees a run quickly. Change it.
