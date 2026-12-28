--- The Line Name Studio window: seven tabs (Line names, Vehicle names, Roles and names, Colors, Personal Setups, Tools, Options) over one
-- draft of the settings, and the footer with Save. Nothing changes in the game until Save and rename.
-- The draft outlives the window: right-click and Esc close it, and the next opening goes on from there.
-- Save without renaming keeps the draft in the save too (store.saveDraft).
--
-- GUI rules (from Seb's other mods): every hook first and in the same order on each render, then
-- pcall the rest and show a short error on failure, so an error never drops the game UI.
local MOD = "kesso247_line_name_studio"
local req = ug_require or require
local react = req("::/gui/main/react.lua")
local builtin = req("::/gui/main/builtin.lua")
local gameGlobals = req("::/gui/main/game_react_globals.tl")

local log = require(MOD .. "::/line_name_studio/log.lua")
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local roles = require(MOD .. "::/line_name_studio/roles.lua")
local settings = require(MOD .. "::/line_name_studio/settings.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")
local auto = require(MOD .. "::/line_name_studio/auto.lua")
local undo = require(MOD .. "::/line_name_studio/undo.lua")
local tabNames = require(MOD .. "::/line_name_studio/tab_names.lua")
local tabShort = require(MOD .. "::/line_name_studio/tab_short.lua")
local tabColors = require(MOD .. "::/line_name_studio/tab_colors.lua")
local tabSetups = require(MOD .. "::/line_name_studio/tab_setups.lua")
local changesView = require(MOD .. "::/line_name_studio/changes_view.lua")
local tabSettings = require(MOD .. "::/line_name_studio/tab_settings.lua")
local text = require(MOD .. "::/line_name_studio/text.lua")
local client = require(MOD .. "::/line_name_studio/k247_client.lua")

local tr = i18n.tr
local studio = {}

studio.WINDOW_ID = "kesso247-lns-window"
local WIDTH = 1260
local BODY_W = 1248 -- where the Line names tab's columns end; the footer ends there too
local COUNT_LIMIT = 600 -- lines counted for "Save and rename N lines"; more shows "N+"

-- draft: the player's edits that no save button has taken yet, nil when there are none
local session = { open = false, nonce = 0, draft = nil }

-- a switch set in K247 Control Panel also goes into the edits, so a later Save doesn't turn it back
store.onSwitch = function(section, key, on)
	if session.draft then
		local copy = settings.copy(session.draft)
		copy[section][key] = on
		session.draft = copy
	end
end

-- so does a block added in the line window
store.onBegin = function(drop)
	if drop then session.draft = nil end
	return session.draft ~= nil and not settings.same(session.draft, store.draft() or store.settings())
end
store.onEdit = function(fn)
	if session.draft then
		local copy = settings.copy(session.draft)
		fn(copy)
		session.draft = copy
	end
	store.switches = store.switches + 1 -- an open window shows it
end

local Window

-- the count of lines a Save renames, worked out once per draft
local counted = { draft = nil, version = -1, n = 0, more = false }
local function changes(draft, lang, busy)
	if not busy and (counted.draft ~= draft or counted.version ~= store.version) then
		counted.version = store.version
		local ok, n, more = pcall(naming.countChanges, draft, lang, COUNT_LIMIT)
		counted.draft, counted.n, counted.more = draft, ok and n or 0, ok and more or false
		if not ok then log.once("could not count the lines to rename: " .. tostring(n)) end
	end
	return counted.n, counted.more
end

local function close()
	if not session.open then return end -- removing the window calls onClose again
	ui.commitTyping()
	session.open = false
	local windows = gameGlobals.getDefaultWindowApi()
	if windows then pcall(windows.removeAllWindows, Window) end
end

--- First Save in a game: lines whose name starts with a role code get that role.
local function importRoles(s)
	local imported = 0
	for _i, e in ipairs(facts.lines() or {}) do
		local rec = store.line(e)
		if rec == nil or rec.role == nil then
			local f = naming.factsOf(e)
			local key = roles.fromName(facts.name(e), s.roles, f and f.kind, s.ownRoles)
			if key then
				rec = rec or {}
				rec.role = key
				store.setLine(e, rec)
				imported = imported + 1
			end
		end
	end
	log.info("first save: " .. imported .. " line(s) took their role from their name")
end

local function save(draft, note, draftState, repick)
	local first = not store.started()
	local was = undo.capture()
	store.saveSettings(draft)
	session.draft = nil
	draftState:set(settings.copy(store.settings()))
	if first and not repick then importRoles(store.settings()) end
	store.write()
	naming.clearCache()
	counted.draft = nil
	auto.renameAll(facts.lines() or {}, function(n)
		log.info("save done: " .. n .. " line(s) looked at")
	end, was, repick)
	note:set({ text = tr("Saved. Renaming your lines, a few at a time."), color = ui.GREEN })
end

--- Takes the last rename back. Its settings stay in the window as edits, unless there are other edits already.
local function undoRename(note, draftState)
	local undone = auto.undoLast()
	if session.draft == nil and store.draft() == nil then session.draft = undone end
	draftState:set(settings.copy(session.draft or store.draft() or store.settings()))
	counted.draft = nil
	note:set({ text = tr("Undoing the last rename, a few lines at a time."), color = ui.GREEN })
end

--- Keeps the draft in the save; lines and the settings they follow stay as they are.
local function saveOnly(draft, note, draftState)
	if not store.saveDraft(draft) then
		note:set({ text = tr("Could not save your changes. See stdout.txt."), color = ui.RED })
		return
	end
	session.draft = nil
	draftState:set(settings.copy(store.draft() or store.settings()))
	note:set(nil)
	log.info("settings saved without renaming")
end

--- Back to the settings the lines use now.
local function discard(note, draftState)
	if store.draft() and not store.saveDraft(nil) then
		note:set({ text = tr("Could not save your changes. See stdout.txt."), color = ui.RED })
		return
	end
	session.draft = nil
	draftState:set(settings.copy(store.settings()))
	note:set(nil)
end

local TABS = {
	{ key = "lines", label = "Line names" },
	{ key = "vehicles", label = "Vehicle names" },
	{ key = "short", label = "Roles and names" },
	{ key = "colors", label = "Colors" },
	{ key = "setups", label = "Personal Setups" },
	{ key = "tools", label = "Tools" },
	{ key = "options", label = "Options" },
}
local TAB_GAP, SAVE_GAP, SAVE_W = 4, 8, 205
local ICON_WINDOW = MOD .. "::/line_name_studio/new_window.tga"

-- the tabs fill the row up to the save button; a longer label gets a wider tab
local function tabWidths(panel)
	local need, sum = {}, 0
	for i, t in ipairs(TABS) do
		need[i] = text.width(tr(t.label)) * 7.5 + (panel and t.key == "options" and 20 or 0)
		sum = sum + need[i]
	end
	local room = BODY_W - SAVE_GAP - SAVE_W - ui.BUTTON_EXTRA - #TABS * ui.BUTTON_EXTRA - (#TABS - 1) * TAB_GAP
	local spare = math.max(0, (room - sum) / #TABS)
	for i, w in ipairs(need) do need[i] = math.floor(w + spare) end
	return need
end

local Content = react.RegisterRecipe("Kesso247LineNameStudioContent", function()
	-- hooks: always all of them, always in this order
	local tab = react.useState("lines")
	local draft = react.useState(settings.copy(session.draft or store.draft() or store.settings()))
	local kind = react.useState("pax")
	local target = react.useState(nil)
	local sel = react.useState(1)
	local shortTab = react.useState("roles")
	local page = react.useState(1)
	local search = react.useState("")
	local note = react.useState(nil)
	local tick = react.useState(0)
	local confirm = react.useState(false)
	local confirmDiscard = react.useState(false)
	local how = react.useState(false) -- Roles and names, Roles: how the mod picks a role
	local steps = react.useRef and react.useRef(0) or nil
	local busy = react.useRef and react.useRef(false) or nil -- the window shows "Renaming ..."
	local rule = react.useState(1) -- Roles and names, Rules: the rule being edited
	local repick = react.useState(false) -- Roles and names, Rules: { off } while the list of lines that get another role shows
	local switches = react.useState(store.switches) -- the switches of K247 Control Panel this window has

	local locks = react.useState(nil) -- Tools, Locks: the list of locked lines (naming.locked), as it was when it opened
	local shown = react.useState(nil) -- what the last rename changed (changes_view.lua), nil while the list is closed

	if react.onStep and steps then
		react.onStep(function()
			local n = (steps:get() or 0) + 1
			steps:set(n)
			if switches:old() ~= store.switches then
				switches:set(store.switches)
				draft:set(settings.copy(session.draft or store.draft() or store.settings()))
			end
			local done, total = auto.progress()
			if total > 0 then
				if n % 20 == 0 then tick:set(tick:old() + 1) end
			elseif busy:get() then
				-- a few lines are done within one step: without this the button stays at "Renaming 0 of 3"
				busy:set(false)
				if auto.what() == "undo" then
					note:set({ text = tr("Undone. Names that changed back: {n}.", { n = auto.renamed() }), color = ui.GREEN })
				else
					note:set({ text = tr("Done. New names: {n}.", { n = auto.renamed() }), color = ui.GREEN, undo = true })
				end
				tick:set(tick:old() + 1)
			end
		end)
	end

	local ok, node = pcall(function()
		local lang = i18n.lang()
		local d = draft:old()
		-- a role of the player's own can be gone (removed, discarded, undone)
		local known = { old = function() return roles.get(target:old(), d.ownRoles) and target:old() or nil end, set = function(_s, v) target:set(v) end }
		-- the list of changes closes when another rename takes the place of the one it shows: Undo would not fit it
		local view = shown:old()
		if view and view.step ~= store.data().undo then view = nil end
		local st = { kind = kind, target = known, rule = rule, repick = repick, sel = sel, shortTab = shortTab, page = page, search = search, confirm = confirm, how = how, locks = locks, changes = shown }
		local ctx = {
			d = d, lang = lang, st = st,
			note = function(m) note:set(m) end,
			repick = function(picked)
				ui.commitTyping()
				shown:set(nil)
				save(session.draft or draft:old(), note, draft, picked)
			end,
			showLocks = function()
				page:set(1); search:set(""); repick:set(false); confirm:set(false)
				locks:set(naming.locked())
				shown:set(nil)
				tab:set("tools")
			end,
			showChanges = function()
				ui.commitTyping()
				page:set(1); search:set(""); repick:set(false); confirm:set(false); confirmDiscard:set(false)
				locks:set(nil)
				shown:set({ items = undo.changes(), step = store.data().undo, from = tab:old() })
				tab:set("tools")
			end,
			hideChanges = function()
				local s = shown:old()
				page:set(1); search:set("")
				shown:set(nil)
				if s and s.from then tab:set(s.from) end
			end,
			unsaved = not settings.same(d, store.draft() or store.settings()),
			current = function() ui.commitTyping(); return session.draft or draft:old() end,
			redraw = function() tick:set(tick:old() + 1) end,
			undo = function() undoRename(note, draft) end,
			update = function(fn)
				local copy = settings.copy(session.draft or draft:old())
				fn(copy)
				-- kept first: a field can hand in its text while the window is already closing
				session.draft = copy
				draft:set(copy)
				confirmDiscard:set(false)
				repick:set(false)
			end,
		}

		-- tabs
		local tabRow = {}
		local panel = client.ready()
		local widths = tabWidths(panel)
		for i, t in ipairs(TABS) do
			if i > 1 then tabRow[#tabRow + 1] = ui.gap(TAB_GAP, 1) end
			local opens = panel and t.key == "options" -- the switches are in K247 Control Panel: not twice
			local selected = tab:old() == t.key
			tabRow[#tabRow + 1] = ui.button(ui.text(tr(t.label), selected and ui.WHITE or ui.MUTED), function()
				if opens then
					if client.open() then return end
					log.info("K247 Control Panel did not open; the switches show here")
				end
				tab:set(t.key); sel:set(1); confirm:set(false); confirmDiscard:set(false); repick:set(false)
				locks:set(nil); shown:set(nil); page:set(1); search:set("")
				tabSetups.reset()
			end, { class = selected and "lns-tab-on" or "lns-tab", width = widths[i],
				icon = opens and ICON_WINDOW or nil, iconColor = selected and ui.WHITE or ui.MUTED,
				tooltip = opens and tr("Open these switches in K247 Control Panel. There they take effect at once.") or nil })
		end

		local body
		local which = tab:old()
		if which ~= "setups" then -- there the tab has the button itself
			tabRow[#tabRow + 1] = ui.gap(SAVE_GAP, 1)
			tabRow[#tabRow + 1] = ui.button(tr("Save as a new setup"), function()
				ui.commitTyping()
				tab:set("setups"); sel:set(1); confirm:set(false); confirmDiscard:set(false); repick:set(false)
				locks:set(nil); shown:set(nil); page:set(1); search:set("")
				tabSetups.reset(); tabSetups.begin()
			end, { width = SAVE_W, tooltip = tabSetups.saveTip() })
		end
		if which == "vehicles" then ctx.mode = "vehicle"; body = tabNames.render(ctx)
		elseif which == "short" then body = tabShort.render(ctx)
		elseif which == "colors" then body = tabColors.render(ctx)
		elseif which == "setups" then body = ui.scroll(tabSetups.render(ctx), tabSettings.WIDTH, tabSettings.BODY_H)
		elseif which == "tools" then body = view and changesView.render(ctx) or tabSettings.tools(ctx)
		elseif which == "options" then body = tabSettings.options(ctx)
		else ctx.mode = "line"; body = tabNames.render(ctx) end

		-- footer
		local done, total = auto.progress()
		if busy and total > 0 then busy:set(true) end
		local dirty = not settings.same(d, store.settings())
		local unsaved = ctx.unsaved
		local n, more = changes(d, lang, total > 0)
		local saveLabel
		if total > 0 then
			saveLabel = tr("Renaming {done} of {total}", { done = done, total = total })
		elseif n == 0 and not dirty and store.started() then
			saveLabel = tr("Nothing to save")
		else
			saveLabel = tr("Save and rename all lines")
		end
		-- Save always goes through every line at once; the count says how many get a new name
		local saveTip = tr("Goes through all your lines at once: {n} get a new name, the others already match. Lines with Name locked keep theirs.",
			{ n = tostring(n) .. (more and "+" or "") })
		local status, lockButton = "", nil
		if unsaved then status = tr("You have unsaved changes.")
		elseif dirty then status = tr("Saved. Your lines still use the settings from before.")
		else
			local locked = naming.lockCounts()
			if locked > 0 and not locks:old() then
				lockButton = ui.button(tr("Locked names: {n}. Show them", { n = locked }), ctx.showLocks, { icon = ui.ICON_LOCK })
			end
		end
		local sure = confirmDiscard:old()
		local canDiscard = dirty or unsaved
		-- the save buttons take session.draft: a click on them first makes a field hand in its text
		local statusW = BODY_W - (180 + 110 + 200 + 260) - 4 * ui.BUTTON_EXTRA - 3 * 8
		local footer = ui.hbox({
			lockButton and ui.block({ size = { statusW, -1 } }, lockButton) or ui.text(status, ui.AMBER, { width = statusW }),
			canDiscard and ui.button(sure and tr("Click again to discard") or tr("Discard changes"), function()
				ui.commitTyping()
				confirmDiscard:set(not sure)
				if sure then discard(note, draft) end
			end, { width = 180, tooltip = tr("Goes back to the settings your lines use now.") }) or ui.gap(180 + ui.BUTTON_EXTRA, 1),
			ui.gap(8, 1),
			ui.button(tr("Close"), close, { width = 110,
				tooltip = unsaved and tr("Your changes stay in this window until you leave the game. Save without renaming keeps them in your save.") or nil }),
			ui.gap(8, 1),
			ui.button(tr("Save without renaming"), function() ui.commitTyping(); confirmDiscard:set(false); saveOnly(session.draft or d, note, draft) end, { width = 200, enabled = unsaved,
				tooltip = tr("Keeps your changes for later, the next time you save the game too. No line changes, and new lines still use the settings from before.") }),
			ui.gap(8, 1),
			ui.button(saveLabel, function() ui.commitTyping(); confirmDiscard:set(false); shown:set(nil); save(session.draft or d, note, draft) end,
				{ primary = true, width = 260, tooltip = saveTip, enabled = total == 0 and (dirty or n > 0 or not store.started()) }),
		})

		local rows = { ui.hbox(tabRow), ui.gap(1, 10) }
		rows[#rows + 1] = body
		rows[#rows + 1] = ui.gap(1, 12)
		local msg = note:old()
		if msg and not (view and msg.undo) then -- the list has its own Undo
			local line = ui.text(msg.text, msg.color)
			if msg.undo and undo.fresh and undo.available() and total == 0 then
				line = ui.hbox({ line, ui.gap(12, 1), ui.button(tr("Show changes"), ctx.showChanges, { enabled = undo.available() > 0, tooltip = changesView.tip() }),
					ui.gap(8, 1), ui.button(tr("Undo"), ctx.undo, { tooltip = ui.wrap(undo.help(), 80) }) })
			end
			rows[#rows + 1] = line
			rows[#rows + 1] = ui.gap(1, 6)
		end
		rows[#rows + 1] = footer
		return ui.blockOf({ size = { WIDTH + 24, -1 }, padding = { 10, 12, 12, 12 } }, rows, true)
	end)
	-- a recipe must return a layout; blockOf() is a Component
	if ok then return ui.hbox({ node }) end
	log.info("window failed: " .. tostring(node))
	return ui.vbox({ ui.text(tr("Line Name Studio hit an error. See stdout.txt."), ui.RED), ui.text(ui.wrap(tostring(node), 100), ui.MUTED) })
end)

Window = react.RegisterWrapperRecipe("Kesso247LineNameStudioWindow", builtin.Window, function()
	return builtin.Window{
		id = studio.WINDOW_ID,
		title = tr("Line Name Studio"),
		closable = true,
		movable = true,
		pinnable = true,
		initialX = 0.5,
		initialY = 0.5,
		onClose = close,
		content = builtin.BoxLayout{
			orientation = builtin.type.Orientation.Vertical,
			meta = { localKey = "kesso247-lns-" .. tostring(session.nonce) },
			children = { Content({}) },
		},
	}
end)

--- Opens the window (again, fresh, when it is open).
function studio.open()
	local windows = gameGlobals.getDefaultWindowApi()
	if not windows then
		log.info("no window api: can't open the window")
		return
	end
	ui.commitTyping()
	if session.open then
		session.open = false
		pcall(windows.removeAllWindows, Window)
	end
	naming.clearCache()
	tabShort.clearTowns()
	tabSetups.reset()
	counted.draft = nil
	store.data()
	session.nonce = session.nonce + 1
	windows.addSingletonWindow(Window, {})
	session.open = true
	log.info("window opened")
end

studio.Window = Window
return studio
