--- The settings: their defaults, how a stored copy is read back safely, and which parts every game
-- shares. Plain Lua.
local MOD = "kesso247_line_name_studio"
local blocks = require(MOD .. "::/line_name_studio/blocks.lua")
local roles = require(MOD .. "::/line_name_studio/roles.lua")
local rules = require(MOD .. "::/line_name_studio/rules.lua")
local guess = require(MOD .. "::/line_name_studio/guess.lua")

local settings = {}

settings.VERSION = 2 -- 2: light rail is a type of its own (before, it was a tram)

--- Vehicle types: code, name (English key) and the color used when lines are colored by type.
settings.TYPES = {
	{ code = "R", name = "Rail", color = "c4423a" },
	{ code = "B", name = "Bus", color = "3f9a5c" },
	{ code = "TM", name = "Tram", color = "e7c13a" },
	{ code = "LR", name = "Light rail", color = "d9772b" },
	{ code = "T", name = "Truck", color = "8a5a3c" },
	{ code = "S", name = "Ship", color = "1aa3a8" },
	{ code = "A", name = "Air", color = "7a34b8" },
	{ code = "H", name = "Helicopter", color = "8fbc2e" },
}
settings.TYPE_BY_CODE = {}
for _i, t in ipairs(settings.TYPES) do settings.TYPE_BY_CODE[t.code] = t end

