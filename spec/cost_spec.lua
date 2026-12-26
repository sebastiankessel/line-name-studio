-- What the background work costs in a big save where nothing changes: calls into the game per step. The numbers the
-- game's own profilers show come from here (every step is one frame).
local mock = require("mock_game")
local DIR = MOD_ID .. "::/line_name_studio/"
local function mod(name) return require(DIR .. name .. ".lua") end

-- lines (default 100) with 4 stops and 10 vehicles each; every stop reaches 60 buildings. Names and
-- paints vehicles too. Then the background work runs until every line had each of its looks.
local function big(lines)
	lines = lines or 100
	local w = mock.reset()
	local store, naming, facts, auto = mod("store"), mod("naming"), mod("facts"), mod("auto")
	local s = store.settings()
	s.vehicle.on, s.colors.vehicle, s.colors.line = true, "line", "role"
	store.saveSettings(s)
	for i = 1, 60 do w.components[20000 + i] = { [9] = { type = 0 }, [11] = {} } end
	local buildings = {}
	for i = 1, 60 do buildings[i] = 20000 + i end
	for _i, st in ipairs({ 300, 301, 302, 305, 306 }) do w.catch[st], w.people[st] = buildings, buildings end
	for i = 1, lines do
		local e = 2000 + i
		w.addLine(e, "Line " .. e, { 205, 206, 201, 202 }, w.MODES.BUS, { 0 })
		w.vehicles[e] = {}
		for k = 1, 10 do
			local v = 100000 + i * 100 + k
			w.vehicles[e][k] = v
			w.names[v] = "Vehicle " .. v
			w.setParts(v, { -1 })
			w.components[v][7].config = { allCaps = { 10, 0, 0, 0, 0 }, transportModes = { [w.MODES.BUS] = true } }
		end
	end
	auto.renameAll(facts.lines())
	while auto.progress() < select(2, auto.progress()) do auto.tick() end
	for _i = 1, auto.SCAN_EVERY * (math.ceil(lines / 15) + 2) do auto.tick() end
	return w, { store = store, naming = naming, facts = facts, auto = auto }
end

