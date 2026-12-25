-- What version 2.0 adds: undo, nicknames, via, numbers per town, own roles and rules.
local mock = require("mock_game")

local function load()
	mock.reset()
	local m = {}
	for _i, n in ipairs({ "store", "naming", "facts", "auto", "studio", "panel", "undo", "settings", "blocks", "engine", "roles", "guess" }) do
		m[n] = require(MOD_ID .. "::/line_name_studio/" .. n .. ".lua")
	end
	return m
end

local function run(m, n) for _i = 1, n or 5 do m.auto.tick() end end
local function scan(m, n) run(m, m.auto.SCAN_EVERY * (n or 4)) end
local function names() return { mock.world.names[10], mock.world.names[11], mock.world.names[12] } end
local function show(m) return mock.render(m.studio.Window, {}).content.children[1] end
local function press(m, label)
	local b = mock.find(show(m), label)
	assert.truthy(b, label .. " not in: " .. mock.texts(show(m)))
	b.onClick()
end

describe("undo of the last rename", function()
	it("gives names, colors, roles and settings back after the first save", function()
		local m = load()
		local before = names()
		m.studio.open()
		press(m, "Save and rename")
		run(m)
		assert.truthy(mock.world.names[11] ~= before[2])
		press(m, "Settings")
		press(m, "Undo the last rename")
		run(m)
		assert.same(before, names())
		assert.falsy(m.store.started())
		assert.is_nil(m.store.line(11))
		assert.is_nil(m.undo.available())
		local c = mock.world.components[11][6].color
		assert.truthy(math.abs(c.x - 0.5) < 0.01 and math.abs(c.z - 0.5) < 0.01)
		scan(m)
		assert.same(before, names())
	end)

	local function named()
		local m = load()
		m.store.saveSettings(m.store.settings())
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		return m
	end
	local function shorter(m)
		local was = m.undo.capture()
		local s = m.settings.copy(m.store.settings())
		s.patterns.pax = { { b = "role", as = "code" }, { b = "number", width = 2 } }
		s.patterns.freight = m.blocks.copy(s.patterns.pax)
		m.store.saveSettings(s)
		m.auto.renameAll(m.facts.lines(), nil, was)
		run(m)
	end

	it("leaves lines that were renamed, locked or built since", function()
		local m = named()
		local before = names()
		shorter(m)
		assert.equal("XF01", mock.world.names[10])
		mock.world.names[11] = "Mine"
		m.naming.setLock(12, "name", true)
		local locked = mock.world.names[12]
		mock.world.addLine(13, "Line 13", { 205, 206 }, mock.world.MODES.BUS, { 0 })
		scan(m)
		local built = mock.world.names[13]
		m.auto.undoLast()
		run(m)
		assert.equal(before[1], mock.world.names[10])
		assert.equal("Mine", mock.world.names[11])
		assert.equal(locked, mock.world.names[12])
		assert.equal(built, mock.world.names[13])
		scan(m)
		assert.equal(before[1], mock.world.names[10])
		assert.falsy(m.store.line(10).nameLock)
	end)

	it("does not take the undone name, still shown for a moment, for a rename by hand", function()
		local m = named()
		shorter(m)
		m.auto.undoLast()
		run(m)
		mock.world.names[10] = "XF01"
		scan(m, 3)
		assert.falsy(m.store.line(10).nameLock)
	end)

	it("gives vehicles their names and paint back, also none at all", function()
		local m = named()
		api.res.modelRep = { get = function() return {} end }
		mock.world.setParts(1010, { -1, -1 })
		mock.world.setParts(1011, { 0.2, 0.6 })
		mock.world.setParts(1012, { 0.2, 0.2 })
		local was = m.undo.capture()
		local s = m.settings.copy(m.store.settings())
		s.vehicle.on = true
		m.store.saveSettings(s)
		m.auto.renameAll(m.facts.lines(), nil, was)
		run(m)
		assert.truthy(mock.world.names[1010] ~= "Vehicle A")
		m.auto.undoLast()
		run(m)
		assert.equal("Vehicle A", mock.world.names[1010])
		assert.equal("none", m.facts.paintOf(1010))
		assert.truthy(m.facts.paintOf(1011) ~= "none") -- two colors: the new one stays
		assert.falsy(m.store.settings().vehicle.on)
	end)

	it("goes on after the save is loaded again", function()
		local m = named()
		local before = names()
		shorter(m)
		m.store.write()
		m.store.reset()
		assert.equal(3, m.undo.available())
		m.auto.undoLast()
		run(m)
		assert.same(before, names())
	end)

	it("keeps the step before a rename that changed nothing", function()
		local m = named()
		shorter(m)
		m.auto.renameAll(m.facts.lines())
		run(m)
		assert.equal(3, m.undo.available())
	end)

	it("offers itself in the message after a rename and keeps the undone settings as edits", function()
		local m = named()
		m.studio.open()
		local d = m.settings.copy(m.store.settings())
		d.limit = 25
		m.store.saveDraft(d)
		mock.hooks.list = {}
		press(m, "Save and rename")
		show(m)
		run(m)
		for _i, step in ipairs(mock.steps) do step() end
		press(m, "Undo")
		run(m)
		assert.equal(60, m.store.settings().limit)
		local text = mock.texts(show(m))
		assert.truthy(text:find("You have unsaved changes", 1, true), text)
		assert.truthy(text:find("of 25 characters", 1, true), text)
	end)
end)

