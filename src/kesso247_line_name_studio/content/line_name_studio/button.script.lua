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

local okArea, modButtonArea = pcall(req, "::/gui/main/main_mod_button_area.tl")
if not okArea or type(modButtonArea) ~= "table" then modButtonArea = nil end

local auto = nil
local function tick()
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

-- the game's own Auto-Rename icon (Line Manager), so the button reads as "names for lines"
local ICON = "::/gui/line_vehicle_mgmt/icons/symbol_autorename.tga"
local function icon()
	local ok, node = pcall(function()
		return builtin.ImageView{
			meta = { styleSheet = styleutil.makeStyle{ size = { 20, 20 } } },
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
					meta = { tooltip = i18n.tr("Line Name Studio: names and colors for your lines.") },
					content = builtin.BoxLayout{
						orientation = builtin.type.Orientation.Horizontal,
						children = { icon(), builtin.TextView{ meta = { class = "font-scale-body" }, text = " " .. i18n.tr("Line names") } },
					},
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
