--- The "Line names" button in the mod button area at the top of the screen. It also runs the mod's
-- background work (auto.lua) on every game step. It loads while the game UI starts, so the window
-- module loads on the first click, inside pcall: an error is logged and never stops the game UI.
local MOD = "kesso247_line_name_studio"
local req = ug_require or require

local react = req("::/gui/main/react.lua")
local builtin = req("::/gui/main/builtin.lua")
local styleutil = req("::/gui/main/styleutil.tl")
local log = require(MOD .. "::/line_name_studio/log.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")

-- the switches of the Options tab, for K247 Control Panel
local okPage, pageErr = pcall(function() require(MOD .. "::/line_name_studio/panel_page.lua").register() end)
if not okPage then log.once("no page in K247 Control Panel: " .. tostring(pageErr)) end

local okArea, modButtonArea = pcall(req, "::/gui/main/main_mod_button_area.tl")
if not okArea or type(modButtonArea) ~= "table" then modButtonArea = nil end

-- Before the first Save the mod only looks whether it is new in this save (welcome.lua).
local welcome = nil
local function greet()
	if welcome == nil then
		local ok, m = pcall(require, MOD .. "::/line_name_studio/welcome.lua")
		if not ok then log.once("the first-run message could not load: " .. tostring(m)) end
		welcome = ok and m or false
	end
	if welcome then welcome.tick() end
end

-- what the rows of the Line Manager left for a step
local okLooks, looks = pcall(require, MOD .. "::/line_name_studio/looks.lua")
if not okLooks then log.once("the Line Manager's rows can't be looked at: " .. tostring(looks)) end

local auto = nil
local function tick()
	if okLooks then looks.run() end
	greet()
	if auto == nil then
		local ok, m = pcall(require, MOD .. "::/line_name_studio/auto.lua")
		if not ok then
			log.once("background work could not load: " .. tostring(m))
			auto = false
			return
		end
		auto = m
	end
	if auto then auto.tick() end
end

-- the mod's own icon: a line with two stops and a pencil (tools/art/make_icon.py draws it)
local ICON = MOD .. "::/line_name_studio/toolbar_icon.tga"
local function icon()
	local ok, node = pcall(function()
		return builtin.ImageView{
			meta = { styleSheet = styleutil.makeStyle{ size = { 26, 26 } } },
			path = ICON,
			scaling = builtin.type.ImageViewScaling.AutoFit,
		}
	end)
	if ok then return node end
	return builtin.TextView{ text = "" }
end

local function buttonFn()
	if react.onStep then pcall(react.onStep, tick) end
	local ok, node = pcall(function()
		return builtin.BoxLayout{
			orientation = builtin.type.Orientation.Horizontal,
			children = {
				builtin.Button{
					meta = { class = "lns-toolbar", tooltip = i18n.tr("Line Name Studio: names and colors for your lines.") },
					content = icon(),
					onClick = function()
						local okOpen, err = pcall(function() require(MOD .. "::/line_name_studio/studio.lua").open() end)
						if not okOpen then log.info("could not open the window: " .. tostring(err)) end
					end,
				},
			},
		}
	end)
	if ok then return node end
	log.info("button failed: " .. tostring(node))
	return builtin.BoxLayout{}
end

local ModButton
if modButtonArea and modButtonArea.MainModButtonAreaExtension then
	ModButton = react.RegisterPluginRecipe(modButtonArea.MainModButtonAreaExtension, "Kesso247LineNameStudioButton", buttonFn)
else
	log.once("mod button area extension point not found")
	ModButton = react.RegisterRecipe("Kesso247LineNameStudioButton", buttonFn)
end

local M = { ModButton = ModButton }

-- The game loads *.script.lua resources by calling data().
function data()
	return M
end

return M
