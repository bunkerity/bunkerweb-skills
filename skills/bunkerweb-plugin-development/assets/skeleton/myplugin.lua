-- luacheck: read globals ngx
-- luacheck: globals ngx.header
local class = require("middleclass")
local plugin = require("bunkerweb.plugin")
local utils = require("bunkerweb.utils")
local helpers = require("myplugin/myplugin_helpers")
local PluginClass = class("myplugin", plugin)
local decisions

local function worker_cache()
	if not decisions then
		decisions = assert(require("resty.lrucache").new(256))
	end
	return decisions
end

function PluginClass:initialize(ctx)
	plugin.initialize(self, "myplugin", ctx)
end

function PluginClass:init_workers()
	worker_cache()
	return self:ret(true, "worker cache ready")
end

function PluginClass:unavailable(reason)
	self:log_throttled(ngx.WARN, "classifier", reason)
	if helpers.fail_action(self.variables.MYPLUGIN_FAIL_MODE) == "pass" then
		return self:ret(true, "failure mode permits request")
	end
	return self:ret(true, "classifier unavailable", ngx.HTTP_INTERNAL_SERVER_ERROR)
end

function PluginClass:access()
	if not self.variables or self.variables.USE_MYPLUGIN ~= "yes" then
		return self:ret(true, "disabled")
	end
	local settings = self.variables
	if not settings.MYPLUGIN_UPSTREAM or not settings.MYPLUGIN_FAIL_MODE then
		return self:unavailable("classifier settings missing")
	end
	ngx.req.read_body()
	if ngx.req.get_body_file() then
		return self:unavailable("request body exceeded in-memory buffer")
	end
	local hash = require("resty.sha256"):new()
	hash:update(ngx.req.get_body_data() or "")
	local digest = require("resty.string").to_hex(hash:final())
	local key = helpers.cache_key(digest, settings)
	local cache = worker_cache()
	local decision = cache:get(key)
	if not decision then
		local client = require("resty.http").new()
		if not client then
			return self:unavailable("could not create classifier client")
		end
		client:set_timeouts(500, 500, 1000)
		local response, err = client:request_uri(settings.MYPLUGIN_UPSTREAM, {
			method = "HEAD",
			headers = { ["X-Body-SHA256"] = digest },
		})
		decision = helpers.verdict(response and response.status, response and response.headers)
		if decision == "error" then
			local cause = response and ("HTTP " .. response.status) or err or "no response"
			return self:unavailable("classifier failed to return a verdict: " .. cause)
		end
		cache:set(key, decision, 5)
	end
	if decision == "deny" then
		return self:ret(true, "classifier denied body digest", utils.get_deny_status())
	end
	return self:ret(true, "classifier allowed body digest")
end

function PluginClass:header()
	if self.variables and self.variables.USE_MYPLUGIN == "yes" and self.variables.MYPLUGIN_WORKER_HEADER == "yes" then
		ngx.header["X-Myplugin-Worker"] = tostring(ngx.worker.pid())
	end
	return self:ret(true, "response headers ready")
end

return PluginClass
