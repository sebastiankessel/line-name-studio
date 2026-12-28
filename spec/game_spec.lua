local mock = require("mock_game")

local function load()
	mock.reset()
	return {
		store = require(MOD_ID .. "::/line_name_studio/store.lua"),
		naming = require(MOD_ID .. "::/line_name_studio/naming.lua"),
		facts = require(MOD_ID .. "::/line_name_studio/facts.lua"),
		auto = require(MOD_ID .. "::/line_name_studio/auto.lua"),
		studio = require(MOD_ID .. "::/line_name_studio/studio.lua"),
		panel = require(MOD_ID .. "::/line_name_studio/panel.lua"),
		ui = require(MOD_ID .. "::/line_name_studio/ui.lua"),
		roles = require(MOD_ID .. "::/line_name_studio/roles.lua"),
		guess = require(MOD_ID .. "::/line_name_studio/guess.lua"),
	}
end

describe("facts", function()
	it("reads stops, towns, industries, cargo and type", function()
		local m = load()
		local f = m.facts.line(11)
		assert.equal("freight", f.kind)
		assert.equal("R", f.typeCode)
		assert.equal("Neuquén", f.stops[1].town)
		assert.equal("Río Negro Refinery", f.stops[2].industry)
		assert.equal("Oil", f.cargos[2].name)
		local p = m.facts.line(12)
		assert.equal("pax", p.kind)
		assert.equal("B", p.typeCode)
		assert.truthy(p.stops[1].hub)
	end)
	it("tells a loop's direction, and no direction for out-and-back lines", function()
		local m = load()
		local function pts(list)
			local out = {}
			for i, p in ipairs(list) do out[i] = { group = p[3] or i, x = p[1], y = p[2] } end
			return out
		end
		-- x east, y north: east, then north, then west is a left turn, counterclockwise
		assert.equal("ccw", m.facts.direction(pts({ { 0, 0 }, { 100, 0 }, { 100, 100 }, { 0, 100 } })))
		assert.equal("cw", m.facts.direction(pts({ { 0, 0 }, { 0, 100 }, { 100, 100 }, { 100, 0 } })))
		assert.is_nil(m.facts.direction(pts({ { 0, 0 }, { 100, 0 } })))
		assert.is_nil(m.facts.direction(pts({ { 0, 0, 1 }, { 100, 0, 2 }, { 100, 100, 3 }, { 100, 0, 2 } })))
		assert.is_nil(m.facts.direction({ { group = 1, x = 0, y = 0 }, { group = 2 }, { group = 3, x = 5, y = 5 } }))
	end)
	it("calls a town loop past a station Local, and a station shuttle or a loop to another town's station Shuttle", function()
		local m = load()
		local w = mock.world
		local function place(group, x, y)
			local p = w.components[group + 100][8].catchmentAreas[1].position
			p.x, p.y = x, y
		end
		local function role(...)
			w.addLine(20, "Line", { ... }, w.MODES.BUS, { 0 })
			local f = m.facts.line(20)
			return m.guess.role(f), f
		end
		w.addLine(30, "Train", { 200, 204 }, w.MODES.TRAIN, { 0 }) -- makes 200 a station in Santa Cruz
		place(200, 0, 0); place(201, 1000, 0); place(202, 500, 900)
		local got, f = role(200, 201, 202)
		assert.truthy(f.stops[1].hub)
		assert.equal("ccw", f.direction)
		assert.equal("LC", got)
		assert.equal("SH", (role(200, 201, 202, 201))) -- out and back
		assert.equal("SH", (role(200, 201)))
		place(206, 500, 900) -- a stop in Neuquén
		got, f = role(206, 201, 200) -- round, to the station of another town
		assert.equal("ccw", m.facts.direction({ f.stops[3], f.stops[2], f.stops[1] }))
		assert.equal("cw", f.direction)
		assert.equal("SH", got)
	end)
	it("makes a town loop an older version called a Shuttle Local when it is named again", function()
		local m = load()
		local w = mock.world
		w.addLine(30, "Train", { 200, 204 }, w.MODES.TRAIN, { 0 })
		local p = w.components[302][8].catchmentAreas[1].position
		p.x, p.y = 500, 900
		w.addLine(20, "Line", { 200, 201, 202 }, w.MODES.BUS, { 0 })
		m.store.setLine(20, { role = "SH", t = "B", n = 1, guessed = "2," .. m.facts.signature(m.facts.line(20)) })
		m.naming.update(20)
		assert.equal("LC", m.store.line(20).role)
		m.naming.setRole(20, "SH") -- the player's own choice stays
		m.naming.update(20)
		assert.equal("SH", m.store.line(20).role)
	end)
	it("gives a line along a bent street no direction, in its name as in the Line Manager", function()
		local m = load()
		local w = mock.world
		w.addLine(20, "Line", { 200, 201, 202 }, w.MODES.BUS, { 0 })
		local p = w.components[302][8].catchmentAreas[1].position
		p.x, p.y = 2000, 900 -- the straight way home is 0.93 of the way out
		assert.is_nil(m.facts.loop(20))
		assert.is_nil(m.facts.line(20).direction)
		p.x = 500
		assert.equal("ccw", m.facts.loop(20).direction)
		assert.equal("ccw", m.facts.line(20).direction)
	end)
end)

describe("the distance between a line's towns", function()
	it("decides Intercity or Regional, for any vehicle", function()
		local m = load()
		local M = mock.world.MODES
		for i, mode in ipairs({ M.BUS, M.TRAM, M.TRAIN, M.SHIP }) do
			local line = 20 + i
			mock.world.addLine(line, "Line", { 200, 206 }, mode, { 0 })
			mock.world.centers[101] = { x = 3000, y = 0 }
			assert.equal("RG", m.guess.role(m.facts.line(line)))
			mock.world.centers[101] = { x = 3000, y = 4000 } -- 5 km
			assert.equal("IC", m.guess.role(m.facts.line(line)))
		end
	end)
	it("goes by the stops when the game does not give the towns' centers", function()
		local m = load()
		mock.world.centers = { [100] = { x = 0, y = 0 } }
		mock.world.addLine(21, "Bus", { 200, 206 }, mock.world.MODES.BUS, { 0 }) -- stops 6 km apart
		assert.is_nil(m.facts.line(21).stops[1].townX)
		assert.equal("IC", m.guess.role(m.facts.line(21)))
	end)
end)

describe("the last stop of a freight line", function()
	it("is in a town only when it reaches town buildings", function()
		local m = load()
		assert.is_true(m.facts.line(10).stops[3].townGoods)
		assert.is_true(m.facts.line(10).stops[1].townGoods) -- both ends: the line may have been built from the town
		assert.is_nil(m.facts.line(10).stops[2].townGoods)
		mock.world.catch[302] = {}
		assert.is_false(m.facts.line(10).stops[3].townGoods)
		local kept = api.type.ComponentType.TOWN_BUILDING
		api.type.ComponentType.TOWN_BUILDING = nil
		local unknown = m.facts.line(10).stops[3].townGoods
		api.type.ComponentType.TOWN_BUILDING = kept -- every world shares this table
		assert.is_nil(unknown)
	end)
	it("passes an industry that has nothing to do with the line's cargo", function()
		local m = load()
		local w = mock.world
		w.addLine(21, "Truck", { 203, 202 }, w.MODES.TRUCK, { 1 })
		w.setIndustry(703, {}, { 1 }) -- the first stop's makes the line's fuel
		local function ends() w.catch[302] = { 702, 900 }; local f = m.facts.line(21); return f.stops[1].passing, f.stops[2].passing, m.guess.role(f) end
		w.names[702] = "Farm"
		w.setIndustry(702, { 2 }, { 3 })
		local first, last, role = ends()
		assert.is_nil(first)
		assert.is_true(last)
		assert.equal("DL", role)
		w.setIndustry(702, { 2, 1 }, {}) -- now it takes fuel
		first, last, role = ends()
		assert.is_nil(last)
		assert.equal("FR", role)
		w.components[5702] = nil -- the game can't say: as before, an industry is an industry
		first, last, role = ends()
		assert.is_nil(last)
		assert.equal("FR", role)
	end)
	it("guesses again when a town grows around a first stop that passes an industry, but not when the cargo is switched off", function()
		local m = load()
		local w = mock.world
		w.addLine(21, "Truck", { 203, 202 }, w.MODES.TRUCK, { 1 })
		w.setIndustry(703, { 2 }, { 3 }) -- nothing to do with the line's fuel
		w.catch[302] = {}
		m.store.saveSettings(m.store.settings())
		m.naming.update(21, { force = true })
		assert.equal("XF", m.store.line(21).role)
		w.catch[303] = { 703, 900 } -- the town grew
		m.naming.update(21, { force = true })
		assert.equal("DL", m.store.line(21).role)
		local read = m.facts.line
		m.facts.line = function(...) local f = read(...); f.cargos, f.stops[1].passing = {}, nil; return f end
		m.naming.update(21, { force = true })
		assert.equal("DL", m.store.line(21).role)
		m.facts.line = read
	end)
	it("knows a line that takes people from homes to a station by the homes at its other stops", function()
		local m = load()
		local w, PERSONS = mock.world, api.type.ComponentType.PERSON_CAPACITY
		w.components[801] = { [PERSONS] = { type = 0, capacity = 500 } }
		w.components[802] = { [PERSONS] = { type = 1, capacity = 400 } }
		w.components[803] = { [PERSONS] = { type = 2, capacity = 100 } }
		local function toHub() return m.facts.line(12).homesToHub() end
		w.people[306] = { 801, 802 }
		assert.is_true(toHub())
		w.people[306] = { 801, 802, 803 } -- as many shops and workplaces as homes
		assert.is_false(toHub())
		w.people[306] = {}
		assert.is_false(toHub())
		w.people[306] = { 801 }
		w.addLine(21, "Bus", { 206, 202 }, w.MODES.BUS, { 0 }) -- no hub
		w.setLoad(21, { 0 })
		assert.is_false(m.facts.line(21).homesToHub())
	end)
	it("knows a stop on the way by the name of any industry it reaches", function()
		local m = load()
		local w = mock.world
		w.names[702], w.names[703] = "Farm", "Oil Well"
		w.setIndustry(702, {}, {}); w.setIndustry(703, {}, {})
		w.addLine(21, "Bus", { 200, 202, 201 }, w.MODES.BUS, { 0 })
		w.catch[302] = { 702, 703 }
		w.names[202] = "Oil Well 2"
		assert.is_true(m.facts.line(21).stops[2].workplaceNamed)
		w.names[202] = "Main Street"
		assert.is_false(m.facts.line(21).stops[2].workplaceNamed)
	end)
	it("changes a role an older version guessed when the line is named again, not before", function()
		local m = load()
		mock.world.catch[302], mock.world.catch[300] = {}, {}
		mock.world.addLine(21, "DL-T-001", { 200, 202 }, mock.world.MODES.TRUCK, { 1 })
		m.store.saveSettings(m.store.settings())
		m.naming.update(21)
		local rec = m.store.line(21)
		-- as revision 4 left it
		rec.role, rec.guessed, rec.n = "DL", m.facts.signature(m.facts.line(21)), 1
		m.store.setLine(21, rec)
		for _i = 1, m.auto.SCAN_EVERY * 20 do m.auto.tick() end
		assert.equal("DL", m.store.line(21).role)
		m.naming.update(21, { force = true })
		assert.equal("XF", m.store.line(21).role)
		mock.world.catch[302] = { 900 } -- the town grew around its last stop
		m.naming.update(21, { force = true })
		assert.equal("DL", m.store.line(21).role)
		mock.world.catch[302] = {}
		m.naming.update(21, { force = true })
		assert.equal("XF", m.store.line(21).role)
		mock.world.catch[300] = { 900 } -- and around its first: which end is which does not matter
		m.naming.update(21, { force = true })
		assert.equal("DL", m.store.line(21).role)
		mock.world.catch[300] = {}
		m.naming.setRole(21, "DL") -- the player's own choice stays
		m.naming.update(21, { force = true })
		assert.equal("DL", m.store.line(21).role)
	end)
end)

