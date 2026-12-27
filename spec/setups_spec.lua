-- Version 2.2: saved setups, Kesso's choice, the setup for new games, and the Personal Setups tab.
local mock = require("mock_game")

local DIR = "mod_presets/"
local function modules()
	local m = {}
	for _i, n in ipairs({ "setups", "store", "settings", "studio", "text", "roles" }) do m[n] = require(MOD_ID .. "::/line_name_studio/" .. n .. ".lua") end
	return m
end
local function load() mock.reset(); return modules() end
-- another game of the same player: the folder stays, the save is new
local function newGame()
	local files = mock.world.userdata
	mock.reset()
	mock.world.userdata = files
	return modules()
end
local function names(m)
	local out = {}
	for _i, s in ipairs(m.setups.list()) do out[#out + 1] = s.name or "*" end
	return table.concat(out, ", ")
end
local function byName(m, name)
	for _i, s in ipairs(m.setups.list()) do if s.name == name then return s end end
end
local function edited(m, limit)
	local s = m.settings.copy(m.store.settings())
	s.limit = limit
	return s
end

describe("setups", function()
	it("keep several copies by name, and give one back", function()
		local m = load()
		assert.equal("*", names(m))
		assert.equal("Zebra", m.setups.saveAs("  Zebra ", edited(m, 40)))
		assert.equal("Ábaco", m.setups.saveAs("Ábaco", edited(m, 50)))
		assert.equal("*, Ábaco, Zebra", names(m))
		assert.truthy(mock.world.userdata[DIR .. "kesso247_names_abaco"])
		assert.equal(40, m.setups.apply(m.store.settings(), byName(m, "Zebra")).limit)
		assert.is_true(m.setups.matches(edited(m, 40), byName(m, "Zebra")))
		assert.is_false(m.setups.matches(edited(m, 41), byName(m, "Zebra")))
	end)
	it("leave the town names and the sharing switch of the game alone", function()
		local m = load()
		local s = edited(m, 40)
		s.towns = { ["100"] = { short = "Other" } }
		s.auto.shared = true
		m.setups.saveAs("A", s)
		assert.is_nil(byName(m, "A").settings.towns)
		local here = edited(m, 60)
		here.towns = { ["100"] = { short = "Mine" } }
		here.auto.shared = false
		local got = m.setups.apply(here, byName(m, "A"))
		assert.equal("Mine", got.towns["100"].short)
		assert.is_false(got.auto.shared)
		assert.equal(40, got.limit)
	end)
	it("never write over another one, and keep names within the limit", function()
		local m = load()
		assert.equal("A", m.setups.saveAs("A", edited(m, 40)))
		assert.equal("a 2", m.setups.saveAs("a", edited(m, 50)))
		assert.equal("Kesso's choice 2", m.setups.saveAs("Kesso's choice", edited(m, 50)))
		assert.equal("Auswahl 2", m.setups.saveAs("Auswahl", edited(m, 50), "Auswahl"))
		assert.equal(40, byName(m, "A").settings.limit)
		local long = ("x"):rep(60)
		assert.equal(("x"):rep(40), m.setups.saveAs(long, edited(m, 50)))
		assert.equal(("x"):rep(38) .. " 2", m.setups.saveAs(long, edited(m, 50)))
		assert.is_nil(m.setups.saveAs("  ", edited(m, 50)))
		-- names without a Latin letter get a file too
		assert.equal("我的", m.setups.saveAs("我的", edited(m, 50)))
		assert.equal("你的", m.setups.saveAs("你的", edited(m, 50)))
		assert.truthy(byName(m, "我的") and byName(m, "你的"))
	end)
	it("can be overwritten, renamed and deleted", function()
		local m = load()
		m.setups.saveAs("A", edited(m, 40)); m.setups.saveAs("B", edited(m, 50))
		assert.is_true(m.setups.overwrite(byName(m, "A"), edited(m, 70)))
		assert.equal(70, byName(m, "A").settings.limit)
		assert.is_true(m.setups.rename(byName(m, "A"), "B"))
		assert.equal("*, B, B 2", names(m))
		assert.is_true(m.setups.rename(byName(m, "B 2"), " "))
		assert.is_true(m.setups.remove(byName(m, "B")))
		assert.equal("*, B 2", names(m))
	end)
	it("keep a name that changed after the window was drawn", function()
		local m = load()
		m.setups.saveAs("A", edited(m, 40))
		local old = byName(m, "A")
		m.setups.rename(old, "B")
		m.setups.overwrite(old, edited(m, 70))
		assert.equal(70, byName(m, "B").settings.limit)
		assert.is_nil(byName(m, "A"))
	end)
	it("are not written while the game can't list the files: one could be written over", function()
		local m = load()
		m.setups.saveAs("A", edited(m, 40))
		local list = app.getAllUserdata
		app.getAllUserdata = function() error("no") end -- luacheck: ignore 122
		assert.is_nil(m.setups.saveAs("A", edited(m, 50)))
		app.getAllUserdata = list -- luacheck: ignore 122
		assert.equal(40, byName(m, "A").settings.limit)
	end)
	it("skip files that are no setups, or broken", function()
		local m = load()
		local u = mock.world.userdata
		u[DIR .. "Default.preset"] = { mods = {} }
		u[DIR .. "kesso247_names_text"] = "text"
		u[DIR .. "kesso247_names_empty"] = {}
		u[DIR .. "kesso247_names_odd"] = { v = "x", name = 7, settings = { patterns = 3, rules = { 1, { when = 2 } }, ownRoles = { "x", {} }, words = { 1 }, limit = {} } }
		m.setups.list()
		for _i, s in ipairs(m.setups.list()) do m.setups.apply(m.store.settings(), s) end
		assert.is_nil(names(m):find("text", 1, true))
		assert.is_nil(names(m):find("empty", 1, true))
	end)
	it("upgrade the rules of an older version", function()
		local m = load()
		mock.world.userdata[DIR .. "kesso247_names_old"] = { v = 1, name = "Old", settings = { rules = { { to = "EX", when = { { k = "type", v = "TM" } } } } } }
		assert.equal("TM+LR", m.setups.apply(m.store.settings(), byName(m, "Old")).rules[1].when[1].v)
	end)
	it("survive a folder the game can't read or write", function()
		local m = load()
		app.getAllUserdata = function() error("no") end -- luacheck: ignore 122
		app.saveUserdata = function() error("no") end -- luacheck: ignore 122
		assert.equal("*", names(m))
		assert.is_nil(m.setups.saveAs("A", edited(m, 40)))
		assert.is_nil(m.setups.start())
	end)
end)

describe("Kesso's choice", function()
	it("has the subway role with its rule, and nothing in it is dropped when it is read", function()
		local m = load()
		local modder = m.setups.list()[1]
		assert.is_true(modder.fixed)
		local s = m.setups.apply(m.store.settings(), modder)
		assert.equal("SW", s.ownRoles[1].code)
		assert.equal("Subway", s.ownRoles[1].name)
		assert.equal(s.ownRoles[1].key, s.rules[1].to)
		assert.equal("TM+LR", s.rules[1].when[2].v)
		assert.is_true(s.vehicle.on)
		for _i, k in ipairs(m.settings.SHARED) do
			if modder.settings[k] ~= nil then assert.same(modder.settings[k], s[k], k) end
		end
	end)
	it("can't be changed, renamed or deleted, only saved under another name", function()
		local m = load()
		local modder = m.setups.list()[1]
		assert.is_false(m.setups.overwrite(modder, edited(m, 40)))
		assert.is_false(m.setups.rename(modder, "Mine"))
		assert.is_false(m.setups.remove(modder))
		assert.is_nil(next(mock.world.userdata))
		local s = m.setups.apply(m.store.settings(), modder)
		s.ownRoles[1].code = "UG" -- a change in the window does not reach the mod's own copy
		assert.equal("Mine", m.setups.saveAs("Mine", s))
		assert.equal("SW", m.setups.list()[1].settings.ownRoles[1].code)
		assert.equal("UG", byName(m, "Mine").settings.ownRoles[1].code)
	end)
end)

describe("a new game without a setup for new games", function()
	it("starts with the defaults, and its first Save does not replace what the other games share", function()
		local m = load()
		m.store.saveSettings(edited(m, 80))
		m = newGame()
		assert.equal(60, m.store.settings().limit)
		assert.is_false(m.store.settings().auto.shared)
		m.store.saveSettings(edited(m, 45))
		assert.equal(80, mock.world.userdata[DIR .. MOD_ID].settings.limit)
	end)
	it("shares its settings when no other game does", function()
		assert.is_true(load().store.settings().auto.shared)
	end)
	it("keeps its settings to itself when the game can't list the folder", function()
		local m = load()
		m.store.saveSettings(edited(m, 80))
		m = newGame()
		app.getAllUserdata = function() error("not now") end -- luacheck: ignore 122
		assert.equal(60, m.store.settings().limit)
		assert.is_false(m.store.settings().auto.shared)
	end)
	it("can start with the settings of the other games, or with a setup, until its first Save", function()
		local m = load()
		m.store.saveSettings(edited(m, 80))
		m = newGame()
		assert.is_true(m.store.startWith(m.setups.kesso()))
		assert.equal("SW", m.store.settings().ownRoles[1].code)
		assert.is_false(m.store.settings().auto.shared)
		assert.is_true(m.store.startShared())
		assert.equal(80, m.store.settings().limit)
		assert.equal(0, #m.store.settings().ownRoles)
		assert.is_true(m.store.settings().auto.shared)
		assert.is_false(m.store.started())
		m.store.saveSettings(edited(m, 45))
		assert.is_false(m.store.startWith(m.setups.kesso()))
		assert.is_false(m.store.startShared())
		assert.equal(45, m.store.settings().limit)
	end)
end)

describe("the setup for new games", function()
	it("starts a game that is new to the mod, which then keeps its settings to itself", function()
		local m = load()
		m.store.saveSettings(edited(m, 80)) -- shared with every game
		m.setups.saveAs("A", edited(m, 40))
		m.setups.setDefault(byName(m, "A").id)
		m = newGame()
		assert.equal(40, m.store.settings().limit)
		assert.is_false(m.store.settings().auto.shared)
		assert.is_false(m.store.started())
		m.store.saveSettings(edited(m, 45))
		assert.equal(80, mock.world.userdata[DIR .. MOD_ID].settings.limit)
	end)
	it("can be Kesso's choice", function()
		local m = load()
		m.setups.setDefault(m.setups.MODDER)
		m = newGame()
		assert.equal("SW", m.store.settings().ownRoles[1].code)
	end)
	it("changes no game that has the mod already", function()
		local m = load()
		m.store.saveSettings(edited(m, 80))
		local save = mock.world.save
		m.setups.setDefault(m.setups.MODDER)
		m = newGame()
		mock.world.save = save
		assert.equal(80, m.store.settings().limit)
		assert.equal(0, #m.store.settings().ownRoles)
	end)
	it("is none when it was taken off, deleted, or its file is gone", function()
		local m = load()
		m.setups.saveAs("A", edited(m, 40))
		local a = byName(m, "A")
		m.setups.setDefault(a.id); m.setups.setDefault(nil)
		assert.is_nil(m.setups.default())
		m.setups.setDefault(a.id); m.setups.remove(a)
		assert.is_nil(m.setups.default())
		m.setups.setDefault("kesso247_names_gone")
		m = newGame()
		assert.equal(60, m.store.settings().limit)
		assert.is_true(m.store.settings().auto.shared)
	end)
	it("asks the game for no file that is not there: that writes an error to its log", function()
		local m = load()
		local read = {}
		local old = app.loadUserdata
		app.loadUserdata = function(d, f) read[#read + 1] = f; return old(d, f) end -- luacheck: ignore 122
		m.setups.default(); m.setups.start(); m.setups.list()
		assert.equal(0, #read)
	end)
end)

describe("the Personal Setups tab", function()
	local function show(m) return mock.render(m.studio.Window, {}).content.children[1] end
	local function press(m, label)
		local b = mock.find(show(m), label)
		assert.truthy(b, label .. " not in: " .. mock.texts(show(m)))
		assert.is_true(b.meta.enabled, label .. " is off")
		b.onClick()
	end
	local function all(node, kind, out)
		out = out or {}
		if type(node) ~= "table" then return out end
		if node.__kind == kind then out[#out + 1] = node end
		for k, v in pairs(node) do if type(v) == "table" and k ~= "meta" then all(v, kind, out) end end
		return out
	end
	local function field(m, text)
		for _i, f in ipairs(all(show(m), "TextInputField")) do
			if f.placeholderText == text or f.value == text then return f end
		end
		error("no field " .. text)
	end
	local function open()
		local m = load()
		m.store.saveSettings(m.store.settings())
		m.studio.open()
		press(m, "Personal Setups")
		return m
	end
	local function button(m, label) -- with just this text
		for _i, b in ipairs(all(show(m), "Button")) do if mock.texts(b.content) == label then return b end end
	end
	local function saveAs(m, name)
		press(m, "Save as a new setup")
		field(m, "Name of the new setup").onValueChange(name)
		button(m, "Save").onClick()
	end
	it("saves with two clicks, from any tab, under a name that is filled in", function()
		local m = open()
		assert.truthy(mock.texts(show(m)):find("Your current settings are the default settings", 1, true))
		press(m, "Colors"); press(m, "By vehicle type"); press(m, "Personal Setups")
		assert.truthy(mock.texts(show(m)):find("not saved as a setup", 1, true))
		for _i = 1, 2 do
			press(m, "Line names")
			press(m, "Save as a new setup")
			button(m, "Save").onClick()
		end
		assert.equal("*, My setup, My setup 2", names(m))
		assert.truthy(mock.texts(show(m)):find("Your current settings are the setup My setup", 1, true))
		assert.is_nil(button(m, "Save"))
	end)
	it("saves nothing without a name, or after Cancel or another tab", function()
		local m = open()
		press(m, "Save as a new setup")
		field(m, "My setup").onValueChange(" ")
		assert.is_false(button(m, "Save").meta.enabled)
		press(m, "Cancel")
		assert.is_nil(button(m, "Save"))
		press(m, "Save as a new setup"); press(m, "Colors"); press(m, "Personal Setups")
		assert.is_nil(button(m, "Save"))
		assert.equal("*", names(m))
	end)
	it("loads Kesso's choice into the window; the lines follow with Save", function()
		local m = open()
		press(m, "Load")
		assert.truthy(mock.texts(show(m)):find("Kesso's choice is loaded", 1, true))
		assert.equal(0, #m.store.settings().ownRoles)
		press(m, "Save and rename all lines")
		assert.equal("SW", m.store.settings().ownRoles[1].code)
	end)
	it("takes a loaded setup off again, also after a change in it, and the setup stays in the list", function()
		local m = open()
		local BACK = "Back to the default settings"
		assert.is_false(button(m, BACK).meta.enabled)
		press(m, "Load")
		press(m, "Save and rename all lines")
		assert.equal("SW", m.store.settings().ownRoles[1].code)
		for _i = 1, 10 do require(MOD_ID .. "::/line_name_studio/auto.lua").tick() end -- the rename ends
		press(m, BACK) -- nothing is lost: Kesso's choice is a setup
		assert.truthy(mock.texts(show(m)):find("The default settings are back", 1, true))
		assert.equal("SW", m.store.settings().ownRoles[1].code) -- the lines follow with Save
		press(m, "Save and rename all lines")
		assert.is_true(m.settings.same(m.settings.defaults(), m.store.settings()))
		assert.equal("*", names(m))
		press(m, "Load"); press(m, "Colors"); press(m, "By vehicle type"); press(m, "Personal Setups")
		press(m, BACK); press(m, "Drop my changes")
		assert.is_false(button(m, BACK).meta.enabled)
	end)
	it("lists the settings of the other games while this game keeps its own, and loading them joins the others", function()
		local ROW = "Settings of my other games"
		local m = load()
		m.store.saveSettings(edited(m, 80))
		m.studio.open(); press(m, "Personal Setups")
		assert.falsy(mock.texts(show(m)):find(ROW, 1, true)) -- shared already
		m = newGame()
		m.studio.open(); press(m, "Personal Setups")
		assert.truthy(mock.texts(show(m)):find(ROW, 1, true))
		local loads = {}
		for _i, b in ipairs(all(show(m), "Button")) do if mock.texts(b.content) == "Load" then loads[#loads + 1] = b end end
		assert.equal(2, #loads) -- Kesso's choice, then this
		loads[2].onClick()
		press(m, "Save and rename all lines")
		assert.equal(80, m.store.settings().limit)
		assert.is_true(m.store.settings().auto.shared)
		assert.equal(80, mock.world.userdata[DIR .. MOD_ID].settings.limit)
	end)
	it("keeps the town names and the sharing switch when a setup is taken off", function()
		local m = load()
		local s = edited(m, 40)
		s.towns = { ["100"] = { short = "Mine" } }
		s.auto.shared = false
		local got = m.setups.apply(s, m.setups.NONE)
		assert.equal(60, got.limit)
		assert.equal("Mine", got.towns["100"].short)
		assert.is_false(got.auto.shared)
	end)
	it("asks before it drops unsaved changes", function()
		local m = open()
		saveAs(m, "Mine")
		assert.truthy(byName(m, "Mine"))
		press(m, "Load") -- Kesso's choice; "Mine" is what the window has
		assert.is_nil(mock.find(show(m), "Drop my changes")) -- nothing was lost
		press(m, "Load") -- and back: Kesso's choice is not lost either
		assert.truthy(mock.texts(show(m)):find("Mine is loaded", 1, true))
		press(m, "Colors")
		press(m, "By vehicle type")
		press(m, "Personal Setups")
		press(m, "Load")
		assert.truthy(mock.find(show(m), "Drop my changes"))
		press(m, "Drop my changes")
		assert.is_nil(mock.find(show(m), "Drop my changes"))
	end)
	it("asks before it drops changes kept with Save without renaming", function()
		local m = open()
		press(m, "Colors"); press(m, "By vehicle type")
		press(m, "Save without renaming")
		press(m, "Personal Setups"); press(m, "Load")
		assert.truthy(mock.find(show(m), "Drop my changes"))
	end)
	it("shows a setup that gets another name during a search", function()
		local m = open()
		for _i, n in ipairs({ "Aa", "Bb", "Cc", "D1", "D2", "D3", "D4", "D5", "D6", "D7" }) do m.setups.saveAs(n, edited(m, 40)) end
		press(m, "Personal Setups")
		field(m, "Search").onValueChange("Bb")
		show(m)
		field(m, "Bb").onValueChange("Zz")
		local names_ = {}
		for _i, f in ipairs(all(show(m), "TextInputField")) do names_[f.value] = true end
		assert.truthy(names_.Zz)
		assert.is_nil(names_.Cc)
	end)
	it("saves, renames, overwrites and deletes with a second click", function()
		local m = open()
		saveAs(m, "Mine")
		field(m, "Mine").onValueChange("Yours")
		assert.equal("*, Yours", names(m))
		press(m, "Load")
		press(m, "Overwrite")
		assert.equal(60, byName(m, "Yours").settings.limit)
		press(m, "Click again")
		assert.equal(65, byName(m, "Yours").settings.limit)
		press(m, "Delete"); press(m, "Click again")
		assert.equal("*", names(m))
	end)
	it("has one setup for new games at a time", function()
		local m = open()
		saveAs(m, "Mine")
		local function boxes() return all(show(m), "CheckBox") end
		assert.equal(2, #boxes())
		for _i, b in ipairs(boxes()) do b.onValueChange(1) end
		local on = 0
		for _i, b in ipairs(boxes()) do on = on + b.value end
		assert.equal(1, on)
		assert.truthy(m.setups.default())
	end)
	it("reads the folder when it opens and after a change, not at every render", function()
		local m = open()
		show(m)
		local n, old = 0, app.getAllUserdata
		app.getAllUserdata = function(d) n = n + 1; return old(d) end -- luacheck: ignore 122
		for _i = 1, 10 do show(m) end
		assert.equal(0, n)
		mock.world.userdata[DIR .. "kesso247_names_friend"] = { v = 2, name = "Friend", settings = {} }
		press(m, "Personal Setups")
		assert.truthy(field(m, "Friend"))
	end)
end)
