--- The nine line roles: passenger roles first, then freight. The player can add own ones (settings.ownRoles):
-- { key, like = <one of the nine>, code, name, color }. An own role is for passengers or freight as the one it works
-- like, and names treat its lines the same way (Local: the direction, Shuttle: the hub goes last). Each game language has its own
-- default codes; the visible names, help and detect texts are English keys that strings.json translates.
-- detect says in short when guess.role picks the role: change it together with the rules in guess.lua.
local roles = {}

roles.LIST = {
	{ key = "LC", kind = "pax", color = "3f9a5c", name = "Local", help = "short trips within one town",
		detect = "All stops are in one town, and neither Shuttle nor Workers fits." },
	{ key = "SH", kind = "pax", color = "1aa3a8", name = "Shuttle", help = "links a town to its station, airport or port",
		detect = "A bus or tram line with one end at a station, airport or port, or a stop at one within a single town. A loop inside one town only when all its other stops are mostly among homes." },
	{ key = "RG", kind = "pax", color = "3a78c4", name = "Regional", help = "connects neighboring towns",
		detect = "Any other line between towns, when its two farthest towns are less than {km} km apart. Never a plane or helicopter." },
	{ key = "IC", kind = "pax", color = "2a2f8f", name = "Intercity", help = "long trips between cities",
		detect = "Any other line between towns, when its two farthest towns are {km} km or more apart. A plane or helicopter, when they are closer than that." },
	{ key = "EX", kind = "pax", color = "c4423a", name = "Express", help = "few stops, high speed",
		detect = "A train through three or more towns, with no more than one stop for each town. Or a plane or helicopter between towns {km} km or more apart." },
	{ key = "WK", kind = "pax", color = "8fbc2e", name = "Workers", help = "brings workers to an industry",
		detect = "One end is at an industry with no homes around it, or has the industry's name. At a station, airport or port only the name counts. Trains and planes between towns: only when that end is outside every town." },
	{ key = "FR", kind = "freight", color = "8a5a3c", name = "Freight", help = "supplies industries",
		detect = "Every other freight line, such as one from an industry to another or to a warehouse." },
	{ key = "XF", kind = "freight", color = "e7c13a", name = "Transfer", help = "moves goods between terminals",
		detect = "Neither end is in a town or at an industry for the line's cargo, such as a line between two warehouses." },
	{ key = "DL", kind = "freight", color = "7a34b8", name = "Distribution", help = "delivers goods into a town",
		detect = "Either end reaches town buildings that take goods, and no warehouse or industry for the line's cargo. The direction does not matter." },
}

roles.BY_KEY = {}
for i, r in ipairs(roles.LIST) do
	r.index = i
	roles.BY_KEY[r.key] = r
end

roles.MAX_OWN = 12

--- A role by its key: one of the nine, or one of own (settings.ownRoles). nil when there is none (any more).
function roles.get(key, own)
	if key == nil then return nil end
	if roles.BY_KEY[key] then return roles.BY_KEY[key] end
	for _i, r in ipairs(own or {}) do
		if r.key == key then
			return { key = key, own = true, like = r.like, kind = roles.BY_KEY[r.like].kind, code = r.code, name = r.name, color = r.color }
		end
	end
	return nil
end

--- The role of the nine that a role works like (itself, for one of the nine).
function roles.base(key, own)
	local r = roles.get(key, own)
	return r and (r.like or r.key) or nil
end

