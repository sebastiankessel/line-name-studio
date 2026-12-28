--- What the last rename changed (undo.changes): one row per line, the old name next to the new one, with its role,
-- color and vehicles. The button in the Vehicles column opens the vehicles of that line.
-- The state (ctx.st.changes): { items, step (the undo step they are from; studio.lua closes the list when another
--   rename replaces it), from (the tab it was opened on), line (whose vehicles show, or nil),
--   page, search (of the list of lines, while the vehicles show) }.
local MOD = "kesso247_line_name_studio"
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local text = require(MOD .. "::/line_name_studio/text.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")
local undo = require(MOD .. "::/line_name_studio/undo.lua")
local auto = require(MOD .. "::/line_name_studio/auto.lua")
local list = require(MOD .. "::/line_name_studio/list_view.lua")

local tr = i18n.tr
local M = {}

M.WIDTH, M.BODY_H = 1260, 560
local NAME_W, ROLE_W, COLOR_W = 430, 130, 110
local NAME_CHARS = ui.charsFor(NAME_W) - 2
local NOTHING = "–"

function M.tip()
	return tr("Lists every line the last rename changed: names, roles, colors and vehicles, old next to new.")
end

local function with(state, over)
	local new = {}
	for k, v in pairs(state) do new[k] = v end
	for k, v in pairs(over) do new[k] = v end
	return new
end

-- The old name in gray and the new one in white with what is new in amber, as in the preview.
local function nameColumns()
	return {
		{ label = tr("Old name"), space = NAME_W, value = function(x) return x.was or "" end, cell = function(x)
			return ui.text(ui.wrap(x.was or NOTHING, NAME_CHARS), ui.MUTED, { width = NAME_W })
		end },
		{ label = tr("New name"), space = NAME_W, value = function(x) return x.name or "" end, cell = function(x)
			local _old, new = text.diff(x.was or "", x.name or NOTHING)
			return ui.block({ size = { NAME_W, -1 } }, ui.pieceLines(new, ui.WHITE, ui.AMBER, NAME_CHARS))
		end },
	}
end

local function swatch(hex)
	if hex == nil or hex == "none" then return ui.text(NOTHING, ui.MUTED) end
	return ui.block({ size = { 20, 20 }, backgroundColor = ui.rgba(hex), borderColor = ui.EDGE, borderWidth = { 1, 1, 1, 1 } }, ui.text(""))
end

local function colorColumn()
	return list.cell(tr("Color"), COLOR_W, function(x)
		if not x.color then return ui.text(NOTHING, ui.MUTED, { width = COLOR_W }) end
		return ui.block({ size = { COLOR_W, -1 } }, ui.hbox({ swatch(x.color.was), ui.gap(6, 1), ui.text("→", ui.MUTED), ui.gap(6, 1), swatch(x.color.now) }))
	end)
end

-- a role's code; one of the player's own can be gone since, then the settings from before the rename may know it
local function code(key)
	if key == nil then return NOTHING end
	local before = store.data().undo
	local view = naming.role(key, store.settings()) or before and before.settings and naming.role(key, before.settings)
	return view and view.code or key
end

local function roleText(x)
	return x.role and code(x.role.was) .. " → " .. code(x.role.now) or NOTHING
end

local function vehiclesView(ctx, state)
	local line = state.line
	local fields = nameColumns()
	fields[3] = colorColumn()
	return list.render(ctx.st, {
		items = line.vehicles,
		columns = 1,
		help = tr("Vehicles of {line}", { line = line.name or "" }),
		tools = { ui.button(tr("Back to the lines"), function()
			list.reset(ctx.st)
			ctx.st.page:set(state.page or 1)
			ctx.st.search:set(state.search or "")
			state = with(state, {})
			state.line = nil
			ctx.st.changes:set(state)
		end) },
		fields = fields,
	})
end

function M.render(ctx)
	local state = ctx.st.changes:old()
	local node
	if state.line then node = vehiclesView(ctx, state)
	else
		local _done, total = auto.progress()
		local fields = nameColumns()
		fields[3] = { label = tr("Role"), space = ROLE_W, value = roleText, cell = function(x)
			return ui.text(roleText(x), x.role and ui.AMBER or ui.MUTED, { width = ROLE_W })
		end }
		fields[4] = colorColumn()
		fields[5] = list.cell(tr("Vehicles"), nil, function(x)
			if #x.vehicles == 0 then return ui.text(NOTHING, ui.MUTED) end
			return ui.button(tr("{n} changed", { n = #x.vehicles }), function()
				local page, search = ctx.st.page:old(), ctx.st.search:old()
				list.reset(ctx.st)
				ctx.st.changes:set(with(state, { line = x, page = page, search = search }))
			end, { tooltip = tr("Shows the vehicles of this line, old names next to new ones.") })
		end)
		node = list.render(ctx.st, {
			items = state.items,
			columns = 1,
			help = #state.items > 0 and tr("Lines the last rename changed: {n}. What is new in a name is yellow.", { n = #state.items })
				or tr("The last rename changed no name, role or color."),
			tools = {
				ui.button(tr("Back"), ctx.hideChanges, { width = 110 }),
				ui.button(tr("Undo"), function() ctx.hideChanges(); ctx.undo() end,
					{ enabled = total == 0 and undo.available() ~= nil, tooltip = ui.wrap(undo.help(), 80) }),
			},
			fields = fields,
		})
	end
	return ui.scroll(node, M.WIDTH, M.BODY_H)
end

return M
