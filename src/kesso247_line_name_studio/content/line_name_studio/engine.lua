--- The naming engine: plain Lua, no game calls. It turns a pattern and the facts of a line into a name.
--
-- facts = {
--   kind = "pax" | "freight", typeCode = "TM", typeName = "Tram",
--   stops = { { name = "Neuquén Oil Field", town = "Neuquén", townKey = "123", industry = "Neuquén Oil Field" }, ... },
--   cargos = { { key = "fuel", name = "Fuel" }, ... },
-- }
-- ctx = {
--   roleKey = "XF", roleBase = "XF" (the role of the nine it works like), roleCode = "XF", roleName = "Transfer", number = 2,
--   short = { towns = { [townKey] = { short =, code = } }, words = { { from =, to = } }, cargo = { [key] = short } },
--   limit = 60, nickname = "Southern Arrow" or nil, viaWord = "via" (the Via block's word in the game's language),
--   -- vehicle names only: lineName, vehicleNumber, model, year, home (engine.homeStop of the line)
-- }
local MOD = "kesso247_line_name_studio"
local text = require(MOD .. "::/line_name_studio/text.lua")
local blocks = require(MOD .. "::/line_name_studio/blocks.lua")
local guess = require(MOD .. "::/line_name_studio/guess.lua")

local engine = {}

engine.DEFAULT_LIMIT = 60

-- numbers ----------------------------------------------------------------------------------------

--- 2 -> "002" (digits, width 3); 1 -> "AAA", 2 -> "AAB" (letters, width 3); 1 -> "A" (letters, width 1).
function engine.formatNumber(n, style, width)
	n = math.max(1, math.floor(tonumber(n) or 1))
	width = math.max(1, math.min(4, math.floor(tonumber(width) or 1)))
	if style == "letters" then
		local v, out = n - 1, ""
		repeat
			out = string.char(65 + v % 26) .. out
			v = math.floor(v / 26)
		until v == 0
		while #out < width do out = "A" .. out end
		return out
	end
	local s = tostring(n)
	while #s < width do s = "0" .. s end
	return s
end

-- short names ------------------------------------------------------------------------------------

