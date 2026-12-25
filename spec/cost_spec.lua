-- What the background work costs in a big save where nothing changes: calls into the game per step. The numbers the
-- game's own profilers show come from here (every step is one frame).
local mock = require("mock_game")
local DIR = MOD_ID .. "::/line_name_studio/"
local function mod(name) return require(DIR .. name .. ".lua") end

-- 200 lines with 4 stops and 10 vehicles each; every stop reaches 60 buildings. Names and paints vehicles too.
local function big()
	local w = mock.reset()
	local store, naming, facts, auto = mod("store"), mod("naming"), mod("facts"), mod("auto")
	local s = store.settings()
	s.vehicle.on, s.colors.vehicle, s.colors.line = true, "line", "role"
	store.saveSettings(s)
	for i = 1, 60 do w.components[20000 + i] = { [9] = { type = 0 }, [11] = {} } end
	local buildings = {}
	for i = 1, 60 do buildings[i] = 20000 + i end
	for _i, st in ipairs({ 300, 301, 302, 305, 306 }) do w.catch[st], w.people[st] = buildings, buildings end
	for i = 1, 200 do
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
	for _i = 1, auto.SCAN_EVERY * 12 do auto.tick() end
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
		local _w, m = big()
		local count = counted()
		local total, worst, steps = 0, 0, m.auto.SCAN_EVERY * 8
		for _i = 1, steps do
			count.n = 0
			m.auto.tick()
			total, worst = total + count.n, math.max(worst, count.n)
		end
		if BENCH then
			print(string.format("calls into the game per step: %.1f on average, %d in the worst step", total / steps, worst))
			for k, n in pairs(count.by) do print(string.format("  %-26s %.2f", k, n / steps)) end
		end
		assert.truthy(total / steps < 20, "average " .. total / steps)
		assert.truthy(worst < 40, "worst " .. worst)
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

	it("reads the station map once for a whole rename, and once for a single line", function()
		local w, m = big()
		local count = counted()
		m.auto.renameAll(m.facts.lines())
		while m.auto.progress() < select(2, m.auto.progress()) do m.auto.tick() end
		assert.equal(1, count.by.getStation2TownMap)
		assert.falsy(m.facts.running())
		m.facts.line(2001)
		assert.equal(2, count.by.getStation2TownMap)
		assert.truthy(w)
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
end)
