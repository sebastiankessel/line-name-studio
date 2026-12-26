--- The player's own rules for picking a role. Plain Lua. A rule: { to = <role key>, when = { condition, ... } }.
-- Rules are checked from the top; the first one whose conditions all fit a line gives it its role, before the mod's
-- own rules (guess.lua). A role is for passengers or for freight, so its rules only fit such lines.
--
-- A condition: { k = <id>, ... } with, by its form:
--   choice  v = the value, no = true for "is not" (type, kind, cargo, level); level also has at, as words have
--   number  v = the number, op = "min" (at least), "max" (at most) or "is" (exactly)
--   words   v = the words, at = "any", "all", "first" or "last" stop, no = true for "does not contain"
--   yesno   no = true for "no"
local MOD = "kesso247_line_name_studio"
local text = require(MOD .. "::/line_name_studio/text.lua")
local guess = require(MOD .. "::/line_name_studio/guess.lua")
local roles = require(MOD .. "::/line_name_studio/roles.lua")

local rules = {}

rules.MAX, rules.MAX_CONDITIONS = 20, 6

-- Values of the type condition besides the type codes: a rule can tell light rail from other trams (type TM).
rules.LIGHT_RAIL = "LR"
rules.TRAM_OR_LIGHT_RAIL = "TM+LR"

rules.CONDITIONS = {
	{ k = "type", form = "choice", name = "Vehicle type", first = "B" },
	{ k = "kind", form = "choice", name = "Passengers or freight", first = "pax" },
	{ k = "stops", form = "number", name = "Number of stops", first = 3, min = 1, max = 50, step = 1 },
	{ k = "towns", form = "number", name = "Number of towns", first = 2, min = 0, max = 30, step = 1 },
	{ k = "distance", form = "number", name = "Distance in km between the two farthest towns", first = 10, min = 0.5, max = 100, step = 0.5 },
	{ k = "name", form = "words", name = "Words in a stop's name", first = "", at = true },
	{ k = "level", form = "choice", name = "Level of a stop", first = "under", at = true },
	{ k = "cargo", form = "choice", name = "Cargo" },
	{ k = "hub", form = "yesno", name = "One end is at a station, airport or port" },
	{ k = "industry", form = "yesno", name = "One end is at an industry or warehouse" },
}
rules.BY_K = {}
for _i, c in ipairs(rules.CONDITIONS) do rules.BY_K[c.k] = c end

--- A new condition with its first values.
function rules.new(k)
	local def = rules.BY_K[k]
	local c = { k = k, v = def.first }
	if def.at then c.at = "any" end
	if def.form == "number" then c.op = "min" end
	return c
end

-- names as the search compares them; folding a name is slow and the same names come back for every rule
local folded, count = {}, 0
local function key(s)
	local k = folded[s]
	if k == nil then
		if count > 5000 then folded, count = {}, 0 end
		k = text.key(s)
		folded[s], count = k, count + 1
	end
	return k
end

local function ends(f)
	local stops = f.stops or {}
	return stops[1], stops[guess.farEnd(stops)]
end

local function compare(n, c)
	local v = tonumber(c.v)
	if v == nil then return false end
	if c.op == "max" then return n <= v elseif c.op == "is" then return n == v end
	return n >= v
end

-- does a condition hold for the stops it is about? has(stop) may say nil, for "the game can't tell": the answer is nil
-- then too, unless another stop settles it. "is not" is about each stop: Any stop is not underground = at least one
-- isn't, All stops are not underground = none is.
local function atStops(c, f, has)
	local function yes(s)
		local v = has(s)
		if v == nil then return nil end
		return v ~= (c.no == true)
	end
	local first, last = ends(f)
	if first == nil then return false end
	if c.at == "first" then return yes(first) elseif c.at == "last" then return yes(last) end
	local settles = c.at ~= "all" -- one yes settles Any stop, one no settles All stops
	local answer = not settles
	for _i, s in ipairs(f.stops) do
		local v = yes(s)
		if v == settles then return settles end
		if v == nil then answer = nil end
	end
	return answer
