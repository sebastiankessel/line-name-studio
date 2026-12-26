-- What version 2.1 adds: light rail as a type, the list of lines that get another role, the list of locked lines.
local mock = require("mock_game")

local function load()
	mock.reset()
	local m = {}
	for _i, n in ipairs({ "store", "naming", "facts", "auto", "studio", "settings", "rules", "guess", "undo" }) do
		m[n] = require(MOD_ID .. "::/line_name_studio/" .. n .. ".lua")
	end
	return m
end
local function run(m, n) for _i = 1, n or 5 do m.auto.tick() end end
local function scan(m, n) run(m, m.auto.SCAN_EVERY * (n or 4)) end
local function show(m) return mock.render(m.studio.Window, {}).content.children[1] end
local function press(m, label)
	local b = mock.find(show(m), label)
	assert.truthy(b, label .. " not in: " .. mock.texts(show(m)))
	b.onClick()
end
-- every check box or button in a tree, in order
local function all(node, kind, out)
	out = out or {}
	if type(node) ~= "table" then return out end
	if node.__kind == kind then out[#out + 1] = node end
	for _i, k in ipairs({ "content", "layout", "item" }) do all(node[k], kind, out) end
	for _i, c in ipairs(node.children or {}) do all(c, kind, out) end
	return out
end

describe("light rail in the rules", function()
	local function rule(m, v, no)
		local s = m.settings.copy(m.store.settings())
		s.rules = { { to = "EX", when = { { k = "type", v = v, no = no } } } }
		m.store.saveSettings(s)
		m.naming.clearCache()
	end
	local function begin()
		local m = load()
		m.store.saveSettings(m.store.settings())
		return m, mock.world.MODES, mock.world.CARRIER
	end
	local function named()
		local m, M, C = begin()
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		return m, M, C
	end
	it("is a tram that also runs on train track, or a train that also runs on tram track", function()
		local m, M, C = named()
		local function light(...) mock.world.setType(12, ...); return m.facts.line(12).light == true end
		assert.is_false(light(M.TRAM, nil, C.TRAM))
		assert.is_true(light(M.TRAM, M.TRAM_TRACK, C.TRAM))
		assert.is_true(light(M.TRAM, M.ELECTRIC_TRAM_TRACK, C.TRAM))
		assert.is_true(light(M.TRAIN, M.TRAM, C.RAIL))
		assert.is_false(light(M.TRAIN, nil, C.RAIL))
	end)
	it("is a tram everywhere else: the same code, number and color", function()
		local m, M = named()
		mock.world.setType(12, M.TRAM)
		m.naming.update(12)
		local before, number = mock.world.names[12], m.store.line(12).n
		assert.truthy(before:find("TM", 1, true), before)
		mock.world.setType(12, M.TRAM, M.TRAM_TRACK)
		scan(m, 8)
		assert.equal(before, mock.world.names[12])
		assert.equal(number, m.store.line(12).n)
		assert.is_nil(m.settings.TYPE_BY_CODE.LR)
	end)
	it("fits its own rule, and not the one for trams", function()
		local m, M = begin()
		local function picks(v, no) rule(m, v, no); return m.naming.pick(m.naming.read(12), m.store.settings()) == "EX" end
		mock.world.setType(12, M.TRAM, M.TRAM_TRACK)
		assert.is_true(picks("LR")); assert.is_false(picks("TM")); assert.is_true(picks("TM+LR"))
		assert.is_false(picks("LR", true)); assert.is_true(picks("TM", true))
		mock.world.setType(12, M.TRAM)
		assert.is_false(picks("LR")); assert.is_true(picks("TM")); assert.is_true(picks("TM+LR"))
		mock.world.setType(12, M.BUS)
		assert.is_false(picks("LR")); assert.is_false(picks("TM")); assert.is_false(picks("TM+LR"))
	end)
	it("gives a new line its role when the first light rail is bought", function()
		local m, M = begin()
		rule(m, "LR")
		mock.world.vehicles[12] = {}
		mock.world.modes[12] = { [M.TRAM] = true }
		m.naming.update(12)
		assert.falsy(m.store.line(12).role == "EX")
		mock.world.setType(12, M.TRAM, M.TRAM_TRACK)
		scan(m, 6)
		assert.equal("EX", m.store.line(12).role)
		mock.world.vehicles[12] = {} -- sold, to be replaced
		scan(m, 6)
		assert.equal("EX", m.store.line(12).role)
	end)

	-- a save of version 2.0, in which line 12 is light rail
	local function older(change)
		local m, M = named()
		mock.world.setType(12, M.TRAM, M.TRAM_TRACK)
		m.naming.update(12)
		local d = m.store.data()
		local rec = d.lines["12"]
		for _k, r in pairs(d.lines) do r.light = nil end
		rec.sig, rec.guessed = rec.sig:gsub(",light", ""), rec.guessed:gsub(",light", "")
		d.settings.v = 1
		if change then change(d, rec) end
		m.store.write()
		m.store.reset()
		return m
	end
	it("changes no line of an older save by itself, also when a rule for it is added", function()
		local m = older()
		local before, role = mock.world.names[12], m.store.line(12).role
		scan(m, 8)
		assert.equal(before, mock.world.names[12])
		rule(m, "LR")
		m.auto.renameAll(m.facts.lines()); run(m)
		scan(m, 8)
		assert.equal(role, m.store.line(12).role) -- Pick every role again changes it
		assert.is_true(m.store.line(12).light)
		assert.equal(12, m.naming.listRepicked(m.store.settings())[1].entity)
	end)
	it("guesses a role again after an unlock when the line changed while it was locked", function()
		local m = older(function(_d, rec) rec.guessed, rec.role, rec.nameLock = "2,outdated", "RG", true end)
		local right = m.naming.pick(m.facts.line(12), m.store.settings())
		assert.falsy(right == "RG")
		m.auto.renameAll(m.facts.lines()); run(m)
		assert.equal("RG", m.store.line(12).role)
		m.naming.holdLock(12, "name", false)
		m.auto.renameAll(m.facts.lines()); run(m)
		assert.equal(right, m.store.line(12).role)
	end)
	it("is still in the tram rules of an older version, in the save and in the shared settings", function()
		local function tramRule() return { { to = "EX", when = { { k = "type", v = "TM" } } } } end
		local m = older(function(d) d.settings.rules = tramRule() end)
		assert.equal("TM+LR", m.store.settings().rules[1].when[1].v)
		assert.equal("EX", m.naming.pick(m.naming.read(12), m.store.settings()))
		-- a rule made since then is about trams only
		local s = m.settings.copy(m.store.settings())
		s.rules = tramRule()
		assert.equal("TM", m.settings.normalize(s).rules[1].when[1].v)
		assert.equal("TM+LR", m.settings.adopt(s, { rules = tramRule() }, 1).rules[1].when[1].v)
		assert.equal("TM", m.settings.adopt(s, { rules = tramRule() }, 2).rules[1].when[1].v)
		m.store.saveSettings(s)
		assert.equal(2, app.loadUserdata(m.store.SHARED_DIR, m.store.SHARED_FILE).v)
	end)
	it("is a choice next to Tram in the window", function()
		local m = begin()
		rule(m, "TM")
		m.studio.open()
		press(m, "Roles and names"); press(m, "Rules"); press(m, "Light rail"); press(m, "Save and rename")
		assert.equal("LR", m.store.settings().rules[1].when[1].v)
	end)
end)

describe("Pick every role again", function()
	local function ready()
		local m = load()
		m.store.saveSettings(m.store.settings())
		mock.world.addLine(13, "Bus two", { 205, 206 }, mock.world.MODES.BUS, { 0 })
		for _i, e in ipairs({ 10, 11, 12, 13 }) do m.naming.update(e) end
		m.naming.holdLock(10, "name", true) -- its role comes from its name; locked, it is not in the list
		local s = m.settings.copy(m.store.settings())
		s.rules = { { to = "EX", when = { { k = "stops", op = "is", v = 2 } } } }
		m.store.saveSettings(s)
		m.studio.open()
		press(m, "Roles and names"); press(m, "Rules"); press(m, "Pick every role again")
		return m
	end
	it("lists the lines, and the unchecked ones keep their role", function()
		local m = ready()
		local before = m.store.line(12).role
		assert.equal(2, #all(show(m), "CheckBox"))
		local first = m.naming.listRepicked(m.store.settings())[1].entity
		local other = first == 12 and 13 or 12
		all(show(m), "CheckBox")[1].onValueChange(0)
		assert.equal(0, all(show(m), "CheckBox")[1].value)
		press(m, "Change these roles: 1")
		run(m)
		assert.equal(before, m.store.line(first).role)
		assert.equal("EX", m.store.line(other).role)
		assert.truthy(mock.find(show(m), "Pick every role again")) -- back on the rules
		scan(m)
		assert.equal(before, m.store.line(first).role)
	end)
	it("gives the roles the list showed, and leaves lines alone that were not on it", function()
		local m = ready()
		show(m)
		local button = mock.find(show(m), "Change these roles: 2")
		-- while the list is open, a stop is added: the rule for two stops no longer fits line 12
		table.insert(mock.world.components[12][1].stops, { stationGroup = 204, station = 0, stopConfig = { load = { true } } })
		mock.world.addLine(15, "Bus three", { 205, 206 }, mock.world.MODES.BUS, { 0 })
		m.naming.setRole(15, "RG") -- fits the rule, but came after the list
		button.onClick()
		run(m)
		assert.equal("EX", m.store.line(12).role)
		assert.equal("EX", m.store.line(13).role)
		assert.equal("RG", m.store.line(15).role)
	end)
	it("changes nothing on Cancel, on another tab, or with every line unchecked", function()
		local m = ready()
		press(m, "Uncheck all")
		assert.falsy(mock.find(show(m), "Change these roles: 0").meta.enabled)
		press(m, "Check all")
		assert.truthy(mock.find(show(m), "Change these roles: 2").meta.enabled)
		press(m, "Cancel")
		assert.equal(0, #all(show(m), "CheckBox"))
		press(m, "Pick every role again"); press(m, "Types"); press(m, "Rules")
		assert.truthy(mock.find(show(m), "+ Add a rule"))
		run(m)
		assert.falsy(m.store.line(12).role == "EX")
	end)
end)

describe("the list of locked lines", function()
	it("opens from the footer and takes locks off one by one, without a rename", function()
		local m = load()
		m.store.saveSettings(m.store.settings())
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		m.naming.setLock(10, "name", true)
		m.naming.setLock(12, "color", true)
		mock.world.names[10] = "My own name"
		m.studio.open()
		press(m, "Locked names: 1. Show them")
		local texts = mock.texts(show(m))
		assert.truthy(texts:find("My own name", 1, true), texts)
		assert.falsy(texts:find(mock.world.names[11], 1, true))
		press(m, "Name locked")
		assert.is_nil(m.store.line(10).nameLock)
		assert.truthy(mock.texts(show(m)):find("My own name", 1, true)) -- the row stays, to take a click back
		scan(m)
		assert.equal("My own name", mock.world.names[10])
		assert.is_nil(m.store.line(10).nameLock)
		press(m, "Color locked")
		assert.same({ 0, 0 }, { m.naming.lockCounts() })
		press(m, "Back to Settings")
		assert.falsy(mock.find(show(m), "Show locked lines").meta.enabled)
	end)
	it("puts a lock back", function()
		local m = load()
		m.store.saveSettings(m.store.settings())
		m.naming.update(10)
		m.naming.setLock(10, "name", true)
		m.studio.open()
		press(m, "Settings"); press(m, "Show locked lines"); press(m, "Name locked"); press(m, "Name auto")
		assert.truthy(m.store.line(10).nameLock)
	end)
end)
