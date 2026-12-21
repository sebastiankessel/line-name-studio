--- The name the Line Manager's Auto-Rename dialog gets for a line: the same one Save would write.
-- Falls back to the line's current name, so the dialog never breaks.
local MOD = "kesso247_line_name_studio"

local M = {
	renameFn = function(params)
		local entity = type(params) == "table" and params.lineEntity or nil
		local ok, name = pcall(function()
			local naming = require(MOD .. "::/line_name_studio/naming.lua")
			local facts = require(MOD .. "::/line_name_studio/facts.lua")
			local store = require(MOD .. "::/line_name_studio/store.lua")
			local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
			local f = facts.line(entity)
			if f == nil then return nil end
			return (naming.nameFor(entity, f, store.settings(), i18n.lang()))
		end)
		if ok and type(name) == "string" and name ~= "" then return name end
		if not ok then print("[" .. MOD .. "] auto-rename failed: " .. tostring(name)) end
		local okName, current = pcall(api.engine.util.getEntityName, entity)
		return okName and current or ""
	end,
}

function data()
	return M
end

return M