local function stop(town, name, group) return { name = name or (town .. " Stop"), town = town, townKey = town, group = group } end

describe("the Via block", function()
	local function via(m, stops, over)
		local b = m.blocks.new("via")
		for k, v in pairs(over or {}) do b[k] = v end
		return m.engine.render({ m.blocks.new("route"), b }, { kind = "pax", typeCode = "R", stops = stops }, { roleKey = "IC", limit = over and over.limit or 60 })
	end
	it("writes the towns between the ends", function()
		local m = load()
		local A, B, C, D, E = stop("Jujuy", nil, 1), stop("Salta", nil, 2), stop("Tucumán", nil, 3), stop("Rosario", nil, 4), stop("La Plata", nil, 5)
		assert.equal("Jujuy – Tucumán via Salta", (via(m, { A, B, C })))
		assert.equal("Jujuy – Tucumán via Salta", (via(m, { A, B, C, B }))) -- out and back
		assert.equal("Jujuy – La Plata via Tucumán", (via(m, { A, B, C, D, E })))
		assert.equal("Jujuy – La Plata via Salta, Rosario", (via(m, { A, B, C, D, E }, { max = 2 })))
		assert.equal("Jujuy – La Plata por SAL, TUC, ROS", (via(m, { A, B, C, D, E }, { max = 3, source = "codes", word = "por" })))
		assert.equal("Jujuy – Tucumán via Salta Stop", (via(m, { A, B, C }, { source = "stops" })))
		assert.equal("Jujuy – Tucumán", (via(m, { A, stop("Jujuy", "Jujuy East", 9), C })))
	end)
	it("goes before the route gets shorter", function()
		local m = load()
		assert.equal("Jujuy – Tucumán", (via(m, { stop("Jujuy", nil, 1), stop("Salta", nil, 2), stop("Tucumán", nil, 3) }, { limit = 20 })))
	end)
end)

describe("nicknames", function()
	local params = { entityId = 12, ownershipState = "Player" }
	local function field(node)
		if type(node) ~= "table" then return nil end
		if node.__kind == "TextInputField" then return node end
		for k, v in pairs(node) do
			local f = k ~= "meta" and type(v) == "table" and field(v)
			if f then return f end
		end
	end
	it("are typed in the line window, which offers to add the block", function()
		local m = load()
		m.store.saveSettings(m.store.settings())
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		local before = names()
		field(mock.render(m.panel.render, params)).onValueChange("  Southern Arrow ")
		assert.equal("Southern Arrow", m.store.line(12).nick)
		assert.same(before, names())
		mock.find(mock.render(m.panel.render, params), "Add the Nickname block").onClick()
		assert.equal(before[3] .. " | Southern Arrow", mock.world.names[12])
		assert.is_nil(mock.find(mock.render(m.panel.render, params), "Add the Nickname block"))
		m.auto.renameAll(m.facts.lines())
		run(m)
		assert.equal(before[1], mock.world.names[10])
		field(mock.render(m.panel.render, params)).onValueChange("")
		assert.equal(before[3], mock.world.names[12])
	end)
	it("wait while the name is locked", function()
		local m = load()
		m.naming.update(12)
		m.store.addBlock("SH", "pax", "nickname")
		m.naming.setLock(12, "name", true)
		local before = mock.world.names[12]
		m.naming.setNickname(12, "Arrow")
		assert.equal(before, mock.world.names[12])
		m.naming.setLock(12, "name", false)
		assert.equal(before .. " | Arrow", mock.world.names[12])
	end)
	it("add the block to the edits of an open window too", function()
		local m = load()
		local d = m.settings.copy(m.store.settings())
		d.limit = 80
		m.store.saveDraft(d)
		m.store.addBlock("LC", "pax", "nickname")
		assert.truthy(m.blocks.has(m.store.draft().patterns.pax, "nickname"))
		assert.falsy(m.blocks.has(m.store.draft().patterns.freight, "nickname"))
	end)
end)

