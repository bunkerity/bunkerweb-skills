local M = {}

-- The classifier communicates decisions through status alone.
function M.verdict(status, _headers)
	if status == 200 then
		return "allow"
	elseif status == 403 then
		return "deny"
	end
	return "error"
end

function M.cache_key(body_hash, settings_identity)
	local url = settings_identity.MYPLUGIN_UPSTREAM
	return body_hash .. ":" .. #url .. ":" .. url .. ":" .. settings_identity.MYPLUGIN_FAIL_MODE
end

function M.fail_action(mode)
	if mode == "open" then
		return "pass"
	end
	return "deny500"
end

return M