describe("naming", function()
	it("names a line from its facts and keeps the role its name starts with", function()
		local m = load()
		assert.equal("renamed", m.naming.update(10))
		assert.equal("XF-TM-001 | Santa Cruz | Fuel, Stone, Fish", mock.world.names[10])
		assert.equal("same", m.naming.update(10))
	end)
	it("leaves a line's name alone when every block of its pattern is left out", function()
		local m = load()
		m.store.settings().patterns.pax = { { b = "direction" } }
		assert.equal("same", m.naming.update(12))
		assert.equal("Bus line", mock.world.names[12])
	end)
	it("locks a name the player changed by hand", function()
		local m = load()
		m.naming.update(11)
		mock.world.names[11] = "My own name"
		assert.equal("locked", m.naming.update(11))
		assert.equal("My own name", mock.world.names[11])
		assert.truthy(m.store.line(11).nameLock)
	end)
	it("stays unlocked after an unlock, until the next rename by hand", function()
		local m = load()
		m.naming.update(11)
		mock.world.names[11] = "Mine"
		assert.truthy(m.naming.noticeRename(11))
		assert.falsy(m.naming.noticeRename(11)) -- it has its lock
		m.naming.unlockAll()
		assert.same({ 0, 0 }, { m.naming.lockCounts() })
		assert.equal("Mine", mock.world.names[11])
		assert.falsy(m.naming.noticeRename(11))
		assert.equal("renamed", m.naming.update(11))
		mock.world.names[11] = "Mine"
		assert.falsy(m.naming.noticeRename(11)) -- can be the game, still showing the old name
		mock.world.names[11] = m.store.line(11).name
		m.naming.noticeRename(11)
		mock.world.names[11] = "Mine" -- the game took the mod's name, so this is the player again
		assert.truthy(m.naming.noticeRename(11))
	end)
	it("leaves the vehicle colors of a line with Color locked", function()
		local m = load()
		m.store.settings().colors.vehicle = "cargo"
		m.naming.lockAll()
		m.naming.update(11)
		for _i, cmd in ipairs(mock.world.sent) do assert.truthy(cmd.kind ~= "color") end
		m.naming.unlockAll()
		m.naming.update(11)
		local n = 0
		for _i, cmd in ipairs(mock.world.sent) do if cmd.kind == "color" then n = n + 1 end end
		assert.equal(3, n) -- the line and its two vehicles
	end)
	it("numbers lines per role and type", function()
		local m = load()
		m.naming.setRole(10, "FR")
		m.naming.setRole(11, "FR")
		assert.truthy(mock.world.names[10]:find("^CA%-") or mock.world.names[10]:find("^FR%-TM%-001"))
		assert.truthy(mock.world.names[11]:find("^FR%-R%-001"))
	end)
	it("sets the role color", function()
		local m = load()
		m.naming.setRole(12, "SH")
		local c = mock.world.components[12][6].color
		assert.truthy(math.abs(c.x - 0x1a / 255) < 0.01)
	end)
end)