--- The Words list a new game starts with (whole words, any language the map's names use).
settings.DEFAULT_WORDS = {
	{ from = "Station", to = "Sta." }, { from = "Street", to = "St." }, { from = "Saint", to = "St." },
	{ from = "Airport", to = "Apt." }, { from = "Harbour", to = "Hbr." }, { from = "Harbor", to = "Hbr." },
	{ from = "North", to = "N." }, { from = "South", to = "S." }, { from = "East", to = "E." }, { from = "West", to = "W." },
	{ from = "Central", to = "Ctr." }, { from = "Mount", to = "Mt." }, { from = "Industrial", to = "Ind." },
	{ from = "Estación", to = "Est." }, { from = "Aeropuerto", to = "Aerop." }, { from = "Puerto", to = "Pto." },
	{ from = "Santa", to = "Sta." }, { from = "San", to = "S." }, { from = "General", to = "Gral." },
	{ from = "Buenos Aires", to = "Bs. As." }, { from = "Río", to = "R." },
	{ from = "Bahnhof", to = "Bf." }, { from = "Hauptbahnhof", to = "Hbf." },
}

settings.LINE_COLOR = { "role", "type", "cargo", "game" }
settings.VEHICLE_COLOR = { "line", "cargo", "game" }

--- The fields every game shares when "Same settings in every game" is on. Towns stay in each game:
-- they belong to one map.
settings.SHARED = { "patterns", "vehicle", "roles", "types", "words", "cargo", "colors", "auto", "manager", "limit", "ownRoles", "rules", "intercity" }

local function copy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = copy(x) end
	return out
end
settings.copy = copy

function settings.defaults()
	return {
		v = settings.VERSION,
		patterns = { pax = blocks.defaultPattern("pax"), freight = blocks.defaultPattern("freight"), roles = {} },
		vehicle = { on = false, pax = blocks.defaultPattern("pax", "vehicle"), freight = blocks.defaultPattern("freight", "vehicle"), roles = {} },
		roles = {},
		ownRoles = {}, -- roles.lua
		rules = {}, -- rules.lua
		intercity = guess.INTERCITY, -- meters between a line's farthest towns that make it Intercity
		types = {},
		towns = {},
		words = copy(settings.DEFAULT_WORDS),
		cargo = {},
		colors = { line = "role", vehicle = "line", types = {}, cargos = {} },
		auto = { nameNew = true, follow = true, shared = true },
		manager = { arrows = true, scroll = true }, -- line names in the Line Manager
		limit = 60,
	}
end

local function oneOf(value, list, fallback)
	for _i, v in ipairs(list) do if v == value then return value end end
	return fallback
end

local function bool(value, fallback)
	if type(value) == "boolean" then return value end
	return fallback
end

local function hex(value)
	if type(value) == "string" and value:gsub("^#", ""):match("^%x%x%x%x%x%x$") then return (value:gsub("^#", ""):lower()) end
	return nil
end

local function cleanPatterns(stored, mode, own)
	local d = settings.defaults()
	local def = mode == "vehicle" and d.vehicle or d.patterns
	stored = type(stored) == "table" and stored or {}
	local out = {
		pax = blocks.clean(type(stored.pax) == "table" and #stored.pax > 0 and stored.pax or def.pax, "pax", mode),
		freight = blocks.clean(type(stored.freight) == "table" and #stored.freight > 0 and stored.freight or def.freight, "freight", mode),
		roles = {},
	}
	for key, p in pairs(type(stored.roles) == "table" and stored.roles or {}) do
		local r = roles.get(key, own)
		if r and type(p) == "table" and #p > 0 then out.roles[key] = blocks.clean(p, r.kind, mode) end
	end
	if mode == "vehicle" then out.on = bool(stored.on, false) end
	return out
end

--- Rules of an older version, so that they fit the lines they did: "Tram" had light rail in it. version: the
-- settings.VERSION they were saved with.
local function upgradeRules(list, version)
	if version >= 2 or type(list) ~= "table" then return list end
	list = copy(list)
	for _i, r in ipairs(list) do
		for _j, c in ipairs(type(r) == "table" and type(r.when) == "table" and r.when or {}) do
			if type(c) == "table" and c.k == "type" and c.v == "TM" then c.v = rules.TRAM_OR_LIGHT_RAIL end
		end
	end
	return list
end

--- A full, safe copy of stored settings (anything missing or broken gets its default).
function settings.normalize(stored)
	local d = settings.defaults()
	stored = type(stored) == "table" and stored or {}
	local own = roles.cleanOwn(stored.ownRoles)
	local s = {
		v = settings.VERSION,
		ownRoles = own,
		rules = rules.clean(upgradeRules(stored.rules, tonumber(stored.v) or settings.VERSION), own),
		intercity = math.max(1000, math.min(20000, tonumber(stored.intercity) or d.intercity)),
		patterns = cleanPatterns(stored.patterns, nil, own),
		vehicle = cleanPatterns(stored.vehicle, "vehicle", own),
		roles = {},
		types = {},
		towns = {},
		words = {},
		cargo = {},
		colors = {},
		auto = {},
		limit = math.max(20, math.min(120, math.floor(tonumber(stored.limit) or d.limit))),
	}
	for lang, edits in pairs(type(stored.roles) == "table" and stored.roles or {}) do
		if type(lang) == "string" and type(edits) == "table" then
			s.roles[lang] = {}
			for key, e in pairs(edits) do
				if roles.BY_KEY[key] and type(e) == "table" then
					local c = {}
					if type(e.code) == "string" and e.code ~= "" then c.code = e.code end
					if type(e.name) == "string" and e.name ~= "" then c.name = e.name end
					c.color = hex(e.color)
					if next(c) then s.roles[lang][key] = c end
				end
			end
			if next(s.roles[lang]) == nil then s.roles[lang] = nil end
		end
	end
	for lang, edits in pairs(type(stored.types) == "table" and stored.types or {}) do
		if type(lang) == "string" and type(edits) == "table" then
			local list = {}
			for code, e in pairs(edits) do
				if settings.TYPE_BY_CODE[code] and type(e) == "table" then
					local c = {}
					if type(e.code) == "string" and e.code ~= "" then c.code = e.code end
					if type(e.name) == "string" and e.name ~= "" then c.name = e.name end
					if next(c) then list[code] = c end
				end
			end
			if next(list) then s.types[lang] = list end
		end
	end
	for key, t in pairs(type(stored.towns) == "table" and stored.towns or {}) do
		if type(t) == "table" then
			local c = {}
			if type(t.short) == "string" and t.short ~= "" then c.short = t.short end
			if type(t.code) == "string" and t.code ~= "" then c.code = t.code end
			if next(c) then s.towns[tostring(key)] = c end
		end
	end
	local words = type(stored.words) == "table" and stored.words or d.words
	for _i, w in ipairs(words) do
		if type(w) == "table" and type(w.from) == "string" and w.from ~= "" then
			s.words[#s.words + 1] = { from = w.from, to = type(w.to) == "string" and w.to or "" }
		end
	end
	for key, short in pairs(type(stored.cargo) == "table" and stored.cargo or {}) do
		if type(short) == "string" and short ~= "" then s.cargo[tostring(key)] = short end
	end
	local colors = type(stored.colors) == "table" and stored.colors or {}
	s.colors.line = oneOf(colors.line, settings.LINE_COLOR, d.colors.line)
	s.colors.vehicle = oneOf(colors.vehicle, settings.VEHICLE_COLOR, d.colors.vehicle)
	s.colors.types, s.colors.cargos = {}, {}
	for code, h in pairs(type(colors.types) == "table" and colors.types or {}) do
		if settings.TYPE_BY_CODE[code] then s.colors.types[code] = hex(h) end
	end
	for key, h in pairs(type(colors.cargos) == "table" and colors.cargos or {}) do s.colors.cargos[tostring(key)] = hex(h) end
	local auto = type(stored.auto) == "table" and stored.auto or {}
	s.auto.nameNew = bool(auto.nameNew, d.auto.nameNew)
	s.auto.follow = bool(auto.follow, d.auto.follow)
	s.auto.shared = bool(auto.shared, d.auto.shared)
	local manager = type(stored.manager) == "table" and stored.manager or {}
	s.manager = { arrows = bool(manager.arrows, d.manager.arrows), scroll = bool(manager.scroll, d.manager.scroll) }
	return s
end

--- The pattern a role uses: its own, or its kind's default. Returns pattern, isCustom.
function settings.patternFor(s, roleKey, kind, mode)
	local p = mode == "vehicle" and s.vehicle or s.patterns
	local own = roleKey and p.roles[roleKey]
	if own then return own, true end
	local r = roles.get(roleKey, s.ownRoles)
	return p[(r and r.kind) or kind or "pax"], false
end

--- What a type shows in a language: code, name (the player's own, else the default). Everything else
-- (numbers, colors, role guesses) goes by the type's fixed code.
function settings.typeView(s, code, lang, tr)
	local t = settings.TYPE_BY_CODE[code]
	local own = s.types and s.types[lang] and s.types[lang][code] or {}
	return own.code or code, own.name or (t and tr(t.name)) or code
end

--- The color (hex) of a type.
function settings.typeColor(s, code)
	local t = settings.TYPE_BY_CODE[code]
	return (s.colors.types[code]) or (t and t.color) or nil
end

--- The part of the settings every game shares.
function settings.shared(s)
	local out = {}
	for _i, k in ipairs(settings.SHARED) do out[k] = copy(s[k]) end
	return out
end

--- s with the shared fields taken from shared. version: the settings.VERSION shared was saved with.
function settings.adopt(s, shared, version)
	local out = copy(s)
	shared = copy(shared)
	shared.rules = upgradeRules(shared.rules, version or settings.VERSION)
	for _i, k in ipairs(settings.SHARED) do
		if shared[k] ~= nil then out[k] = copy(shared[k]) end
	end
	return settings.normalize(out)
end

--- Deep equality, for "is there anything to save".
function settings.same(a, b)
	if type(a) ~= type(b) then return false end
	if type(a) ~= "table" then return a == b end
	for k, v in pairs(a) do if not settings.same(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

return settings
