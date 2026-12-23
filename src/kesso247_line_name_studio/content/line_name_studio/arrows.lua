--- Finds the Direction block's text in a line's name, so the Line Manager can draw it as an arrow.
-- The name itself never changes. A name alone can mislead (in Spanish H is both Horario and the
-- helicopter type), so the line has to be a loop, and its own direction has to be in the name.
local MOD = "kesso247_line_name_studio"
local text = require(MOD .. "::/line_name_studio/text.lua")
local engine = require(MOD .. "::/line_name_studio/engine.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")
local settings = require(MOD .. "::/line_name_studio/settings.lua")

local arrows = {}

local MARK = "\1" -- stands for each letter of the direction while a name is rendered again to find its place

local function isWordChar(ch)
	return ch ~= nil and (text.isLetter(ch) or ch:match("^%d$") ~= nil)
end

--- Every place where word stands on its own in name (no letter or digit next to it): { from, to }.
function arrows.places(name, word)
	local out = {}
	if type(name) ~= "string" or type(word) ~= "string" or word == "" then return out end
	local at = 1
	while true do
		local from, to = name:find(word, at, true)
		if from == nil then return out end
		local before = text.chars(name:sub(1, from - 1))
		local after = text.chars(name:sub(to + 1))
		if not isWordChar(before[#before]) and not isWordChar(after[1]) then out[#out + 1] = { from = from, to = to } end
		at = to + 1
	end
end

--- Where the direction stands in name, for a line with these facts and settings: the place whose text
-- before it is what the pattern writes before the direction. nil when the pattern has another idea.
function arrows.pick(name, places, before)
	if before == nil then return nil end
	for _i, p in ipairs(places) do
		if name:sub(1, p.from - 1) == before then return p end
	end
	return nil
end

--- What the line's pattern writes before the direction, or nil when it writes none.
local function textBefore(entity, f)
	-- as long as the real text, so the name is shortened in the same way
	local marked = {}
	for k, v in pairs(f) do marked[k] = v end
	marked.directionText = { code = MARK:rep(text.len(f.directionText.code)), word = MARK:rep(text.len(f.directionText.word)) }
	local name = naming.nameFor(entity, marked, store.settings(), i18n.lang())
	local at = name and name:find(MARK, 1, true)
	return at and name:sub(1, at - 1) or nil
end

--- Does a stop, town, industry or hub of the line have this word in its name (Plaza H), or a town in
-- its code or short name?
local function inStops(f, word)
	local short = naming.short(store.settings())
	for _i, s in ipairs(f.stops) do
		for _k, v in pairs(s) do
			if type(v) == "string" and #arrows.places(v, word) > 0 then return true end
		end
		if s.town then
			if #arrows.places(engine.townCode(s.town, s.townKey, short), word) > 0
				or #arrows.places(engine.townShort(s.town, s.townKey, short), word) > 0 then return true end
		end
	end
	return false
end

--- Is this the line's number, written in letters (line 8 is H)?
local function isNumber(entity, word)
	local rec = store.line(entity)
	return rec ~= nil and rec.n ~= nil and engine.formatNumber(rec.n, "letters", text.len(word)) == word
end

local function find(entity, name)
	local loop = facts.loop(entity)
	if loop == nil then return nil end
	local places = {}
	for _i, word in ipairs({ loop.text.code, loop.text.word }) do
		for _j, p in ipairs(arrows.places(name, word)) do places[#places + 1] = p end
	end
	if #places == 0 then return nil end
	local f = facts.line(entity)
	if f == nil or f.directionText == nil then return nil end
	local place = arrows.pick(name, places, textBefore(entity, f))
	if place == nil then
		-- The name is not what the pattern writes now: the player's own, or written with earlier settings
		-- (an older save takes the settings of the newest game, and its lines keep their names until
		-- Save). One match will do, unless it reads like the vehicle type. A name that is just what the
		-- pattern writes has no direction in it: the match is something else, such as a stop's name.
		if #places > 1 then return nil end
		place = places[1]
		local word, s, lang = name:sub(place.from, place.to), store.settings(), i18n.lang()
		if word == f.typeCode or word == (settings.typeView(s, f.typeCode, lang, i18n.tr)) then return nil end
		if inStops(f, word) or isNumber(entity, word) or naming.nameFor(entity, f, s, lang) == name then return nil end
	end
	return { direction = loop.direction, before = name:sub(1, place.from - 1), after = name:sub(place.to + 1) }
end

-- the last answer per line, with what it depends on: rows draw again on every hover
local cache = {}

--- Any direction text in the name at all? Most names have none, and then nothing else is read.
local function mayHave(name)
	for _i, key in ipairs({ i18n.tr("CW"), i18n.tr("CCW"), i18n.tr("Clockwise"), i18n.tr("Counterclockwise") }) do
		if #arrows.places(name, key) > 0 then return true end
	end
	return false
end

--- { direction = "cw" | "ccw", before, after } for a line whose name shows its direction, else nil.
function arrows.locate(entity, name)
	local c = cache[entity]
	if c == nil or c.name ~= name then
		c = { name = name, may = mayHave(name) }
		cache[entity] = c
	end
	if not c.may then return nil end
	-- Save puts a new settings table in place, so the same table means the same patterns
	local stops, s = facts.stopsKey(entity), store.settings()
	if c.settings ~= s or c.stops ~= stops then
		c.settings, c.stops, c.found = s, stops, find(entity, name)
	end
	return c.found
end

--- For the specs.
function arrows.reset() cache = {} end

arrows.ICONS = {
	cw = MOD .. "::/line_name_studio/loop_cw.tga",
	ccw = MOD .. "::/line_name_studio/loop_ccw.tga",
}

return arrows
