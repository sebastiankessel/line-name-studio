--- The Setups tab: named copies of the settings (setups.lua). Load puts one into the window; like every other change
-- there, it reaches the lines with Save and rename all lines.
local MOD = "kesso247_line_name_studio"
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local setups = require(MOD .. "::/line_name_studio/setups.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local list = require(MOD .. "::/line_name_studio/list_view.lua")

local tr = i18n.tr
local M = {}

local typed = "" -- the name for a new setup
local seen = nil -- { list, default } as last read from the folder: a render must not read files

--- Reads the folder again at the next render: the window calls it when the tab or the window opens.
function M.refresh() seen = nil end

function M.render(ctx)
	local d, confirm = ctx.d, ctx.st.confirm
	if seen == nil then seen = { list = setups.list(), default = setups.default() } end
	local shown = seen
	local default = shown.default
	local function nameOf(s) return s.fixed and tr("Modder's choice") or s.name end
	local function failed() ctx.note({ text = tr("Could not save your changes. See stdout.txt."), color = ui.RED }) end
	local function said(ok, message)
		M.refresh()
		if ok then ctx.note({ text = message, color = ui.GREEN }) else failed() end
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

	-- a load takes the place of unsaved changes, and of those kept with Save without renaming, unless a setup has just
	-- these settings
	local same, kept = {}, false
	for _i, s in ipairs(shown.list) do
		same[s.id] = setups.matches(d, s)
		kept = kept or same[s.id]
	end
	local risky = not kept and (ctx.unsaved or store.draft() ~= nil)

	local function load(s)
		if same[s.id] then return ui.text(tr("Loaded"), ui.GREEN) end
		return twice("load " .. s.id, tr("Load"), tr("Drop my changes"), risky, function()
			ctx.update(function(x)
				local new = setups.apply(x, s)
				for k in pairs(x) do x[k] = nil end
				for k, v in pairs(new) do x[k] = v end
			end)
			ctx.note({ text = tr("{name} is loaded. Your lines change when you press Save and rename all lines.", { name = nameOf(s) }), color = ui.GREEN })
		end, { width = 180, tooltip = risky and tr("You have unsaved changes.") or nil })
	end
	local function overwrite(s)
		if s.fixed then return ui.small(ui.wrap(tr("Part of the mod. To change it, load it and save it under another name."), 60), ui.MUTED) end
		return twice("save " .. s.id, tr("Overwrite"), tr("Click again"), true, function()
			said(setups.overwrite(s, ctx.current()), tr("{name} now has the settings of this window.", { name = nameOf(s) }))
		end, { width = 130, enabled = not same[s.id], tooltip = tr("Puts the settings of this window into the setup.") })
	end
	local function delete(s)
		if s.fixed then return ui.gap(1, 1) end
		return twice("delete " .. s.id, tr("Delete"), tr("Click again"), true, function()
			said(setups.remove(s), tr("{name} is deleted. Your games keep their settings.", { name = nameOf(s) }))
		end, { width = 130 })
	end

	local function saveNew()
		local s = ctx.current()
		local name = setups.saveAs(typed, s, tr("Modder's choice"))
		if name then
			typed = ""
			ctx.note({ text = tr("{name} is saved. You can load it in every game.", { name = name }), color = ui.GREEN })
		else failed() end
		M.refresh()
		confirm:set(false)
		ctx.redraw()
	end

	local help = tr("A setup holds your patterns, roles, rules, short names, words, colors and switches. Every game can load it. Town short names stay in each game.")
	if d.auto.shared then
		help = help .. " " .. tr("Same settings in every game is on, so Save and rename all lines also gives the settings to your other games. For another setup in each game, turn it off on the Settings tab.")
	end
	return list.render(ctx.st, {
		items = shown.list,
		key = function(s) return s.id end, -- a new name moves a setup in the list
		columns = 1,
		help = ui.wrap(help, 150),
		tools = {
			ui.field(typed, function(v) typed = v; ctx.redraw() end, { width = 260, maxLength = setups.NAME, placeholder = tr("Name of the new setup"), live = true }),
			ui.button(tr("Save as a new setup"), saveNew, { width = 220, primary = true, enabled = typed:find("%S") ~= nil,
				tooltip = tr("Keeps the settings of this window, also changes you have not saved yet.") }),
			ui.button(tr("Open the folder"), function() if not setups.openFolder() then failed() end end, { width = 180,
				tooltip = ui.wrap(tr("Each setup is a file whose name starts with {prefix}. Send it to another player, or put one you got into this folder and open this tab again.", { prefix = setups.PREFIX })
					.. " " .. tr("Only add files from people you trust."), 70) }),
		},
		fields = {
			{ label = tr("Setup"), space = 330, value = nameOf, cell = function(s)
				if s.fixed then return ui.text(nameOf(s), ui.WHITE, { width = 330 }) end
				return ui.hbox({ ui.field(s.name, function(v)
					if not setups.rename(s, v, tr("Modder's choice")) then failed() end
					M.refresh()
					ctx.redraw()
				end, { width = 300, maxLength = setups.NAME }), ui.gap(24, 1) })
			end },
			list.cell(tr("For new games"), 180, function(s)
				return ui.block({ size = { 180, -1 } }, ui.toggle("", default == s.id, function(on)
					if not setups.setDefault(on and s.id or nil) then failed() end
					M.refresh()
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
