--- This mod's page in K247 Control Panel (k247_client.lua says what a page is): the switches of the Settings tab. Here
-- they take effect at once, without Save and rename (store.setSwitch).
local MOD = "kesso247_line_name_studio"
local client = require(MOD .. "::/line_name_studio/k247_client.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")

local tr = i18n.tr
local M = {}

local function switch(section, key, name, help)
	return { key = section .. "." .. key, name = name, help = help, description = help,
		options = { { value = false, label = tr("Off") }, { value = true, label = tr("On") } },
		get = function() return store.settings()[section][key] end,
		set = function(on) store.setSwitch(section, key, on) end }
end

M.PAGE = {
	modId = MOD,
	name = "Line Name Studio",
	groups = function()
		return {
			{ name = tr("Automatic"), settings = {
				switch("auto", "nameNew", tr("Name new lines by themselves"), tr("A line you build gets its role and name a moment later.")),
				switch("auto", "follow", tr("Follow stop and cargo changes"), tr("A line gets a new name when its stops or its cargo change. Lines with Name locked keep theirs.")),
				switch("auto", "shared", tr("Same settings in every game"), tr("Save also keeps these settings for your other games. Town short names stay in each game.")),
			} },
			{ name = tr("Line Manager"), settings = {
				switch("manager", "arrows", tr("Show the direction as an arrow"), tr("Draws the Direction block of a loop line as a round arrow in the Line Manager. The name itself keeps its text.")),
				switch("manager", "scroll", tr("Scroll long names under the mouse"), tr("A name that is too long for the Line Manager moves while the mouse is on it.")),
			} },
		}
	end,
}

function M.register() client.register(M.PAGE) end

return M
