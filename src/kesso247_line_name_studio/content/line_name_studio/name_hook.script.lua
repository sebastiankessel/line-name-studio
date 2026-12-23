--- The react-replacement-config hook (name_hook.res.lua). The work is in name_hook.lua; if it fails to
-- load, nothing is installed and the Line Manager stays as it is.
local MOD = "kesso247_line_name_studio"

-- loaded now, while the game's own functions are still unchanged
local okHook, hook = pcall(require, MOD .. "::/line_name_studio/name_hook.lua")

local M = {
	install = function(replacementApi)
		local ok, err = okHook, hook
		if ok then ok, err = pcall(hook.install, replacementApi) end
		if not ok then print("[" .. MOD .. "] line names in the Line Manager stay as they are: " .. tostring(err)) end
	end,
}

-- The game loads *.script.lua resources by calling data().
function data()
	return M
end

return M
