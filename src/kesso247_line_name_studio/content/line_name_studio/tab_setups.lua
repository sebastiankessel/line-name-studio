--- The Personal Setups tab: named copies of the settings (setups.lua). Load puts one into the window; like every other change
-- there, it reaches the lines with Save and rename all lines.
local MOD = "kesso247_line_name_studio"
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local setups = require(MOD .. "::/line_name_studio/setups.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local list = require(MOD .. "::/line_name_studio/list_view.lua")

local tr = i18n.tr
local M = {}

local typed = nil -- the name for a new setup, while the tab asks for it
local seen = nil -- { list, default } as last read from the folder: a render must not read files

--- Reads the folder again at the next render.
function M.refresh() seen = nil end

--- The same, and no longer asks for a name.
function M.reset() typed = nil; M.refresh() end

--- Asks for the name of a new setup, with one filled in.
function M.begin() typed = setups.suggest(tr("My setup"), tr("Kesso's choice")) end

function M.saveTip() return tr("Keeps the settings of this window, also changes you have not saved yet.") end

function M.render(ctx)
	local d, confirm = ctx.d, ctx.st.confirm
	if seen == nil then seen = { list = setups.list(), default = setups.default(), others = store.others() } end
	local shown = seen
	local default = shown.default
	-- what the other games share, while this game keeps its settings to itself: loading it joins them
	local others = shown.others and not d.auto.shared and { id = "shared", fixed = true, shared = true, v = tonumber(shown.others.v) or 1, settings = shown.others.settings } or nil
	local items = {}
	for i, s in ipairs(shown.list) do
		items[#items + 1] = s
		if i == 1 then items[#items + 1] = others end
	end
	local function nameOf(s) return s.shared and tr("Settings of my other games") or s.fixed and tr("Kesso's choice") or s.name end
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
	kept = kept or others ~= nil and setups.matches(d, others)
	local plain = setups.matches(d, setups.NONE) -- the mod's defaults: nothing to lose, nothing to go back from
	local risky = not kept and not plain and (ctx.unsaved or store.draft() ~= nil)

	local tip = risky and tr("You have unsaved changes.") or nil
	if d.auto.shared then
		tip = ui.wrap((tip and tip .. " " or "") .. tr("Same settings in every game is on, so Save and rename all lines also gives the settings to your other games. For another setup in each game, turn it off on the Options tab."), 70)
	end

	local function put(s)
		ctx.update(function(x)
			local new = setups.apply(x, s)
			for k in pairs(x) do x[k] = nil end
			for k, v in pairs(new) do x[k] = v end
			if s.shared then x.auto.shared = true end
		end)
	end
	local function load(s)
		if same[s.id] then return ui.text(tr("Loaded"), ui.GREEN) end
		return twice("load " .. s.id, tr("Load"), tr("Drop my changes"), risky, function()
			put(s)
			ctx.note({ text = s.shared and tr("This game has the settings of your other games. Your lines change when you press Save and rename all lines.")
				or tr("{name} is loaded. Your lines change when you press Save and rename all lines.", { name = nameOf(s) }), color = ui.GREEN })
		end, { width = 180, tooltip = tip })
	end
	local function overwrite(s)
		if s.shared then return ui.small(ui.wrap(tr("Loading them also turns on Same settings in every game."), 60), ui.MUTED) end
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
		local name = setups.saveAs(typed, s, tr("Kesso's choice"))
		if name then
			typed = nil
			ctx.note({ text = tr("{name} is saved. You can load it in every game.", { name = name }), color = ui.GREEN })
		else failed() end
		M.refresh()
		confirm:set(false)
		ctx.redraw()
	end

	-- one button; it asks for the name, with one filled in, so a second click is enough
	local tools
	if typed then
		tools = {
			ui.field(typed, function(v) typed = v; ctx.redraw() end, { width = 300, maxLength = setups.NAME, placeholder = tr("Name of the new setup"), live = true }),
			ui.button(tr("Save"), saveNew, { width = 130, primary = true, enabled = typed:find("%S") ~= nil }),
			ui.button(tr("Cancel"), function() typed = nil; ctx.redraw() end, { width = 110 }),
		}
	else
		local current = plain and tr("Your current settings are the default settings.") or tr("Your current settings are not saved as a setup.")
		for _i, s in ipairs(shown.list) do
			if same[s.id] then current = tr("Your current settings are the setup {name}.", { name = nameOf(s) }); break end
		end
		tools = {
			ui.button(tr("Save as a new setup"), function() M.begin(); ctx.redraw() end, { width = 220, primary = true, tooltip = M.saveTip() }),
			-- a loaded setup is taken off here; it also works after the player changed something in it
			twice("defaults", tr("Back to the default settings"), tr("Drop my changes"), risky, function()
				put(setups.NONE)
				ctx.note({ text = tr("The default settings are back. Your lines change when you press Save and rename all lines."), color = ui.GREEN })
			end, { width = 280, enabled = not plain, tooltip = ui.wrap(tr("Takes a loaded setup off. The setup stays in the list.") .. (tip and " " .. tip:gsub("\n", " ") or ""), 70) }),
			ui.text(current, (kept or plain) and ui.MUTED or ui.AMBER),
		}
	end
	return list.render(ctx.st, {
		items = items,
		key = function(s) return s.id end, -- a new name moves a setup in the list
		columns = 1,
		search = #items > list.ROWS,
		help = ui.wrap(tr("A setup holds your patterns, roles, rules, short names, words, colors and switches. Every game can load it. Town short names stay in each game."), 150),
		tools = tools,
		fields = {
			{ label = tr("Setup"), space = 330, value = nameOf, cell = function(s)
				if s.fixed then return ui.text(nameOf(s), ui.WHITE, { width = 330 }) end
				return ui.hbox({ ui.field(s.name, function(v)
					if not setups.rename(s, v, tr("Kesso's choice")) then failed() end
					M.refresh()
					ctx.redraw()
				end, { width = 300, maxLength = setups.NAME }), ui.gap(24, 1) })
			end },
			list.cell(tr("For new games"), 180, function(s)
				if s.shared then return ui.gap(180, 1) end
				return ui.block({ size = { 180, -1 } }, ui.toggle("", default == s.id, function(on)
					if not setups.setDefault(on and s.id or nil) then failed() end
					M.refresh()
					ctx.redraw()
				end, { tooltip = ui.wrap(tr("A game that is new to the mod starts with this setup. Same settings in every game is off there, so your other games keep theirs."), 70) }))
			end),
			list.cell("", 220, function(s)
				return ui.block({ size = { 220, -1 } }, load(s))
			end),
			list.cell("", 160, function(s) return s.fixed and overwrite(s) or ui.block({ size = { 160, -1 } }, overwrite(s)) end),
			list.cell("", nil, delete),
		},
	})
end

return M
