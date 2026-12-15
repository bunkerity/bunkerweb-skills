---
max_turns: 10
allowed_tools: [Read, Glob, Grep, Skill]
---

I run BunkerWeb 1.6.20 in Docker. Write me a new external plugin with the id `uploadscan`. On every POST or PUT that has a body, it must send the body to my scanner sidecar at `http://scanner:8080/scan` (the reply is JSON, either `{"verdict":"malicious"}` or `{"verdict":"clean"}`) and refuse the request when the verdict is `malicious`. I want a setting that switches it on per service, one for the scanner URL, and one that says whether a scanner outage lets requests through or blocks them. The scanner takes a few hundred milliseconds, so cache each body's verdict in memory for a short time. Show me the `plugin.json` and the Lua `access()` method.
