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
		press(m, "Tools")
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

	it("lists what the last rename changed: names, roles, colors and vehicles", function()
		local m = named()
		assert.same({}, m.undo.changes())
		local before = names()
		api.res.modelRep = { get = function() return {} end }
		mock.world.setParts(1010, { -1, -1 })
		mock.world.setParts(1011, { 0.2, 0.6 })
		local was = m.undo.capture()
		local s = m.settings.copy(m.store.settings())
		s.vehicle.on = true
		m.store.saveSettings(s)
		m.auto.renameAll(m.facts.lines(), nil, was, { [12] = "EX" })
		run(m)
		local function check()
			local by, vehicles = {}, {}
			for _i, l in ipairs(m.undo.changes()) do
				by[l.entity] = l
				for _j, v in ipairs(l.vehicles) do vehicles[v.entity] = v end
			end
			assert.equal("EX", by[12].role.now)
			assert.truthy(by[12].role.was ~= "EX")
			assert.truthy(by[12].renamed)
			assert.equal(before[3], by[12].was)
			assert.equal(mock.world.names[12], by[12].name)
			assert.equal("Vehicle A", vehicles[1010].was)
			assert.equal(mock.world.names[1010], vehicles[1010].name)
			assert.equal("none", vehicles[1010].color.was)
			assert.is_nil(vehicles[1011].color.was) -- its cars had different colors
			assert.truthy(vehicles[1011].color.now)
			if by[10] then assert.is_nil(by[10].role); assert.falsy(by[10].renamed) end
		end
		check()
		m.store.write()
		m.store.reset()
		check()
		m.auto.undoLast()
		run(m)
		assert.same({}, m.undo.changes())
	end)

	it("shows the changes from the message after a rename and from Tools", function()
		local m = named()
		local before = names()
		m.studio.open()
		press(m, "Tools")
		assert.falsy(mock.find(show(m), "Show changes").meta.enabled)
		press(m, "Line names")
		local d = m.settings.copy(m.store.settings())
		d.patterns.pax = { { b = "role", as = "code" }, { b = "number", width = 2 } }
		d.patterns.freight = m.blocks.copy(d.patterns.pax)
		d.vehicle.on = true
		m.store.saveDraft(d)
		mock.hooks.list = {}
		press(m, "Save and rename")
		show(m)
		run(m)
		for _i, step in ipairs(mock.steps) do step() end
		press(m, "Show changes")
		local text = mock.texts(show(m))
		assert.falsy(text:find("hit an error", 1, true), text)
		assert.truthy(text:find("Old name", 1, true), text)
		assert.truthy(text:find(before[1], 1, true), text)
		assert.truthy(text:find("XF01", 1, true), text)
		assert.falsy(text:find("Done. New names", 1, true), text)
		press(m, " changed")
		text = mock.texts(show(m))
		assert.falsy(text:find("hit an error", 1, true), text)
		assert.truthy(text:find("Vehicles of ", 1, true), text)
		press(m, "Back to the lines")
		press(m, "Back")
		text = mock.texts(show(m))
		assert.truthy(text:find("Done. New names", 1, true), text)
		assert.truthy(text:find("Preview", 1, true), text) -- the tab it was opened on
		press(m, "Tools")
		press(m, "Show changes")
		press(m, "Undo")
		run(m)
		assert.same(before, names())
		assert.is_nil(m.undo.available())
		assert.falsy(mock.texts(show(m)):find("Old name", 1, true))
	end)

	it("closes the list of changes when another rename takes its place, and shows errors beside it", function()
		local m = named()
		shorter(m)
		m.studio.open()
		press(m, "Tools"); press(m, "Show changes")
		assert.truthy(mock.texts(show(m)):find("Old name", 1, true))
		local s = m.settings.copy(m.store.settings())
		s.limit = 30
		m.store.saveSettings(s)
		mock.world.names[10] = "Other"
		m.store.line(10).name = "Other"
		m.auto.renameAll(m.facts.lines())
		run(m)
		assert.falsy(mock.texts(show(m)):find("Old name", 1, true))
		press(m, "Show changes")
		m.studio.open()
		local d = m.settings.copy(m.store.settings())
		d.limit = 40
		m.store.saveDraft(d)
		mock.hooks.list = {}
		press(m, "Tools"); press(m, "Show changes")
		m.store.saveDraft = function() return false end
		press(m, "Discard changes"); press(m, "Click again to discard")
		local text = mock.texts(show(m))
		assert.truthy(text:find("Old name", 1, true), text)
		assert.truthy(text:find("Could not save your changes", 1, true), text)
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

	it("gives a line another number when a line built since then has its old one", function()
		local m = named()
		local old = m.store.line(12).n
		local was = m.undo.capture()
		local s = m.settings.copy(m.store.settings())
		s.rules = { { to = "EX", when = { { k = "type", v = "B" }, { k = "name", at = "any", v = "Central" } } } }
		m.store.saveSettings(s)
		m.auto.renameAll(m.facts.lines(), nil, was, { [12] = "EX" })
		run(m)
		assert.equal("EX", m.store.line(12).role)
		mock.world.addLine(13, "Line 13", { 205, 206 }, mock.world.MODES.BUS, { 0 })
		m.naming.setRole(13, "SH")
		assert.equal(old, m.store.line(13).n)
		m.auto.undoLast()
		run(m)
		assert.equal("SH", m.store.line(12).role)
		assert.truthy(m.store.line(12).n ~= old)
		assert.truthy(mock.world.names[12] ~= mock.world.names[13])
	end)
	it("does not lock a line again that was unlocked since", function()
		local m = named()
		mock.world.names[12] = "Mine"
		m.naming.setLock(12, "name", true)
		shorter(m)
		m.naming.unlockAll()
		m.auto.undoLast()
		run(m)
		scan(m, 4)
		assert.falsy(m.store.line(12).nameLock)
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
	it("leave a line alone that the mod never named", function()
		local m = load()
		m.naming.setNickname(12, "Arrow")
		assert.equal("Bus line", mock.world.names[12])
		assert.equal("Arrow", m.store.line(12).nick)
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

describe("roles of the player's own", function()
	local METRO = { key = "own1", like = "LC", code = "MT", name = "Metro", color = "112233" }
	local function with(m, change)
		local s = m.settings.copy(m.store.settings())
		s.ownRoles = { m.settings.copy(METRO) }
		if change then change(s) end
		m.store.saveSettings(s)
		return m.store.settings()
	end
	it("name and color a line, and work like the role they were based on", function()
		local m = load()
		with(m, function(s) s.patterns.roles.own1 = { { b = "role", as = "name" }, { b = "sep", text = " " }, { b = "number", width = 1 }, { b = "direction" } } end)
		m.naming.setRole(12, "own1")
		assert.equal("Metro 1", mock.world.names[12])
		local c = mock.world.components[12][6].color
		assert.equal("112233", m.roles.hex(c.x, c.y, c.z))
		local ctx = m.naming.context(12, m.store.settings(), "en", "own1", 1)
		assert.equal("LC", ctx.roleBase)
		local f = { kind = "pax", typeCode = "B", stops = {}, directionText = { code = "CW", word = "Clockwise" } }
		assert.equal("Metro 1 CW", (m.engine.render(m.store.settings().patterns.roles.own1, f, ctx)))
	end)
	it("have a button in the line window and a place on every tab", function()
		local m = load()
		with(m)
		mock.find(mock.render(m.panel.render, { entityId = 12, ownershipState = "Player" }), "MT").onClick()
		assert.equal("own1", m.store.line(12).role)
		m.studio.open()
		for _i, tab in ipairs({ "Line names", "Vehicle names", "Roles and names", "Colors" }) do
			press(m, tab)
			if tab == "Roles and names" then press(m, ">") end -- the second page
			local texts = mock.texts(show(m))
			assert.falsy(texts:find("hit an error", 1, true), texts)
			assert.truthy(texts:find("MT", 1, true) or tab == "Roles and names" and texts:find("Works like", 1, true), tab .. texts)
		end
	end)
	it("give their lines back to the mod when they are removed", function()
		local m = load()
		with(m)
		m.naming.setRole(12, "own1")
		local s = m.settings.copy(m.store.settings())
		s.ownRoles = {}
		m.store.saveSettings(s)
		assert.falsy(mock.texts(mock.render(m.panel.render, { entityId = 12, ownershipState = "Player" })):find("MT", 1, true))
		m.auto.renameAll(m.facts.lines())
		run(m)
		assert.equal("SH", m.store.line(12).role)
	end)
	it("are added and removed in the window, also while one is selected", function()
		local m = load()
		m.studio.open()
		press(m, "Roles and names")
		press(m, "+ Add a role")
		press(m, "Line names")
		press(m, "New role")
		press(m, "Roles and names")
		assert.truthy(mock.texts(show(m)):find("Works like LC Local", 1, true), mock.texts(show(m)))
		press(m, "Remove")
		press(m, "Line names")
		local texts = mock.texts(show(m))
		assert.falsy(texts:find("hit an error", 1, true), texts)
		assert.falsy(texts:find("New role", 1, true))
	end)
	it("survive a save and a load, broken ones do not", function()
		local m = load()
		local s = m.settings.normalize({ ownRoles = { METRO, { key = "LC", like = "LC" }, { key = "x", like = "??" }, METRO },
			rules = { { to = "own1", when = { { k = "type", v = "TM" }, { k = "??" } } }, { to = "gone", when = {} } } })
		assert.equal(1, #s.ownRoles)
		assert.equal(1, #s.rules)
		assert.equal(1, #s.rules[1].when)
		assert.truthy(m.settings.same(s, m.settings.normalize(s)))
	end)
end)

describe("the player's rules", function()
	local function fits(m, when, f, to) return require(MOD_ID .. "::/line_name_studio/rules.lua").fits({ to = to or "LC", when = when }, f, {}) end
	it("compare what the plan lists", function()
		local m = load()
		local f = m.facts.line(12) -- a bus from Neuquén Central Station, a hub, to Neuquén Plaza
		assert.truthy(fits(m, { { k = "type", v = "B" } }, f))
		assert.falsy(fits(m, { { k = "type", v = "B", no = true } }, f))
		assert.truthy(fits(m, { { k = "kind", v = "pax" }, { k = "hub" } }, f))
		assert.falsy(fits(m, { { k = "hub", no = true } }, f))
		assert.truthy(fits(m, { { k = "stops", op = "is", v = 2 }, { k = "towns", op = "max", v = 1 } }, f))
		assert.falsy(fits(m, { { k = "stops", op = "min", v = 3 } }, f))
		assert.falsy(fits(m, { { k = "distance", op = "min", v = 1 } }, f))
		assert.truthy(fits(m, { { k = "name", at = "any", v = "neuquen plaza" } }, f))
		assert.falsy(fits(m, { { k = "name", at = "first", v = "plaza" } }, f))
		assert.truthy(fits(m, { { k = "name", at = "last", v = "plaza" } }, f))
		assert.truthy(fits(m, { { k = "name", at = "any", v = "subway", no = true } }, f))
		local oil = m.facts.line(11)
		assert.truthy(fits(m, { { k = "cargo", v = "oil" }, { k = "industry" } }, oil, "FR"))
		assert.falsy(fits(m, { { k = "cargo", v = "fish" } }, oil, "FR"))
	end)
	it("tell underground, ground and elevated stops apart", function()
		local m = load()
		local w = mock.world
		local TYPES = api.type.enum.BaseEdgeType
		local function at(first, last)
			require(MOD_ID .. "::/line_name_studio/levels.lua").forget()
			w.setLevel(205, table.unpack(first)); w.setLevel(206, table.unpack(last))
			return m.facts.line(12)
		end
		local function level(v, where, no) return { { k = "level", v = v, at = where, no = no } } end
		local f = at({ 40, TYPES.NORMAL }, { 51, TYPES.NORMAL })
		assert.truthy(fits(m, level("under", "any"), f))
		assert.truthy(fits(m, level("under", "first"), f))
		assert.falsy(fits(m, level("under", "last"), f))
		assert.truthy(fits(m, level("ground", "last"), f))
		assert.falsy(fits(m, level("over", "any"), f))
		assert.truthy(fits(m, level("over", "any", true), f))
		f = at({ 58, nil, true }, { 47.5, nil, true }) -- in the station's own network; 2.5 m down is still the ground
		assert.truthy(fits(m, level("over", "first"), f))
		assert.truthy(fits(m, level("ground", "last"), f))
		f = at({ 50, TYPES.BRIDGE }, { 50, TYPES.TUNNEL }) -- a street that is a bridge or a tunnel says it by itself
		assert.truthy(fits(m, level("over", "first"), f))
		assert.truthy(fits(m, level("under", "last"), f))
		f = at({ 50, TYPES.NORMAL, false, TYPES.TUNNEL }, { 50, nil, false, TYPES.BRIDGE }) -- a platform that ends at a tunnel, at a bridge
		assert.truthy(fits(m, level("ground", "first"), f))
		assert.truthy(fits(m, level("ground", "last"), f))
	end)
	it("fit no level when the game can't say, and a ship is always on the ground", function()
		local m = load()
		require(MOD_ID .. "::/line_name_studio/levels.lua").forget()
		local f = m.facts.line(12) -- its stations have no terminals here
		for _i, v in ipairs({ "under", "ground", "over" }) do
			assert.falsy(fits(m, { { k = "level", v = v, at = "any" } }, f))
			assert.falsy(fits(m, { { k = "level", v = v, at = "any", no = true } }, f))
		end
		mock.world.setLevel(206, 50, 0) -- the other end is known now, asked again at once
		assert.truthy(fits(m, { { k = "level", v = "ground", at = "any" } }, f))
		assert.truthy(fits(m, { { k = "level", v = "under", at = "any", no = true } }, f))
		assert.falsy(fits(m, { { k = "level", v = "ground", at = "all" } }, f)) -- one stop is still unknown
		assert.falsy(fits(m, { { k = "level", v = "under", at = "all", no = true } }, f))
		assert.falsy(fits(m, { { k = "level", v = "under", at = "all" } }, f))
		mock.world.setLevel(205, 90, 0)
		mock.world.setType(12, mock.world.MODES.SHIP)
		assert.truthy(fits(m, { { k = "level", v = "ground", at = "first" } }, m.facts.line(12)))
	end)
	it("read no level for lines while no rule asks for one", function()
		local m = load()
		local n, was = 0, api.engine.terrain.getHeightAt
		mock.world.setLevel(205, 40, 0)
		api.engine.terrain.getHeightAt = function(p) n = n + 1; return was(p) end
		local s = m.settings.copy(m.store.settings())
		s.rules = { { to = "EX", when = { { k = "type", v = "B" } } } }
		m.store.saveSettings(s)
		m.naming.pick(m.facts.line(12), m.store.settings())
		assert.equal(0, n)
	end)
	it("open from a role's Rules button, which starts the first one", function()
		local m = load()
		m.studio.open()
		press(m, "Roles and names"); press(m, "+ Add a role")
		local function pressRules() -- the one in the role's row; the first is the list button on top
			local all = {}
			local function walk(n)
				if type(n) ~= "table" then return end
				if n.__kind == "Button" and mock.texts(n.content or {}) == "Rules" then all[#all + 1] = n end
				for k, v in pairs(n) do if type(v) == "table" and k ~= "meta" then walk(v) end end
			end
			walk(show(m))
			for _i, b in ipairs(all) do if b.meta.tooltip then return b.onClick() end end
			error("no Rules button in the role's row")
		end
		pressRules()
		local texts = mock.texts(show(m))
		assert.truthy(texts:find("Rule 1 of 1", 1, true), texts)
		assert.truthy(texts:find("1. R1 New role", 1, true), texts)
		press(m, "+ Level of a stop")
		press(m, "Elevated")
		assert.truthy(mock.texts(show(m)):find("Any stop: Elevated", 1, true), mock.texts(show(m)))
		press(m, "All stops")
		assert.truthy(mock.texts(show(m)):find("All stops: Elevated", 1, true), mock.texts(show(m)))
		press(m, "Types") -- "Roles" is in the tab's name too: the tab, then the list it opens with
		m.studio.open(); mock.hooks.list = {}
		press(m, "Roles and names")
		pressRules()
		assert.truthy(mock.texts(show(m)):find("Rule 1 of 1", 1, true)) -- it has a rule now: no second one
		press(m, "+ Add a rule")
		assert.truthy(mock.texts(show(m)):find("2. R1 New role", 1, true))
	end)
	it("ask for any stop or for all stops, and is not is about each stop", function()
		local m = load()
		local function at(a, b)
			mock.world.setLevel(205, a, 0); mock.world.setLevel(206, b, 0)
			require(MOD_ID .. "::/line_name_studio/levels.lua").forget()
			return m.facts.line(12)
		end
		local function under(f, where, no) return fits(m, { { k = "level", v = "under", at = where, no = no } }, f) end
		--                         any    all    any, is not  all, is not
		for _i, case in ipairs({ { 40, 40, true, true, false, false }, { 40, 50, true, false, true, false }, { 50, 50, false, false, true, true } }) do
			local f = at(case[1], case[2])
			assert.equal(case[3], under(f, "any"))
			assert.equal(case[4], under(f, "all"))
			assert.equal(case[5], under(f, "any", true))
			assert.equal(case[6], under(f, "all", true))
		end
		local f = m.facts.line(12) -- Neuquén Central Station to Neuquén Plaza
		local function has(v, where, no) return fits(m, { { k = "name", v = v, at = where, no = no } }, f) end
		assert.truthy(has("neuquen", "all"))
		assert.falsy(has("plaza", "all"))
		assert.truthy(has("plaza", "any", true))
		assert.falsy(has("plaza", "all", true))
		assert.truthy(has("subway", "all", true))
		assert.equal("all", m.settings.normalize({ rules = { { to = "LC", when = { { k = "name", at = "all", v = "x" } } } } }).rules[1].when[1].at)
	end)
	it("read a level again for every batch", function()
		local m = load()
		mock.world.setLevel(205, 40, 0)
		local f = m.facts.line(12)
		local when = { { k = "level", v = "under", at = "first" } }
		assert.truthy(fits(m, when, f))
		mock.world.setLevel(205, 50, 0)
		m.facts.begin()
		assert.falsy(fits(m, when, f))
		m.facts.finish()
	end)
	it("can't be opened from a role without one when the list is full", function()
		load()
		local tab = require(MOD_ID .. "::/line_name_studio/tab_rules.lua")
		local d = { rules = {} }
		for i = 1, 20 do d.rules[i] = { to = "LC", when = {} } end
		assert.falsy(tab.canShow(d, "own1"))
		assert.truthy(tab.canShow(d, "LC"))
		d.rules[20] = nil
		assert.truthy(tab.canShow(d, "own1"))
	end)
	it("keep where a level is asked for", function()
		local m = load()
		local s = m.settings.normalize({ rules = { { to = "LC", when = { { k = "level", v = "over", at = "last" }, { k = "level", v = "under", at = "??" } } } } })
		assert.equal("last", s.rules[1].when[1].at)
		assert.equal("any", s.rules[1].when[2].at)
	end)
	it("do nothing without a filled-in condition, or for the other kind of line", function()
		local m = load()
		local f = m.facts.line(12)
		assert.falsy(fits(m, {}, f))
		assert.falsy(fits(m, { { k = "name", at = "any", v = " ", no = true } }, f))
		assert.falsy(fits(m, { { k = "type", v = "B" } }, f, "FR"))
	end)
	local function saveRule(m)
		local s = m.settings.copy(m.store.settings())
		s.rules = { { to = "EX", when = { { k = "type", v = "B" } } }, { to = "RG", when = { { k = "type", v = "B" } } } }
		m.store.saveSettings(s)
	end
	it("name new lines, the first one that fits wins, and older lines keep their role", function()
		local m = load()
		m.store.saveSettings(m.store.settings())
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		saveRule(m)
		mock.world.addLine(13, "Line 13", { 205, 206 }, mock.world.MODES.BUS, { 0 })
		scan(m)
		assert.equal("EX", m.store.line(13).role)
		m.auto.renameAll(m.facts.lines())
		run(m)
		assert.equal("SH", m.store.line(12).role)
	end)
	it("reach every line with Pick every role again, after a count, and it can be undone", function()
		local m = load()
		m.store.saveSettings(m.store.settings())
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		m.naming.setRole(10, "FR")
		m.naming.setLock(10, "name", true)
		saveRule(m)
		local before = names()
		m.studio.open()
		press(m, "Roles and names"); press(m, "Rules")
		press(m, "Pick every role again")
		assert.same(before, names())
		assert.truthy(mock.texts(show(m)):find("New role", 1, true))
		press(m, "Change these roles: 1")
		run(m)
		assert.equal("EX", m.store.line(12).role)
		assert.equal("FR", m.store.line(10).role)
		m.auto.undoLast()
		run(m)
		assert.same(before, names())
		assert.equal("SH", m.store.line(12).role)
	end)
	it("are made in the window with every kind of condition", function()
		local m = load()
		m.studio.open()
		press(m, "Roles and names"); press(m, "Rules")
		for _i, def in ipairs(require(MOD_ID .. "::/line_name_studio/rules.lua").CONDITIONS) do
			press(m, "+ Add a rule")
			press(m, "+ " .. def.name)
			local texts = mock.texts(show(m))
			assert.falsy(texts:find("hit an error", 1, true), texts)
			assert.truthy(texts:find(def.form == "words" and "does nothing yet" or "Lines that fit now", 1, true), texts)
		end
		press(m, "Check earlier")
		press(m, "Remove this rule")
		assert.truthy(mock.texts(show(m)):find("of 9", 1, true))
	end)
	it("move the distance that makes a line Intercity", function()
		local m = load()
		mock.world.addLine(21, "Bus", { 200, 206 }, mock.world.MODES.BUS, { 0 })
		mock.world.centers[101] = { x = 3000, y = 4000 } -- 5 km
		local s = m.settings.copy(m.store.settings())
		assert.equal("IC", m.naming.pick(m.facts.line(21), s))
		s.intercity = 6000
		assert.equal("RG", m.naming.pick(m.facts.line(21), s))
		assert.truthy(m.naming.role("IC", s, "en").detect:find("are 6 km or more", 1, true))
	end)
end)

describe("the languages", function()
	it("break long Chinese and Japanese texts, not before a closing mark", function()
		load()
		local ui = require(MOD_ID .. "::/line_name_studio/ui.lua")
		assert.equal("线路只有一\n个站点。", ui.wrap("线路只有一个站点。", 10))
		assert.equal("在“选项”\n中选择", ui.wrap("在“选项”中选择", 9))
		assert.equal("노선에 역이\n하나뿐이면", ui.wrap("노선에 역이 하나뿐이면", 12))
		assert.equal("one two\nthree", ui.wrap("one two three", 8))
	end)
	it("open every tab without an error", function()
		local strings = require("json").decode(read_file("src/" .. MOD_ID .. "/strings.json"))
		for lang, t in pairs(strings) do
			local m = load()
			_ = function(s) return t[s] or s end -- luacheck: ignore 121
			m.studio.open()
			for _i, tab in ipairs({ "Options", "Tools", "Personal Setups", "Colors", "Vehicle names", "Roles and names", "Line names" }) do
				press(m, t[tab])
				local texts = mock.texts(show(m))
				assert.falsy(texts:find(t["Line Name Studio hit an error. See stdout.txt."], 1, true), lang .. " " .. tab .. texts)
			end
		end
		mock.reset()
	end)
end)