-- counts calls into the game: count.n
local function counted()
	local count = { n = 0, by = {} }
	local function wrap(t, k)
		local fn = t[k]
		t[k] = function(...) count.n = count.n + 1; count.by[k] = (count.by[k] or 0) + 1; return fn(...) end
	end
	wrap(api.engine, "getComponent")
	wrap(api.engine, "entityExists")
	for _k, group in pairs({ api.engine.system.lineSystem, api.engine.system.stationSystem, api.engine.system.stationGroupSystem,
		api.engine.system.catchmentAreaSystem, api.engine.system.transportVehicleSystem, api.engine.util.line,
		api.engine.util.town, api.engine.util.station, api.gui.game, api.cmd }) do
		local keys = {}
		for k in pairs(group) do keys[#keys + 1] = k end
		for _i, k in ipairs(keys) do wrap(group, k) end
	end
	wrap(api.engine.util, "getEntityName")
	return count
end

describe("the cost of the background work", function()
	it("stays small in every step of a big save where nothing changes", function()
		local _w, m = big(345) -- as many as in Seb's test save
		local count = counted()
		local total, worst, steps = 0, 0, m.auto.SCAN_EVERY * 24
		for _i = 1, steps do
			count.n = 0
			m.auto.tick()
			total, worst = total + count.n, math.max(worst, count.n)
		end
		if BENCH then
			print(string.format("calls into the game per step: %.1f on average, %d in the worst step", total / steps, worst))
			for k, n in pairs(count.by) do print(string.format("  %-26s %.2f", k, n / steps)) end
		end
		assert.truthy(total / steps < 10, "average " .. total / steps)
		assert.truthy(worst <= 20, "worst " .. worst)
		assert.is_nil(count.by.getStation2TownMap)
		assert.is_nil(count.by.getStationCatchables)
		assert.is_nil(count.by.setGuiSaveData)
	end)

	it("still finds every vehicle the player replaced, a few per look", function()
		local w, m = big()
		local line = 2001
		local r = w.components[line][6].color
		for _i, v in ipairs(w.vehicles[line]) do w.setParts(v, { -1 }, 5) end
		for _i = 1, m.auto.SCAN_EVERY * 16 do m.auto.tick() end
		for _i, v in ipairs(w.vehicles[line]) do
			assert.equal(r.x, w.components[v][7].transportVehicleConfig.vehicles[1].part.color.x)
		end
	end)

	it("reads the station map a few times for a whole rename, and once for a single line", function()
		local w, m = big()
		local count = counted()
		m.auto.renameAll(m.facts.lines())
		while m.auto.progress() < select(2, m.auto.progress()) do m.auto.tick() end
		assert.truthy(count.by.getStation2TownMap <= 3, count.by.getStation2TownMap) -- 25 steps
		count.by.getStation2TownMap = 0
		assert.falsy(m.facts.running())
		m.facts.line(2001)
		assert.equal(1, count.by.getStation2TownMap)
		assert.truthy(w)
	end)

	it("paints a vehicle that was replaced before its turn came", function()
		local w, m = big()
		local e = 2800
		w.addLine(e, "Long line", { 205, 206 }, w.MODES.BUS, { 0 })
		w.vehicles[e] = {}
		for k = 1, 30 do
			w.vehicles[e][k] = 500000 + k
			w.names[500000 + k] = "V"
			w.setParts(500000 + k, { -1 })
		end
		m.naming.update(e)
		-- the looks that note its vehicles: the scan makes them in a row
		local looks, again = 0, true
		while again do
			_, again = m.naming.followVehicles(e) -- luacheck: ignore 121
			looks = looks + 1
		end
		assert.equal(3, looks)
		for _i, v in ipairs(w.vehicles[e]) do w.setParts(v, { -1 }, 5) end
		for _i = 1, 7 do m.naming.followVehicles(e) end
		for _i, v in ipairs(w.vehicles[e]) do
			assert.truthy(w.components[v][7].transportVehicleConfig.vehicles[1].part.color.x ~= -1, v)
		end
	end)

	it("names a line whose second stop was gone for a moment", function()
		local w, m = big()
		local e = 2801
		w.addLine(e, "New line", { 205, 206 }, w.MODES.BUS, { 0 })
		local stops = w.components[e][1].stops
		local real = m.facts.stopCount
		local asked = 0
		m.facts.stopCount = function(x)
			if x ~= e then return real(x) end
			asked = asked + 1
			return asked == 1 and 2 or #w.components[e][1].stops -- removed between the look and the job
		end
		local second = table.remove(stops)
		for _i = 1, m.auto.SCAN_EVERY do m.auto.tick() end
		m.facts.stopCount = real
		stops[2] = second
		for _i = 1, m.auto.SCAN_EVERY * 2 do m.auto.tick() end
		assert.truthy(asked > 1)
		assert.truthy(w.names[e] ~= "New line")
	end)

	it("leaves a line alone that was removed during a scan", function()
		local w, m = big()
		for _i = 1, 60 do
			m.auto.tick()
			w.components[2005] = nil
		end
		local get = api.engine.getComponent
		local asked = false
		api.engine.getComponent = function(e, ...) if e == 2005 then asked = true end return get(e, ...) end
		for _i = 1, m.auto.SCAN_EVERY * 8 do m.auto.tick() end
		assert.falsy(asked)
	end)

	it("reads the list of lines in parts, sorted, and never mixes two lists", function()
		local w, m = mock.reset(), { facts = mod("facts") }
		for e = 2001, 2342 do w.addLine(e, "Line " .. e, { 205, 206 }, w.MODES.BUS, { 0 }) end
		local system = api.engine.system.lineSystem
		local game = {}
		for i, e in ipairs(m.facts.lines()) do game[i] = e end
		for i = 1, #game - 1, 2 do game[i], game[#game - i + 1] = game[#game - i + 1], game[i] end -- any order
		system.getLinesForPlayer = function() return game end
		local part, done, steps = nil, false, 0
		while not done do
			local before = part and part.at or 0
			part, done = m.facts.linesStep(part)
			assert.truthy(part.at - before <= m.facts.LINES_PER_STEP, part.at)
			steps = steps + 1
		end
		assert.equal(3, steps)
		assert.same(m.facts.lines(), part.lines)
		-- one removed and one built after the first part
		part = m.facts.linesStep(nil)
		table.remove(game, 5)
		part, done = m.facts.linesStep(part)
		game[#game + 1] = 9999
		while not done do part, done = m.facts.linesStep(part) end
		assert.same(m.facts.lines(), part.lines)
		-- a save with far more lines still takes three steps
		for e = 10001, 12000 do game[#game + 1] = e end
		part, done, steps = nil, false, 0
		while not done do part, done = m.facts.linesStep(part); steps = steps + 1 end
		assert.equal(3, steps)
		assert.equal(#game, #part.lines)
		assert.truthy(w)
	end)

	it("names a line that is built while a scan is under way in that same scan", function()
		local w, m = big()
		local named, update = nil, m.naming.update
		m.naming.update = function(e, o) if e == 2900 then named = named or true end return update(e, o) end
		local real, lists = m.facts.linesStep, 0
		m.facts.linesStep = function(part)
			if part == nil then lists = lists + 1 end
			if part == nil and lists == 2 then w.addLine(2900, "New line", { 205, 206 }, w.MODES.BUS, { 0 }) end -- the last moment
			return real(part)
		end
		local steps = 0
		while lists < 2 do m.auto.tick() end
		while not named and steps < 60 do m.auto.tick(); steps = steps + 1 end
		m.facts.linesStep, m.naming.update = real, update
		assert.truthy(steps <= m.auto.SCAN_EVERY - m.auto.LOOK_STEPS, steps)
		assert.equal(2, lists)
	end)

	it("reads a line with many vehicles in several steps, and still follows it", function()
		local w, m = big()
		local e = 2901
		w.addLine(e, "Long line", { 205, 206 }, w.MODES.BUS, { 0 })
		w.vehicles[e] = {}
		for k = 1, 100 do
			local v = 600000 + k
			w.vehicles[e][k], w.names[v] = v, "V"
			w.setParts(v, { -1 })
			w.components[v][7].config = { allCaps = { 10, 0, 0, 0, 0 }, transportModes = { [w.MODES.BUS] = true } }
		end
		m.naming.update(e)
		local sig = m.store.line(e).sig
		local count = counted()
		local function run(scans)
			local worst = 0
			for _i = 1, m.auto.SCAN_EVERY * scans do
				count.n = 0
				m.auto.tick()
				worst = math.max(worst, count.n)
			end
			return worst
		end
		local worst = run(20) -- every line has had its turn
		assert.truthy(worst <= 30, "worst " .. worst)
		-- the player replaces them all: only a full look at the vehicles can tell
		for _i, v in ipairs(w.vehicles[e]) do w.components[v][7].config.transportModes = { [w.MODES.TRAM] = true } end
		run(20)
		assert.truthy(m.store.line(e).sig ~= sig)
	end)
end)