--- All roles: the nine, then the player's own.
function roles.all(own)
	local out = {}
	for _i, r in ipairs(roles.LIST) do out[#out + 1] = r end
	for _i, r in ipairs(own or {}) do out[#out + 1] = roles.get(r.key, own) end
	return out
end

--- Stored own roles, read back safely.
function roles.cleanOwn(stored)
	local out, seen = {}, {}
	for _i, r in ipairs(type(stored) == "table" and stored or {}) do
		if type(r) == "table" and type(r.key) == "string" and not seen[r.key] and not roles.BY_KEY[r.key]
			and roles.BY_KEY[r.like] and #out < roles.MAX_OWN then
			seen[r.key] = true
			local function str(v, default) return type(v) == "string" and v ~= "" and v or default end
			out[#out + 1] = { key = r.key, like = r.like, code = str(r.code, "X"), name = str(r.name, "X"),
				color = roles.rgb(r.color) and r.color:gsub("^#", "") or "888888" }
		end
	end
	return out
end

--- Default codes per game language. A language that isn't listed uses the English codes.
roles.CODES = {
	en = { LC = "LC", SH = "SH", RG = "RG", IC = "IC", EX = "EX", WK = "WK", FR = "FR", XF = "XF", DL = "DL" },
	es = { LC = "LO", SH = "TS", RG = "RG", IC = "IU", EX = "EX", WK = "TR", FR = "CA", XF = "TF", DL = "DI" },
	de = { LC = "OV", SH = "ZB", RG = "RG", IC = "FV", EX = "EX", WK = "WV", FR = "GV", XF = "UM", DL = "VT" },
	fr = { LC = "LO", SH = "NA", RG = "RG", IC = "IC", EX = "EX", WK = "OU", FR = "FR", XF = "TB", DL = "DI" },
	it = { LC = "LO", SH = "NV", RG = "RG", IC = "IC", EX = "ES", WK = "OP", FR = "ME", XF = "TR", DL = "DI" },
	nl = { LC = "LK", SH = "PD", RG = "RG", IC = "IC", EX = "SN", WK = "WV", FR = "VR", XF = "OS", DL = "DT" },
	pl = { LC = "LO", SH = "DW", RG = "RG", IC = "MM", EX = "EK", WK = "PR", FR = "TW", XF = "PZ", DL = "DY" },
	pt_BR = { LC = "LC", SH = "TL", RG = "RG", IC = "IM", EX = "EX", WK = "OP", FR = "CA", XF = "TB", DL = "DI" },
	ru = { LC = "МС", SH = "ШТ", RG = "РГ", IC = "МГ", EX = "ЭК", WK = "РБ", FR = "ГР", XF = "ПВ", DL = "РЗ" },
}

--- The language part the code tables use: "es_AR" -> "es", nil -> "en".
function roles.langKey(lang)
	if type(lang) ~= "string" or lang == "" then return "en" end
	if roles.CODES[lang] then return lang end
	if lang:lower():match("^pt") then return "pt_BR" end
	local base = lang:match("^(%a%a)")
	if base and roles.CODES[base:lower()] then return base:lower() end
	return lang
end

--- The roles of one kind ("pax" or "freight"), in order, the player's own last.
function roles.ofKind(kind, own)
	local out = {}
	for _i, r in ipairs(roles.all(own)) do if r.kind == kind then out[#out + 1] = r end end
	return out
end

--- What a role shows in a language: { key, kind, code, name, help, detect, color }.
-- edits = settings.roles[lang] (the player's changes for that language); tr translates.
function roles.view(key, lang, edits, tr, own)
	local r = roles.get(key, own)
	if r == nil then return nil end
	tr = tr or function(s) return s end
	if r.own then
		return { key = key, kind = r.kind, code = r.code, name = r.name, color = r.color, own = true, edited = true,
			help = tr("your own role, works like {role}", { role = roles.view(r.like, lang, edits, tr).name }),
			detect = tr("One of your rules gives it to a line, or you click it in the line window.") }
	end
	local codes = roles.CODES[roles.langKey(lang)] or roles.CODES.en
	local e = (edits or {})[key] or {}
	local code = e.code
	if code == nil or code == "" then code = codes[key] or key end
	local name = e.name
	if name == nil or name == "" then name = tr(r.name) end
	return {
		key = key,
		kind = r.kind,
		code = code,
		name = name,
		help = tr(r.help),
		detect = tr(r.detect),
		color = (e.color and e.color ~= "") and e.color or r.color,
		edited = e.code ~= nil or e.name ~= nil or e.color ~= nil,
	}
end

--- Every code a role is known by: the defaults of every language and the player's edits.
-- Used to find the role at the start of an existing line name.
function roles.allCodes(allEdits, own)
	local out = {}
	local function add(code, key)
		if type(code) == "string" and code ~= "" then out[#out + 1] = { code = code, key = key } end
	end
	for _lang, codes in pairs(roles.CODES) do
		for key, code in pairs(codes) do add(code, key) end
	end
	for _lang, edits in pairs(allEdits or {}) do
		for key, e in pairs(edits) do if roles.BY_KEY[key] then add(e.code, key) end end
	end
	for _i, r in ipairs(own or {}) do add(r.code, r.key) end
	-- longest first, so "TS" doesn't hide behind "T"
	table.sort(out, function(a, b)
		if #a.code ~= #b.code then return #a.code > #b.code end
		if a.code ~= b.code then return a.code < b.code end
		return a.key < b.key
	end)
	return out
end

--- The role a line name starts with ("XF-TM-002 | ..." -> "XF"), or nil. The code must be followed
-- by a character that isn't a letter or digit. kind limits it to roles of that kind.
function roles.fromName(name, allEdits, kind, own)
	if type(name) ~= "string" then return nil end
	for _i, c in ipairs(roles.allCodes(allEdits, own)) do
		local r = roles.get(c.key, own)
		if (kind == nil or r.kind == kind) and name:sub(1, #c.code) == c.code then
			-- the next character must not be a letter or digit (any byte from 128 up starts a letter
			-- of another alphabet, such as Cyrillic)
			local nextByte = name:byte(#c.code + 1)
			if nextByte == nil or (nextByte < 128 and not string.char(nextByte):match("[%w]")) then return c.key end
		end
	end
	return nil
end

--- "e7c13a" -> 0.906, 0.757, 0.227 (nil for a bad value).
function roles.rgb(hex)
	if type(hex) ~= "string" then return nil end
	local r, g, b = hex:gsub("^#", ""):match("^(%x%x)(%x%x)(%x%x)$")
	if not r then return nil end
	return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255
end

--- 0.906, 0.757, 0.227 -> "e7c13a".
function roles.hex(r, g, b)
	local function c(v) return math.max(0, math.min(255, math.floor((tonumber(v) or 0) * 255 + 0.5))) end
	return string.format("%02x%02x%02x", c(r), c(g), c(b))
end

--- Dark text on light colors, white on dark ones.
function roles.inkFor(hex)
	local r, g, b = roles.rgb(hex)
	if not r then return "ffffff" end
	local light = 0.299 * r + 0.587 * g + 0.114 * b
	return light > 0.6 and "161c24" or "ffffff"
end

return roles
