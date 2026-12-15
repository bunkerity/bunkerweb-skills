---
type: llm
weight: 2
---

Score 1 only if ALL hold:

6. Says that BunkerWeb 1.6.20 has no dedicated "banned" page: a banned client receives the normal deny response (the 403 error page by default, a dropped connection when `DENY_HTTP_STATUS=444`). It therefore tells the user to confirm from the log or `bwcli bans` that the message really comes from a BunkerWeb ban. An answer that takes the quoted message as proof of a BunkerWeb ban FAILS.
7. States the unban scope: `bwcli unban <ip>` without `-service` removes the global ban and every service-scoped ban for that IP, while `-service <name>` removes only that service's ban.
