---
max_turns: 10
allowed_tools: [Read, Glob, Grep, Skill]
---

On a plain OpenResty server (nothing else in front of it), how do I call an internal HTTP service from an `access_by_lua_block` with lua-resty-http, using timeouts and a keepalive pool, and answer 403 when the service replies `deny`? Give me the nginx `location` block.
