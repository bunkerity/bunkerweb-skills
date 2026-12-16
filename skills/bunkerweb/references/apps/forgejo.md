# Forgejo behind BunkerWeb

No template exists in the template hub for this app. Everything below was found by running it live against BunkerWeb 1.6.20, see `## Verified live`.

- **Upstream and URL.** `REVERSE_PROXY_HOST` points at the container's port `3000`. Set Forgejo's `ROOT_URL` to the public address: the LFS batch answer built its upload and download links from it. No WebSocket is needed; the notification stream is Server-Sent Events on `/user/events` and it passed with the default proxy settings.
- **Method allow-list.** The API, LFS and package registry use `PUT`, `PATCH` and `DELETE`, which the default `ALLOWED_METHODS` (`GET|POST|HEAD|QUERY`) does not list. In block mode BunkerWeb answers a method outside the list with `405` (`core/misc/misc.lua`); the block runs here used the wider list below, so no `405` was observed. Use `GET|POST|HEAD|OPTIONS|PUT|DELETE|PATCH` (`OPTIONS` was not exercised). This value drops the default `QUERY`; no flow here used it, and `|QUERY` at the end keeps it.
- **Upload size.** `MAX_CLIENT_SIZE` defaults to `10m`. A 22 MB `git push`, a 22 MB LFS object `PUT`, a 25 MB package `PUT`, a 25 MB release asset and a 21 MB web attachment all got `413` and the nginx error `client intended to send too large body`. The test used `100m`; set it above your largest push, and use LFS for big files.
- **Rate limit.** `LIMIT_REQ_RATE` defaults to `2r/s` per URL. In block mode it answered `429` to the web login `POST`, and in detect mode the log named the limit for `/user/login` and for a new-file URL. The test used `20r/s`.
- **Bans.** `BAD_BEHAVIOR_STATUS_CODES` defaults to `400 401 403 404 405 429 444`. Ten of them in 60 seconds ban the client IP for a day (`bwcli unban <ip>`). `401` counts too: it is the first answer to a Git client that has not sent credentials yet, and the final run logged two. Add the exclusions below before block mode, or a first repository fetch blocks its own user.

## CRS exclusions

Git over HTTPS is the first thing CRS blocks: every smart-HTTP and LFS URL contains `.git/`. Rule `930130` (restricted file, target `REQUEST_FILENAME`) scored on clone, push and LFS requests, and `920420` (content type `application/x-git-upload-pack-request`, `application/x-git-receive-pack-request`, `application/octet-stream`) on clone, push and package uploads. The LFS content type `application/vnd.git-lfs+json` did not score `920420` on BunkerWeb 1.6.20 with CRS 4.30.0. A package `PUT` that sends no `Content-Type` (`curl -T` sets none) scored `920340` and `920640` and got `403`: send `Content-Type: application/octet-stream`. Rule `920440` rejects the file extension in URLs such as `/contents/scripts/install.sh`. Issue, comment and file text is code by nature; rules `930120`, `932xxx`, `933xxx` and `941xxx` fired on shell, PHP and HTML snippets. A page that shows a script is a separate case: `950140` matches the shebang in the response body and `959100` then closes the connection (rule `10203` below).

Custom config of type `modsec-crs` (phase 1 rules; environment form `<server_name>_CUSTOM_CONF_MODSEC_CRS_forgejo`):

