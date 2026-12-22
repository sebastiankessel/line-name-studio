--- The Colors tab: what line colors follow (role, vehicle type, cargo or the game) and what vehicle
-- colors follow (the line, cargo or the game).
local MOD = "kesso247_line_name_studio"
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local settings = require(MOD .. "::/line_name_studio/settings.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")
local roles = require(MOD .. "::/line_name_studio/roles.lua")

local tr = i18n.tr
local M = {}

M.WIDTH, M.BODY_H = 1260, 560

local LINE_CHOICES = {
	{ value = "role", label = "By role", tooltip = "Each role has its own color. Pick them below." },
	{ value = "type", label = "By vehicle type", tooltip = "Rail, bus, tram, truck, ship, air and helicopter each get a color." },
	{ value = "cargo", label = "By cargo", tooltip = "The color of the first good the line loads." },
	{ value = "game", label = "Game colors", tooltip = "The mod leaves line colors alone." },
}
local VEHICLE_CHOICES = {
	{ value = "line", label = "Follow the line", tooltip = "Vehicles take their line's color." },
	{ value = "cargo", label = "By cargo", tooltip = "Vehicles take the color of the first good their line loads." },
	{ value = "game", label = "Game colors", tooltip = "The mod leaves vehicle colors alone." },
}

local function translated(list)
	local out = {}
	for _i, c in ipairs(list) do out[#out + 1] = { value = c.value, label = tr(c.label), tooltip = tr(c.tooltip) } end
	return out
end

-- one row of the color list: the label, then the picker, left-aligned in fixed columns
local function colorRow(label, hex, onChange, tooltip, defaults)
	return ui.hbox({
		ui.text(label, ui.WHITE, { width = 240 }),
		ui.colorPicker(hex, onChange, tooltip, defaults),
	})
end

-- the list for the chosen line color mode, set right here (also for roles)
local function lineList(ctx)
	local d, lang = ctx.d, ctx.lang
	local rows = {}
	local mode = d.colors.line
	if mode == "role" then
		local lastKind = nil
		for _i, r in ipairs(roles.LIST) do
			if r.kind ~= lastKind then
				if lastKind then rows[#rows + 1] = ui.gap(1, 8) end
				rows[#rows + 1] = ui.small(r.kind == "pax" and tr("Passenger") or tr("Freight"), ui.MUTED)
				rows[#rows + 1] = ui.gap(1, 4)
				lastKind = r.kind
			end
			local view = naming.role(r.key, d, lang)
			rows[#rows + 1] = colorRow(view.code .. "  " .. view.name, view.color, function(hex)
				ctx.update(function(x)
					x.roles[lang] = x.roles[lang] or {}
					local e = x.roles[lang][r.key] or {}
					e.color = hex
					x.roles[lang][r.key] = e
				end)
			end, tr("Color of {role} lines", { role = view.name }), { r.color })
			rows[#rows + 1] = ui.gap(1, 4)
		end
		rows[#rows + 1] = ui.gap(1, 4)
		rows[#rows + 1] = ui.small(tr("A line with Color locked keeps its color."), ui.MUTED)
	elseif mode == "type" then
		for _i, t in ipairs(settings.TYPES) do
			rows[#rows + 1] = colorRow(t.code .. "  " .. tr(t.name), settings.typeColor(d, t.code), function(hex)
				ctx.update(function(x) x.colors.types[t.code] = hex end)
			end, tr("Color of {type} lines", { type = tr(t.name) }), { t.color })
			rows[#rows + 1] = ui.gap(1, 4)
		end
	elseif mode == "cargo" then
		rows[#rows + 1] = ui.small(tr("Passenger lines keep their role color."), ui.MUTED)
		rows[#rows + 1] = ui.gap(1, 6)
		for _i, c in ipairs(facts.freightCargos()) do
			rows[#rows + 1] = colorRow(c.name, naming.cargoColor(d, c), function(hex)
				ctx.update(function(x) x.colors.cargos[c.key] = hex end)
			end, tr("Color of lines that carry {cargo}", { cargo = c.name }))
			rows[#rows + 1] = ui.gap(1, 4)
		end
	else
		rows[#rows + 1] = ui.small(tr("Line colors stay as the game or you set them."), ui.MUTED)
	end
	return rows
end

-- One column, top to bottom: line colors and their list, then vehicle colors. Every row starts
-- at the left edge, so nothing floats in the middle of the window.
function M.render(ctx)
	local d = ctx.d
	local rows = {
		ui.text(tr("Line colors"), ui.AMBER),
		ui.gap(1, 6),
		ui.choices(translated(LINE_CHOICES), d.colors.line, function(v) ctx.update(function(x) x.colors.line = v end) end, { width = 136 }),
		ui.gap(1, 10),
	}
	for _i, r in ipairs(lineList(ctx)) do rows[#rows + 1] = r end
	rows[#rows + 1] = ui.gap(1, 22)
	rows[#rows + 1] = ui.text(tr("Vehicle colors"), ui.AMBER)
	rows[#rows + 1] = ui.gap(1, 6)
	rows[#rows + 1] = ui.choices(translated(VEHICLE_CHOICES), d.colors.vehicle, function(v) ctx.update(function(x) x.colors.vehicle = v end) end, { width = 136 })
	rows[#rows + 1] = ui.gap(1, 10)
	rows[#rows + 1] = ui.small(tr("Colors change when you press Save, and on new lines after that."), ui.MUTED)
	return ui.scroll(ui.vbox(rows), M.WIDTH, M.BODY_H)
end

return M
