-- Line names in the Line Manager: arrows, full names and scrolling (name_hook.lua). The order is late,
-- so a mod that replaced the same piece of the row is already there and keeps working.
function data()
	return {
		type = "react-replacement-config",
		data = {
			filePath = "kesso247_line_name_studio::/line_name_studio/name_hook.script",
			doReplaceFn = "install",
			order = 900000000,
		},
	}
end
