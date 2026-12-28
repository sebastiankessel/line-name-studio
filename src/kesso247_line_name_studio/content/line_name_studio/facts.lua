--- Reads what the naming engine needs from the game: the player's lines, their stops, towns,
-- industries and cargo. Every game call is wrapped in pcall: a line the mod can't read is skipped.
-- API: https://wiki.transportfever3.com/script-doc/ (lineSystem, stationSystem, catchmentAreaSystem).
local MOD = "kesso247_line_name_studio"
local log = require(MOD .. "::/line_name_studio/log.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local settings = require(MOD .. "::/line_name_studio/settings.lua")
local roles = require(MOD .. "::/line_name_studio/roles.lua")
local guess = require(MOD .. "::/line_name_studio/guess.lua")
local levels = require(MOD .. "::/line_name_studio/levels.lua")
local loops = require(MOD .. "::/line_name_studio/k247_loop.lua")

local facts = {}

local function try(fn, ...)
	local ok, a, b = pcall(fn, ...)
	if ok then return a, b end
	return nil
end

local function ct() return api.type.ComponentType end

function facts.name(entity)
	local n = try(api.engine.util.getEntityName, entity)
	if type(n) == "string" then return n end
	return nil
end

--- The player's line entities, oldest first.
--- The player's lines, sorted. nil when the game could not list them (never mistake that for "no lines").
function facts.lines()
	local list = try(function() return api.engine.system.lineSystem.getLinesForPlayer(api.engine.util.getPlayer()) end)
	if list == nil then return nil end
	local out = {}
	for i = 1, #list do out[#out + 1] = list[i] end
	table.sort(out)
	return out
end

facts.LINES_PER_STEP = 120 -- lines read or looked through per step when the work on the whole list is spread
facts.LIST_STEPS = 3 -- in a save with more lines than fit in that many steps, each step takes more

--- How many lines of n one step takes.
function facts.listShare(n) return math.max(facts.LINES_PER_STEP, math.ceil(n / facts.LIST_STEPS)) end

--- facts.lines, spread over several steps. part: what the last step returned (nil at first). Returns the part, and
-- whether it is complete: then part.lines is the list. nil when the game could not list the lines.
-- The game's own list is asked for again in each step. When a line was built or removed since, reading starts over, so
-- the result is never a mix of two lists.
function facts.linesStep(part)
	local list = try(function() return api.engine.system.lineSystem.getLinesForPlayer(api.engine.util.getPlayer()) end)
	if list == nil then return nil end
	local n = #list
	if part == nil or part.n ~= n or (part.at > 0 and list[part.at] ~= part.last) then
		part = { n = n, at = 0, lines = {} }
	end
	local new = {}
	for i = part.at + 1, math.min(part.at + facts.listShare(n), n) do new[#new + 1] = list[i] end
	part.at = part.at + #new
	part.last = new[#new]
	table.sort(new)
	local old = part.lines
	if #old == 0 then part.lines = new
	elseif #new > 0 then -- both are sorted
		local out, i, k = {}, 1, 1
		while old[i] or new[k] do
			if new[k] == nil or (old[i] and old[i] < new[k]) then out[#out + 1] = old[i]; i = i + 1
			else out[#out + 1] = new[k]; k = k + 1 end
		end
		part.lines = out
	end
	return part, part.at >= n
end

--- Is an entity still in the game? True when the game can't say.
function facts.exists(entity) return try(api.engine.entityExists, entity) ~= false end

function facts.isLine(entity)
	return entity ~= nil and try(api.engine.getComponent, entity, ct().LINE) ~= nil
end

--- How many stops a line has (a cheap read), or nil when it can't be read.
function facts.stopCount(entity)
	local line = try(api.engine.getComponent, entity, ct().LINE)
	return line and line.stops and #line.stops or nil
end

--- The station groups a line stops at, in order (a cheap read), or nil when it can't be read.
function facts.stopsKey(entity)
	return try(function()
		local stops = api.engine.getComponent(entity, ct().LINE).stops
		local ids = {}
		for i = 1, #stops do ids[i] = tostring(stops[i].stationGroup) end
		return table.concat(ids, ",")
	end)
end

-- cargo types ------------------------------------------------------------------------------------

local cargoTypes = nil
--- { [id] = { id, key, name, passenger } } for every cargo type of the game (ids from 0).
function facts.cargoTypes()
	if cargoTypes then return cargoTypes end
	cargoTypes = {}
	for id = 0, 63 do
		local c = try(api.res.cargoTypeRep.get, id)
		if c and c.name and c.name ~= "" then
			local passenger = false
			for _k, cls in pairs(c.cargoClasses or {}) do if cls == "PASSENGERS" then passenger = true end end
			local path = try(api.res.cargoTypeRep.getName, id)
			local key = type(path) == "string" and path:match("cargos/([^/]+)/") or tostring(id)
			if id == 0 and not passenger and key:lower():find("passenger") then passenger = true end
			cargoTypes[id] = { id = id, key = key, name = i18n.tr(c.name), passenger = passenger, icon = c.icon }
		end
	end
	return cargoTypes
end

--- The freight cargo types, sorted by name.
function facts.freightCargos()
	local out = {}
	for _id, c in pairs(facts.cargoTypes()) do if not c.passenger then out[#out + 1] = c end end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

-- one stop ---------------------------------------------------------------------------------------

local function stationOf(stop)
	local group = try(api.engine.getComponent, stop.stationGroup, ct().STATION_GROUP)
	if group == nil or group.stations == nil then return nil end
	return group.stations[(stop.station or 0) + 1] or group.stations[1]
end

--- The cargo type ids a stop loads (stopConfig.load is indexed from 1 = cargo id 0).
local function loads(stop)
	local out = {}
	local load = stop.stopConfig and stop.stopConfig.load
	if load == nil then return out end
	local k = 0
	local function read()
		while k < 64 do
			k = k + 1
			if load[k] == true then out[#out + 1] = k - 1 end
		end
	end
	-- an index the game refuses is skipped: the next round goes on after it
	while k < 64 do pcall(read) end
	return out
end


local TYPE_MODES = {
	{ "TRAM", "TM" }, { "ELECTRIC_TRAM", "TM" }, { "TRAIN", "R" }, { "ELECTRIC_TRAIN", "R" },
	{ "BUS", "B" }, { "TRUCK", "T" }, { "SHIP", "S" }, { "SMALL_SHIP", "S" },
	{ "HELICOPTER", "H" }, { "AIRCRAFT", "A" }, { "SMALL_AIRCRAFT", "A" },
}

-- The type code of a set of transport modes ({ [mode] = true }), or nil. A street stop on tram tracks
-- offers tram, bus and truck; skip leaves out the types that can't be meant.
local function codeOfModes(modes, skip)
	local enum = api.type.enum and api.type.enum.TransportMode
	if modes == nil or enum == nil then return nil end
	for _i, m in ipairs(TYPE_MODES) do
		local value = enum[m[1]]
		if value ~= nil and modes[value] and not (skip and skip[m[2]]) then return m[2] end
	end
	return nil
end

-- Is a vehicle light rail, as the game's own windows tell it: a tram that also runs on train track, or a train that also
-- runs on tram track?
local function isLightRail(tv)
	local modes, enum = tv.config.transportModes, api.type.enum.TransportMode
	local function has(name) return enum[name] ~= nil and modes[enum[name]] and true or false end
	if has("TRAM_TRACK") or has("ELECTRIC_TRAM_TRACK") then return true end
	return tv.carrier ~= nil and tv.carrier == api.type.enum.Carrier.RAIL and (has("TRAM") or has("ELECTRIC_TRAM"))
end

-- Does every stop of a line have tram tracks? The line's own modes are those of all its stops together,
-- so one stop on tracks is enough there. True when the game can't say.
local function tramAtEveryStop(entity)
	local enum = api.type.enum and api.type.enum.TransportMode
	local line = try(api.engine.getComponent, entity, ct().LINE)
	if enum == nil or line == nil or line.stops == nil then return true end
	for i = 1, #line.stops do
		local offered = try(function()
			return api.engine.system.stationGroupSystem.getCarriers(line.stops[i].stationGroup, -1, -1)[2]
		end)
		if offered == nil then return true end
		local tram = false
		for k = 1, #offered do
			if offered[k] == enum.TRAM or offered[k] == enum.ELECTRIC_TRAM then tram = true end
		end
		if not tram then return false end
	end
	return true
end

-- The type code of a line that has no vehicles: what they were (lastType), else a guess from its stops.
local function typeCodeOf(entity, kind, lastType)
	if lastType then return lastType end
	local modes = try(api.engine.util.line.getLineTransportModesUnion, entity)
	local skip = { [kind == "freight" and "B" or "T"] = true } -- a road stop takes buses and trucks
	local code = codeOfModes(modes, skip)
	if code == "TM" and not tramAtEveryStop(entity) then
		skip.TM = true
		code = codeOfModes(modes, skip)
	end
	return code or (kind == "freight" and "T" or "B")
end

-- a run caches what many lines share (station to town map, industries, hubs) ------------------------
-- Each part is read when a line first needs it: the map alone holds every station of the game.

local run = nil
local hubCache = nil -- { at, list }: the hubs read last outside a batch (a batch keeps its own in run.hubs)

facts.HUBS_FRESH = 3 -- seconds the hubs stay good for single reads outside a batch (the line window, the Line Manager)

--- Starts a batch: what lines share is read once. Call facts.finish() after.
function facts.begin()
	run = { industries = {}, centers = {}, towns = {} }
	levels.forget()
end

function facts.finish() run = nil end

--- A batch goes on in the next step: lets go of the game's own station map, which is only good within a step. The towns
-- already looked up stay.
function facts.rest() if run then run.s2t = nil end end

--- Is a batch open?
function facts.running() return run ~= nil end

local function town(station)
	if station == nil then return nil end
	if run == nil then
		local map = try(api.engine.system.stationSystem.getStation2TownMap)
		return map and map[station]
	end
	if run.towns[station] == nil then
		run.s2t = run.s2t or try(api.engine.system.stationSystem.getStation2TownMap) or {}
		run.towns[station] = run.s2t[station] or false
	end
	return run.towns[station] or nil
end

--- Where a town's center is: x, y (nil when the game can't say). No component holds it; the middle of
-- its shops is what the game offers.
local function centerOf(townEntity)
	if townEntity == nil then return nil end
	local c = run and run.centers[townEntity]
	if c == nil then
		local shops = try(function() return api.type.enum.LandUseType.COMMERCIAL end) or 1
		local p = try(function() return api.engine.util.town.getTownDistrictCenter(townEntity, shops) end)
		local x = p and try(function() return tonumber(p.x or p[1]) end)
		local y = p and try(function() return tonumber(p.y or p[2]) end)
		if x == 0 and y == 0 then x = nil end -- no shops: the game does not document what it gives then
		c = x and y and { x = x, y = y } or {}
		if run then run.centers[townEntity] = c end
	end
	return c.x, c.y
end

--- The industry (or warehouse) a station serves: name, isWarehouse.
local function industryAt(station)
	if station == nil then return nil end
	if run and run.industries[station] ~= nil then
		local c = run.industries[station]
		if c == false then return nil end
		return c.name, c.warehouse
	end
	local found = nil
	local list = try(api.engine.system.catchmentAreaSystem.getStationCatchables, station, true) or {}
	for i = 1, #list do
		local e = list[i]
		if try(api.engine.getComponent, e, ct().WAREHOUSE) then
			found = { name = facts.name(e), warehouse = true }
			break
		end
		if found == nil and try(api.engine.getComponent, e, ct().INDUSTRY) then
			found = { name = facts.name(e), warehouse = false }
		end
	end
	if run then run.industries[station] = found or false end
	if found == nil then return nil end
	return found.name, found.warehouse
end

-- What an industry takes and makes: two sets of cargo type ids, or nil when the game can't say.
local function cargoOf(industry)
	local ok, takes, makes = pcall(function()
		local list = api.engine.getComponent(api.engine.getComponent(industry, ct().INDUSTRY).stockList, ct().STOCK_LIST)
		local inputs, outputs = {}, {}
		for _i, rule in ipairs(list.rules) do
			for _j, input in ipairs(rule.input) do
				for i = 1, #input do if input[i] > 0 then inputs[list.stocks[i].cargoType] = true end end
			end
			for cargo, n in pairs(rule.output) do if n > 0 then outputs[cargo] = true end end
		end
		return inputs, outputs
	end)
	if ok then return takes, makes end
	return nil
end

-- Has a stop that reaches industries nothing to do with them: does none take a cargo of the line, nor make one the line
-- loads here? cargos: the line's; loaded: the ids this stop loads. False when the game can't say.
local function passesIndustry(station, cargos, loaded)
	local list = station and try(api.engine.system.catchmentAreaSystem.getStationCatchables, station, true)
	if not list or #cargos == 0 then return false end
	local found = false
	for i = 1, #list do
		if try(api.engine.getComponent, list[i], ct().INDUSTRY) then
			found = true
			local takes, makes = cargoOf(list[i])
			if takes == nil then return false end
			for _k, c in ipairs(cargos) do if takes[c.id] then return false end end
			for _k, id in ipairs(loaded) do if makes[id] then return false end end
		end
	end
	return found
end

--- Does a station reach town buildings that take goods? nil when the game can't say.
local function townGoodsAt(station)
	local building = ct().TOWN_BUILDING
	local list = station and building and try(api.engine.system.catchmentAreaSystem.getStationCatchables, station, true)
	if not list then return nil end
	for i = 1, #list do
		if try(api.engine.getComponent, list[i], building) then return true end
	end
	return false
end

--- Is a passenger stop there for an industry's workers? It catches an industry, and either no homes
-- or its name is the industry's (the game names a stop outside the streets after the industry).
-- Returns workplace, named. When the homes can't be read, only the name counts.
local function workplaceAt(station, stopName)
	if station == nil then return false end
	local industry, homes, named = false, false, false
	local homesRead = false
	local home = api.type.enum and api.type.enum.LandUseType and api.type.enum.LandUseType.RESIDENTIAL
	for _i, cargo in ipairs({ true, false }) do
		local list = try(api.engine.system.catchmentAreaSystem.getStationCatchables, station, cargo)
		if not cargo and list ~= nil and home ~= nil then homesRead = true end
		list = list or {}
		for i = 1, #list do
			local e = list[i]
			if try(api.engine.getComponent, e, ct().INDUSTRY) and not try(api.engine.getComponent, e, ct().WAREHOUSE) then
				industry = true
				local n = facts.name(e)
				if n and n ~= "" and stopName and stopName:find(n, 1, true) then named = true end
			elseif not cargo and not homes then
				local people = try(api.engine.getComponent, e, ct().PERSON_CAPACITY)
				if people and people.type == home then homes = true end
			end
		end
	end
	return industry and (named or (homesRead and not homes)), named
end

-- Does a stop on the way have the name of an industry (no warehouse) it reaches? It can reach several.
local function namedForIndustry(station, stopName)
	local list = try(api.engine.system.catchmentAreaSystem.getStationCatchables, station, true) or {}
	for i = 1, #list do
		local e = list[i]
		if try(api.engine.getComponent, e, ct().INDUSTRY) and not try(api.engine.getComponent, e, ct().WAREHOUSE) then
			local n = facts.name(e)
			if n and n ~= "" and stopName:find(n, 1, true) then return true end
		end
	end
	return false
end

-- Does a station reach more homes than shops and workplaces? False when the game can't say.
local function amongHomes(station)
	local home = api.type.enum and api.type.enum.LandUseType and api.type.enum.LandUseType.RESIDENTIAL
	local list = station and home ~= nil and try(api.engine.system.catchmentAreaSystem.getStationCatchables, station, false)
	if not list then return false end
	local homes, others = 0, 0
	for i = 1, #list do
		local people = try(api.engine.getComponent, list[i], ct().PERSON_CAPACITY)
		local n = people and tonumber(people.capacity) or 0
		if people and people.type == home then homes = homes + n else others = others + n end
	end
	return homes > others
end

-- Does a line take people from their homes to a station, airport or port: it stops at one, and each of its other stops
-- is among homes? raw: the stops as facts.outline has them.
local function homesToHub(stops, raw)
	local hub, others = false, 0
	for _i, s in ipairs(stops) do if s.hub then hub = true else others = others + 1 end end
	if not hub or others == 0 then return false end
	for i, s in ipairs(stops) do if not s.hub and not amongHomes(raw[i].station) then return false end end
	return true
end

--- Where a station is on the map: x, y of its first catchment area (nil when unknown).
local function positionOf(station)
	if station == nil then return nil end
	local st = try(api.engine.getComponent, station, ct().STATION)
	local area = st and st.catchmentAreas and st.catchmentAreas[1]
	local p = area and area.position
	if p == nil then return nil end
	local x, y = tonumber(p.x or p[1]), tonumber(p.y or p[2])
	if x == nil or y == nil then return nil end
	return x, y
end

-- How far from a hub's middle a stop may be and still serve it: an airport or port is big, so its
-- street stops can be well away from where the game puts it.
local HUB_REACH = { R = 250, A = 500, S = 350 }

--- Every station on a train, plane or ship line: { { x, y, name, group, reach } }. Read once in a
-- batch; outside one, read again after a few seconds.
local function hubs()
	local batch = run and not run.single
	if batch and run.hubs then return run.hubs end
	if not batch and hubCache and os.clock() - hubCache.at < facts.HUBS_FRESH then return hubCache.list end
	local out, seen = {}, {}
	for _i, e in ipairs(facts.lines() or {}) do
		-- its stops say enough here, and quicker than its vehicles
		local code = codeOfModes(try(api.engine.util.line.getLineTransportModesUnion, e))
		local reach = code and HUB_REACH[code]
		local line = reach and try(api.engine.getComponent, e, ct().LINE)
		if line and line.stops then
			for i = 1, #line.stops do
				local stop = line.stops[i]
				if not seen[stop.stationGroup] then
					seen[stop.stationGroup] = true
					local x, y = positionOf(stationOf(stop))
					if x then
						out[#out + 1] = { x = x, y = y, group = stop.stationGroup, reach = reach,
							name = facts.name(stop.stationGroup) or "?" }
					end
				end
			end
		end
	end
	if batch then run.hubs = out end
	hubCache = { at = os.clock(), list = out }
	return out
end

--- The hub (station, airport or port) a stop is at or next to: its name, or nil.
local function hubNear(group, x, y)
	if x == nil then return nil end
	local best, bestD = nil, nil
	for _i, h in ipairs(hubs()) do
		if h.group == group then return h.name end
		local d = math.sqrt((h.x - x) ^ 2 + (h.y - y) ^ 2)
		if d <= h.reach and (bestD == nil or d < bestD) then best, bestD = h, d end
	end
	return best and best.name or nil
end

--- "cw" or "ccw" for a loop, nil for anything else. points = { { group, x, y } }. The rule is the one Platform Picker
-- uses too (k247_loop.lua).
function facts.direction(points) return loops.of_points(points) end

--- The game language's texts for a direction.
local function directionText(direction)
	return {
		code = direction == "cw" and i18n.tr("CW") or i18n.tr("CCW"),
		word = direction == "cw" and i18n.tr("Clockwise") or i18n.tr("Counterclockwise"),
	}
end

--- Only a line's direction: { direction, text = { code, word } }, or nil when it is no loop. Much less
-- to read than facts.line.
function facts.loop(entity)
	local direction = loops.of_line(entity)
	return direction and { direction = direction, text = directionText(direction) } or nil
end

-- the places of the passenger and of the freight types in a list of capacities
local places = nil
local function capacityPlaces()
	if places == nil then
		places = { pax = {}, freight = {} }
		for id, c in pairs(facts.cargoTypes()) do
			local list = c.passenger and places.pax or places.freight
			list[#list + 1] = id + 1
		end
	end
	return places
end

local function anyOf(caps, list)
	for i = 1, #list do
		if (tonumber(caps[list[i]]) or 0) > 0 then return true end
	end
	return false
end

facts.VEHICLES_PER_STEP = 20 -- vehicles of a line read per step when the background work checks it for changes

--- What a line's vehicles are and what they are for. census: what the last call returned (nil at first); limit: how many
-- vehicles this call reads (nil: all). Returns the census; its done says whether every vehicle was read. It keeps only
-- what it found out, so it can go on in a later step.
function facts.census(entity, census, limit)
	local c = census or { vehicles = facts.vehicles(entity) or {}, at = 0, read = 0, light = 0, types = {}, pax = false, freight = false }
	local at = capacityPlaces()
	local last = math.min(#c.vehicles, c.at + (limit or #c.vehicles))
	for i = c.at + 1, last do
		local tv = try(api.engine.getComponent, c.vehicles[i], ct().TRANSPORT_VEHICLE)
		if tv then
			c.read = c.read + 1
			local code = try(function() return codeOfModes(tv.config.transportModes) end)
			if code then c.types[code] = (c.types[code] or 0) + 1 end
			if try(isLightRail, tv) then c.light = c.light + 1 end
			if not (c.pax and c.freight) then
				try(function()
					local caps = tv.config.allCaps
					-- what another vehicle already said is not looked up again
					local p, f = c.pax or anyOf(caps, at.pax), c.freight or anyOf(caps, at.freight)
					c.pax, c.freight = p, f
				end)
			end
		end
	end
	c.at = last
	c.done = last >= #c.vehicles
	return c
end

-- What a census says. load: "pax", "freight", "both", or nil when no vehicle says so (an engine carries neither). ran:
-- the type code most vehicles have, nil when none has one. light: are most of them light rail? Only the player's rules
-- ask; in names, numbers and colors it is a tram.
local function resultOf(c)
	local load = c.pax and (c.freight and "both" or "pax") or c.freight and "freight" or nil
	local ran = nil
	for _i, m in ipairs(TYPE_MODES) do -- in a fixed order, so a tie never flips
		local n = c.types[m[2]]
		if n and (ran == nil or n > c.types[ran]) then ran = m[2] end
	end
	return load, ran, ran ~= nil and c.light * 2 > c.read or nil
end

--- What a line's vehicles are for, in any of their load settings (see resultOf).
function facts.lineLoad(entity) return (resultOf(facts.census(entity))) end

--- The part of a line's facts that its signature is made of: kind, load, ran, typeCode, cargos and stops with only
-- their group, plus raw = { { stop, station } }. No towns, industries or hubs, so it is quick to read: the check
-- for changed lines uses it all the time. nil when the line can't be read. lastLoad, lastType: see facts.line.
-- census: a complete facts.census of the line, when there is one.
function facts.outline(entity, lastLoad, lastType, census)
	local line = try(api.engine.getComponent, entity, ct().LINE)
	if line == nil or line.stops == nil then return nil end
	local types = facts.cargoTypes()
	local cargos, seenCargo = {}, {}
	local freightLoads, paxLoads = false, false
	local cargoStation = nil
	local raw = {}
	for i = 1, #line.stops do
		local stop = line.stops[i]
		local station = stationOf(stop)
		raw[i] = { stop = stop, station = station }
		for _j, id in ipairs(loads(stop)) do
			local c = types[id]
			if c and c.passenger then paxLoads = true
			elseif c then
				freightLoads = true
				if not seenCargo[id] then
					seenCargo[id] = true
					cargos[#cargos + 1] = { key = c.key, name = c.name, id = id }
				end
			end
		end
		if i == 1 and station then
			cargoStation = try(api.engine.util.station.isStationOfType, station, true)
		end
	end
	local kind = "pax"
	-- the vehicles say what the line is for. The stops are only a guess: a road stop takes buses and trucks,
	-- and the game can leave only passengers on at a truck line's stops after an edit.
	local load, ran, light = resultOf(census or facts.census(entity))
	local by = load or lastLoad
	if by == "freight" then kind = "freight"
	elseif by == "pax" then cargos = {}
	elseif freightLoads or (not paxLoads and cargoStation == true) then kind = "freight" end
	local path = {}
	for i, r in ipairs(raw) do path[i] = { group = r.stop.stationGroup } end
	return { entity = entity, kind = kind, load = load, ran = ran, light = light, typeCode = ran or typeCodeOf(entity, kind, lastType),
		stops = path, cargos = cargos, raw = raw }
end

--- The facts of one line (engine.lua describes them), or nil when it can't be read. lastLoad: what the
-- line's vehicles were for when it last had some, lastType: what they were (naming.read keeps both).
function facts.line(entity, lastLoad, lastType)
	if run then return facts.readLine(entity, lastLoad, lastType) end
	-- a single line: its stops share one reading of the map, and the hubs of the last few seconds do
	run = { single = true, industries = {}, centers = {}, towns = {} }
	local ok, f = pcall(facts.readLine, entity, lastLoad, lastType)
	run = nil
	if not ok then error(f, 0) end
	return f
end

-- facts.line inside a run.
function facts.readLine(entity, lastLoad, lastType)
	local o = facts.outline(entity, lastLoad, lastType)
	if o == nil then return nil end
	local kind, stops = o.kind, {}
	local far = guess.farEnd(o.stops)
	for i, r in ipairs(o.raw) do
		local t = town(r.station)
		local s = {
			name = facts.name(r.stop.stationGroup) or "?",
			group = r.stop.stationGroup,
			town = t and facts.name(t) or nil,
			townKey = t and tostring(t) or nil,
		}
		local industry, warehouse = industryAt(r.station)
		s.industry, s.warehouse = industry, warehouse
		if kind == "pax" and (i == 1 or i == far) then s.workplace, s.workplaceNamed = workplaceAt(r.station, s.name)
		elseif kind == "pax" and industry then s.workplaceNamed = namedForIndustry(r.station, s.name) end
		if kind == "pax" then s.townX, s.townY = centerOf(t) end
		if kind == "freight" and (i == 1 or i == far) then
			s.townGoods = townGoodsAt(r.station)
			if industry and not warehouse then s.passing = passesIndustry(r.station, o.cargos, loads(r.stop)) or nil end
		end
		s.x, s.y = positionOf(r.station)
		s.hubName = hubNear(s.group, s.x, s.y)
		s.hub = s.hubName ~= nil
		-- read when a rule asks: most players have none that does. Ships and aircraft have no such level, and the
		-- ground under a port is the bottom of the sea.
		if o.typeCode ~= "S" and o.typeCode ~= "A" and o.typeCode ~= "H" then
			local terminal = r.stop.terminal
			s.level = function() return levels.of(r.station, terminal, s.name) end
		else s.level = function() return "ground" end end
		stops[i] = s
	end
	local typeCode = o.typeCode
	local typeDef = settings.TYPE_BY_CODE[typeCode]
	local direction = facts.direction(stops)
	return {
		direction = direction,
		directionText = direction and directionText(direction) or nil,
		entity = entity,
		kind = kind,
		load = o.load,
		ran = o.ran,
		light = o.light,
		typeCode = typeCode,
		typeName = typeDef and i18n.tr(typeDef.name) or typeCode,
		stops = stops,
		cargos = o.cargos,
		-- read when the guess asks: only a loop inside one town needs it
		homesToHub = function() return homesToHub(stops, o.raw) end,
	}
end

--- A short fingerprint of what a name depends on: stops and cargo. A change means "rename".
function facts.signature(f)
	if f == nil then return "" end
	local parts = { f.kind, f.typeCode }
	for _i, s in ipairs(f.stops) do parts[#parts + 1] = tostring(s.group) end
	parts[#parts + 1] = "|"
	for _i, c in ipairs(f.cargos) do parts[#parts + 1] = c.key end
	return table.concat(parts, ",")
end

--- "Tram · 4 stops, 1 town" for the preview.
function facts.describe(f)
	if f == nil then return "" end
	local towns, seen = 0, {}
	for _i, s in ipairs(f.stops) do
		if s.townKey and not seen[s.townKey] then seen[s.townKey] = true; towns = towns + 1 end
	end
	local stops = #f.stops == 1 and i18n.tr("1 stop") or i18n.tr("{n} stops", { n = #f.stops })
	local townText = towns == 1 and i18n.tr("1 town") or i18n.tr("{n} towns", { n = towns })
	return (f.typeName or "") .. " · " .. stops .. ", " .. townText
end

-- vehicles ---------------------------------------------------------------------------------------

--- The vehicles of a line; nil when the game could not list them this time.
-- last: an earlier answer; it is returned itself while the game lists the same vehicles in the same order.
function facts.vehicles(lineEntity, last)
	local list = try(api.engine.system.transportVehicleSystem.getLineVehicles, lineEntity)
	if list == nil then return nil end
	if last and #last == #list then
		local same = true
		for i = 1, #last do
			if last[i] ~= list[i] then same = false; break end
		end
		if same then return last end
	end
	local out = {}
	for i = 1, #list do out[#out + 1] = list[i] end
	return out
end

--- Does a line have vehicles? (Without a copy of the list.)
function facts.hasVehicles(lineEntity)
	local list = try(api.engine.system.transportVehicleSystem.getLineVehicles, lineEntity)
	return list ~= nil and #list > 0
end

--- A fingerprint of which vehicles are on a line, whatever order the game lists them in.
function facts.vehicleSignature(vehicles)
	local ids = {}
	for i, v in ipairs(vehicles) do ids[i] = tostring(v) end
	table.sort(ids)
	return table.concat(ids, ",")
end

--- What a vehicle is made of, to see that the player replaced it: the game keeps its id then. nil when
-- the game does not say. Also returns when its oldest part was bought (facts.yearOf).
function facts.partsKey(vehicle)
	local ok, key, bought = pcall(function()
		local out, oldest = {}, nil
		for i, p in ipairs(api.engine.getComponent(vehicle, ct().TRANSPORT_VEHICLE).transportVehicleConfig.vehicles) do
			out[i] = tostring(p.part.modelId) .. ":" .. tostring(p.purchaseTime)
			if oldest == nil or p.purchaseTime < oldest then oldest = p.purchaseTime end
		end
		return table.concat(out, ","), oldest
	end)
	if ok then return key, bought end
	return nil
end

--- The year of a game time, as text; nil when the game does not say.
function facts.yearOf(time)
	local date = time and try(api.engine.util.getCalendarDate, time)
	return date and date.year and tostring(date.year) or nil
end

--- A model's name, as the game's vehicle list shows it; nil when the game does not say.
function facts.modelName(modelId)
	local ok, name = pcall(function() return api.res.modelRep.get(modelId).metadata.description.name end)
	return ok and type(name) == "string" and name ~= "" and name or nil
end

--- What a vehicle is: { model = the model's name (first car or engine), year = the year the
-- oldest part was bought }. Either can be nil when the game does not say.
function facts.vehicleInfo(vehicle)
	local out = {}
	pcall(function()
		local tv = api.engine.getComponent(vehicle, ct().TRANSPORT_VEHICLE)
		local parts = tv and tv.transportVehicleConfig and tv.transportVehicleConfig.vehicles
		if not parts or not parts[1] then return end
		local first = parts[1]
		out.model = facts.modelName(first.part.modelId)
		local t = first.purchaseTime
		for i = 2, #parts do if parts[i].purchaseTime < t then t = parts[i].purchaseTime end end
		out.year = facts.yearOf(t)
	end)
	return out
end

-- towns ------------------------------------------------------------------------------------------

--- Every town of the map: { { key, name, entity } }, sorted by name.
function facts.towns()
	local out = {}
	local ok, err = pcall(function()
		api.engine.forEachEntityWithComponent(function(e)
			out[#out + 1] = { key = tostring(e), entity = e, name = facts.name(e) or "?" }
		end, ct().TOWN)
	end)
	if not ok then log.once("could not list towns: " .. tostring(err)) end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

-- commands ---------------------------------------------------------------------------------------

-- undo.lua: function(kind, entity, value, now) told of each change to a name or a color ("name" or "color") before
-- it is sent: the new value (a name or hex color) and the one it replaces.
facts.onWrite = nil

function facts.setName(entity, name)
	if facts.onWrite then facts.onWrite("name", entity, name, facts.name(entity)) end
	local ok, err = pcall(function() api.cmd.sendCommand(api.cmd.makeEntitySetNameCmd(entity, name)) end)
	if not ok then log.once("rename failed: " .. tostring(err)) end
	return ok
end

--- Sets the color of a line or of a whole vehicle.
function facts.setColor(entity, r, g, b)
	if facts.onWrite then
		local cr, cg, cb = facts.color(entity)
		facts.onWrite("color", entity, roles.hex(r, g, b), cr and roles.hex(cr, cg, cb) or nil)
	end
	local ok, err = pcall(function()
		api.cmd.sendCommand(api.cmd.makeEntitySetColorCmd(entity, api.type.Vec3f.new(r, g, b)))
	end)
	if not ok then log.once("color change failed: " .. tostring(err)) end
	return ok
end

-- Can this model be painted? (The game's own color button asks the same.)
local function takesPaint(modelId)
	local desc = try(api.res.modelRep.get, modelId)
	local tv = desc and desc.metadata and desc.metadata.transportVehicle
	return not (tv and tv.noCblendMask == true)
end

--- Does a vehicle need paint to have this color? The game keeps a vehicle's paint on each of its parts
-- (-1 = not painted), not on the vehicle. Parts that can't be painted don't count. True when the game
-- does not say.
function facts.needsPaint(vehicle, r, g, b)
	local ok, needs = pcall(function()
		for _i, p in ipairs(api.engine.getComponent(vehicle, ct().TRANSPORT_VEHICLE).transportVehicleConfig.vehicles) do
			local c = p.part.color
			local same = math.abs(c.x - r) < 0.004 and math.abs(c.y - g) < 0.004 and math.abs(c.z - b) < 0.004
			if not same and takesPaint(p.part.modelId) then return true end
		end
		return false
	end)
	return not ok or needs
end

--- The one color a whole vehicle is painted in, as hex; "none" when it is not painted, nil when its cars have
-- different colors or the game does not say. Parts that can't be painted don't count.
function facts.paintOf(vehicle)
	local ok, color = pcall(function()
		local found = nil
		for _i, p in ipairs(api.engine.getComponent(vehicle, ct().TRANSPORT_VEHICLE).transportVehicleConfig.vehicles) do
			if takesPaint(p.part.modelId) then
				local c = p.part.color
				local hex = c.x < 0 and "none" or roles.hex(c.x, c.y, c.z)
				if found and found ~= hex then return nil end
				found = hex
			end
		end
		return found
	end)
	return ok and color or nil
end

--- The current color of a line as r, g, b (nil when it has none; vehicles: see facts.needsPaint).
function facts.color(entity)
	local c = try(api.engine.getComponent, entity, ct().COLOR)
	if c and c.color then return c.color.x, c.color.y, c.color.z end
	return nil
end

return facts
