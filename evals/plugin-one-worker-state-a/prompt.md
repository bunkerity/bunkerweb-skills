---
max_turns: 10
allowed_tools: [Read, Glob, Grep, Skill]
---

BunkerWeb 1.6.20 with several nginx workers. My plugin `hostallow` builds a lookup table of allowed `Host` names at start and checks it in `access()`. It works for a while, then some requests that should be refused go through while others are refused; a `curl` loop in my terminal gives inconsistent answers. The table is built like this:

```lua
local allowed

function PluginClass:init_worker()
	allowed = {}
	for host in (self.variables.HOSTALLOW_HOSTS or ""):gmatch("%S+") do
		allowed[host] = true
	end
	return self:ret(true, "allowed hosts loaded")
end

function PluginClass:access()
	if not self.variables or self.variables.USE_HOSTALLOW ~= "yes" then
		return self:ret(true, "disabled")
	end
	if not allowed[self.ctx.bw.http_host] then
		return self:ret(true, "host not allowed", utils.get_deny_status())
	end
	return self:ret(true, "host allowed")
end
```

What is wrong, how do I fix it, and how do I prove with `curl` that the fix works? Show the corrected code.