describe("numbers that count in each town", function()
	local M
	-- buses in Santa Cruz (stops 200 to 202) and Neuquén (206, 207), all Local
	local function world()
		local m = load()
		M = mock.world.MODES
		mock.world.addLine(20, "a", { 200, 201 }, M.BUS, { 0 })
		mock.world.addLine(21, "b", { 206, 207 }, M.BUS, { 0 })
		mock.world.addLine(22, "c", { 201, 202 }, M.BUS, { 0 })
		mock.world.addLine(23, "d", { 206, 207 }, M.BUS, { 0 })
		for _i, e in ipairs({ 20, 21, 22, 23 }) do m.store.setLine(e, { role = "LC" }) end
		m.store.saveSettings(m.store.settings())
		m.auto.renameAll(m.facts.lines())
		run(m)
		return m
	end
	local function perTown(m, on)
		local s = m.settings.copy(m.store.settings())
		for _i, b in ipairs(s.patterns.pax) do if b.b == "number" then b.count = on == false and "map" or "town" end end
		return s
	end
	local function save(m, s)
		m.naming.clearCache()
		m.store.saveSettings(s)
		m.auto.renameAll(m.facts.lines())
		run(m)
	end
	local function numbers(m)
		local out = {}
		for i, e in ipairs({ 20, 21, 22, 23 }) do out[i] = tonumber(mock.world.names[e]:match("%-(%d+)")) end
		return out
	end
	it("start at 1 in every town, with the oldest line first", function()
		local m = world()
		assert.same({ 1, 2, 3, 4 }, numbers(m))
		save(m, perTown(m))
		assert.same({ 1, 1, 2, 2 }, numbers(m))
		mock.world.addLine(24, "e", { 200, 202 }, M.BUS, { 0 })
		m.naming.setRole(24, "LC")
		assert.truthy(mock.world.names[24]:find("^LC%-B%-003"), mock.world.names[24])
		save(m, perTown(m, false))
		assert.same({ 1, 2, 3, 4 }, numbers(m))
	end)
	it("show in the count before the save", function()
		local m = world()
		assert.equal(3, (m.naming.countChanges(perTown(m), "en")))
	end)
	it("leave a locked name its number", function()
		local m = world()
		m.naming.setLock(22, "name", true) -- 003 in Santa Cruz
		m.naming.setLock(23, "name", true) -- 004 in Neuquén
		mock.world.addLine(24, "e", { 200, 202 }, M.BUS, { 0 })
		mock.world.addLine(25, "f", { 200, 202 }, M.BUS, { 0 })
		m.store.setLine(24, { role = "LC" }); m.store.setLine(25, { role = "LC" })
		save(m, perTown(m))
		assert.same({ 1, 1, 3, 4 }, numbers(m))
		assert.truthy(mock.world.names[24]:find("^LC%-B%-002"), mock.world.names[24])
		assert.truthy(mock.world.names[25]:find("^LC%-B%-004"), mock.world.names[25])
	end)
	it("go to the town a shuttle serves, not to its hub", function()
		local m = load()
		local f = { kind = "pax", typeCode = "B", stops = { stop("Salta", "Airport", 1), stop("Jujuy", nil, 2) } }
		f.stops[1].hub = true
		local route = { m.blocks.new("route") }
		assert.equal("Jujuy", m.engine.homeStop(route, f, "SH").town)
		assert.equal("Salta", m.engine.homeStop(route, f, "RG").town)
		assert.equal("Salta", m.engine.homeStop({ m.blocks.new("first_town") }, f, "SH").town)
	end)
	it("need the town in line and vehicle names", function()
		local m = load()
		local n, v = m.blocks.new("number"), m.blocks.defaultPattern("pax", "vehicle")
		n.count = "town"
		assert.falsy(m.blocks.showsTown({ n }))
		assert.truthy(m.blocks.showsTown({ n, m.blocks.new("route") }))
		assert.truthy(m.blocks.showsTown({ m.blocks.new("number") }))
		assert.falsy(m.blocks.showsTown(v, { n }))
		v[#v + 1] = m.blocks.new("town", "vehicle")
		assert.truthy(m.blocks.showsTown(v, { n }))
	end)
	it("write the town in vehicle names", function()
		local m = world()
		local s = perTown(m)
		s.vehicle.on = true
		s.vehicle.pax = { { b = "town", as = "code" }, { b = "sep", text = "-" }, { b = "line_number", width = 1 }, { b = "sep", text = "." }, { b = "vehicle_number", width = 1 } }
		save(m, s)
		assert.equal("SC-2.1", mock.world.names[1022])
		assert.equal("NEU-2.2", mock.world.names[1024])
	end)
end)
