--- The Line Name Studio window: four tabs (Line names, Vehicle names, Short names, Colors) over one
-- draft of the settings, and the footer with the switches and Save. Nothing changes in the game
-- until Save.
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
local tabNames = require(MOD .. "::/line_name_studio/tab_names.lua")
local tabShort = require(MOD .. "::/line_name_studio/tab_short.lua")
local tabColors = require(MOD .. "::/line_name_studio/tab_colors.lua")

local tr = i18n.tr
local studio = {}

studio.WINDOW_ID = "kesso247-lns-window"
local WIDTH = 1260
local COUNT_LIMIT = 600 -- lines counted for "Save and rename N lines"; more shows "N+"

local session = { open = false, nonce = 0 }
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
	session.open = false
	local windows = gameGlobals.getDefaultWindowApi()
	if windows then pcall(windows.removeAllWindows, Window) end
end

--- First Save in a game: lines whose name starts with a role code get that role and keep their color.
local function importRoles(s)
	local imported = 0
	for _i, e in ipairs(facts.lines() or {}) do
		if store.line(e) == nil then
			local f = naming.factsOf(e)
			local key = roles.fromName(facts.name(e), s.roles, f and f.kind)
			if key then
				store.setLine(e, { role = key, colorLock = true })
				imported = imported + 1
			end
		end
	end
	log.info("first save: " .. imported .. " line(s) took their role from their name")
end

local function save(draft, note, draftState)
	local first = not store.started()
	store.saveSettings(draft)
	draftState:set(settings.copy(store.settings()))
	if first then importRoles(store.settings()) end
	store.write()
	naming.clearCache()
	counted.draft = nil
	auto.renameAll(facts.lines() or {}, function(n)
		log.info("save done: " .. n .. " line(s) looked at")
	end)
	note:set({ text = tr("Saved. Renaming your lines, a few at a time."), color = ui.GREEN })
end

local TABS = {
	{ key = "lines", label = "Line names" },
	{ key = "vehicles", label = "Vehicle names" },
	{ key = "short", label = "Short names" },
	{ key = "colors", label = "Colors" },
}

local Content = react.RegisterRecipe("Kesso247LineNameStudioContent", function()
	-- hooks: always all of them, always in this order
	local tab = react.useState("lines")
	local draft = react.useState(settings.copy(store.settings()))
	local kind = react.useState("freight")
	local target = react.useState(nil)
	local sel = react.useState(1)
	local shortTab = react.useState("roles")
	local page = react.useState(1)
	local search = react.useState("")
	local note = react.useState(nil)
	local tick = react.useState(0)
	local steps = react.useRef and react.useRef(0) or nil

	if react.onStep and steps then
		react.onStep(function()
			local n = (steps:get() or 0) + 1
			steps:set(n)
			local done, total = auto.progress()
			if n % 20 == 0 and (total > 0 or tick:old() > 0) then
				tick:set(total > 0 and (tick:old() + 1) or 0)
			end
		end)
	end

	local ok, node = pcall(function()
		local lang = i18n.lang()
		local d = draft:old()
		local st = { kind = kind, target = target, sel = sel, shortTab = shortTab, page = page, search = search }
		local ctx = {
			d = d, lang = lang, st = st,
			update = function(fn)
				local copy = settings.copy(draft:old())
				fn(copy)
				draft:set(copy)
			end,
		}

		-- tabs
		local tabRow = {}
		for i, t in ipairs(TABS) do
			if i > 1 then tabRow[#tabRow + 1] = ui.gap(4, 1) end
			local selected = tab:old() == t.key
			tabRow[#tabRow + 1] = ui.button(ui.text(tr(t.label), selected and ui.WHITE or ui.MUTED), function()
				tab:set(t.key); sel:set(1)
			end, { class = selected and "lns-tab-on" or "lns-tab", width = 150 })
		end

		local body
		local which = tab:old()
		if which == "vehicles" then ctx.mode = "vehicle"; body = tabNames.render(ctx)
		elseif which == "short" then body = tabShort.render(ctx)
		elseif which == "colors" then body = tabColors.render(ctx)
		else ctx.mode = "line"; body = tabNames.render(ctx) end

		-- footer
		local done, total = auto.progress()
		local dirty = not settings.same(d, store.settings())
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
		local footer = ui.hbox({
			ui.toggle(tr("Name new lines by themselves"), d.auto.nameNew, function(on) ctx.update(function(x) x.auto.nameNew = on end) end,
				{ tooltip = tr("A line you build gets its role and name a moment later.") }),
			ui.gap(14, 1),
			ui.toggle(tr("Follow stop and cargo changes"), d.auto.follow, function(on) ctx.update(function(x) x.auto.follow = on end) end,
				{ tooltip = tr("A line gets a new name when its stops or its cargo change. Lines with Name locked keep theirs.") }),
			ui.gap(14, 1),
			ui.toggle(tr("Same settings in every game"), d.auto.shared, function(on) ctx.update(function(x) x.auto.shared = on end) end,
				{ tooltip = tr("Save also keeps these settings for your other games. Town short names stay in each game.") }),
			ui.gap(24, 1),
			ui.button(tr("Close"), close, { width = 110, tooltip = dirty and tr("Closes without saving your changes.") or nil }),
			ui.gap(8, 1),
			ui.button(saveLabel, function() save(d, note, draft) end,
				{ primary = true, width = 260, tooltip = saveTip, enabled = total == 0 and (dirty or n > 0 or not store.started()) }),
		})

		local rows = { ui.hbox(tabRow), ui.gap(1, 10) }
		rows[#rows + 1] = body
		rows[#rows + 1] = ui.gap(1, 12)
		local msg = note:old()
		if msg then
			rows[#rows + 1] = ui.text(msg.text, msg.color)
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
	if session.open then
		session.open = false
		pcall(windows.removeAllWindows, Window)
	end
	naming.clearCache()
	tabShort.clearTowns()
	counted.draft = nil
	store.data()
	session.nonce = session.nonce + 1
	windows.addSingletonWindow(Window, {})
	session.open = true
	log.info("window opened")
end

studio.Window = Window
return studio
