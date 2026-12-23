--- Puts name_cell.lua into the Line Manager's line rows and changes nothing else in them.
--
-- The game does not export the row, only pieces of it. In a line row it calls ColorWidget{ entity },
-- then TextView{ text = the line's name } (manager_window.tl, LineAndDepotListEntry). So ColorWidget is
-- replaced by itself plus a note of the line, and the next TextView of that row becomes our name.
-- TextView is only watched from that note until that call: every other text in the game stays direct.
--
-- Other mods: Line Manager Stats replaces another piece (ManagerNotificationWidget), which this never
-- touches. Visual Auto Namer puts its own name in before the game's TextView is reached, so a line it
-- draws never gets here. A mod that already replaced ColorWidget is called as before.
local MOD = "kesso247_line_name_studio"
local req = ug_require or require
local react = req("::/gui/main/react.lua")
local builtin = req("::/gui/main/builtin.lua")
local line_react_util = req("::/gui/line_vehicle_mgmt/line_react_util.tl")
local log = require(MOD .. "::/line_name_studio/log.lua")

local hook = {}

local ROW = "LineAndDepotListEntry"

-- the game's own functions, read while the scripts load: before any mod changes them
local ColorWidget, TextView = line_react_util.ColorWidget, builtin.TextView
local Columns = line_react_util.ManagerNotificationWidget

local function inRow()
	local ok, name = pcall(react.getCurrentRecipeName)
	return ok and name == ROW
end

function hook.install(replacementApi)
	local slots = type(_react) == "table" and _react.recipeReplace or nil
	local originals = type(_react) == "table" and _react.originalRecipeFn or nil
	local colorId, textId = react.GetRecipeId(ColorWidget), react.GetRecipeId(TextView)
	if slots == nil or originals == nil or colorId == nil or textId == nil or originals[colorId] == nil
		or type(react.getCurrentRecipeName) ~= "function" then
		log.once("this game version builds the Line Manager in another way; line names stay as they are")
		return false
	end
	local cell = require(MOD .. "::/line_name_studio/name_cell.lua")
	local columnsId = Columns and react.GetRecipeId(Columns)
	cell.isNarrow = function() return columnsId ~= nil and slots[columnsId] ~= nil end

	local line = nil -- the line whose row is being built, until its name is reached
	local before = nil -- what stood in TextView's slot
	local watch

	local function release()
		if slots[textId] == watch then slots[textId] = before end
		line, before = nil, nil
	end

	watch = function(...)
		-- the game's TextView itself draws the text, with the watch out of its slot
		if not inRow() then
			slots[textId] = before
			local out = TextView(...)
			slots[textId] = watch
			return out
		end
		local entity = line
		release()
		local p = select(select("#", ...), ...)
		local ok, node = pcall(function()
			-- a depot's name after a line that is being renamed, or a name that just changed: the game's own
			if type(p) ~= "table" or p.text == nil or p.text == "" or p.text ~= api.engine.util.getEntityName(entity) then return nil end
			return cell.Name{ entity = entity, name = p.text, class = p.meta and p.meta.class or "font-scale-body" }
		end)
		if ok and node ~= nil then return node end
		if not ok then log.once("could not put a name in the Line Manager: " .. tostring(node)) end
		return TextView(...)
	end

	local color = slots[colorId] or originals[colorId]
	replacementApi.ReplaceRecipe(ColorWidget, function(...)
		local node = color(...)
		local p = select("#", ...) > 0 and select(select("#", ...), ...) or nil
		if type(p) == "table" and p.entity ~= nil and inRow() then
			line = p.entity
			if slots[textId] ~= watch then before, slots[textId] = slots[textId], watch end
		end
		return node
	end)
	return true
end

return hook
