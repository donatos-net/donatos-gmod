-- The menu's redeemCoupon action (donatos.net.server), with the API, net and player stubbed.
local t = require("harness")

-- How the stubbed API answers, and what it was asked.
local answer, requests = nil, {}
package.loaded["donatos.server-api"] = {
	UNAVAILABLE = "unavailable",
	request = function(action, input)
		table.insert(requests, { action = action, input = input })
		return answer()
	end,
}
package.loaded["donatos.net"] = { toClient = function() end }
package.loaded["donatos.client-view"] = {}
package.loaded["donatos.item"] = {}
package.loaded["donatos.server-utils"] = {}
package.loaded["donatos.utils.load-remote-config"] = {}
local loads = 0
package.loaded["player.server"] = {
	of = function() return { loadRemoteData = function() loads = loads + 1 end } end,
}
net = { Receive = function() end }
string.Trim = string.Trim or function(text) return (text:gsub("^%s+", ""):gsub("%s+$", "")) end

local async = require("utils.async")
local handlers = require("donatos.net.server").handlers

local STEAM_ID = "76561198000000001"
local ply = t.player(STEAM_ID)

local function redeem(input)
	requests, loads = {}, 0
	local result
	async.run(function() result = handlers.redeemCoupon(ply, input) end)
	return result
end

t.test("a code goes to the API with the SteamID, and the player is reloaded", function()
	answer = function() return { amount = 100, balance = 150 }, nil end
	t.eq(redeem({ code = " abcde-12345 " }), { success = true, data = { amount = 100, balance = 150 } })
	t.eq(requests, { { action = "player:redeem-coupon", input = { playerExternalId = STEAM_ID, code = "abcde-12345" } } }, "requests")
	t.eq(loads, 1, "loads")
end)

t.test("the API's refusal is shown as is, with no reload", function()
	answer = function() return nil, "Купон уже использован" end
	t.eq(redeem({ code = "ABCDE12345" }), { success = false, error = "Купон уже использован" })
	t.eq(loads, 0, "loads")
end)

t.test("an API without coupons gives a readable error", function()
	answer = function() return nil, 'Переданы неверные параметры: {"action":["Invalid option"]}' end
	t.eq(redeem({ code = "ABCDE12345" }).error, "Купоны пока недоступны")
end)

t.test("input that can't be a code never reaches the API", function()
	answer = function() error("requested") end
	for _, input in ipairs({ {}, { code = "  " }, { code = 5 }, { code = {} }, { code = ("A"):rep(65) } }) do
		t.eq(redeem(input).success, false, "success")
		t.eq(#requests, 0, "requests")
	end
	t.eq(redeem(nil).success, false, "no input")
end)

t.finish()
