--- Styles for this mod's own classes only (lns-*) and its own window. Stylesheets run without
-- api.engine, so nothing here reads settings.
local ssu = require("::/gui/main/stylesheetutil.lua")

function data()
	local result = {}
	local add = ssu.makeAdder(result)
	-- the window opens in the middle of the screen
	add("Window#kesso247-lns-window", { anchorPoint = { 0.5, 0.5 }, gravity = { 0.5, 0.5 } })
	local ok, colors = pcall(function()
		return api.gui.genericRep.get(api.gui.genericRep.find("::/gui/main/default_colors.gres")).data
	end)
	if ok and colors then
		-- chips, switches and tabs: no button frame of their own (their content draws the look)
		add("Button!lns-flat, Button!lns-tab", { backgroundColor1 = colors.Invisible, borderColor = colors.Invisible })
		add("Button!lns-flat:hover, Button!lns-tab:hover", { backgroundColor1 = colors.Invisible, borderColor = colors.BaseVeryLight })
		add("Button!lns-tab-on", { backgroundColor1 = { 0.157, 0.188, 0.216, 1 }, borderColor = colors.Invisible })
	end
	return result
end