--- A name with the Words list applied: each whole word that matches a "from" (ignoring case and
-- accents) becomes its "to". Words of several parts ("Buenos Aires") match as a whole.
function engine.applyWords(name, words)
	if name == nil or words == nil or #words == 0 then return name end
	local parts = text.words(name)
	local out, i = {}, 1
	while i <= #parts do
		local matched = false
		for _j, w in ipairs(words) do
			local from = text.words(w.from)
			if #from > 0 and i + #from - 1 <= #parts then
				local same = true
				for k = 1, #from do
					local word = parts[i + k - 1]:gsub("[,;:]$", "")
					if text.key(word) ~= text.key(from[k]) then same = false; break end
				end
				if same then
					local trailing = parts[i + #from - 1]:match("([,;:])$") or ""
					if w.to and w.to ~= "" then out[#out + 1] = w.to .. trailing end
					i = i + #from
					matched = true
					break
				end
			end
		end
		if not matched then
			out[#out + 1] = parts[i]
			i = i + 1
		end
	end
	return table.concat(out, " ")
end

--- A code made from a town name: the first letters of its words (Río Negro -> RN, Tierra del Fuego
-- -> TDF), or the first three letters of a one-word name (Córdoba -> COR).
function engine.autoCode(name)
	local words = {}
	for _i, w in ipairs(text.words(text.fold(name or ""))) do
		local letters = {}
		for _j, ch in ipairs(text.chars(w)) do if text.isLetter(ch) then letters[#letters + 1] = ch end end
		if #letters > 0 then words[#words + 1] = letters end
	end
	if #words == 0 then return nil end
	if #words == 1 then return text.upper(table.concat(words[1], "", 1, math.min(3, #words[1]))) end
	local out = ""
	for i = 1, math.min(4, #words) do out = out .. words[i][1] end
	return text.upper(out)
end

local function townEntry(short, key)
	return short and short.towns and key and short.towns[tostring(key)] or nil
end

--- The short name of a town: the player's own, else the town's name with the Words list applied.
function engine.townShort(name, key, short)
	local e = townEntry(short, key)
	if e and e.short and e.short ~= "" then return e.short end
	return engine.applyWords(name, short and short.words)
end

function engine.townCode(name, key, short)
	local e = townEntry(short, key)
	if e and e.code and e.code ~= "" then return e.code end
	return engine.autoCode(name)
end

local function nameOf(value, useShort, short)
	if value == nil or value == "" then return nil end
	if useShort then return engine.applyWords(value, short and short.words) end
	return value
end

-- blocks -----------------------------------------------------------------------------------------

local function stopTown(stop, useShort, short)
	if stop == nil or stop.town == nil or stop.town == "" then return nil end
	if useShort then return engine.townShort(stop.town, stop.townKey, short) end
	return stop.town
end

-- Does a name belong to another town than t, one whose name starts with t's: "Monte Hermoso Station" and "Monte"?
-- towns: set of town names.
local function longerTown(name, t, towns)
	for l in pairs(towns) do
		if #l > #t and l:sub(1, #t + 1) == t .. " " and (name == l or name:sub(1, #l + 1) == l .. " ") then return true end
	end
	return false
end

-- Does a text show town t, and not only as the start of a longer town's name?
local function showsTown(shown, t, towns)
	local at = shown:find(t, 1, true)
	while at do
		if not longerTown(shown:sub(at), t, towns) then return true end
		at = shown:find(t, at + 1, true)
	end
	return false
end

-- each town once: drops an item another item already shows, and a town name at the start of a
-- stop name when that town is in the route too ("Córdoba – Córdoba Aserradero" gives
-- "Córdoba – Aserradero"). towns: set of the names of the line's towns, which stay whole.
local function dedupe(items, towns)
	local out, seen = {}, {}
	for _i, v in ipairs(items) do
		if not seen[v] then seen[v] = true; out[#out + 1] = v end
	end
	for i, v in ipairs(out) do
		for j, w in ipairs(out) do
			if i ~= j and #v > #w + 1 and v:sub(1, #w + 1) == w .. " " and not longerTown(v, w, towns) then
				out[i] = v:sub(#w + 2)
				break
			end
		end
	end
	return out
end

-- The stops a name is about: up to the far end. A line that goes out and back (A, B, C, D, C, B) ends
-- where it turns back (D), not at the last stop of its list.
local function wayOut(facts)
	local stops = facts.stops or {}
	local out = {}
	for i = 1, guess.farEnd(stops) do out[i] = stops[i] end
	return out
end

-- A Shuttle with one end at or next to a station, airport or port: that end is written by the
-- hub's name and goes last, so the name shows which hub the line serves.
local function hubEnd(facts, stops, ctx, b)
	if (ctx.roleBase or ctx.roleKey) ~= "SH" or b.hub == "off" then return nil end
	local a, z = stops[1], stops[#stops]
	if a.hub and not z.hub then return 1 end
	if z.hub and not a.hub then return #stops end
	-- a hub on the way, where an out-and-back line makes its last stop (A, hub, C, hub)
	local all = facts.stops
	local last = all[#all]
	if not a.hub and last.hub then
		for i, s in ipairs(stops) do if s.group == last.group then return i end end
	end
	return nil
end

--- The stop a line's name starts with, for its town: the first one, or on a Shuttle line that ends at the hub the
-- stop at its other end. roleKey: one of the nine (roles.base). nil for a line without stops.
function engine.homeStop(pattern, facts, roleKey)
	local stops = wayOut(facts)
	for _i, b in ipairs(pattern or {}) do
		if b.b == "first_town" or b.b == "first_stop" then break end
		if b.b == "route" then
			if #stops >= 2 and (b.source or "towns") == "towns" and hubEnd(facts, stops, { roleKey = roleKey }, b) == 1 then return stops[#stops] end
			break
		end
	end
	return stops[1]
end

--- The route items, before they are joined.
local function routeItems(b, facts, short, over, ctx)
	local stops = wayOut(facts)
	if #stops < 2 then return nil end
	local source = over.source or b.source or "towns"
	if source == "industries" and facts.kind ~= "freight" then source = "towns" end
	local span = over.span or b.span or "ends"
	local useShort = over.short or b.short
	local once = b.once
	if once == nil then once = true end
	local picked = {}
	if span == "all" then
		for i = 1, #stops do picked[#picked + 1] = stops[i] end
	else
		picked = { stops[1], stops[#stops] }
	end
	local hub = source == "towns" and hubEnd(facts, stops, ctx or {}, b) or nil
	if hub then
		local hubStop = stops[hub]
		local rest = {}
		-- between the ends, the hub takes the place of the turning stop
		if span ~= "all" and hub ~= 1 then picked = { stops[1] } end
		for _i, s in ipairs(picked) do if s ~= hubStop then rest[#rest + 1] = s end end
		if hub == 1 and span == "all" then
			local rev = {}
			for i = #rest, 1, -1 do rev[#rev + 1] = rest[i] end
			rest = rev
		end
		rest[#rest + 1] = hubStop
		picked = rest
	end
	local items = {}
	for _i, s in ipairs(picked) do
		local v
		if hub and s == stops[hub] then v = nameOf(s.hubName or s.name, useShort, short)
		elseif source == "stops" then v = nameOf(s.name, useShort, short)
		elseif source == "codes" then v = s.town and engine.townCode(s.town, s.townKey, short) or nil
		elseif source == "industries" then v = nameOf(s.industry or s.name, useShort, short)
		else v = stopTown(s, useShort, short) or nameOf(s.name, useShort, short) end
		if v and v ~= "" then items[#items + 1] = v end
	end
	if once then
		local towns = {}
		for _i, s in ipairs(facts.stops) do
			if s.town and s.town ~= "" then towns[s.town] = true; towns[stopTown(s, true, short)] = true end
		end
		items = dedupe(items, towns)
	end
	if #items == 0 then return nil end
	return items
end

-- The Via block: the towns between the two ends, each once, at most b.max of them, taken from the middle.
local function viaText(b, facts, ctx, useShort)
	local stops, short = wayOut(facts), ctx.short
	if #stops < 3 then return nil end
	local function key(s) return s.townKey or s.town end
	local seen, places = {}, {}
	for _i, s in ipairs({ stops[1], stops[#stops] }) do if key(s) then seen[key(s)] = true end end
	for i = 2, #stops - 1 do
		local s = stops[i]
		if s.town and s.town ~= "" and not seen[key(s)] then
			seen[key(s)] = true
			places[#places + 1] = s
		end
	end
	if #places == 0 then return nil end
	local n = math.min(#places, math.max(1, math.floor(tonumber(b.max) or 1)))
	local out = {}
	for i = 1, n do
		local s = places[math.floor(i * (#places + 1) / (n + 1) + 0.5)]
		local v
		if b.source == "stops" then v = nameOf(s.name, useShort, short)
		elseif b.source == "codes" then v = engine.townCode(s.town, s.townKey, short)
		else v = stopTown(s, useShort, short) end
		if v and v ~= "" then out[#out + 1] = v end -- a town name without letters has no code
	end
	if #out == 0 then return nil end
	local word = b.word and b.word ~= "" and b.word or ctx.viaWord or "via"
	return word .. " " .. table.concat(out, ", ")
end

--- The text of one block, or nil when it is empty. over = shortening overrides for the route.
local function value(b, facts, ctx, over)
	local id = b.b
	local short = ctx.short
	local stops = wayOut(facts)
	if id == "role" then
		if b.as == "name" then return ctx.roleName end
		return ctx.roleCode
	elseif id == "type" then
		local own = short and short.types and short.types[facts.typeCode] or {}
		if b.as == "name" then return own.name or facts.typeName or facts.typeCode end
		return own.code or facts.typeCode
	elseif id == "number" or id == "line_number" then
		return engine.formatNumber(ctx.number or 1, b.style, b.width or 3)
	elseif id == "vehicle_number" then
		return engine.formatNumber(ctx.vehicleNumber or 1, "digits", b.width or 2)
	elseif id == "line_name" then
		return ctx.lineName
	elseif id == "model" then
		return ctx.model
	elseif id == "year" then
		if not ctx.year then return nil end
		if b.digits == "2" then return ctx.year:sub(-2) end
		return ctx.year
	elseif id == "route" then
		local items = routeItems(b, facts, short, over.route or {}, ctx)
		if items == nil then return nil end
		local s = table.concat(items, blocks.ROUTE_JOIN)
		if over.routeMax and text.len(s) > over.routeMax then s = text.cut(s, over.routeMax) end
		return s
	elseif id == "via" then
		if over.noVia then return nil end
		return viaText(b, facts, ctx, b.short or over.short)
	elseif id == "nickname" then
		return ctx.nickname
	elseif id == "town" then
		local s = ctx.home
		if s == nil or s.town == nil or s.town == "" then return nil end
		if b.as == "name" then return stopTown(s, b.short or over.short, short) end
		return engine.townCode(s.town, s.townKey, short)
	elseif id == "first_stop" or id == "last_stop" then
		if #stops == 0 or (id == "last_stop" and #stops < 2) then return nil end
		local s = id == "first_stop" and stops[1] or stops[#stops]
		local useShort = b.short or over.short
		return nameOf(s.name, useShort, short)
	elseif id == "first_town" or id == "last_town" then
		if #stops == 0 or (id == "last_town" and #stops < 2) then return nil end
		local s = id == "first_town" and stops[1] or stops[#stops]
		if s.town == nil or s.town == "" then return nil end
		if b.as == "code" then return engine.townCode(s.town, s.townKey, short) end
		return stopTown(s, b.short or over.short, short)
	elseif id == "first_industry" or id == "last_industry" then
		if facts.kind ~= "freight" or #stops == 0 or (id == "last_industry" and #stops < 2) then return nil end
		local s = id == "first_industry" and stops[1] or stops[#stops]
		return nameOf(s.industry, b.short or over.short, short)
	elseif id == "cargo" then
		if facts.kind ~= "freight" then return nil end
		local names = {}
		local max = math.max(1, math.floor(tonumber(b.max) or 3))
		for _i, c in ipairs(facts.cargos or {}) do
			if #names >= max then break end
			local n = c.name
			if (b.short or over.short) and short and short.cargo and c.key and short.cargo[c.key] and short.cargo[c.key] ~= "" then
				n = short.cargo[c.key]
			end
			if n and n ~= "" then names[#names + 1] = n end
		end
		if #names == 0 then return nil end
		return table.concat(names, ", ")
	elseif id == "direction" then
		local d = facts.directionText
		-- only on Local lines: a line between towns that never repeats a stop is no loop to its passengers
		local role = ctx.roleBase or ctx.roleKey
		if d == nil or (role ~= nil and role ~= "LC") then return nil end
		local t = d.code
		if b.as == "word" then t = d.word end
		if t == nil or t == "" then return nil end
		-- the block's own separators: they show and go with the direction
		return (b.before or "") .. t .. (b.after or "")
	elseif id == "text" then
		local t = b.text
		if t == nil or t == "" then return nil end
		return t
	end
	return nil
end

-- The direction never touches a letter or digit next to it: with nothing else between them, a space comes in
-- (Tucumán CW, not TucumánCW). So do the towns on the way and the nickname. left and right are blocks with the
-- values lv and rv.
local WORDS = { via = true, nickname = true }
local function needsSpace(left, lv, right, rv)
	local open = right.b == "direction" and (right.before or "") == "" or left.b == "direction" and (left.after or "") == ""
	if not open and not WORDS[left.b] and not WORDS[right.b] then return false end
	local function touches(b, ch) return b.b == "direction" or ch ~= nil and (text.isLetter(ch) or ch:match("^%d$") ~= nil) end
	local l = text.chars(lv)
	return touches(left, l[#l]) and touches(right, text.chars(rv)[1])
end

--- Joins the block values. A separator stays only between two blocks that have a value; when an
-- empty block sat between two values, only the first separator before it is kept.
local function join(pattern, values)
	local out = {}
	local pendingSeps, sawEmpty, haveValue = {}, false, false
	local last, lastValue
	for i, b in ipairs(pattern) do
		if b.b == "sep" then
			pendingSeps[#pendingSeps + 1] = b.text or ""
		else
			local v = values[i]
			if v == nil or v == "" then
				sawEmpty = true
			else
				if haveValue then
					local sep = sawEmpty and (pendingSeps[1] or "") or table.concat(pendingSeps)
					if sep == "" and needsSpace(last, lastValue, b, v) then sep = " " end
					out[#out + 1] = sep
				end
				out[#out + 1] = v
				last, lastValue = b, v
				haveValue = true
				pendingSeps, sawEmpty = {}, false
			end
		end
	end
	-- separators after the last block stay, when the block before them was written
	if haveValue and not sawEmpty and #pendingSeps > 0 then out[#out + 1] = table.concat(pendingSeps) end
	return text.trim(table.concat(out))
end

local NAMED_STOP = { first_stop = true, last_stop = true, first_industry = true, last_industry = true }

-- With Town name only once (the Route block's option, on unless turned off), a stop or industry
-- name that starts with a town the name already shows loses that town: "Entre Ríos – Entre Ríos
-- Granja de cultivos" gives "Entre Ríos – Granja de cultivos".
local function townOnce(pattern, facts, values)
	for _i, b in ipairs(pattern) do
		if b.b == "route" and b.once == false then return end
	end
	local towns = {}
	for _i, s in ipairs(facts.stops or {}) do
		if s.town and s.town ~= "" then towns[s.town] = true end
	end
	for i, b in ipairs(pattern) do
		local v = values[i]
		if NAMED_STOP[b.b] and v then
			for t in pairs(towns) do
				if #v > #t + 1 and v:sub(1, #t + 1) == t .. " " and not longerTown(v, t, towns) then
					local elsewhere = false
					for j, w in pairs(values) do
						if j ~= i and w and showsTown(w, t, towns) then elsewhere = true end
					end
					if elsewhere then values[i] = v:sub(#t + 2); break end
				end
			end
		end
	end
end

local function renderWith(pattern, facts, ctx, over)
	local values = {}
	for i, b in ipairs(pattern) do
		if b.b ~= "sep" then values[i] = value(b, facts, ctx, over) end
	end
	townOnce(pattern, facts, values)
	return join(pattern, values)
end

--- The name for a line. Returns name, info = { length, limit, shortened = level (0 = as set) }.
-- When the name is longer than the limit, it gets shorter step by step: no Via block, then short names, then
-- only the ends of the route, then town codes in the route, then a cut route, then a cut name.
function engine.render(pattern, facts, ctx)
	ctx = ctx or {}
	facts = facts or {}
	local limit = math.max(10, math.floor(tonumber(ctx.limit) or engine.DEFAULT_LIMIT))
	local steps = {
		{ level = 0 },
		{ level = 1, noVia = true },
		{ level = 1, noVia = true, short = true, route = { short = true } },
		{ level = 2, noVia = true, short = true, route = { short = true, span = "ends" } },
		{ level = 3, noVia = true, short = true, route = { short = true, span = "ends", source = "codes" } },
	}
	local name
	for _i, over in ipairs(steps) do
		name = renderWith(pattern, facts, ctx, over)
		if text.len(name) <= limit then
			return name, { length = text.len(name), limit = limit, shortened = over.level }
		end
	end
	-- cut the route to whatever room is left
	local full = renderWith(pattern, facts, ctx, steps[4])
	local routeBlock
	for _i, b in ipairs(pattern) do if b.b == "route" then routeBlock = b; break end end
	local routeNow = routeBlock and value(routeBlock, facts, ctx, steps[4]) or ""
	local room = text.len(routeNow) - (text.len(full) - limit)
	if routeBlock and room >= 6 then
		local over = { noVia = true, short = true, route = { short = true, span = "ends" }, routeMax = room }
		name = renderWith(pattern, facts, ctx, over)
		if text.len(name) <= limit then
			return name, { length = text.len(name), limit = limit, shortened = 4 }
		end
	end
	name = text.cut(name, limit)
	return name, { length = text.len(name), limit = limit, shortened = 5 }
end

--- What one block writes for a line (for the help panel's examples).
function engine.blockValue(b, facts, ctx)
	return value(b, facts or {}, ctx or {}, {})
end

return engine
