-- luacheck: globals describe it
local helpers = require("myplugin_helpers")
local ngx = require("ngx_stub")

describe("myplugin policy", function()
	it("maps upstream status to a decision", function()
		assert.are.equal("allow", helpers.verdict(ngx.HTTP_OK, {}))
		assert.are.equal("deny", helpers.verdict(ngx.HTTP_FORBIDDEN, {}))
		assert.are.equal("error", helpers.verdict(ngx.HTTP_BAD_GATEWAY, {}))
		assert.are.equal("error", helpers.verdict(nil, {}))
	end)

	it("honours each failure mode", function()
		assert.are.equal("deny500", helpers.fail_action("closed"))
		assert.are.equal("pass", helpers.fail_action("open"))
	end)

	it("scopes a cached verdict to its input, upstream and failure mode", function()
		local function key(hash, url, mode)
			return helpers.cache_key(hash, { MYPLUGIN_UPSTREAM = url, MYPLUGIN_FAIL_MODE = mode })
		end
		local first = key("one", "http://first", "open")
		assert.are.equal(first, key("one", "http://first", "open"))
		assert.are_not.equal(first, key("one", "http://second", "open"))
		assert.are_not.equal(first, key("one", "http://first", "closed"))
		assert.are_not.equal(first, key("two", "http://first", "open"))
	end)
end)