```text
SecRule REQUEST_FILENAME "@rx ^/[^/]+/[^/]+\.git/(?:info/refs|git-upload-pack|git-receive-pack|info/lfs/.+)$" \
    "id:10200,phase:1,pass,nolog,t:none,t:normalizePath,chain,ctl:ruleRemoveTargetById=930130;REQUEST_FILENAME"
SecRule REQUEST_METHOD "@rx ^(?:GET|POST|PUT)$" "t:none,nolog"
SecRule REQUEST_FILENAME "@rx ^/(?:[^/]+/[^/]+\.git/(?:git-upload-pack|git-receive-pack|info/lfs/.+)|api/packages/[^/]+/.+)$" \
    "id:10201,phase:1,pass,nolog,t:none,t:normalizePath,chain,ctl:ruleRemoveById=920420"
SecRule REQUEST_METHOD "@rx ^(?:POST|PUT)$" "t:none,nolog"
SecRule REQUEST_FILENAME "@rx ^/(?:api/v1/repos/[^/]+/[^/]+/contents/.+|[^/]+/[^/]+/(?:src|raw|blame|_new|_edit|_delete|_upload|commits)/.+)$" \
    "id:10202,phase:1,pass,nolog,t:none,t:normalizePath,chain,ctl:ruleRemoveById=920440"
SecRule REQUEST_METHOD "@rx ^(?:GET|HEAD|POST|PUT|PATCH|DELETE)$" "t:none,nolog"
SecRule REQUEST_FILENAME "@rx ^/[^/]+/[^/]+/(?:(?:issues|pulls)/[0-9]+|raw/.+)$" \
    "id:10203,phase:1,pass,nolog,t:none,t:normalizePath,chain,ctl:ruleRemoveById=950140,ctl:ruleRemoveById=953120"
SecRule REQUEST_METHOD "@rx ^(?:GET|HEAD)$" "t:none,nolog"
```

Rule `10203` is for the pages that show code. `950140` (CGI source code leakage) and `959100` fired on an issue page whose text held a shell snippet and on the raw file of a script, and the connection was closed in block mode until the rule was added (run again without the rule: the issue, pull request and raw pages all got a closed connection). The rule lifts `950140` for issue and pull request pages and for `raw` only; `959100` stays on. `953120` (PHP source code leakage) is the PHP counterpart and the rule lifts it too, but the test showed no `953120` hit. A pull request page whose body held the same shell snippet returned `200` with the full page. A script without a file extension served outside those routes, such as on the API `raw` route, still got a closed connection: that is the boundary check.

Custom config of type `modsec`, for the text fields (environment form `<server_name>_CUSTOM_CONF_MODSEC_forgejo_text`). The path regex covers the API routes and the web forms, and the `ctl:` lines cover the four tags `attack-rce`, `attack-lfi`, `attack-xss` and `attack-injection-php` for the two fields that scored. Add a pair of `ctl:` lines for each other field:

```text
SecRule REQUEST_FILENAME "@rx ^/(?:api/v1/repos/[^/]+/[^/]+/(?:issues|pulls|contents)(?:/.*)?|[^/]+/[^/]+/(?:issues/new|(?:issues|pulls)/[0-9]+/comments|(?:_new|_edit)/.+))$" \
    "id:10210,phase:1,pass,nolog,t:none,t:normalizePath,chain,\
    ctl:ruleRemoveTargetByTag=attack-rce;ARGS:json.body,ctl:ruleRemoveTargetByTag=attack-rce;ARGS:content,\
    ctl:ruleRemoveTargetByTag=attack-lfi;ARGS:json.body,ctl:ruleRemoveTargetByTag=attack-lfi;ARGS:content,\
    ctl:ruleRemoveTargetByTag=attack-xss;ARGS:json.body,ctl:ruleRemoveTargetByTag=attack-xss;ARGS:content,\
    ctl:ruleRemoveTargetByTag=attack-injection-php;ARGS:json.body,ctl:ruleRemoveTargetByTag=attack-injection-php;ARGS:content"
SecRule REQUEST_METHOD "@rx ^(?:POST|PUT|PATCH)$" "t:none,nolog"
```

The fields that scored in the test were `ARGS:json.body` on the API routes `issues` and `issues/<n>/comments`, and `ARGS:content` on the web forms `issues/new`, `issues/<n>/comments`, `_new` and `_edit`. Add other fields where your users paste code, such as titles and commit messages, the same way. `attack-sqli` is deliberately not listed: no `942xxx` rule fired on code snippets, and a SQL injection string in the excluded field still got `403`. In a Compose `environment:` block write each `$` as `$$`. A target regex (`ARGS:/re/`) loads without error and does nothing at 1.6.20, so list the field names. A probe rule on 1.6.20 showed the same for the `ARGS_POST` collection on a `POST`, and `ARGS:/^q$/` failed the nginx config test. A literal name (`ARGS:q`) and the whole `ARGS` did work.