end

local TEST = {
	type = function(c, f)
		if c.v == rules.LIGHT_RAIL then return f.light == true end
		if c.v == rules.TRAM_OR_LIGHT_RAIL then return f.typeCode == "TM" or f.light == true end
		return f.typeCode == c.v and not (c.v == "TM" and f.light)
	end,
	kind = function(c, f) return f.kind == c.v end,
	cargo = function(c, f)
		for _i, g in ipairs(f.cargos or {}) do if g.key == c.v then return true end end
		return false
	end,
	stops = function(c, f) return compare(#(f.stops or {}), c) end,
	towns = function(c, f) return compare(guess.townCount(f.stops or {}), c) end,
	distance = function(c, f) return compare(guess.span(f.stops or {}) / 1000, c) end,
	name = function(c, f)
		local words = key(text.trim(c.v))
		return atStops(c, f, function(s) return s.name ~= nil and key(s.name):find(words, 1, true) ~= nil end)
	end,
	level = function(c, f)
		return atStops(c, f, function(s)
			local level = s.level and s.level()
			if level == nil then return nil end
			return level == c.v
		end)
	end,
	hub = function(_c, f)
		local first, last = ends(f)
		return first ~= nil and (first.hub or last.hub) and true or false
	end,
	industry = function(_c, f)
		local first, last = ends(f)
		return first ~= nil and (first.industry or last.industry or first.workplace or last.workplace) and true or false
	end,
}

--- Is a condition filled in? One that is not fits no line.
function rules.complete(c)
	local def = rules.BY_K[c.k]
	if def == nil then return false end
	if def.form == "yesno" then return true end
	if def.form == "words" then return type(c.v) == "string" and text.trim(c.v) ~= "" end
	return c.v ~= nil
end

--- Does a rule fit a line? own: the player's own roles (settings.ownRoles).
function rules.fits(rule, f, own)
	local role = roles.get(rule.to, own)
	if role == nil or f == nil or role.kind ~= f.kind or #(rule.when or {}) == 0 then return false end
	for _i, c in ipairs(rule.when) do
		if not rules.complete(c) then return false end
		local yes = TEST[c.k](c, f)
		if yes == nil then return false end -- unknown: neither "is" nor "is not"
		if c.no and not rules.BY_K[c.k].at then yes = not yes end -- those about stops did it for each stop
		if not yes then return false end
	end
	return true
end

--- The role the first rule that fits gives a line, or nil.
function rules.pick(f, list, own)
	for _i, r in ipairs(list or {}) do if rules.fits(r, f, own) then return r.to end end
	return nil
end

local AT = { any = true, all = true, first = true, last = true }

--- Stored rules, read back safely.
function rules.clean(stored, own)
	local out = {}
	for _i, r in ipairs(type(stored) == "table" and stored or {}) do
		if type(r) == "table" and roles.get(r.to, own) and #out < rules.MAX then
			local rule = { to = r.to, when = {} }
			for _j, c in ipairs(type(r.when) == "table" and r.when or {}) do
				local def = type(c) == "table" and rules.BY_K[c.k]
				if def and #rule.when < rules.MAX_CONDITIONS then
					local n = { k = c.k, no = c.no == true or nil }
					if def.form == "number" then
						n.no = nil
						n.v = math.max(def.min, math.min(def.max, tonumber(c.v) or def.first))
						n.op = (c.op == "max" or c.op == "is") and c.op or "min"
					elseif def.form == "words" then
						n.v = type(c.v) == "string" and c.v or ""
					elseif def.form == "choice" then n.v = type(c.v) == "string" and c.v or def.first end
					if def.at then n.at = AT[c.at] and c.at or "any" end
					rule.when[#rule.when + 1] = n
				end
			end
			out[#out + 1] = rule
		end
	end
	return out
end

return rules
