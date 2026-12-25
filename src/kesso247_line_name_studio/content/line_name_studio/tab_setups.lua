--- The Setups tab: named copies of the settings (setups.lua). Load puts one into the window; like every other change
-- there, it reaches the lines with Save and rename all lines.
local MOD = "kesso247_line_name_studio"
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local setups = require(MOD .. "::/line_name_studio/setups.lua")
local list = require(MOD .. "::/line_name_studio/list_view.lua")

local tr = i18n.tr
local M = {}

local typed = "" -- the name for a new setup

function M.render(ctx)
	local d, confirm = ctx.d, ctx.st.confirm
	local default = setups.default()
	local function nameOf(s) return s.fixed and tr(setups.MODDER_NAME) or s.name end
	local function failed() ctx.note({ text = tr("Could not save your changes. See stdout.txt."), color = ui.RED }) end
	local function said(ok, message, s)
		if ok then ctx.note({ text = tr(message, { name = nameOf(s) }), color = ui.GREEN }) else failed() end
		ctx.redraw()
	end
	-- a button that asks for a second click; needed: only then
	local function twice(id, label, again, needed, run, opts)
		local sure = confirm:old() == id
		opts.primary = sure
		return ui.button(sure and again or label, function()
			if needed and not sure then confirm:set(id); return end
			confirm:set(false)
			run()
		end, opts)
	end

	local function load(s)
		return twice("load " .. s.id, tr("Load"), tr("Drop my changes"), ctx.unsaved, function()
			ctx.update(function(x)
				local new = setups.apply(x, s)
				for k in pairs(x) do x[k] = nil end
				for k, v in pairs(new) do x[k] = v end
			end)
			ctx.note({ text = tr("{name} is loaded. Your lines change when you press Save and rename all lines.", { name = nameOf(s) }), color = ui.GREEN })
		end, { width = 180, enabled = not setups.matches(d, s), tooltip = ctx.unsaved and tr("You have unsaved changes.") or nil })
	end
	local function overwrite(s)
		if s.fixed then return ui.small(tr("Part of the mod. To change it, load it and save it under another name."), ui.MUTED) end
		return twice("save " .. s.id, tr("Overwrite"), tr("Click again"), true, function()
			said(setups.overwrite(s, ctx.current()), "{name} now has the settings of this window.", s)
		end, { width = 130, enabled = not setups.matches(d, s), tooltip = tr("Puts the settings of this window into the setup.") })
	end
	local function delete(s)
		if s.fixed then return ui.gap(1, 1) end
		return twice("delete " .. s.id, tr("Delete"), tr("Click again"), true, function()
			said(setups.remove(s), "{name} is deleted. Your games keep their settings.", s)
		end, { width = 130 })
	end

	local function saveNew()
		local s = ctx.current()
		local name = setups.saveAs(typed, s, tr(setups.MODDER_NAME))
		if name then
			typed = ""
			ctx.note({ text = tr("{name} is saved. You can load it in every game.", { name = name }), color = ui.GREEN })
		else failed() end
		confirm:set(false)
		ctx.redraw()
	end

	local help = tr("A setup holds your patterns, roles, rules, short names, words, colors and switches. Every game can load it. Town short names stay in each game.")
	if d.auto.shared then
		help = help .. " " .. tr("Same settings in every game is on, so Save and rename all lines also gives the settings to your other games. For another setup in each game, turn it off on the Settings tab.")
	end
	return list.render(ctx.st, {
		items = setups.list(),
		columns = 1,
		help = ui.wrap(help, 150),
		tools = {
			ui.field(typed, function(v) typed = v; ctx.redraw() end, { width = 260, maxLength = setups.NAME, placeholder = tr("Name of the new setup"), live = true }),
			ui.button(tr("Save as a new setup"), saveNew, { width = 220, primary = true, enabled = typed:find("%S") ~= nil,
				tooltip = tr("Keeps the settings of this window, also changes you have not saved yet.") }),
			ui.button(tr("Open the folder"), function() if not setups.openFolder() then failed() end end, { width = 180,
				tooltip = ui.wrap(tr("Each setup is a file whose name starts with {prefix}. Send it to another player, or put one you got into this folder and open this tab again.", { prefix = setups.PREFIX }), 70) }),
		},
		fields = {
			{ label = tr("Setup"), space = 330, value = nameOf, cell = function(s)
				if s.fixed then return ui.text(nameOf(s), ui.WHITE, { width = 330 }) end
				return ui.hbox({ ui.field(s.name, function(v) if setups.rename(s, v) then ctx.redraw() end end, { width = 300, maxLength = setups.NAME }), ui.gap(24, 1) })
			end },
			list.cell(tr("For new games"), 180, function(s)
				return ui.block({ size = { 180, -1 } }, ui.toggle("", default == s.id, function(on)
					if not setups.setDefault(on and s.id or nil) then failed() end
					ctx.redraw()
				end, { tooltip = ui.wrap(tr("A game that is new to the mod starts with this setup. Same settings in every game is off there, so your other games keep theirs."), 70) }))
			end),
			list.cell(tr("In this window"), 220, function(s)
				return ui.block({ size = { 220, -1 } }, load(s))
			end),
			list.cell("", 160, function(s) return s.fixed and overwrite(s) or ui.block({ size = { 160, -1 } }, overwrite(s)) end),
			list.cell("", nil, delete),
		},
	})
end

return M
