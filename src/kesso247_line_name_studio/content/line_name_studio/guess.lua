--- The automatic role guess for a line nobody gave a role yet. Plain Lua: it reads the facts that
-- facts.lua collects (engine.lua describes them), plus per stop: hub (a station, airport or port of
-- another kind of transport), warehouse (the stop serves a warehouse), workplace (passenger lines:
-- the stop is there for an industry's workers), workplaceNamed (it carries the industry's name).
local guess = {}

local FAST = { R = true, A = true, H = true }

local function townCount(stops)
	local seen, n = {}, 0
	for _i, s in ipairs(stops) do
		local key = s.townKey or s.town
		if key and not seen[key] then seen[key] = true; n = n + 1 end
	end
	return n
end

-- Do the stops mirror exactly around the middle one (A, B, C, D, C, B)? Also with a side trip on the way.
local function mirrors(stops)
	local n = #stops
	if n < 4 or n % 2 == 1 then return false end
	for i = 2, n / 2 do
		local a, b = stops[i].group, stops[n + 2 - i].group
		if a == nil or a ~= b then return false end
	end
	return true
end

--- The index of a line's far end: where it turns back when it comes back through stops it already
-- made, in reverse order (A, B, C, D, C, B ends at D; the way back may skip stops), else the last stop.
-- A line that only closes the circle (A, B, C, D, A) has no way back.
function guess.farEnd(stops)
	local n = #stops
	if mirrors(stops) then return math.floor(n / 2) + 1 end
	local at, far = {}, n -- at: each station's place in the order they first come
	local places, back = 0, nil -- back: the place of the last stop made on the way back
	for i = 1, n do
		local group = stops[i].group
		if group == nil then return n end
		if i == 1 or group ~= stops[i - 1].group then -- the same station twice in a row counts once
			local place = at[group]
			if place == nil then
				if back then return n end -- a new station after the turn
				places = places + 1
				at[group], far = places, i
			else
				if place >= (back or places) then return n end
				if back == nil and place == 1 and places > 2 then return n end
				back = place
			end
		end
	end
	return back and far or n
end

-- The stop is there for workers. At a station, airport or port only the industry's name says so.
local function forWorkers(stop)
	return stop.workplace and (stop.workplaceNamed or not stop.hub)
end

-- One end is at a station, airport or port and the other is not: the line feeds that hub, also when the
-- hub belongs to another town. The last stop counts too when an out-and-back line passes the hub (A, hub, C, hub).
local function feedsHub(stops)
	local first, far, last = stops[1], stops[guess.farEnd(stops)], stops[#stops]
	if first == nil then return false end
	if first.hub then return not far.hub end
	return far.hub or last.hub or false
end

--- The role key for a line's facts.
function guess.role(facts)
	local stops = facts.stops or {}
	local first, last = stops[1] or {}, stops[#stops] or {}
	if facts.kind == "freight" then
		local firstTerminal = first.warehouse or not first.industry
		local lastTerminal = last.warehouse or not last.industry
		-- the last stop is in a town and supplies no industry: goods go into the town
		if last.town and not last.industry then return "DL" end
		if firstTerminal and lastTerminal then return "XF" end
		return "FR"
	end
	local towns = townCount(stops)
	local hub = false
	for _i, s in ipairs(stops) do if s.hub then hub = true end end
	-- an end of the line is at an industry: workers. The game counts most industry stops to a town, so
	-- the town alone does not say; a train or plane between towns is no workers' line.
	last = stops[guess.farEnd(stops)] or last
	if (last.industry and not last.town) or (first.industry and not first.town) then return "WK" end
	if (forWorkers(last) or forWorkers(first)) and (towns <= 1 or not FAST[facts.typeCode]) then return "WK" end
	local street = facts.typeCode == "B" or facts.typeCode == "TM"
	if street and feedsHub(stops) then return "SH" end
	if towns <= 1 then
		if hub and street then return "SH" end
		return "LC"
	end
	if facts.typeCode == "A" or facts.typeCode == "H" then return "IC" end
	if FAST[facts.typeCode] and towns >= 3 and #stops <= towns then return "EX" end
	if towns >= 3 and FAST[facts.typeCode] then return "IC" end
	return "RG"
end

return guess
