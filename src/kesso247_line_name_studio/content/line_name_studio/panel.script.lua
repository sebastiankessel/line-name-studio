--- The script resource panel.res.lua names. The panel lives in panel.lua; if it fails to load, the
-- line window shows nothing of this mod and the game log says why: the line window keeps working.
local MOD = "kesso247_line_name_studio"
local req = ug_require or require
local react = req("::/gui/main/react.lua")
local builtin = req("::/gui/main/builtin.lua")
local log = require(MOD .. "::/line_name_studio/log.lua")

local okEow, lineEow = pcall(req, "::/gui/entity_window/line/line_eow.script.tl")
if not okEow or type(lineEow) ~= "table" then lineEow = nil end

local panel = nil
local function render(params)
	if panel == nil then
		local ok, m = pcall(require, MOD .. "::/line_name_studio/panel.lua")
		if ok then panel = m else
			log.once("the line window panel could not load: " .. tostring(m))
			panel = false
		end
	end
	if panel then return panel.render(params) end
	return builtin.BoxLayout{}
end

local Panel
if lineEow and lineEow.LineEowExtensionPoint then
	Panel = react.RegisterPluginRecipe(lineEow.LineEowExtensionPoint, "Kesso247LineNameStudioPanel", render)
else
	log.once("line window extension point not found")
	Panel = react.RegisterRecipe("Kesso247LineNameStudioPanel", render)
end

local M = { Panel = Panel }

function data()
	return M
end

return M
