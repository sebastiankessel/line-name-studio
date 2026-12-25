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

describe("light rail", function()
	local function named()
		local m = load()
		m.store.saveSettings(m.store.settings())
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		return m, mock.world.MODES, mock.world.CARRIER
	end
	it("is a tram that also runs on train track, or a train that also runs on tram track", function()
		local m, M, C = named()
		local function code(...) mock.world.setType(12, ...); return m.facts.line(12).typeCode end
		assert.equal("TM", code(M.TRAM, nil, C.TRAM))
		assert.equal("LR", code(M.TRAM, M.TRAM_TRACK, C.TRAM))
		assert.equal("LR", code(M.TRAM, M.ELECTRIC_TRAM_TRACK, C.TRAM))
		assert.equal("LR", code(M.TRAIN, M.TRAM, C.RAIL))
		assert.equal("R", code(M.TRAIN, nil, C.RAIL))
		assert.equal("Light rail", (function() code(M.TRAM, M.TRAM_TRACK); return m.facts.line(12).typeName end)())
	end)
	it("gets its role as a tram does", function()
		local m = load()
		for _i, code in ipairs({ "TM", "LR" }) do
			assert.equal("SH", m.guess.role({ kind = "pax", typeCode = code, stops = { { town = "A" }, { town = "B", hub = true } } }))
		end
	end)

	-- a save of version 2.0: line 12 runs light rail and is named as a tram
	local function older(change)
		local m, M = named()
		mock.world.setType(12, M.TRAM, nil)
		m.naming.update(12)
		local d = m.store.data()
		assert.equal("TM", d.lines["12"].t)
		d.v = 1
		d.settings.v = 1
		if change then change(d) end
		m.store.write()
		mock.world.setType(12, M.TRAM, M.TRAM_TRACK)
		m.store.reset()
		return m
	end
	it("keeps the names of an older save until the next rename", function()
		local m = older()
		local before = mock.world.names[12]
		assert.truthy(before:find("TM", 1, true))
		local role = m.store.line(12).role
		scan(m, 8)
		assert.equal(before, mock.world.names[12])
		m.auto.renameAll(m.facts.lines()); run(m)
		assert.truthy(mock.world.names[12]:find("LR", 1, true), mock.world.names[12])
		assert.equal(role, m.store.line(12).role)
		assert.is_nil(m.store.line(12).old)
		local after = mock.world.names[12]
		scan(m, 8)
		assert.equal(after, mock.world.names[12])
	end)
	it("does not hide a train station that also offers tram track", function()
		local m, M = named()
		local train = mock.world.components[11][1].stops[1].stationGroup
		mock.world.addLine(14, "Bus to the train", { 205, train }, M.BUS, { 0 })
		mock.world.modes[11] = { [M.TRAIN] = true, [M.TRAM_TRACK] = true }
		m.naming.clearCache()
		m.facts.begin()
		assert.truthy(m.facts.line(14).stops[2].hub)
		m.facts.finish()
	end)
	it("keeps the old name after an undo of a rename made in the older version", function()
		local m = older(function(d)
			local rec = {}
			for k, v in pairs(d.lines["12"]) do rec[k] = v end
			d.undo = { n = 1, started = true, lines = { ["12"] = { rec = rec, role = rec.role, was = mock.world.names[12], now = mock.world.names[12] } } }
		end)
		local before = mock.world.names[12]
		m.auto.undoLast(); run(m)
		assert.is_true(m.store.line(12).old)
		scan(m, 8)
		assert.equal(before, mock.world.names[12])
	end)
	it("keeps the name of a modded train of an older save that also runs on tram track", function()
		local m, M, C = named()
		mock.world.setType(12, M.TRAIN, nil, C.RAIL)
		m.naming.update(12)
		local d, before = m.store.data(), mock.world.names[12]
		assert.equal("R", d.lines["12"].t)
		d.v = 1
		m.store.write()
		mock.world.setType(12, M.TRAIN, M.TRAM_TRACK, C.RAIL)
		m.store.reset()
		scan(m, 8)
		assert.equal(before, mock.world.names[12])
		m.auto.renameAll(m.facts.lines()); run(m)
		assert.truthy(mock.world.names[12]:find("LR", 1, true), mock.world.names[12])
	end)
	it("keeps the number of a locked older name taken until it is unlocked", function()
		local m, M = older(), mock.world.MODES
		local before, role = mock.world.names[12], m.store.line(12).role
		m.naming.setLock(12, "name", true)
		m.auto.renameAll(m.facts.lines()); run(m)
		assert.equal(before, mock.world.names[12])
		assert.equal("TM", m.store.line(12).t)
		mock.world.addLine(14, "Tram", { 205, 206 }, M.TRAM, { 0 })
		mock.world.setType(14, M.TRAM)
		m.naming.setRole(14, role)
		assert.falsy(mock.world.names[14] == before)
		m.auto.renameAll(m.facts.lines()); run(m)
		assert.falsy(m.store.line(14).n == m.store.line(12).n)
		m.naming.setLock(12, "name", false)
		assert.truthy(mock.world.names[12]:find("LR", 1, true), mock.world.names[12])
		assert.is_nil(m.store.line(12).old)
	end)
	it("guesses a role again after an unlock when the line changed while it was locked", function()
		local m = older(function(d)
			d.lines["12"].guessed, d.lines["12"].role, d.lines["12"].nameLock = "2,outdated", "RG", true
		end)
		local right = m.naming.pick(m.facts.line(12), m.store.settings())
		assert.falsy(right == "RG")
		m.auto.renameAll(m.facts.lines()); run(m)
		assert.equal("RG", m.store.line(12).role)
		m.naming.holdLock(12, "name", false)
		m.auto.renameAll(m.facts.lines()); run(m)
		assert.equal(right, m.store.line(12).role)
	end)
	it("renames a line of an older save when its stops change", function()
		local m = older()
		scan(m)
		table.remove(mock.world.components[12][1].stops)
		table.insert(mock.world.components[12][1].stops, { stationGroup = 204, station = 0, stopConfig = { load = { true } } })
		scan(m, 8)
		assert.truthy(mock.world.names[12]:find("LR", 1, true), mock.world.names[12])
	end)
	it("renames a line whose trams are replaced by light rail", function()
		local m, M = named()
		mock.world.setType(12, M.TRAM)
		scan(m, 6)
		assert.truthy(mock.world.names[12]:find("TM", 1, true), mock.world.names[12])
		mock.world.setType(12, M.TRAM, M.TRAM_TRACK)
		scan(m, 6)
		assert.truthy(mock.world.names[12]:find("LR", 1, true), mock.world.names[12])
	end)
	it("still fits the tram rules of an older version, in the save and in the shared settings", function()
		local function tramRule() return { { to = "EX", when = { { k = "type", v = "TM" } } } } end
		local m = older(function(d) d.settings.rules = tramRule() end)
		assert.equal("TM+LR", m.store.settings().rules[1].when[1].v)
		assert.equal("EX", m.naming.pick(m.facts.line(12), m.store.settings()))
		-- a rule made since then is about trams only
		local s = m.settings.copy(m.store.settings())
		s.rules = tramRule()
		assert.equal("TM", m.settings.normalize(s).rules[1].when[1].v)
		assert.equal("TM+LR", m.settings.adopt(s, { rules = tramRule() }, 1).rules[1].when[1].v)
		assert.equal("TM", m.settings.adopt(s, { rules = tramRule() }, 2).rules[1].when[1].v)
		m.store.saveSettings(s)
		local file = app.loadUserdata(m.store.SHARED_DIR, m.store.SHARED_FILE)
		assert.equal(2, file.v)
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
