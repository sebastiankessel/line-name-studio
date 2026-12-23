--- Finds the Direction block's text in a line's name, so the Line Manager can draw it as an arrow.
-- The name itself never changes. The arrow stands for exactly what the line's pattern writes: the
-- line's own direction with the block's Text before and Text after. A direction written in any other
-- way stays text (in Spanish H is both Horario and the helicopter type).
local MOD = "kesso247_line_name_studio"
local text = require(MOD .. "::/line_name_studio/text.lua")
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

--- Every place in name where word stands between before and after, as the Direction block writes it:
-- { from, to } of the word alone. At the ends of the name the spaces of before and after may be gone.
-- Without a before (or after), no letter or digit may touch the word there, unless touching is true.
function arrows.places(name, word, before, after, touching)
	local out = {}
	if type(name) ~= "string" or type(word) ~= "string" or word == "" then return out end
	before, after = before or "", after or ""
	local at = 1
	while true do
		local from, to = name:find(word, at, true)
		if from == nil then return out end
		local left, right = name:sub(1, from - 1), name:sub(to + 1)
		local fitsLeft, fitsRight
		if before == "" then
			local chars = text.chars(left)
			fitsLeft = touching or not isWordChar(chars[#chars])
		else
			fitsLeft = left:sub(-#before) == before or left == (before:gsub("^%s+", ""))
		end
		if after == "" then fitsRight = touching or not isWordChar(text.chars(right)[1])
		else fitsRight = right:sub(1, #after) == after or right == (after:gsub("%s+$", "")) end
		if fitsLeft and fitsRight then out[#out + 1] = { from = from, to = to } end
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

local function find(entity, name)
	local loop = facts.loop(entity)
	if loop == nil then return nil end
	local f = facts.line(entity)
	if f == nil or f.directionText == nil then return nil end
	local s = store.settings()
	local role = naming.roleOf(entity, f, store.line(entity), s)
	if role == nil then return nil end
	local function collect(touching)
		local out = {}
		for _i, b in ipairs(settings.patternFor(s, role, f.kind)) do
			if b.b == "direction" then
				local word = b.as == "word" and loop.text.word or loop.text.code
				for _j, p in ipairs(arrows.places(name, word, b.before, b.after, touching)) do out[#out + 1] = p end
			end
		end
		return out
	end
	local places = collect(false)
	local touches = #places == 0
	-- no text around the direction: it touches the word next to it (TucumánCW), so only the pattern can tell
	if touches then places = collect(true) end
	if #places == 0 then return nil end
	-- twice in the name, or it reads like the vehicle type (H): the one where the pattern has it, or none
	local found = name:sub(places[1].from, places[1].to)
	local typeCode = settings.typeView(s, f.typeCode, i18n.lang(), i18n.tr)
	local sure = not touches and #places == 1 and found ~= f.typeCode and found ~= typeCode
	local place = sure and places[1] or arrows.pick(name, places, textBefore(entity, f))
	if place == nil then return nil end
	return { direction = loop.direction, before = name:sub(1, place.from - 1), after = name:sub(place.to + 1) }
end

-- the last answer per line, with what it depends on: rows draw again on every hover
local cache = {}

--- Any direction text in the name at all? Most names have none, and then nothing else is read.
local function mayHave(name)
	for _i, key in ipairs({ i18n.tr("CW"), i18n.tr("CCW"), i18n.tr("Clockwise"), i18n.tr("Counterclockwise") }) do
		if name:find(key, 1, true) then return true end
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