describe("background work", function()
	local function started(m)
		m.store.saveSettings(m.store.settings())
		m.store.write()
	end
	local function steps(m, n) for _i = 1, n do m.auto.tick() end end

	it("keeps every record when the game cannot list the lines", function()
		local m = load()
		started(m)
		m.naming.update(10); m.naming.update(11)
		local lines = api.engine.system.lineSystem
		local real = lines.getLinesForPlayer
		lines.getLinesForPlayer = function() error("not now") end
		steps(m, m.auto.LIST_EVERY + m.auto.SCAN_EVERY)
		lines.getLinesForPlayer = function() return {} end
		steps(m, m.auto.LIST_EVERY + m.auto.SCAN_EVERY)
		lines.getLinesForPlayer = real
		assert.truthy(m.store.line(10))
		assert.truthy(m.store.line(11))
	end)

	it("locks a name the player changed, also with every automatic switch off", function()
		local m = load()
		local s = m.store.settings()
		s.auto.nameNew, s.auto.follow = false, false
		started(m)
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		steps(m, m.auto.SCAN_EVERY)
		mock.world.names[12] = "My own name"
		steps(m, m.auto.SCAN_EVERY)
		assert.falsy(m.store.line(12).nameLock) -- seen once
		steps(m, m.auto.SCAN_EVERY)
		assert.truthy(m.store.line(12).nameLock)
		assert.falsy(m.store.line(10).nameLock)
	end)

	it("names a new line on the next scan", function()
		local m = load()
		started(m)
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		steps(m, m.auto.SCAN_EVERY) -- a first scan lists the lines
		mock.world.addLine(13, "Line 13", { 205, 206 }, mock.world.MODES.BUS, { 0 })
		steps(m, m.auto.SCAN_EVERY)
		assert.truthy(m.store.line(13))
		assert.truthy(mock.world.names[13] ~= "Line 13", mock.world.names[13])
	end)

	-- a big save: 200 more lines, all named and with nothing left to do
	local function big()
		local m = load()
		started(m)
		local w = mock.world
		for e = 2001, 2200 do w.addLine(e, "Line " .. e, { 205, 206 }, w.MODES.BUS, { 0 }) end
		for _i, e in ipairs(m.facts.lines()) do m.naming.update(e) end
		steps(m, m.auto.SCAN_EVERY * 40)
		return m, w
	end

	it("renames a new line one scan after each stop, also in a big save", function()
		local m, w = big()
		w.addLine(9000, "New line", { 200, 201 }, w.MODES.TRAM, { 1 })
		steps(m, m.auto.SCAN_EVERY)
		for _i, stop in ipairs({ 202, 203, 204 }) do
			local stops = w.components[9000][1].stops
			stops[#stops + 1] = { stationGroup = stop, station = 0, stopConfig = stops[1].stopConfig }
			local sig = m.store.line(9000).sig
			steps(m, m.auto.SCAN_EVERY)
			assert.truthy(m.store.line(9000).sig ~= sig, "stop " .. stop)
		end
	end)

	it("finds an old line the player edits within a few scans", function()
		local m, w = big()
		local sig = m.store.line(2150).sig
		local stops = w.components[2150][1].stops
		stops[#stops + 1] = { stationGroup = 200, station = 0, stopConfig = stops[1].stopConfig }
		steps(m, m.auto.SCAN_EVERY * 8)
		assert.truthy(m.store.line(2150).sig ~= sig)
	end)

	it("follows every line when many change at once", function()
		local m, w = big()
		local sigs = {}
		for e = 2001, 2030 do
			sigs[e] = m.store.line(e).sig
			local stops = w.components[e][1].stops
			stops[#stops + 1] = { stationGroup = 200, station = 0, stopConfig = stops[1].stopConfig }
		end
		steps(m, m.auto.SCAN_EVERY * 14)
		for e, sig in pairs(sigs) do assert.truthy(m.store.line(e).sig ~= sig, "line " .. e) end
	end)

	it("goes on with the next line when one fails", function()
		local m = load()
		started(m)
		local update = m.naming.update
		m.naming.update = function(e, o) if e == 10 then error("broken line") end return update(e, o) end
		steps(m, m.auto.SCAN_EVERY)
		m.naming.update = update
		assert.falsy(m.store.line(10))
		assert.truthy(m.store.line(11))
		assert.truthy(m.store.line(12))
	end)
end)

describe("the role of a line that is still being built", function()
	-- a road stop takes trucks too, and the game sets no cargo on a line with one stop
	local function build()
		local m = load()
		m.store.saveSettings(m.store.settings())
		m.store.write()
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		mock.world.cargoStations[305] = true
		mock.world.addLine(13, "Line 13", { 205 }, mock.world.MODES.BUS, {})
		return m
	end
	local function scans(m, n) for _i = 1, n * m.auto.SCAN_EVERY do m.auto.tick() end end
	local function stops(groups) mock.world.addLine(13, mock.world.names[13], groups, mock.world.MODES.BUS, { 0 }) end

	it("waits for the second stop", function()
		local m = build()
		scans(m, 3)
		assert.falsy(m.store.line(13))
		assert.equal("Line 13", mock.world.names[13])
		stops({ 205, 206 })
		scans(m, 1)
		assert.equal("SH", m.store.line(13).role)
	end)
	it("changes with the stops while the role is the mod's own guess", function()
		local m = build()
		stops({ 205, 206 })
		scans(m, 1)
		assert.equal("SH", m.store.line(13).role)
		stops({ 205, 206, 207 })
		scans(m, 3)
		assert.equal("WK", m.store.line(13).role)
		assert.truthy(mock.world.names[13]:find("^WK%-B%-001"), mock.world.names[13])
	end)
	it("stays when the player set it, or locked the name", function()
		local m = build()
		stops({ 205, 206 })
		scans(m, 1)
		m.naming.setRole(13, "RG")
		stops({ 205, 206, 207 })
		scans(m, 3)
		assert.equal("RG", m.store.line(13).role)
		m.store.setLine(13, { role = "LC", guessed = "old", t = "B", n = 1, sig = "old", nameLock = true })
		scans(m, 3)
		assert.equal("LC", m.store.line(13).role)
		m.naming.setLock(13, "name", false)
		assert.equal("WK", m.store.line(13).role)
	end)
	it("is not guessed from one stop by Save, a lock or the line window", function()
		local m = build()
		m.naming.setLock(13, "color", true)
		assert.is_nil(m.naming.update(13, { force = true }))
		assert.is_nil(m.store.line(13).role)
		assert.equal("Line 13", mock.world.names[13])
		local node = mock.render(m.panel.render, { entityId = 13 })
		assert.truthy(mock.texts(node):find("No role yet. Click one.", 1, true))
		m.store.settings().auto.follow = false
		stops({ 205, 206 })
		scans(m, 1)
		assert.equal("SH", m.store.line(13).role)
		assert.truthy(m.store.line(13).colorLock)
	end)
	it("finds the industry at the far end of a line that comes back", function()
		local m = build()
		stops({ 205, 206, 207, 206 })
		scans(m, 1)
		assert.equal("WK", m.store.line(13).role)
	end)
	it("stays when a line is cut back to one stop", function()
		local m = build()
		stops({ 205, 206 })
		scans(m, 1)
		mock.world.addLine(13, mock.world.names[13], { 205 }, mock.world.MODES.BUS, {})
		scans(m, 3)
		assert.equal("SH", m.store.line(13).role)
	end)
end)

describe("passengers or freight", function()
	-- two stops in two towns, on road stops that take buses and trucks; a train stops at the first one, so
	-- a bus line there is a Shuttle
	local function build(vehicles, ids)
		local m = load()
		m.store.saveSettings(m.store.settings())
		m.store.write()
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		mock.world.cargoStations[304], mock.world.cargoStations[306] = true, true
		mock.world.addLine(13, "Line 13", { 204, 206 }, mock.world.MODES.TRUCK, ids)
		mock.world.setLoad(13, vehicles)
		return m
	end
	local function scans(m, n) for _i = 1, n * m.auto.SCAN_EVERY do m.auto.tick() end end
	-- what the stops load changes, the vehicles stay
	local function stopsLoad(ids)
		local vehicles = mock.world.vehicles[13]
		mock.world.addLine(13, mock.world.names[13], { 204, 206 }, mock.world.MODES.TRUCK, ids)
		mock.world.vehicles[13] = vehicles
	end
	local function role(m) return m.store.line(13).role end

	it("a truck line stays Distribution when its stops are left with passengers only", function()
		local m = build({ 1, 2 }, { 1 })
		scans(m, 2)
		assert.equal("DL", role(m))
		stopsLoad({ 0 })
		scans(m, 5)
		assert.equal("DL", role(m))
		assert.truthy(mock.world.names[13]:find("^DL%-"), mock.world.names[13])
	end)
	it("also while its trucks are sold and replaced", function()
		local m = build({ 1, 2 }, { 1 })
		scans(m, 2)
		mock.world.setLoad(13, nil)
		stopsLoad({ 0 })
		scans(m, 5)
		assert.equal("DL", role(m))
		mock.world.setLoad(13, { 0 }) -- buses in place of the trucks
		scans(m, 5)
		assert.equal("SH", role(m))
	end)
	it("a line without vehicles goes by its stops until the first one comes", function()
		local m = build(nil, { 0 })
		scans(m, 2)
		assert.equal("SH", role(m))
		mock.world.setLoad(13, { 1 })
		scans(m, 1)
		assert.equal("DL", role(m))
	end)
	it("a bus line stays a passenger line when its stops load goods too", function()
		local m = build({ 0 }, { 0, 1 })
		scans(m, 2)
		assert.equal("SH", role(m))
		assert.equal(0, #m.facts.line(13).cargos)
	end)
	it("vehicles that carry both, only pull, or can't be read leave it to the stops", function()
		local m = build({ 0, 1 }, { 1 })
		assert.equal("both", m.facts.lineLoad(13))
		assert.equal("freight", m.facts.line(13).kind)
		stopsLoad({ 0 })
		assert.equal("pax", m.facts.line(13).kind)
		mock.world.setLoad(13, {})
		assert.is_nil(m.facts.lineLoad(13))
		assert.equal("pax", m.facts.line(13).kind)
		mock.world.components[1013], mock.world.components[1014] = nil, nil
		assert.is_nil(m.facts.lineLoad(13))
	end)
	it("one freight vehicle after many for passengers still counts", function()
		local m = build({ 1 }, { 0, 1 })
		local freight = mock.world.vehicles[13][2] -- line 12 shares the first one in this mock
		mock.world.setLoad(12, { 0 })
		local bus = mock.world.vehicles[12][1]
		mock.world.vehicles[13] = { bus, bus, bus, bus, bus, bus, bus, bus, bus, bus, freight }
		assert.equal("both", m.facts.lineLoad(13))
		assert.equal("freight", m.facts.line(13).kind)
	end)
	it("a role the player clicked stays", function()
		local m = build({ 1 }, { 1 })
		scans(m, 2)
		m.naming.setRole(13, "FR")
		mock.world.setLoad(13, { 0 })
		stopsLoad({ 0 })
		scans(m, 5)
		assert.equal("FR", role(m))
	end)
end)

describe("stops at an industry", function()
	it("are workplaces when no homes are near, or when they carry the industry's name", function()
		local m = load()
		local function last()
			mock.world.addLine(13, "Line 13", { 205, 206, 207 }, mock.world.MODES.BUS, { 0 })
			local s = m.facts.line(13).stops
			return s[#s].workplace, s[1].workplace
		end
		local farm, town = last()
		assert.truthy(farm); assert.falsy(town)
		mock.world.people[307] = { 707, 800 }
		assert.truthy((last()))
		mock.world.names[207] = "Main Street"
		assert.falsy((last()))
		-- the homes can't be read: only the name counts
		local sys = api.engine.system.catchmentAreaSystem
		local real = sys.getStationCatchables
		mock.world.catch[307] = { 707 }
		sys.getStationCatchables = function(st, cargo) if not cargo then error("not now") end return real(st, cargo) end
		assert.falsy((last()))
	end)
end)

describe("vehicles with Follow the line", function()
	local function start()
		local m = load()
		m.store.saveSettings(m.store.settings())
		local w = mock.world
		w.vehicles[12] = { 2012, 2013 }
		w.setParts(2012, { 0.3, -1 }) -- painted by another mod, not painted
		w.setParts(2013, { -1 })
		return m, w
	end
	local function scan(m) for _i = 1, m.auto.SCAN_EVERY do m.auto.tick() end end
	local function part(v, i) return api.engine.getComponent(v, api.type.ComponentType.TRANSPORT_VEHICLE).transportVehicleConfig.vehicles[i or 1].part.color end
	local function same(v, i, line)
		local r, g, b = require("kesso247_line_name_studio::/line_name_studio/facts.lua").color(line or 12)
		local c = part(v, i)
		assert.truthy(math.abs(c.x - r) < 0.004 and math.abs(c.y - g) < 0.004 and math.abs(c.z - b) < 0.004)
	end
	local function lineColor(x) api.cmd.sendCommand(api.cmd.makeEntitySetColorCmd(12, { x = x, y = x, z = x })) end
	local function colors(w)
		local n = 0
		for _i, cmd in ipairs(w.sent) do if cmd.kind == "color" and (cmd.e == 2012 or cmd.e == 2013 or cmd.e == 2099) then n = n + 1 end end
		return n
	end

	it("get the line's color on Save, every part, and only once", function()
		local m, w = start()
		m.naming.update(12)
		same(2012, 1); same(2012, 2); same(2013, 1)
		assert.equal(2, colors(w))
		m.naming.update(12)
		scan(m); scan(m)
		assert.equal(2, colors(w))
	end)
	it("get it when they join later", function()
		local m, w = start()
		m.naming.update(12)
		w.setParts(2099, { 0.3 })
		w.vehicles[12] = { 2012, 2013, 2099 }
		scan(m)
		same(2099)
		assert.equal(3, colors(w))
	end)
	it("follow a new color of the line, after two looks", function()
		local m, w = start()
		m.naming.update(12)
		lineColor(0.2)
		scan(m)
		assert.equal(2, colors(w))
		scan(m)
		same(2012, 1); same(2013, 1)
		assert.equal(4, colors(w))
	end)
	it("keep their colors on a line with Color locked", function()
		local m, w = start()
		m.naming.update(12)
		m.store.line(12).colorLock = true
		lineColor(0.2)
		scan(m); scan(m)
		m.naming.update(12)
		assert.equal(2, colors(w))
	end)
	it("take the color the player gave the line when the mod leaves line colors alone", function()
		local m = start()
		m.store.settings().colors.line = "game"
		m.naming.update(12)
		same(2012, 1); same(2013, 1)
	end)
	it("wait for the next Save on a line from an older version", function()
		local m, w = start()
		m.naming.update(12)
		m.store.line(12).vcol = nil
		w.setParts(2012, { 0.3 })
		scan(m); scan(m)
		assert.equal(2, colors(w))
	end)
	it("keep a color of the player's own when another vehicle joins or leaves", function()
		local m, w = start()
		m.naming.update(12)
		w.setParts(2012, { 0.3 }) -- painted by the player
		w.vehicles[12] = { 2012 }
		scan(m); scan(m)
		assert.equal(2, colors(w))
		w.setParts(2099, { -1 })
		w.vehicles[12] = { 2012, 2099 }
		scan(m); scan(m)
		same(2099)
		assert.equal(0.3, part(2012).x)
		assert.equal(3, colors(w))
	end)
	it("keep it too when a vehicle joined before the update to this version", function()
		local m, w = start()
		m.naming.update(12)
		m.store.line(12).vcol = nil
		w.setParts(2012, { 0.3 })
		w.setParts(2099, { -1 })
		w.vehicles[12] = { 2012, 2013, 2099 }
		scan(m); scan(m)
		assert.equal(0.3, part(2012).x)
		same(2099)
	end)
	it("all follow when a vehicle joins and the line's color changes together", function()
		local m, w = start()
		m.naming.update(12)
		w.setParts(2099, { -1 })
		w.vehicles[12] = { 2012, 2013, 2099 }
		lineColor(0.2)
		scan(m); scan(m); scan(m)
		same(2012, 1); same(2013, 1); same(2099)
	end)
	it("get it again when the player replaces them", function()
		local m, w = start()
		m.naming.update(12)
		scan(m)
		w.setParts(2013, { -1 }, 5)
		scan(m)
		same(2013)
		assert.equal(3, colors(w))
	end)
	it("wait for the next Save after Unlock all lines", function()
		local m, w = start()
		m.naming.update(12)
		m.naming.lockAll()
		lineColor(0.2)
		m.naming.unlockAll()
		scan(m); scan(m); scan(m)
		assert.equal(2, colors(w))
	end)
	it("get no command for parts that can't be painted", function()
		local m, w = start()
		local real = api.res.modelRep
		api.res.modelRep = { get = function(id) return { metadata = { transportVehicle = { noCblendMask = id == 2 } } } end }
		w.setParts(2012, { { -1, 2 } })
		m.naming.update(12)
		api.res.modelRep = real
		assert.equal(-1, part(2012).x)
		assert.equal(1, colors(w))
	end)
	it("keep their colors with Game colors", function()
		local m, w = start()
		m.store.settings().colors.vehicle = "game"
		m.naming.update(12)
		scan(m); scan(m)
		assert.equal(0, colors(w))
	end)
end)

describe("vehicles that join a line later", function()
	local function start(on, vehicleColor)
		local m = load()
		local s = m.store.settings()
		s.vehicle.on = on
		s.colors.vehicle = vehicleColor or "line"
		s.auto.nameNew, s.auto.follow = false, false
		m.store.saveSettings(s)
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		return m, mock.world
	end
	local function scan(m) for _i = 1, m.auto.SCAN_EVERY do m.auto.tick() end end

	it("get the vehicle pattern on the next scan, and the line keeps its name", function()
		local m, w = start(true)
		local line = w.names[10]
		w.vehicles[10] = { 1010, 1011, 1099 }
		w.names[1099] = "Bought later"
		scan(m)
		assert.truthy(w.names[1099] ~= "Bought later")
		assert.truthy(w.names[1099]:find("03", 1, true), w.names[1099])
		assert.equal(line, w.names[10])
	end)
	it("are named on a line that was empty", function()
		local m, w = start(true)
		w.vehicles[11] = {}
		scan(m)
		w.vehicles[11] = { 1099 }
		w.names[1099] = "First one"
		scan(m)
		assert.truthy(w.names[1099] ~= "First one")
	end)
	it("cause no commands while nothing changes, also in another order", function()
		local m, w = start(true)
		scan(m)
		local sent = #w.sent
		w.vehicles[10] = { 1011, 1010 }
		scan(m)
		assert.equal(sent, #w.sent)
	end)
	it("leave the vehicles of a line from revision 1 alone until one joins", function()
		local m, w = start(true)
		m.store.line(10).vsig = nil
		w.names[1010] = "My tram"
		scan(m)
		assert.equal("My tram", w.names[1010])
		w.vehicles[10] = { 1010, 1011, 1099 }
		w.names[1099] = "Bought later"
		scan(m)
		assert.truthy(w.names[1099] ~= "Bought later")
	end)
	it("wait when the game cannot list the vehicles", function()
		local m, w = start(true)
		w.names[1011] = "My tram"
		local list = w.vehicles[10]
		w.vehicles[10] = nil
		local system = api.engine.system.transportVehicleSystem
		local read = system.getLineVehicles
		system.getLineVehicles = function() error("not now") end
		scan(m)
		system.getLineVehicles = read
		w.vehicles[10] = list
		scan(m)
		assert.equal("My tram", w.names[1011])
	end)
	it("wait until a line has its number", function()
		local m, w = start(true)
		m.store.setLine(10, { role = "XF" })
		w.names[1010] = "Vehicle A"
		scan(m)
		assert.equal("Vehicle A", w.names[1010])
	end)
	it("follow the Auto-Rename dialog only once the line has the new name", function()
		local m, w = start(true)
		w.addLine(13, "New line", { 200, 201 }, w.MODES.TRAM, { 1 })
		local name = m.naming.planned(13)
		scan(m)
		assert.equal("Vehicle A", w.names[1013]) -- canceled
		w.names[13] = name
		scan(m)
		assert.truthy(w.names[1013] ~= "Vehicle A")
	end)
	it("keep the line's type and number when only its stops changed", function()
		local m, w = start(true)
		m.store.line(10).t = "R"
		w.vehicles[10] = { 1010, 1011, 1099 }
		scan(m)
		assert.truthy(w.names[1099]:find("-R-", 1, true), w.names[1099])
	end)
	it("keep their names while Name vehicles too is off", function()
		local m, w = start(false)
		w.vehicles[10] = { 1010, 1011, 1099 }
		w.names[1099] = "Bought later"
		scan(m)
		assert.equal("Bought later", w.names[1099])
	end)
end)

describe("vehicles the player replaced", function()
	-- line 10 with three vehicles bought in 1906, named by the mod; setParts' third value is the year they were bought
	local function start(change)
		local m = load()
		local w = mock.world
		local s = m.store.settings()
		s.vehicle.on, s.auto.nameNew, s.auto.follow = true, false, false
		if change then change(s) end
		m.store.saveSettings(s)
		api.engine.util.getCalendarDate = function(t) return { year = t } end
		api.res.modelRep = { get = function() return { metadata = { description = { name = "Tram" } } } end }
		w.vehicles[10] = { 1010, 3011, 3012 }
		for _i, v in ipairs(w.vehicles[10]) do w.setParts(v, { -1 }, 1906); w.names[v] = "Vehicle" end
		m.naming.update(10)
		return m, w
	end
	local function scan(m) for _i = 1, m.auto.SCAN_EVERY do m.auto.tick() end end
	local function year(w, v) return w.names[v]:match("%d+$") end

	it("get their name again, with the new year, and the others keep theirs", function()
		local m, w = start()
		assert.equal("1906", year(w, 3011))
		local before = w.names[3011]
		scan(m)
		w.names[1010] = "My tram"
		w.setParts(3011, { -1 }, 1950)
		scan(m)
		assert.equal((before:gsub("1906", "1950")), w.names[3011])
		assert.equal("My tram", w.names[1010])
		assert.equal("1906", year(w, 3012))
	end)
	it("get it with Game colors and with Color locked too", function()
		local m, w = start(function(s) s.colors.vehicle = "game" end)
		scan(m)
		w.setParts(3011, { -1 }, 1950)
		scan(m)
		assert.equal("1950", year(w, 3011))
		m, w = start()
		m.store.line(10).colorLock = true
		scan(m)
		w.setParts(3011, { -1 }, 1950)
		scan(m)
		assert.equal("1950", year(w, 3011))
		assert.equal(-1, api.engine.getComponent(3011, api.type.ComponentType.TRANSPORT_VEHICLE).transportVehicleConfig.vehicles[1].part.color.x)
	end)
	it("before the game was loaded lose the old year, and names of the player's own stay", function()
		local m, w = start()
		w.names[3012] = "Old 1906"
		w.setParts(3011, { -1 }, 1950) -- the mod has not looked at them yet
		w.setParts(3012, { -1 }, 1950)
		scan(m)
		assert.equal("1950", year(w, 3011))
		assert.equal("Old 1906", w.names[3012])
	end)
	it("before the game was loaded keep their number when the game lists them in another order", function()
		local m, w = start()
		local before = w.names[3011]
		w.setParts(3011, { -1 }, 1950)
		w.vehicles[10] = { 3011, 1010, 3012 }
		scan(m)
		assert.equal((before:gsub("1906", "1950")), w.names[3011])
		assert.equal("1906", year(w, 1010))
	end)
	it("keep their names while Name vehicles too is off", function()
		local m, w = start(function(s) s.vehicle.on = false end)
		scan(m)
		w.setParts(3011, { -1 }, 1950)
		scan(m)
		assert.equal("Vehicle", w.names[3011])
	end)
	it("never share a name when the game lists them in another order", function()
		local m, w = start()
		scan(m)
		w.setParts(1010, { -1 }, 1906.5)
		api.engine.util.getCalendarDate = function(t) return { year = math.floor(t) } end
		w.vehicles[10] = { 3011, 3012, 1010 }
		scan(m)
		local a, b, c = w.names[1010], w.names[3011], w.names[3012]
		assert.truthy(a ~= b and b ~= c and a ~= c, a .. " " .. b .. " " .. c)
	end)
	it("wait for the next look when the line can't be read", function()
		local m, w = start()
		scan(m)
		w.setParts(3011, { -1 }, 1950)
		local read = m.naming.read
		m.naming.read = function() return nil end
		scan(m)
		m.naming.read = read
		assert.equal("1906", year(w, 3011))
		scan(m)
		assert.equal("1950", year(w, 3011))
	end)
	it("keep their number, whatever order the game lists them in", function()
		local m, w = start()
		scan(m)
		local before = w.names[1010]
		w.names[3012] = "My tram"
		w.vehicles[10] = { 3011, 3012, 1010 }
		w.setParts(1010, { -1 }, 1950)
		scan(m)
		assert.equal((before:gsub("1906", "1950")), w.names[1010])
		assert.equal("My tram", w.names[3012])
	end)
	it("get a free number when their own name had none", function()
		local m, w = start()
		scan(m)
		w.names[1010] = "My tram"
		w.vehicles[10] = { 3011, 3012, 1010 } -- place 3 is taken by 3012
		w.setParts(1010, { -1 }, 1950)
		scan(m)
		assert.truthy(w.names[1010]:find("#01", 1, true), w.names[1010])
		assert.equal("1950", year(w, 1010))
	end)
	it("of an earlier session are looked at again when the line can't be read", function()
		local m, w = start()
		w.setParts(3011, { -1 }, 1950)
		local read = m.naming.read
		m.naming.read = function() return nil end
		scan(m)
		m.naming.read = read
		assert.equal("1906", year(w, 3011))
		scan(m)
		assert.equal("1950", year(w, 3011))
	end)
	it("get their name from before back with Undo", function()
		local m, w = start()
		local undo = require(MOD_ID .. "::/line_name_studio/undo.lua")
		for _i, v in ipairs(w.vehicles[10]) do w.names[v] = "Before " .. v end
		m.auto.renameAll(m.facts.lines(), nil, undo.capture())
		scan(m)
		w.setParts(3011, { -1 }, 1950)
		scan(m); scan(m)
		assert.equal("1950", year(w, 3011))
		m.auto.undoLast()
		scan(m)
		assert.equal("Before 1010", w.names[1010])
		assert.equal("Before 3011", w.names[3011])
	end)
	it("wait while the Auto-Rename dialog planned a name the line does not have", function()
		local m, w = start()
		scan(m)
		local rec = m.store.line(10)
		local name, n = rec.name, rec.n
		rec.planned, rec.n, rec.name = true, 99, "Planned"
		w.setParts(3011, { -1 }, 1950)
		scan(m); scan(m)
		assert.equal("1906", year(w, 3011))
		rec.planned, rec.n, rec.name = nil, n, name
		scan(m)
		assert.equal("1950", year(w, 3011))
		assert.falsy(w.names[3011]:find("099", 1, true))
	end)
	it("lose the old model too, when the names have it", function()
		local m, w = start(function(s)
			s.vehicle.pax = { { b = "model" }, { b = "sep", text = " " }, { b = "vehicle_number", width = 2 }, { b = "sep", text = " " }, { b = "year", digits = "4" } }
			s.vehicle.freight = s.vehicle.pax
		end)
		api.res.modelRep = { get = function(id) return { metadata = { description = { name = id == 2 and "Bus" or "Tram" } } } end }
		scan(m)
		w.vehicles[10] = { 3012, 1010, 3011 }
		w.setParts(3011, { { -1, 2 } }, 1950)
		scan(m)
		assert.equal("Bus 02 1950", w.names[3011])
	end)
	local function number(w, v) return w.names[v]:match("#(%d+)") end
	it("keep their numbers when the game lists them in another order", function()
		local m, w = start()
		m.auto.renameAll(m.facts.lines())
		scan(m)
		local a, b, c = w.names[1010], w.names[3011], w.names[3012]
		w.vehicles[10] = { w.vehicles[10][2], w.vehicles[10][3], w.vehicles[10][1] }
		m.auto.renameAll(m.facts.lines())
		scan(m)
		assert.same({ a, b, c }, { w.names[1010], w.names[3011], w.names[3012] })
	end)
	it("keep their numbers in another pattern and with another line number", function()
		local m, w = start()
		m.auto.renameAll(m.facts.lines())
		scan(m)
		local a, b, c = number(w, 1010), number(w, 3011), number(w, 3012)
		w.vehicles[10] = { w.vehicles[10][2], w.vehicles[10][3], w.vehicles[10][1] }
		local s = require(MOD_ID .. "::/line_name_studio/settings.lua").copy(m.store.settings())
		s.vehicle.freight = { { b = "line_number", width = 2 }, { b = "sep", text = " / #" }, { b = "vehicle_number", width = 2 } }
		s.vehicle.pax = s.vehicle.freight
		m.store.saveSettings(s)
		m.store.line(10).n = 7
		m.auto.renameAll(m.facts.lines())
		scan(m)
		assert.truthy(w.names[1010]:find(" / #", 1, true), w.names[1010])
		assert.same({ a, b, c }, { number(w, 1010), number(w, 3011), number(w, 3012) })
	end)
	it("keep their numbers with mixed models, and when one with the same name joins first", function()
		local m, w = start(function(s)
			s.vehicle.pax = { { b = "line_number", width = 1 }, { b = "sep", text = " " }, { b = "model" }, { b = "sep", text = " #" }, { b = "vehicle_number", width = 2 } }
			s.vehicle.freight = s.vehicle.pax
		end)
		api.res.modelRep = { get = function(id) return { metadata = { description = { name = "Type " .. tostring(id) } } } end }
		w.setParts(1010, { { -1, 3 } }); w.setParts(3011, { { -1, 1 } }); w.setParts(3012, { { -1, 2 } })
		m.auto.renameAll(m.facts.lines())
		scan(m)
		local list = w.vehicles[10]
		local before = {}
		for _i, v in ipairs(list) do before[v] = number(w, v) end
		m.store.write()
		m.store.reset()
		w.vehicles[10] = { list[2], list[3], list[1] }
		m.store.line(10).n = 7
		m.auto.renameAll(m.facts.lines())
		scan(m)
		for v, n in pairs(before) do assert.equal(n, number(w, v)) end
		w.setParts(3099, { { -1, 3 } })
		w.names[3099] = w.names[list[1]]
		w.vehicles[10] = { 3099, list[2], list[3], list[1] }
		scan(m)
		for v, n in pairs(before) do assert.equal(n, number(w, v)) end
		assert.equal("04", number(w, 3099))
	end)
	it("change only what must when one leaves or joins", function()
		local m, w = start()
		m.auto.renameAll(m.facts.lines())
		scan(m)
		local list = w.vehicles[10]
		local first, second, third = list[1], list[2], list[3]
		local two = w.names[second]
		w.vehicles[10] = { third, second }
		scan(m)
		assert.equal(two, w.names[second])
		assert.equal("01", number(w, third)) -- the number that is free
		w.names[first] = "New tram"
		w.vehicles[10] = { first, third, second }
		scan(m)
		assert.equal(two, w.names[second])
		assert.equal("01", number(w, third))
		assert.equal("03", number(w, first))
	end)
	it("cause no commands once they are named", function()
		local m, w = start()
		scan(m)
		w.setParts(3011, { -1 }, 1950)
		scan(m); scan(m)
		local sent = #w.sent
		scan(m); scan(m)
		assert.equal(sent, #w.sent)
	end)
end)

describe("Auto-Rename dialog", function()
	it("gives lines of one group different numbers and records the names", function()
		local m = load()
		mock.world.addLine(13, "XF tram", { 200, 201, 202 }, mock.world.MODES.TRAM, { 1, 2, 3 })
		local scheme = require(MOD_ID .. "::/line_name_studio/scheme_component.script.lua")
		local a = scheme.renameFn({ lineEntity = 10 })
		local b = scheme.renameFn({ lineEntity = 13 })
		assert.truthy(a ~= b, a .. " = " .. b)
		mock.world.names[10], mock.world.names[13] = a, b
		m.naming.update(10)
		assert.falsy(m.store.line(10).nameLock)
		assert.equal(a, mock.world.names[10])
	end)
end)

describe("studio window", function()
	it("renders every tab and saves", function()
		local m = load()
		m.studio.open()
		assert.equal(1, mock.windows.opened)
		local win = mock.render(m.studio.Window, {})
		local content = win.content.children[1]
		assert.equal("table", type(content))
		local Content = nil
		-- the window's content is the already rendered Content node
		local texts = mock.texts(content)
		assert.truthy(texts:find("Line names", 1, true), texts)
		assert.truthy(texts:find("Passenger default", 1, true), texts)
		assert.falsy(texts:find("hit an error", 1, true), texts)
		local save = mock.find(content, "Save and rename")
		assert.truthy(save, texts)
		m.auto.QUEUE_PER_STEP = 1
		save.onClick()
		assert.truthy(m.store.started())
		m.auto.tick()
		local busy = mock.texts(mock.render(m.studio.Window, {}).content.children[1])
		assert.truthy(busy:find("Renaming 1 of 3", 1, true), busy)
		for _i = 1, 10 do m.auto.tick() end
		local idle = mock.texts(mock.render(m.studio.Window, {}).content.children[1])
		assert.truthy(idle:find("Nothing to save", 1, true), idle)
		assert.equal("XF-TM-001 | Santa Cruz | Fuel, Stone, Fish", mock.world.names[10])
		assert.truthy(mock.world.names[11]:find(" | Neuquén – Río Negro", 1, true), mock.world.names[11])
		-- the other tabs
		for _i, label in ipairs({ "Vehicle names", "Roles and names", "Colors" }) do
			local again = mock.render(m.studio.Window, {}).content.children[1]
			local tab = mock.find(again, label)
			assert.truthy(tab, label)
			tab.onClick()
			local after = mock.texts(mock.render(m.studio.Window, {}).content.children[1])
			assert.falsy(after:find("hit an error", 1, true), label .. ": " .. after)
		end
	end)
end)

describe("a draft that is not applied yet", function()
	local function show(m) return mock.render(m.studio.Window, {}).content.children[1] end
	-- closing drops the window's own state; the next opening starts from new hooks
	local function reopen(m)
		mock.render(m.studio.Window, {}).onClose()
		mock.hooks.list = {}
		m.studio.open()
		return show(m)
	end
	local function begin()
		local m = load()
		m.studio.open()
		return m
	end
	-- one edit: the length limit's + button (60 to 65)
	local function edit(m)
		local plus = {}
		local function walk(n)
			if type(n) ~= "table" then return end
			if n.__kind == "Button" and mock.texts(n.content or {}) == "+" then plus[#plus + 1] = n end
			for k, v in pairs(n) do if type(v) == "table" and k ~= "meta" then walk(v) end end
		end
		walk(show(m))
		assert.equal(1, #plus)
		plus[1].onClick()
	end
	local function has(node, s) return mock.texts(node):find(s, 1, true) ~= nil end
	local LIMIT = "of 65 characters"

	it("is still there when the window opens again", function()
		local m = begin()
		assert.falsy(has(show(m), "You have unsaved changes."))
		edit(m)
		local node = reopen(m)
		assert.truthy(has(node, LIMIT), mock.texts(node))
		assert.truthy(has(node, "You have unsaved changes."))
		assert.equal(60, m.store.settings().limit)
		assert.is_nil(m.store.draft())
	end)
	it("goes away with Discard changes, on the second click", function()
		local m = begin()
		edit(m)
		mock.find(show(m), "Discard changes").onClick()
		assert.truthy(has(show(m), LIMIT))
		mock.find(show(m), "Click again to discard").onClick()
		assert.falsy(has(show(m), LIMIT))
		assert.falsy(has(reopen(m), LIMIT))
	end)
	it("is kept by Save without renaming, and no line changes, not even by itself", function()
		local m = begin()
		edit(m)
		local sent = #mock.world.sent
		mock.find(show(m), "Save without renaming").onClick()
		assert.falsy(m.store.started())
		assert.equal(60, m.store.settings().limit)
		for _i = 1, m.auto.SCAN_EVERY * 4 do m.auto.tick() end
		assert.equal(sent, #mock.world.sent)
		assert.is_nil(next(mock.world.userdata))
		assert.truthy(has(show(m), "Saved. Your lines still use the settings from before."))
		-- the save is loaded again
		m.store.reset()
		assert.equal(65, m.store.draft().limit)
		assert.truthy(has(reopen(m), LIMIT))
	end)
	it("is what new lines wait for: they follow the settings in use", function()
		local m = begin()
		mock.find(show(m), "Save and rename").onClick()
		for _i = 1, 10 do m.auto.tick() end
		local draft = m.store.settings()
		draft = require(MOD_ID .. "::/line_name_studio/settings.lua").copy(draft)
		draft.patterns.pax = { { b = "text", text = "DRAFT" }, { b = "number" } }
		m.store.saveDraft(draft)
		mock.world.addLine(13, "Line 13", { 205, 206 }, mock.world.MODES.BUS, { 0 })
		for _i = 1, m.auto.SCAN_EVERY do m.auto.tick() end
		assert.truthy(mock.world.names[13]:find("^SH%-B%-"), mock.world.names[13])
	end)
	it("includes the text a field hands in when a save button is clicked", function()
		local m = begin()
		edit(m)
		local save = mock.find(show(m), "Save without renaming")
		edit(m) -- 70, after the button was drawn
		save.onClick()
		assert.equal(70, m.store.draft().limit)
	end)
	it("is not one click from gone after a save", function()
		local m = begin()
		edit(m)
		mock.find(show(m), "Discard changes").onClick()
		mock.find(show(m), "Save without renaming").onClick()
		assert.falsy(has(show(m), "Click again to discard"))
		mock.find(show(m), "Discard changes").onClick()
		assert.equal(65, m.store.draft().limit)
	end)
	it("stays unsaved when the game does not take it", function()
		local m = begin()
		edit(m)
		local real = api.gui.game.setGuiSaveData
		api.gui.game.setGuiSaveData = function() error("not now") end
		mock.find(show(m), "Save without renaming").onClick()
		assert.is_nil(m.store.draft())
		assert.truthy(has(show(m), "Could not save your changes."))
		assert.truthy(has(show(m), "You have unsaved changes."))
		api.gui.game.setGuiSaveData = real
		mock.find(show(m), "Save without renaming").onClick()
		assert.equal(65, m.store.draft().limit)
	end)
	it("takes newer settings from another game, except what it changed itself", function()
		local m = begin()
		local settings = require(MOD_ID .. "::/line_name_studio/settings.lua")
		m.store.saveSettings(m.store.settings())
		local draft = settings.copy(m.store.settings())
		draft.limit = 65
		m.store.saveDraft(draft)
		local other = settings.shared(m.store.settings())
		other.limit, other.words = 80, { { from = "Plaza", to = "Pl." } }
		app.saveUserdata(m.store.SHARED_DIR, m.store.SHARED_FILE, { v = 1, savedAt = os.time() + 100, settings = other })
		m.store.reset()
		assert.equal(80, m.store.settings().limit)
		assert.equal(65, m.store.draft().limit)
		assert.equal("Plaza", m.store.draft().words[1].from)
	end)
	local function fields(node, out)
		out = out or {}
		if type(node) ~= "table" then return out end
		if node.__kind == "TextInputField" then out[#out + 1] = node end
		for k, v in pairs(node) do if type(v) == "table" and k ~= "meta" then fields(v, out) end end
		return out
	end
	local function field(node, value)
		for _i, f in ipairs(fields(node)) do if f.value == value then return f end end
	end
	local function short(m, tab)
		mock.find(show(m), "Roles and names").onClick()
		mock.find(show(m), tab).onClick()
		return show(m)
	end
	it("keeps text still being typed when right-click or Esc leaves the field, or the window", function()
		local m = begin()
		local f = field(short(m, "Towns"), "Sta. Cruz")
		f.onTyping("Santa C.")
		assert.falsy(has(show(m), "You have unsaved changes."))
		f.onCancel()
		assert.truthy(field(show(m), "Santa C."))
		field(show(m), "Neuquén").onTyping("Neu.") -- the window goes at once
		reopen(m)
		local node = short(m, "Towns")
		assert.truthy(field(node, "Santa C."))
		assert.truthy(field(node, "Neu."))
	end)
	it("forgets typing that ends on the text it started with", function()
		local m = begin()
		local f = field(short(m, "Towns"), "Sta. Cruz")
		f.onTyping("Sta. CruzX")
		f.onTyping("Sta. Cruz")
		field(show(m), "Sta. Cruz").onValueChange("SC") -- changed another way since
		mock.find(show(m), "Save and rename").onClick()
		assert.equal("SC", m.store.settings().towns["100"].short)
	end)
	it("keeps every Roles and names list at the top of the same space", function()
		local m = begin()
		local function lists(node, out)
			if type(node) ~= "table" then return out end
			if node.__kind == "ScrollArea" and mock.find(node, "Roles") and mock.find(node, "Cargo") then out[#out + 1] = node end
			for k, v in pairs(node) do if type(v) == "table" and k ~= "meta" then lists(v, out) end end
			return out
		end
		for _i, tab in ipairs({ "Roles", "Types", "Towns", "Words", "Cargo" }) do
			local found = lists(short(m, tab), {})
			assert.equal(1, #found, tab)
			assert.same({ 1260, 560 }, found[1].meta.styleSheet.size, tab)
		end
	end)
	it("shows two columns of words, adds one on the last page and removes the right one", function()
		local m = begin()
		local node = short(m, "Words")
		assert.equal(41, #fields(node)) -- the search, and 20 words with two fields each
		assert.truthy(field(node, "Station"))
		assert.truthy(field(node, "Buenos Aires")) -- word 20, the last of the second column
		assert.truthy(has(node, "Page 1 of 2"))
		mock.find(node, "+ Add a word").onClick()
		assert.truthy(has(show(m), "Page 2 of 2"))
		assert.truthy(field(show(m), "Word"))
		mock.find(show(m), "Remove").onClick() -- the first word of the second page
		assert.is_nil(field(show(m), "Río"))
		assert.truthy(field(show(m), "Bahnhof"))
		mock.find(show(m), "Save and rename").onClick()
		assert.equal(23, #m.store.settings().words)
		assert.equal("Bahnhof", m.store.settings().words[21].from)
	end)
	it("searches every list by all its texts, and starts each list without a search", function()
		local m = begin()
		local function search(value)
			local s = fields(show(m))[1]
			assert.equal("Search", s.placeholderText)
			s.onTyping(value)
			return show(m)
		end
		for tab, c in pairs({ Roles = { "intercity", "IC", "LC" }, Types = { "helic", "H", "TM" }, Towns = { "santa", "Sta. Cruz" },
			Words = { "aeropuerto", "Aeropuerto", "Station" }, Cargo = { "fuel", "Fuel", "Stone" } }) do
			assert.equal("", fields(short(m, tab))[1].value, tab)
			local node = search(c[1])
			assert.truthy(field(node, c[2]), tab)
			assert.is_nil(c[3] and field(node, c[3]), tab)
			assert.truthy(has(search("zzz"), "Nothing matches."), tab)
		end
	end)
	it("changes and removes the right word while a search is on, and shows a new word", function()
		local m = begin()
		fields(short(m, "Words"))[1].onTyping("bahnhof")
		field(show(m), "Bahnhof").onValueChange("Terminal")
		assert.truthy(field(show(m), "Terminal")) -- stays, though the search no longer finds it
		mock.find(show(m), "Remove").onClick()
		assert.is_nil(field(show(m), "Terminal"))
		assert.truthy(field(show(m), "Hauptbahnhof"))
		mock.find(show(m), "+ Add a word").onClick()
		assert.equal("", fields(show(m))[1].value)
		assert.truthy(field(show(m), "Word"))
		mock.find(show(m), "Save and rename").onClick()
		local words = m.store.settings().words
		assert.equal("Station", words[1].from)
		assert.equal("Hauptbahnhof", words[22].from)
		assert.equal("Word", words[23].from)
	end)
	it("shows no page buttons for a list of one page", function()
		local m = begin()
		assert.falsy(has(short(m, "Towns"), "Page 1"))
		assert.falsy(has(short(m, "Cargo"), "Page 1"))
	end)
	it("says how the mod picks each role, on a click, and goes back", function()
		local m = begin()
		local HELP, RULE = "brings workers to an industry", "One end is at an industry"
		local node = short(m, "Roles")
		assert.truthy(has(node, HELP))
		assert.falsy(has(node, RULE))
		mock.find(node, "How the mod picks a role").onClick()
		node = show(m)
		assert.falsy(has(node, HELP))
		local shown = mock.texts(node):gsub("%s+", " ")
		for _i, r in ipairs(m.roles.LIST) do assert.truthy(shown:find((r.detect:gsub("{km}", "4")), 1, true), r.key) end
		mock.find(node, "How the mod picks a role").onClick()
		assert.truthy(has(show(m), HELP))
		assert.falsy(has(show(m), RULE))
	end)
	it("searches the rules once they show", function()
		local m = begin()
		fields(short(m, "Roles"))[1].onTyping("warehouse")
		assert.truthy(has(show(m), "Nothing matches."))
		mock.find(show(m), "How the mod picks a role").onClick()
		assert.falsy(has(show(m), "Nothing matches."))
		assert.truthy(field(show(m), "XF"))
		assert.is_nil(field(show(m), "LC"))
	end)
	it("says how the mod finds a line's type", function()
		assert.truthy(has(short(begin(), "Types"), "most of the line's vehicles have"))
	end)
	it("warns when two vehicle types read the same", function()
		local m = begin()
		local WARN = "Two types have the same code or name"
		local node = short(m, "Types")
		assert.falsy(has(node, WARN))
		field(node, "TM").onValueChange("B")
		assert.truthy(has(show(m), WARN))
	end)
	it("saves text still being typed", function()
		local m = begin()
		field(short(m, "Towns"), "Sta. Cruz").onTyping("SC")
		mock.find(show(m), "Save and rename").onClick()
		assert.equal("SC", m.store.settings().towns["100"].short)
	end)
	it("shows every default as text to edit, and stores only what differs from it", function()
		local m = begin()
		for tab, value in pairs({ Roles = "Local", Types = "Truck", Towns = "Sta. Cruz", Cargo = "Fuel" }) do
			local f = field(short(m, tab), value)
			assert.truthy(f, tab)
			f.onValueChange(value)
			f.onValueChange("")
			assert.falsy(has(show(m), "You have unsaved changes."), tab)
			f.onValueChange("Mine")
			assert.truthy(field(show(m), "Mine"), tab)
			field(show(m), "Mine").onValueChange("")
			assert.truthy(field(show(m), value), tab)
		end
	end)
	it("renames a vehicle type in the names, and not in the numbering", function()
		local m = begin()
		field(short(m, "Types"), "TM").onValueChange("Tram")
		mock.find(show(m), "Save and rename").onClick()
		for _i = 1, 10 do m.auto.tick() end
		assert.equal("XF-Tram-001 | Santa Cruz | Fuel, Stone, Fish", mock.world.names[10])
		assert.equal("TM", m.store.line(10).t)
	end)
	it("is used up by Save and rename", function()
		local m = begin()
		edit(m)
		mock.find(show(m), "Save without renaming").onClick()
		mock.find(show(m), "Save and rename").onClick()
		assert.equal(65, m.store.settings().limit)
		assert.is_nil(m.store.draft())
		for _i = 1, 10 do m.auto.tick() end
		local node = reopen(m)
		assert.truthy(has(node, "Nothing to save"), mock.texts(node))
		assert.falsy(has(node, "Discard changes"))
	end)
end)

describe("line window panel", function()
	it("says so when the mod leaves line colors to the game", function()
		local m = load()
		m.naming.update(12)
		local params = { entityId = 12, ownershipState = "Player" }
		assert.truthy(mock.find(mock.render(m.panel.render, params), "Color auto"))
		m.store.settings().colors.line = "game"
		-- the lock still protects the vehicles' colors
		local both = mock.render(m.panel.render, params)
		assert.truthy(mock.find(both, "Color auto"))
		assert.truthy(mock.texts(both):find("Line colors: Game colors", 1, true))
		m.store.settings().colors.vehicle = "game"
		local node = mock.render(m.panel.render, params)
		assert.falsy(mock.find(node, "Color auto"))
		assert.truthy(mock.texts(node):find("Line colors: Game colors", 1, true))
		m.store.settings().colors.vehicle = "cargo"
		assert.truthy(mock.find(mock.render(m.panel.render, params), "Color auto"))
		m.store.settings().colors.vehicle = "line"
		m.store.line(12).colorLock = true
		assert.truthy(mock.find(mock.render(m.panel.render, params), "Color locked"))
	end)
	it("shows the roles and sets one", function()
		local m = load()
		local node = mock.render(m.panel.render, { entityId = 12, ownershipState = "Player" })
		local texts = mock.texts(node)
		assert.truthy(texts:find("SH", 1, true), texts)
		assert.truthy(texts:find("Name auto", 1, true), texts)
		mock.find(node, "RG").onClick()
		assert.equal("RG", m.store.line(12).role)
		assert.truthy(mock.world.names[12]:find("^RG%-B%-001"), mock.world.names[12])
		mock.find(mock.render(m.panel.render, { entityId = 12, ownershipState = "Player" }), "Name auto").onClick()
		assert.truthy(m.store.line(12).nameLock)
	end)
end)

describe("buttons", function()
	local function button(m, label)
		return mock.find(mock.render(m.panel.render, { entityId = 12, ownershipState = "Player" }), label)
	end
	local function icon(node)
		if type(node) ~= "table" then return nil end
		if node.__kind == "ImageView" then return node.path end
		for _k, v in pairs(node) do
			local found = icon(v)
			if found then return found end
		end
	end
	it("show a lock's state by fill and icon", function()
		local m = load()
		m.naming.update(12)
		for _i, name in ipairs({ "Name", "Color" }) do
			local b = button(m, name .. " auto")
			assert.equal("lns-button", b.meta.class)
			assert.equal(m.ui.ICON_UNLOCK, icon(b.content))
			b.onClick()
			b = button(m, name .. " locked")
			assert.equal("lns-button-on", b.meta.class)
			assert.equal(m.ui.ICON_LOCK, icon(b.content))
		end
	end)
	it("mark the chosen role, and only that one", function()
		local m = load()
		button(m, "RG").onClick()
		assert.equal("lns-chip-on", button(m, "RG").meta.class)
		assert.equal(m.ui.ICON_CHECK, icon(button(m, "RG").content))
		assert.equal("lns-chip", button(m, "SH").meta.class)
		assert.is_nil(icon(button(m, "SH").content))
		assert.equal("lns-chip-dim", button(m, "FR").meta.class)
	end)
	it("fill a selected separator", function()
		local m = load()
		local function fill(opts) return m.ui.chip("|", function() end, opts).meta.styleSheet.backgroundColor1 end
		assert.same(m.ui.CLEAR, fill({ dashed = true, fill = m.ui.SELECTED }))
		assert.same(m.ui.SELECTED, fill({ dashed = true, ring = true, fill = m.ui.SELECTED }))
	end)
	it("have a style for every class they use, with a fill and an edge at rest", function()
		load()
		require(MOD_ID .. "::/line_name_studio/studio.css.lua")
		local rules = {}
		for _i, r in ipairs(data()) do
			for sel in (r[1] .. ","):gmatch("%s*(.-)%s*,") do
				rules[sel] = rules[sel] or {}
				for k, v in pairs(r[2]) do rules[sel][k] = v end
			end
		end
		for _i, class in ipairs({ "lns-button", "lns-button-on" }) do
			assert.equal(1, rules["Button!" .. class].backgroundColor1[4], class)
			assert.equal(1, rules["Button!" .. class].borderColor[4], class)
			assert.truthy(rules["Button!" .. class .. ":disabled"], class)
		end
		for _i, class in ipairs({ "lns-chip", "lns-chip-on", "lns-chip-dim", "lns-chip-sep" }) do
			assert.equal(1, rules["Button!" .. class].borderColor[4], class)
			assert.truthy(rules["Button!" .. class .. ":hover"], class)
		end
	end)
end)

describe("the first run in a save", function()
	local function first(m)
		m.welcome = require(MOD_ID .. "::/line_name_studio/welcome.lua")
		for _i = 1, m.welcome.EVERY do m.welcome.tick() end
		return m
	end
	it("locks every line, says so once, and changes no name", function()
		local m = first(load())
		assert.equal(1, mock.windows.opened)
		assert.equal(m.welcome.Window, mock.windows.last)
		assert.same({ 3, 3 }, { m.naming.lockCounts() })
		local node = mock.render(m.welcome.Content)
		assert.truthy(mock.texts(node):find("Your lines are locked (3).", 1, true), mock.texts(node))
		mock.find(node, "Keep them locked").onClick()
		assert.same({ 3, 3 }, { m.naming.lockCounts() })
		assert.equal(0, #mock.world.sent)
		for _i = 1, 3 * m.welcome.EVERY do m.welcome.tick() end
		assert.equal(1, mock.windows.opened)
		assert.truthy(mock.world.save[MOD_ID].welcomed) -- so the next load says nothing
	end)
	it("keeps the locks through the first Save, which names only new lines", function()
		local m = first(load())
		local node = mock.render(m.studio.Window)
		mock.find(node, "Save and rename").onClick()
		for _i = 1, 10 do m.auto.tick() end
		assert.equal("Line 11", mock.world.names[11])
		assert.equal("XF", m.store.line(10).role)
		mock.world.addLine(13, "Line 13", { 205, 206 }, mock.world.MODES.BUS, { 0 })
		for _i = 1, 2 * m.auto.SCAN_EVERY do m.auto.tick() end
		assert.truthy(mock.world.names[13] ~= "Line 13")
		assert.equal("Bus line", mock.world.names[12])
	end)
	it("takes the locks off and opens the studio", function()
		local m = first(load())
		mock.find(mock.render(m.welcome.Content), "Unlock all").onClick()
		assert.same({ 0, 0 }, { m.naming.lockCounts() })
		assert.equal(m.studio.Window, mock.windows.last)
		assert.equal("Line 11", mock.world.names[11])
	end)
	it("does nothing in a save that already uses the mod, or that has no lines", function()
		local m = load()
		m.store.saveSettings(m.store.settings())
		first(m)
		assert.equal(0, mock.windows.opened)
		assert.same({ 0, 0 }, { m.naming.lockCounts() })
	end)
	-- a game without lines, looked at until it counts as new
	local function newGame(before)
		local m = load()
		if before then before(m) end
		api.engine.system.lineSystem.getLinesForPlayer = function() return {} end
		first(m)
		assert.falsy(m.store.data().welcomed) -- can be a failed read: look again
		for _i = 1, m.welcome.EMPTY * m.welcome.EVERY do m.welcome.tick() end
		assert.truthy(mock.world.save[MOD_ID].welcomed) -- lines built later are not old ones at the next load
		return m
	end
	it("offers Kesso's choice in a new game, which has the defaults until the player says yes", function()
		local m = newGame()
		assert.equal(1, mock.windows.opened)
		local texts = mock.texts(mock.render(m.welcome.Content))
		assert.falsy(texts:find("locked", 1, true), texts)
		assert.falsy(texts:find("my other games", 1, true), texts)
		assert.equal(0, #m.store.settings().ownRoles)
		mock.find(mock.render(m.welcome.Content), "Yes, load Kesso's choice").onClick()
		assert.equal("SW", mock.world.save[MOD_ID].settings.ownRoles[1].code)
		assert.falsy(m.store.started())
		local node = mock.render(m.welcome.Content)
		assert.truthy(mock.texts(node):find("Kesso's choice is loaded", 1, true), mock.texts(node))
		assert.is_nil(mock.find(node, "Yes, load"))
		mock.find(node, "Open the studio").onClick()
		assert.equal(m.studio.Window, mock.windows.last)
	end)
	it("keeps the defaults after No", function()
		local m = newGame()
		mock.find(mock.render(m.welcome.Content), "No, start with").onClick()
		assert.is_true(require(MOD_ID .. "::/line_name_studio/settings.lua").same(
			require(MOD_ID .. "::/line_name_studio/settings.lua").defaults(), m.store.settings()))
	end)
	it("offers the settings of the other games when there are any", function()
		local m = newGame(function(m)
			local s = require(MOD_ID .. "::/line_name_studio/settings.lua").defaults()
			s.limit = 80
			app.saveUserdata(m.store.SHARED_DIR, m.store.SHARED_FILE, { v = 2, savedAt = 5, settings = s })
		end)
		assert.equal(60, m.store.settings().limit)
		mock.find(mock.render(m.welcome.Content), "my other games").onClick()
		assert.equal(80, m.store.settings().limit)
	end)
	it("asks before the choice drops what the player changed in the studio, and the studio then shows the choice", function()
		local m = newGame()
		m.studio.open()
		-- two windows are open: each has its own state
		local studio, message = {}, {}
		local function window() mock.hooks.list = studio; return mock.render(m.studio.Window, {}).content.children[1] end
		local function first_() mock.hooks.list = message; return mock.render(m.welcome.Content) end
		mock.find(window(), "Colors").onClick()
		mock.find(window(), "By vehicle type").onClick()
		mock.find(first_(), "Yes, load").onClick()
		assert.equal(0, #m.store.settings().ownRoles)
		mock.find(first_(), "Drop my changes").onClick()
		assert.truthy(mock.texts(first_()):find("Kesso's choice is loaded", 1, true))
		window()
		for _i, fn in ipairs(mock.steps) do fn() end
		mock.find(window(), "Save and rename").onClick()
		assert.equal("SW", m.store.settings().ownRoles[1].code)
		assert.equal("role", m.store.settings().colors.line)
	end)
	it("points to the Personal Setups tab when the player saved first", function()
		local m = newGame()
		m.store.saveSettings(m.store.settings())
		mock.find(mock.render(m.welcome.Content), "Yes, load").onClick()
		local texts = mock.texts(mock.render(m.welcome.Content))
		assert.truthy(texts:find("use the Personal Setups tab", 1, true), texts)
		assert.falsy(texts:find("Could not save", 1, true), texts)
	end)
	it("offers nothing when the player chose a setup for new games", function()
		newGame(function() require(MOD_ID .. "::/line_name_studio/setups.lua").setDefault("modder") end)
		assert.equal(0, mock.windows.opened)
	end)
	it("offers Kesso's choice next to the locks in a save with lines, whose names stay", function()
		local m = first(load())
		mock.find(mock.render(m.welcome.Content), "Yes, load Kesso's choice").onClick()
		assert.equal("SW", m.store.settings().ownRoles[1].code)
		assert.same({ 3, 3 }, { m.naming.lockCounts() })
		assert.equal(0, #mock.world.sent)
		assert.truthy(mock.find(mock.render(m.welcome.Content), "Keep them locked"))
	end)
	it("writes nothing when the save data could not be read", function()
		local m = load()
		api.gui.game.getGuiSaveData = function() error("not now") end
		first(m)
		assert.equal(0, mock.windows.opened)
		assert.same({ 0, 0 }, { m.naming.lockCounts() })
		assert.is_nil(mock.world.save[MOD_ID])
	end)
	it("does nothing where the player only used the line window so far", function()
		local m = load()
		m.naming.setRole(12, "RG")
		assert.falsy(m.store.started())
		first(m)
		assert.equal(0, mock.windows.opened)
		assert.same({ 0, 0 }, { m.naming.lockCounts() })
	end)
end)

describe("the save button", function()
	it("says it is done, also when all lines fit in one step", function()
		local m = load()
		mock.find(mock.render(m.studio.Window), "Save and rename").onClick()
		assert.truthy(mock.texts(mock.render(m.studio.Window)):find("Renaming 0 of 3", 1, true))
		local step = mock.steps[1]
		m.auto.tick()
		step()
		local texts = mock.texts(mock.render(m.studio.Window))
		assert.truthy(texts:find("Done. New names: 3.", 1, true), texts)
		assert.falsy(texts:find("Renaming", 1, true))
	end)
end)

describe("settings another game changed", function()
	-- this save named its lines, then another game shared other settings; the save is loaded again
	local function reload(change)
		local m = load()
		m.store.saveSettings(m.store.settings())
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		m.store.write()
		for _p, file in pairs(mock.world.userdata) do
			file.savedAt = file.savedAt + 100
			change(file.settings)
		end
		m.store.reset()
		mock.world.sent = {}
		m.welcome = require(MOD_ID .. "::/line_name_studio/welcome.lua")
		for _i = 1, 2 * m.welcome.EVERY do m.welcome.tick() end
		return m
	end
	local function shorter(s) s.patterns.freight = { { b = "role", as = "code" }, { b = "number", width = 2 } } end
	it("are told once, and the lines renamed on a click", function()
		local m = reload(shorter)
		assert.equal(1, mock.windows.opened)
		local node = mock.render(m.welcome.Content)
		assert.truthy(mock.texts(node):find("a new name: 2.", 1, true), mock.texts(node))
		assert.equal(0, #mock.world.sent)
		mock.find(node, "Rename now").onClick()
		for _i = 1, 5 do m.auto.tick() end
		assert.equal("XF01", mock.world.names[10])
	end)
	it("change nothing with Later", function()
		local m = reload(shorter)
		mock.find(mock.render(m.welcome.Content), "Later").onClick()
		assert.equal(0, #mock.world.sent)
	end)
	it("are not told when every name already matches, or only a switch changed", function()
		reload(function() end)
		assert.equal(0, mock.windows.opened)
		reload(function(s) if s.manager then s.manager.scroll = false end end)
		assert.equal(0, mock.windows.opened)
	end)
end)

describe("the type of a line", function()
	-- three street stops; the game says what they offer together, tram tracks included
	local function build(ids, tracks)
		local m = load()
		m.store.saveSettings(m.store.settings())
		m.store.write()
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		local M = mock.world.MODES
		mock.world.addLine(20, "Line 20", { 204, 206 }, M.TRAM, ids)
		mock.world.modes[20] = { [M.TRAM] = true, [M.BUS] = true, [M.TRUCK] = true }
		mock.world.vehicles[20] = {}
		for g, tram in pairs(tracks or { [204] = true, [206] = true }) do
			mock.world.offers[g] = tram and { M.BUS, M.TRUCK, M.TRAM } or { M.BUS, M.TRUCK }
		end
		return m, M
	end
	local function scans(m, n) for _i = 1, n * m.auto.SCAN_EVERY do m.auto.tick() end end

	it("is its vehicles' own on streets with tram tracks", function()
		for mode, code in pairs({ TRUCK = "T", BUS = "B", TRAM = "TM" }) do
			local m, M = build({ 1 })
			mock.world.setType(20, M[mode])
			assert.equal(code, m.facts.line(20).typeCode)
		end
	end)
	it("renames a truck line that has the tram code, and its vehicles' type stays when they are sold", function()
		local m, M = build({ 1 })
		scans(m, 2)
		assert.equal("TM", m.store.line(20).t)
		mock.world.setType(20, M.TRUCK)
		scans(m, 2)
		assert.equal("T", m.store.line(20).t)
		assert.truthy(mock.world.names[20]:find("^%u+%-T%-"), mock.world.names[20])
		mock.world.vehicles[20] = {}
		scans(m, 5)
		assert.equal("T", m.store.line(20).t)
	end)
	it("corrects a line named by an older version, without an edit", function()
		local m, M = build({ 1 })
		m.naming.update(20)
		m.store.line(20).ran = nil
		mock.world.setType(20, M.TRUCK)
		scans(m, 5)
		assert.equal("T", m.store.line(20).t)
	end)
	it("a line with its name locked keeps its name", function()
		local m, M = build({ 1 })
		m.naming.update(20)
		m.naming.setLock(20, "name", true)
		local name = mock.world.names[20]
		mock.world.setType(20, M.TRUCK)
		scans(m, 5)
		assert.equal(name, mock.world.names[20])
	end)
	it("without vehicles it is a tram only when every stop has tracks", function()
		local m = build({ 1 }, { [204] = true, [206] = false })
		assert.equal("T", m.facts.line(20).typeCode)
		m = build({ 0 }, { [204] = true, [206] = false })
		assert.equal("B", m.facts.line(20).typeCode)
		m = build({ 1 })
		assert.equal("TM", m.facts.line(20).typeCode)
	end)
	it("a freight line on a road stop for buses and trucks is a truck line", function()
		local m, M = build({ 1 })
		mock.world.modes[20] = { [M.BUS] = true, [M.TRUCK] = true }
		assert.equal("T", m.facts.line(20).typeCode)
	end)
	it("goes by most of its vehicles", function()
		local m, M = build({ 1 })
		mock.world.setType(20, M.TRUCK)
		mock.world.vehicles[20][3] = 1012
		mock.world.components[1012] = { [7] = { config = { allCaps = {}, transportModes = { [M.TRAM] = true } } } }
		assert.equal("T", m.facts.line(20).typeCode)
	end)
end)

describe("K247 Control Panel", function()
	local function start()
		local m = load()
		api.engine.config = { getModParams = function() return { kesso247_control_panel = {} } end }
		require(MOD_ID .. "::/line_name_studio/panel_page.lua").register()
		m.hub = ug_require("::/gui/main/react.lua").k247ControlPanel
		return m
	end
	local function setting(m, key)
		for _i, group in ipairs(m.hub.pages[MOD_ID].groups()) do
			for _j, s in ipairs(group.settings) do if s.key == key then return s end end
		end
	end
	local function show(m) return mock.render(m.studio.Window, {}).content.children[1] end

	it("sets a switch at once, without a first Save and without renaming", function()
		local m = start()
		for _i, key in ipairs({ "auto.nameNew", "auto.follow", "auto.shared", "manager.arrows", "manager.scroll" }) do
			local s = setting(m, key)
			assert.is_true(s.get())
			s.set(false)
			assert.is_false(s.get())
		end
		assert.falsy(m.store.started())
		assert.equal("Line 11", mock.world.names[11])
		assert.is_false(mock.world.save[MOD_ID].settings.auto.follow)
		assert.is_nil(next(mock.world.userdata)) -- not shared with other games before the first Save
	end)
	it("keeps the edits that are not applied yet, with the same switch", function()
		local m = start()
		local draft = m.store.settings()
		draft = require(MOD_ID .. "::/line_name_studio/settings.lua").copy(draft)
		draft.limit = 65
		m.store.saveDraft(draft)
		setting(m, "auto.follow").set(false)
		assert.equal(65, m.store.draft().limit)
		assert.is_false(m.store.draft().auto.follow)
		assert.equal(60, m.store.settings().limit)
	end)
	it("shows the switch in the open window, which then has nothing unsaved", function()
		local m = start()
		m.studio.open()
		show(m)
		setting(m, "auto.follow").set(false)
		for _i, fn in ipairs(mock.steps) do fn() end
		local texts = mock.texts(show(m))
		assert.falsy(texts:find("You have unsaved changes.", 1, true), texts)
	end)
	-- the Options tab, with the icon it has while the panel runs
	local function optionsTab(m)
		local icon = MOD_ID .. "::/line_name_studio/new_window.tga"
		local tab = mock.find(show(m), "Options")
		local function has(n)
			if type(n) ~= "table" then return false end
			if n.path == icon then return true end
			for k, v in pairs(n) do if k ~= "meta" and has(v) then return true end end
			return false
		end
		return tab, has(tab.content)
	end
	local SWITCH = "These switches take effect when you press" -- mock.texts leaves the labels of toggles out
	it("without the panel the Options tab has the switches, and Tools never has them", function()
		local m = start()
		m.studio.open()
		local tab, icon = optionsTab(m)
		assert.is_false(icon)
		tab.onClick()
		assert.truthy(mock.texts(show(m)):find(SWITCH, 1, true))
		assert.falsy(mock.texts(show(m)):find("Undo the last rename", 1, true))
		mock.find(show(m), "Tools").onClick()
		assert.falsy(mock.texts(show(m)):find(SWITCH, 1, true))
		assert.truthy(mock.texts(show(m)):find("Undo the last rename", 1, true))
		assert.truthy(mock.texts(show(m)):find("Unlock all lines", 1, true))
	end)
	it("with the panel the Options tab has an icon and opens this mod's page there; the window stays on its tab", function()
		local m = start()
		m.studio.open()
		local asked
		m.hub.panel = { api = 1, ready = true, hide_icons = function() return true end, open = function(id) asked = id return true end }
		mock.find(show(m), "Tools").onClick()
		local tab, icon = optionsTab(m)
		assert.is_true(icon)
		tab.onClick()
		assert.equal(MOD_ID, asked)
		assert.falsy(mock.texts(show(m)):find(SWITCH, 1, true))
		assert.truthy(mock.texts(show(m)):find("Undo the last rename", 1, true))
		read_file("src/" .. MOD_ID .. "/content/line_name_studio/new_window@2x.tga")
	end)
	it("shows the switches here when the panel can't open", function()
		local m = start()
		m.studio.open()
		m.hub.panel = { api = 1, ready = true, hide_icons = function() return true end, open = function() error("broken") end }
		optionsTab(m).onClick()
		assert.truthy(mock.texts(show(m)):find(SWITCH, 1, true))
	end)
	it("changes nothing after a failed read of the save", function()
		local m = start()
		local save = { v = 1, started = true, lines = { ["10"] = { role = "XF" } } }
		mock.world.save[MOD_ID] = save
		local real = api.gui.game.getGuiSaveData
		api.gui.game.getGuiSaveData = function() error("not now") end
		assert.truthy(m.hub.pages[MOD_ID].problem())
		setting(m, "auto.follow").set(false)
		setting(m, "auto.nameNew").set(false)
		setting(m, "auto.nameNew").set(true)
		api.gui.game.getGuiSaveData = real
		assert.equal(save, mock.world.save[MOD_ID])
		assert.same({ role = "XF" }, save.lines["10"])
	end)
	it("names only lines built after the switch was turned on", function()
		local m = start()
		m.store.saveSettings(m.store.settings())
		for _i, e in ipairs({ 10, 11, 12 }) do m.naming.update(e) end
		setting(m, "auto.nameNew").set(false)
		mock.world.addLine(13, "My hand typed name", { 205, 206 }, mock.world.MODES.BUS, { 0 })
		setting(m, "auto.nameNew").set(true)
		mock.world.addLine(14, "Line 14", { 205, 206 }, mock.world.MODES.BUS, { 0 })
		for _i = 1, 3 * m.auto.SCAN_EVERY do m.auto.tick() end
		assert.equal("My hand typed name", mock.world.names[13])
		assert.truthy(mock.world.names[14] ~= "Line 14")
		assert.same({ 1, 1 }, { m.naming.lockCounts() })
	end)
	it("shares one switch, not this game's other settings, and keeps sharing off when it is off", function()
		local m = start()
		m.store.saveSettings(m.store.settings())
		local file
		for _p, f in pairs(mock.world.userdata) do file = f end
		assert.truthy(file)
		setting(m, "auto.shared").set(false)
		local own = require(MOD_ID .. "::/line_name_studio/settings.lua").copy(m.store.settings())
		own.limit = 80
		m.store.saveSettings(own)
		file.savedAt = file.savedAt + 100 -- another game saved since
		setting(m, "auto.shared").set(true)
		setting(m, "manager.arrows").set(false)
		for _p, f in pairs(mock.world.userdata) do
			assert.equal(60, f.settings.limit)
			assert.is_false(f.settings.manager.arrows)
		end
		m.store.reset() -- the save loads again
		assert.equal(80, m.store.settings().limit)
	end)
	it("keeps sharing off before the first Save, also when another game shares newer settings", function()
		local m = start()
		setting(m, "auto.shared").set(false)
		setting(m, "manager.arrows").set(false)
		app.saveUserdata(m.store.SHARED_DIR, m.store.SHARED_FILE, { v = 1, savedAt = 9e9, settings = { auto = { shared = true }, manager = { arrows = true } } })
		m.store.reset()
		assert.is_false(m.store.settings().auto.shared)
		assert.is_false(m.store.settings().manager.arrows)
	end)
end)
