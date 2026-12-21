--- The Colors tab: what line colors follow (role, vehicle type, cargo or the game) and what vehicle
-- colors follow (the line, cargo or the game).
local MOD = "kesso247_line_name_studio"
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local settings = require(MOD .. "::/line_name_studio/settings.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")

local tr = i18n.tr
local M = {}

M.WIDTH, M.BODY_H = 1180, 560

local LINE_CHOICES = {
	{ value = "role", label = "By role", tooltip = "Each role's color, set on Short names → Roles." },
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

function M.render(ctx)
	local d = ctx.d
	local left = {
		ui.text(tr("Line colors"), ui.AMBER),
		ui.gap(1, 6),
		ui.choices(translated(LINE_CHOICES), d.colors.line, function(v) ctx.update(function(x) x.colors.line = v end) end, { width = 136 }),
		ui.gap(1, 12),
	}
	if d.colors.line == "role" then
		left[#left + 1] = ui.small(tr("Role colors are set on Short names → Roles. A line with Color locked keeps its color."))
	elseif d.colors.line == "type" then
		for _i, t in ipairs(settings.TYPES) do
			left[#left + 1] = ui.hbox({
				ui.text(t.code .. "  " .. tr(t.name), ui.WHITE, { width = 200 }),
				ui.colorPicker(settings.typeColor(d, t.code), function(hex)
					ctx.update(function(x) x.colors.types[t.code] = hex end)
				end, tr("Color of {type} lines", { type = tr(t.name) }), { t.color }),
			})
			left[#left + 1] = ui.gap(1, 4)
		end
	elseif d.colors.line == "cargo" then
		local rows = {}
		for _i, c in ipairs(facts.freightCargos()) do
			rows[#rows + 1] = ui.hbox({
				ui.text(c.name, ui.WHITE, { width = 200 }),
				ui.colorPicker(naming.cargoColor(d, c), function(hex)
					ctx.update(function(x) x.colors.cargos[c.key] = hex end)
				end, tr("Color of lines that carry {cargo}", { cargo = c.name })),
			})
			rows[#rows + 1] = ui.gap(1, 4)
		end
		left[#left + 1] = ui.small(tr("Passenger lines keep their role color."))
		left[#left + 1] = ui.gap(1, 6)
		left[#left + 1] = ui.scroll(ui.vbox(rows), 520, M.BODY_H - 160)
	else
		left[#left + 1] = ui.small(tr("Line colors stay as the game or you set them."))
	end

	local right = {
		ui.text(tr("Vehicle colors"), ui.AMBER),
		ui.gap(1, 6),
		ui.choices(translated(VEHICLE_CHOICES), d.colors.vehicle, function(v) ctx.update(function(x) x.colors.vehicle = v end) end, { width = 120 }),
		ui.gap(1, 12),
		ui.small(ui.wrap(tr("Colors change when you press Save, and on new lines after that."), 60)),
	}
	-- the buttons get the game's padding on top of their width: 4 x 136 is about 640 drawn
	return ui.block({ size = { M.WIDTH, M.BODY_H } }, ui.columns({
		ui.block({ size = { 690, M.BODY_H } }, ui.vbox(left)),
		ui.gap(24, 1),
		ui.block({ size = { 440, M.BODY_H } }, ui.vbox(right)),
	}))
end

return M
