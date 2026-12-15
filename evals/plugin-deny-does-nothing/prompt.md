---
max_turns: 10
allowed_tools: [Read, Glob, Grep, Skill]
---

BunkerWeb 1.6.20. My plugin `agentblock` is supposed to refuse any request whose User-Agent contains `evilbot`. The plugin loads, `USE_AGENTBLOCK` is `yes` on my services, and the log shows a line for every such request, but `curl -A evilbot` still gets the page with HTTP 200. This is the hook:

```lua
function PluginClass:access()
	if not self.variables or self.variables.USE_AGENTBLOCK ~= "yes" then
		return self:ret(true, "disabled")
	end
	local ua = ngx.var.http_user_agent or ""
	if ua:find("evilbot", 1, true) then
		return self:ret(false, "evilbot user agent refused")
	end
	return self:ret(true, "user agent allowed")
end
```

The service `shop` runs with `SECURITY_MODE=block` and the service `lab` runs with `SECURITY_MODE=detect`. A colleague says I could do the same check in `log()` instead, so the page is never served to those clients. Why does it not deny today, what is the fixed `access()`, what will `curl -A evilbot` get from `shop` and from `lab` after the fix, and would the `log()` idea work?