## Verified live

Forgejo 16.0.5 (`codeberg.org/forgejo/forgejo:16.0.5`, SQLite), BunkerWeb 1.6.20 (CRS 4.30.0), tested 2026-12-14 with a self-signed certificate (`GENERATE_SELF_SIGNED_SSL=yes`), the settings and the exclusions above. Rules `10203` and `10210` were run again as written on 2026-12-15, under their earlier ids `10000203` and `10000210`; the ids were moved into the local range afterwards, with no other change.

| Flow                                                            | Detect, defaults        | Block, settings only                                              | Block, final |
| --------------------------------------------------------------- | ----------------------- | ----------------------------------------------------------------- | ------------ |
| Pages, assets, `/api/healthz`, web login, settings pages        | pass (login `429` once) | pass (login `429` at the default rate limit)                      | pass         |
| API: token, repo, issue, comment, contents, `PATCH`, branch     | pass                    | `403` on issue, comment and contents with shell, PHP or HTML text | pass         |
| Web forms: new issue, comment, new file with shell and PHP text | pass, scores logged     | `403`                                                             | pass         |
| Issue, source, blame, commit and raw pages that show a script   | pass, `950140` logged   | not reached (client IP banned by the earlier `403`s)              | pass         |
| Clone over HTTPS, 22 MB `git push`, re-clone, sha256 equal      | `413`                   | `403`                                                             | pass         |
| LFS batch, 22 MB upload, verify, download                       | `413` on the upload     | `403`                                                             | pass         |
| Generic package `PUT` 25 MB, `GET`, `DELETE`                    | `413`                   | `403`                                                             | pass         |
| Release asset (multipart 25 MB) and web attachment (21 MB)      | `413`                   | `403`                                                             | pass         |
| `/user/events` stream, archive, raw file, delete                | pass                    | `403` (client IP banned by the earlier `403`s)                    | pass         |

The detect column is the first run on default settings: only the size limit refuses anything there, and the CRS scores are logged only. A detect run with the plain settings above and no CRS exclusions passed all 12 flows too; detect mode refuses nothing, so it does not test the exclusions. The block-final column does: 12 of 12 flows passed with no denied request. In the settings-only column the client IP is banned for bad behavior after about a dozen `403`s, which is why the later flows fail there; each flow was also run on its own after `bwcli unban` while building the exclusions. The shebang page rule `10203` was added after the first final run: without it the issue page and the raw script file got a closed connection (`950140`, then `959100`; `953120`, the PHP counterpart, was not seen). Boundary checks in block mode, each with the rule id in the log: `.git/config` and a `DELETE` on `info/refs` got `403` (`930130`); `application/octet-stream` on `/api/v1/user/repos` and a `PATCH` on a package path got `403` (`920420`); `.sh` or `.sql` in `/explore/` and `/api/v1/user/` got `403` (`920440`); the shell string in another JSON field (`ref`), in `releases` `body`, in a query argument, in a web form field `label_ids` and in `wiki` `content` got `403`; a SQL injection string in the excluded field got `403` (`942100`, `942190`, `942270`); a script without a file extension through the API raw route (`/api/v1/repos/<owner>/<repo>/raw/...`, outside the exclusion) got a closed connection (`950140`, `959100`) while the same file on the `raw` page got `200`; the same script named `install.sh` on the API raw route got `403` (`920440`), since rule `10202` does not cover that route. A scanner User-Agent got `403` (`913100`), a plain request `200`.

Not tested: SSH, Actions and runners, webhooks, OAuth and OpenID Connect, package registries other than generic, mirrors and migrations, the wiki, and Forgejo behind a real client-IP header.
