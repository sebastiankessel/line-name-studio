--- Names and colors lines (and their vehicles): ties the game facts, the save records, the settings
-- and the engine together.
local MOD = "kesso247_line_name_studio"
local log = require(MOD .. "::/line_name_studio/log.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local roles = require(MOD .. "::/line_name_studio/roles.lua")
local rules = require(MOD .. "::/line_name_studio/rules.lua")
local guess = require(MOD .. "::/line_name_studio/guess.lua")
local engine = require(MOD .. "::/line_name_studio/engine.lua")
local blocks = require(MOD .. "::/line_name_studio/blocks.lua")
local numbering = require(MOD .. "::/line_name_studio/numbering.lua")
local settings = require(MOD .. "::/line_name_studio/settings.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")
local text = require(MOD .. "::/line_name_studio/text.lua")
local undo = require(MOD .. "::/line_name_studio/undo.lua")

local naming = {}

-- colors for cargo (by the cargo's place in the game's list) when the player set none
naming.CARGO_PALETTE = { "c4423a", "e7c13a", "3f9a5c", "3a78c4", "8a5a3c", "7a34b8", "1aa3a8", "8fbc2e", "d9772b",
	"b8336a", "5a6b7c", "2a2f8f", "c9a227", "4f8f6f", "9c4f3a", "6c8fd1" }

--- The role view (code, name, help, color) of a role in the game's language.
function naming.role(key, s, lang)
	s = s or store.settings()
	lang = lang or i18n.lang()
	local view = roles.view(key, lang, s.roles[lang], i18n.tr, s.ownRoles)
	if view then view.detect = view.detect:gsub("{km}", (string.format("%.1f", s.intercity / 1000):gsub("%.0$", ""))) end
	return view
end

--- The role for a line's facts: from the player's rules, else from the mod's own.
function naming.pick(f, s)
	return rules.pick(f, s.rules, s.ownRoles) or guess.role(f, s.intercity)
end

function naming.short(s)
	return { towns = s.towns, words = s.words, cargo = s.cargo, types = s.types and s.types[i18n.lang()] }
end

-- Notes on a record what the line's vehicles are and what they are for.
local function noteVehicles(rec, f)
	rec.load, rec.ran = f.load or rec.load, f.ran or rec.ran
end

--- The facts of a line. Its record remembers what its vehicles were and what they were for, so a line
-- that has none for a while (sold, to be replaced) keeps its type and stays passengers or freight.
function naming.read(entity)
	return naming.readWith(facts.line, entity)
end

--- Like naming.read, but only what the signature is made of (facts.outline): enough to see that a line changed.
-- census: see facts.outline.
function naming.outline(entity, census) return naming.readWith(facts.outline, entity, census) end

-- reader: facts.line or facts.outline.
function naming.readWith(reader, entity, census)
	local rec = store.line(entity)
	local f = reader(entity, rec and rec.load, rec and rec.ran, census)
	if f and rec and ((f.load and rec.load ~= f.load) or (f.ran and rec.ran ~= f.ran)) then
		noteVehicles(rec, f)
		store.touch()
	end
	if f and f.ran == nil then f.light = rec and rec.light -- no vehicles: what they were
	elseif f and rec and rec.sig and rec.light == nil and not f.light then
		-- named before 2.1, with no light rail: when it gets some, that is a change like any other
		rec.light = false
		store.touch()
	end
	return f
end

--- facts.signature, and whether the line is light rail. rec: the record to compare with; one from before 2.1 does not
-- say so, and then an update of the mod alone is no change.
function naming.signature(f, rec)
	local light = f ~= nil and f.light and not (rec and rec.light == nil)
	return facts.signature(f) .. (light and ",light" or "")
end

-- What a guess was made from. The 2 is for the rules of the version after 1.2: a role that older rules
-- guessed is guessed again the next time its line is named. So is a freight role when a town grew around
-- the line's far end, or left it, and the role of a loop inside one town that passes a hub: 1.x called it a Shuttle.
-- And a line that begins in a town, or has an end near an industry that has nothing to do with its cargo. And a
-- plane or helicopter between towns: it could not be Express. The homes around a loop's stops are not in it: they change
-- all the time, and a line should not get another name with every new shop. Pick every role again looks at them.
local function guessKey(f, rec)
	local far = f.stops[guess.farEnd(f.stops)]
	local loop = false
	if guess.townLoop(f) then for _i, s in ipairs(f.stops) do loop = loop or s.hub or false end end
	return "2," .. naming.signature(f, rec) .. (far and far.townGoods and ",town" or "") .. (loop and ",loop" or "") .. guess.bothEnds(f)
end

--- Did a line change since the mod guessed its role? A guess made while the line was being built can
-- be wrong. A role the player chose, or a line with Name locked, never changes by itself. Nor does that of a
-- freight line with no cargo ticked: which industries have to do with it can't be said.
local function guessAgain(f, rec, own)
	if f == nil then return false end
	local role = roles.get(rec.role, own)
	if f.kind == "freight" and #f.cargos == 0 and role and role.kind == "freight" then return false end
	return rec.guessed and not rec.nameLock and #f.stops >= 2 and guessKey(f, rec) ~= rec.guessed
end

--- The role a line has: its record's, else the code its name starts with, else the guess. Returns the
-- role and where it is from: "set", "kept" (an earlier guess), "name" or "guess" (guessed now).
-- nil for a line with fewer than two stops: it is still being built, too early for a guess.
function naming.roleOf(entity, f, rec, s)
	if rec and rec.role and roles.get(rec.role, s.ownRoles) then
		if guessAgain(f, rec, s.ownRoles) then return naming.pick(f, s), "guess" end
		return rec.role, rec.guessed and "kept" or "set"
	end
	-- a record with a role that is gone (an own one the player removed): the mod picks again
	local fromName = not (rec and rec.role) and roles.fromName(facts.name(entity), s.roles, f and f.kind, s.ownRoles)
	if fromName then return fromName, "name" end
	if f and #f.stops >= 2 then return naming.pick(f, s), "guess" end
	return nil
end

function naming.cargoColor(s, cargo)
	if cargo == nil then return nil end
	local own = s.colors.cargos[cargo.key]
	if own then return own end
	return naming.CARGO_PALETTE[((cargo.id or 0) % #naming.CARGO_PALETTE) + 1]
end

--- The hex color a line should have, or nil to leave it as it is ("game").
function naming.lineColor(f, roleKey, s, lang)
	local by = s.colors.line
	if by == "role" and roleKey then return naming.role(roleKey, s, lang).color end
	if by == "type" and f then return settings.typeColor(s, f.typeCode) end
	if by == "cargo" and f and f.cargos[1] then return naming.cargoColor(s, f.cargos[1]) end
	-- passenger lines (no cargo) keep their role color when lines follow cargo
	if by == "cargo" and roleKey then return naming.role(roleKey, s, lang).color end
	return nil
end

--- What engine.render needs about a line besides its facts.
function naming.context(entity, s, lang, roleKey, number)
	local rec = store.line(entity) or {}
	local view = roleKey and naming.role(roleKey, s, lang) or {}
	return {
		roleCode = view.code, roleName = view.name, roleKey = roleKey, roleBase = roles.base(roleKey, s.ownRoles), number = number,
		short = naming.short(s), limit = s.limit, nickname = rec.nick, viaWord = i18n.tr("via"),
	}
end

--- The town a line's number counts in: its key, or nil when the line's pattern counts on the whole map.
function naming.countTown(f, s, roleKey)
	local pattern = settings.patternFor(s, roleKey, f.kind)
	if not blocks.perTown(pattern) then return nil end
	local home = engine.homeStop(pattern, f, roles.base(roleKey, s.ownRoles)) or {}
	return home.townKey or home.town or numbering.NO_TOWN
end

--- The role a line gets when every role is picked again, or nil when it keeps the one it has: its name is locked,
-- or it is still being built.
function naming.repicked(f, rec, s)
	if f == nil or #f.stops < 2 or (rec and rec.nameLock) then return nil end
	return naming.pick(f, s)
end

--- The lines that would get another role if every role were picked again, by name:
-- { entity, name, from (nil when it has none yet), to }.
function naming.listRepicked(s)
	local out = {}
	for _i, e in ipairs(facts.lines() or {}) do
		local f, rec = naming.factsOf(e), store.line(e)
		local to = naming.repicked(f, rec, s)
		local from = to and naming.roleOf(e, f, rec, s)
		if to and to ~= from then out[#out + 1] = { entity = e, name = facts.name(e) or "?", from = from, to = to } end
	end
	return naming.byName(out)
end

--- Sorts items with a name and an entity, in place.
function naming.byName(list)
	for _i, item in ipairs(list) do item.key = text.key(item.name) end
	table.sort(list, function(a, b)
		if a.key ~= b.key then return a.key < b.key end
		return a.entity < b.entity
	end)
	return list
end

-- The new role a repick gives a line, or nil. repick: { [entity] = role }, as the player confirmed them; a line that
-- was locked since then keeps its role.
local function newRole(repick, entity, f, rec, s)
	local role = repick and repick[entity]
	return role and naming.repicked(f, rec, s) and role or nil
end

--- The lines a rule fits: how many, and the names of the first few.
function naming.fitting(rule, s, few)
	local n, list = 0, {}
	for _i, e in ipairs(facts.lines() or {}) do
		if rules.fits(rule, naming.factsOf(e), s.ownRoles) then
			n = n + 1
			if n <= few then list[n] = facts.name(e) end
		end
	end
	return n, list
end

local function countsPerTown(s)
	if blocks.perTown(s.patterns.pax) or blocks.perTown(s.patterns.freight) then return true end
	for _k, p in pairs(s.patterns.roles) do if blocks.perTown(p) then return true end end
	return false
end

--- The number of every line with settings s, worked out for all lines at once: { [lineKey] = { n, group } }. Only
-- when numbers count in each town or did until now, else nil: then each line's number is store.numberFor. The oldest
-- line gets 1, after the locked names, which keep what they show. repick: see naming.update.
function naming.plan(s, repick)
	local d = store.data()
	local needed = countsPerTown(s)
	for _k, rec in pairs(d.lines) do if rec.g then needed = true; break end end
	if not needed then return nil end
	local locked, others, groups = {}, {}, {}
	for _i, e in ipairs(facts.lines() or {}) do
		local f = naming.factsOf(e)
		local rec = store.line(e)
		local role = f and (newRole(repick, e, f, rec, s) or naming.roleOf(e, f, rec, s))
		if role then
			local town = naming.countTown(f, s, role)
			local key = store.key(e)
			groups[key] = numbering.group(role, f.typeCode, town)
			local list = rec and rec.nameLock and locked or others
			list[#list + 1] = { key = key, group = groups[key], n = store.holds(rec, role, f.typeCode, town) and rec.n or nil }
		end
	end
	for _i, entry in ipairs(others) do locked[#locked + 1] = entry end
	local plan = {}
	for key, n in pairs(numbering.assign(locked)) do plan[key] = { n = n, group = groups[key] } end
	return plan
end

--- The number of one line. plan: naming.plan, when there is one.
function naming.number(entity, f, s, roleKey, plan)
	local town = naming.countTown(f, s, roleKey)
	local p = plan and plan[store.key(entity)]
	if p and p.group == numbering.group(roleKey, f.typeCode, town) then return p.n, town end
	return store.numberFor(entity, roleKey, f.typeCode, town), town
end

--- Notes on a record whether its role is the mod's guess, and from which stops and cargo.
local function noteGuess(rec, source, f)
	if source == "guess" then rec.guessed = guessKey(f)
	elseif source ~= "kept" then rec.guessed = nil
	-- from before 2.1: the guess still fits, and from now on it says light rail. One that no longer fits (the name was
	-- locked then) stays, so it is made again after an unlock.
	elseif rec.light == nil and guessKey(f, rec) == rec.guessed then rec.guessed = guessKey(f) end
	rec.light = f.light == true
end

--- The name a line gets with settings s. Returns name, info (engine.render), role, number, where the role is from
-- (naming.roleOf) and the town the number counts in. opts: role, plan (naming.plan). nil when the line has no role yet.
function naming.nameFor(entity, f, s, lang, opts)
	opts = opts or {}
	local rec = store.line(entity)
	local roleKey, source = opts.role, opts.source or "set"
	if roleKey == nil then roleKey, source = naming.roleOf(entity, f, rec, s) end
	if roleKey == nil then return nil end
	local number, town = naming.number(entity, f, s, roleKey, opts.plan)
	local pattern = settings.patternFor(s, roleKey, f.kind)
	local name, info = engine.render(pattern, f, naming.context(entity, s, lang, roleKey, number))
	return name, info, roleKey, number, source, town
end

-- cache of facts while the window is open (reading hundreds of lines on every redraw is too slow)
local cache = {}
function naming.clearCache() cache = {} end
function naming.factsOf(entity)
	if cache[entity] == nil then cache[entity] = naming.read(entity) or false end
	return cache[entity] or nil
end

--- Is the player's own name on this line? (They renamed it after the mod did.)
local function renamedByHand(rec, current)
	if rec == nil or rec.name == nil or current == nil then return false end
	return current ~= rec.name and current ~= rec.prev
end

--- Looks whether the player renamed a line since the mod named it, and then locks its name. unsure:
-- only say so. Returns true for a name of the player's own that has no lock (yet).
-- current: the name the line has now, when it was just read.
function naming.noticeRename(entity, unsure, current)
	local rec = store.line(entity)
	if rec == nil or rec.name == nil or rec.nameLock then return false end
	current = current or facts.name(entity)
	if current == rec.name and rec.prev ~= nil then
		-- the game has taken the mod's name: from now on the name before it is the player's choice too
		rec.prev = nil
		store.touch()
	end
	if not renamedByHand(rec, current) then return false end
	if not unsure then
		rec.nameLock = true
		store.touch()
		log.info("line " .. tostring(entity) .. " was renamed by hand: name locked")
	end
	return true
end

--- How many lines have a lock: names, colors.
function naming.lockCounts()
	local names, colors = 0, 0
	for _k, rec in pairs(store.data().lines) do
		if rec.nameLock then names = names + 1 end
		if rec.colorLock then colors = colors + 1 end
	end
	return names, colors
end

--- Locks the name and the color of every line. Returns how many lines there are.
function naming.lockAll()
	local lines = facts.lines() or {}
	for _i, e in ipairs(lines) do
		local rec = store.line(e) or {}
		rec.nameLock, rec.colorLock = true, true
		store.setLine(e, rec)
	end
	store.write()
	return #lines
end

-- The name a line has when it is unlocked is the one to compare with: only a later edit locks it again.
local function unlockName(entity, rec)
	rec.nameLock, rec.prev, rec.planned = nil, nil, nil
	rec.name = facts.name(entity)
end

--- Locks the name and the color of the lines the mod has not named, except those still being built (one stop).
-- Returns false when the game could not list the lines.
function naming.lockUnnamed()
	local lines = facts.lines()
	if lines == nil then return false end
	for _i, e in ipairs(lines) do
		local rec = store.line(e)
		if (rec == nil or rec.role == nil) and (facts.stopCount(e) or 2) >= 2 then
			rec = rec or {}
			rec.nameLock, rec.colorLock = true, true
			store.setLine(e, rec)
		end
	end
	return true
end

--- The lines with a lock, by name: { entity, name }.
function naming.locked()
	local out = {}
	for _i, e in ipairs(facts.lines() or {}) do
		local rec = store.line(e)
		if rec and (rec.nameLock or rec.colorLock) then out[#out + 1] = { entity = e, name = facts.name(e) or "?" } end
	end
	return naming.byName(out)
end

--- Sets or takes off one lock ("name" or "color") and leaves the line as it is until it is named again. (setLock,
-- for the line window, names it at once.)
function naming.holdLock(entity, which, locked)
	local rec = store.line(entity) or {}
	if which == "color" then
		rec.colorLock = locked or nil
		if not locked then rec.vcol = nil end -- as in unlockAll
	elseif locked then rec.nameLock = true
	else unlockName(entity, rec) end
	store.setLine(entity, rec)
	store.flush()
end

--- Takes every lock off. Lines keep their names and colors until they are named again.
function naming.unlockAll()
	for key, rec in pairs(store.data().lines) do
		if rec.nameLock then unlockName(tonumber(key) or key, rec) end
		rec.colorLock, rec.vcol = nil, nil -- a color the line got while locked paints no vehicles
	end
	store.touch()
	store.write()
	cache = {}
end

--- Names and colors one line now. opts.role sets its role first; opts.force renames even when its
-- stops and cargo didn't change; opts.plan: naming.plan, when all lines are named; opts.repick sets
-- the role again of the lines in it: { [entity] = role }. Returns "renamed", "same", "locked" or nil (unreadable, or no
-- role yet).
function naming.update(entity, opts)
	if facts.running() then return naming.updateNow(entity, opts) end
	facts.begin() -- a name is written once and stays: read everything it is made of now
	local ok, result = pcall(naming.updateNow, entity, opts)
	facts.finish()
	if not ok then error(result, 0) end
	return result
end

-- naming.update inside a batch (facts.begin).
function naming.updateNow(entity, opts)
	opts = opts or {}
	local s = store.settings()
	local lang = i18n.lang()
	local f = naming.read(entity)
	if f == nil then return nil end
	cache[entity] = f
	local rec = store.line(entity) or {}
	local current = facts.name(entity)
	if renamedByHand(rec, current) and not rec.nameLock then
		rec.nameLock = true
		log.info("line " .. tostring(entity) .. " was renamed by hand: name locked")
	end
	local role, from = opts.role, nil
	local again = newRole(opts.repick, entity, f, rec, s)
	if again then role, from = again, "guess" end
	local name, _info, roleKey, number, source, town = naming.nameFor(entity, f, s, lang, { role = role, source = from, plan = opts.plan })
	if name == nil then return nil end
	noteGuess(rec, source, f)
	rec.role, rec.t, rec.n, rec.g = roleKey, f.typeCode, number, town
	noteVehicles(rec, f)
	rec.sig, rec.planned = naming.signature(f, rec), nil
	-- a pattern whose blocks are all left out for this line: it keeps the name it has
	if name == "" then name = current end
	local result = "same"
	if rec.nameLock and not opts.unlock then
		result = "locked"
	elseif name ~= current then
		facts.setName(entity, name)
		rec.prev, rec.name = current, name
		result = "renamed"
	else
		rec.name = current
	end
	local painted = nil -- the game can still show the old color for a moment
	if not rec.colorLock then
		local hex = naming.lineColor(f, roleKey, s, lang)
		local r, g, b = roles.rgb(hex)
		if r then
			painted = hex
			local cr, cg, cb = facts.color(entity)
			local function near(x, y) return x and math.abs(x - y) < 0.004 end
			if not (near(cr, r) and near(cg, g) and near(cb, b)) then facts.setColor(entity, r, g, b) end
		end
	end
	store.setLine(entity, rec)
	if s.vehicle.on or s.colors.vehicle ~= "game" then
		naming.updateVehicles(entity, f, rec, s, lang, rec.nameLock and current or name, painted)
	end
	return result
end

--- The name for the Line Manager's Auto-Rename dialog. The game applies it, so the line's record takes
-- it now: its number stays reserved, and the new name is not taken for a rename by hand. A line with
-- Name locked keeps its current name.
function naming.planned(entity)
	local f = naming.read(entity)
	if f == nil then return nil end
	local s = store.settings()
	local rec = store.line(entity) or {}
	local current = facts.name(entity)
	if rec.nameLock then return current end
	local name, _info, roleKey, number, source, town = naming.nameFor(entity, f, s, i18n.lang())
	if name == nil or name == "" then return nil end
	noteGuess(rec, source, f)
	rec.role, rec.t, rec.n, rec.g, rec.sig = roleKey, f.typeCode, number, town, naming.signature(f, rec)
	noteVehicles(rec, f)
	if name ~= current then rec.prev = current end
	rec.name, rec.planned = name, true
	store.setLine(entity, rec)
	store.flush()
	return name
end

-- A line's color in the game, as hex (nil when it has none).
local function currentColor(entity)
	local r, g, b = facts.color(entity)
	return r and roles.hex(r, g, b) or nil
end

-- What each vehicle was made of at the last look (facts.partsKey), to find replaced ones.
local parts = {}
naming.PARTS_PER_LOOK = 5 -- vehicles of a line checked for it per look: the parts are the most there is to read
naming.NOTES_PER_LOOK = 10 -- vehicles seen for the first time that are noted for it per look
local partsAt = {} -- by line: the vehicle checked last

-- Vehicles whose name is still to be checked (nameDue): { bought = when its oldest part was bought }, and for one the
-- player replaced also replaced = true, model = the name of the model it was.
local due = {}

-- Paints vehicles; the ones that have the color already get no command.
local function paint(vehicles, hex)
	local r, g, b = roles.rgb(hex)
	if not r then return end
	for _i, v in ipairs(vehicles) do
		if facts.needsPaint(v, r, g, b) then facts.setColor(v, r, g, b) end
	end
end

-- What writes the names of a line's vehicles: function(i, info) -> name, for the vehicle at place i (info:
-- facts.vehicleInfo); and the pattern it goes by.
local function vehicleNamer(entity, f, rec, s, lang, lineName)
	local pattern = settings.patternFor(s, rec.role, f.kind, "vehicle")
	local ctx = naming.context(entity, s, lang, rec.role, rec.n)
	ctx.lineName = lineName
	ctx.home = engine.homeStop(settings.patternFor(s, rec.role, f.kind), f, ctx.roleBase)
	return function(i, info)
		ctx.vehicleNumber, ctx.model, ctx.year = i, info.model, info.year
		return (engine.render(pattern, f, ctx))
	end, pattern
end

-- The place a vehicle's name was written for, when it is just what the mod writes for that place with any year; nil
-- when it is another name. i: the place to try first; model: the model the name was written for.
local function writtenPlace(write, name, i, model, count)
	local function fits(place)
		for year in name:gmatch("%d+") do
			if write(place, { model = model, year = year }) == name then return true end
		end
		return write(place, { model = model }) == name
	end
	if fits(i) then return i end
	for digits in name:gmatch("%d+") do
		local place = tonumber(digits)
		if place ~= i and place >= 1 and place <= count and fits(place) then return place end
	end
	return nil
end

-- The numbers that names of one shape have where they differ from each other: when a line gets another number or
-- pattern, its vehicles' old names don't fit the new pattern, but they still tell which number each vehicle had.
-- places gets the number of each such vehicle; names: { [i] = name }; count: how many vehicles the line has.
local function readNumbers(names, count, places)
	local shapes = {}
	for i = 1, count do
		if names[i] then
			local shape, digits = names[i]:gsub("%d+", "0"), {}
			for d in names[i]:gmatch("%d+") do digits[#digits + 1] = tonumber(d) end
			local group = shapes[shape] or {}
			shapes[shape] = group
			group[#group + 1] = { i = i, digits = digits }
		end
	end
	for _shape, group in pairs(shapes) do
		-- (one name alone does not tell which of its numbers is the vehicle's)
		local best, most, tie = nil, 0, false
		for c = 1, #group > 1 and #group[1].digits or 0 do
			local seen, distinct, fit = {}, true, 0
			for _i, v in ipairs(group) do
				local n = v.digits[c]
				if seen[n] then distinct = false; break end
				seen[n] = true
				if n >= 1 and n <= count then fit = fit + 1 end
			end
			if distinct and fit > most then best, most, tie = c, fit, false
			elseif distinct and fit == most then tie = true end
		end
		if best and not tie then
			for _i, v in ipairs(group) do places[v.i] = v.digits[best] end
		end
	end
end

-- The numbers a line's vehicles had when they were last named: { [vehicle id as text] = number, or false for one on
-- the line whose number is not on record (named before 2.3.1) }. rec.vnum has them in the order of rec.vsig.
local function numbersOf(rec)
	local out, numbers = {}, {}
	for n in (rec.vnum or ""):gmatch("%d+") do numbers[#numbers + 1] = tonumber(n) end
	local i = 0
	for id in (rec.vsig or ""):gmatch("[^,]+") do i = i + 1; out[id] = numbers[i] or false end
	if i ~= #numbers then for id in pairs(out) do out[id] = false end end
	return out
end

local function noteNumbers(rec, numbers)
	local out = {}
	for id in (rec.vsig or ""):gmatch("[^,]+") do
		if not numbers[id] then rec.vnum = nil; return end
		out[#out + 1] = tostring(numbers[id])
	end
	rec.vnum = #out > 0 and table.concat(out, ",") or nil
end

-- The place each vehicle's name is written for. A vehicle keeps its number, because the game lists a line's vehicles
-- in another order from time to time; the others get the numbers that are free, in the game's order. had: numbersOf
-- the line before.
local function placesOf(write, vehicles, infos, had)
	local count = #vehicles
	local places, others = {}, {}
	local out, taken = {}, {}
	local function take(who)
		for i = 1, count do
			local n = places[i]
			if out[i] == nil and n and n >= 1 and n <= count and not taken[n] and (who == nil or who(tostring(vehicles[i]))) then
				out[i], taken[n] = n, true
			end
		end
	end
	for i, v in ipairs(vehicles) do places[i] = had[tostring(v)] or nil end
	take()
	for i, v in ipairs(vehicles) do if out[i] == nil then
		local name = facts.name(v) or ""
		places[i] = writtenPlace(write, name, i, infos[i].model, count)
		if places[i] == nil then others[i] = name end
	end end
	take(function(id) return had[id] ~= nil end) -- the ones that were on the line go before one that joins
	take() -- names by today's pattern go first
	if next(others) then readNumbers(others, count, places); take() end
	local free = 1
	for i = 1, count do
		if out[i] == nil then
			while taken[free] do free = free + 1 end
			out[i], taken[free] = free, true
		end
	end
	return out
end

-- Gives a vehicle a name; the one it has already gets no command.
local function nameVehicle(v, name)
	if name ~= "" and name ~= facts.name(v) then facts.setName(v, name) end
end

--- Names and colors the vehicles of a line. lineColor: the color the line just got (default: the one it
-- has). joinedOnly: paint only the vehicles that were not in the line's vehicle signature yet, so the
-- others keep a color the player gave them.
function naming.updateVehicles(entity, f, rec, s, lang, lineName, lineColor, joinedOnly)
	local vehicles = facts.vehicles(entity)
	if vehicles == nil then return end
	local before = "," .. (joinedOnly and rec.vsig or "") .. ","
	local had = numbersOf(rec)
	rec.vsig, rec.vnum = facts.vehicleSignature(vehicles), nil
	local toPaint = {}
	local write, pattern, infos, places
	if s.vehicle.on then
		write, pattern = vehicleNamer(entity, f, rec, s, lang, lineName)
		infos = {}
		for i, v in ipairs(vehicles) do infos[i] = facts.vehicleInfo(v) end
		-- (worked out before the first name is written)
		places = blocks.has(pattern, "vehicle_number") and placesOf(write, vehicles, infos, had) or nil
		if places then
			local numbers = {}
			for i, v in ipairs(vehicles) do numbers[tostring(v)] = places[i] end
			noteNumbers(rec, numbers)
		end
	end
	for i, v in ipairs(vehicles) do
		if write then nameVehicle(v, write(places and places[i] or i, infos[i])) end
		due[v] = nil
		if not before:find("," .. tostring(v) .. ",", 1, true) then toPaint[#toPaint + 1] = v end
	end
	if rec.colorLock or s.colors.vehicle ~= "line" then rec.vcol = nil end
	if rec.colorLock then return end -- the line's vehicles keep their colors too
	if s.colors.vehicle == "line" then
		local color = lineColor or currentColor(entity)
		-- the vehicles that stay get a new line color from followColor
		if not joinedOnly or rec.vcol == nil then rec.vcol = color end
		paint(toPaint, color)
	elseif s.colors.vehicle == "cargo" and f.cargos[1] then
		paint(toPaint, naming.cargoColor(s, f.cargos[1]))
	end
end

--- Do vehicles need the mod after their line was named: ones that join later, or a new line color?
-- (The game never gives a vehicle its line's color.)
function naming.followsVehicles(s)
	return s.vehicle.on or s.colors.vehicle ~= "game"
end

-- The facts to name a line's vehicles with. The line's number belongs to the type it was named with.
local function readForVehicles(entity, rec)
	local f = naming.read(entity)
	if f and rec.t and rec.t ~= f.typeCode then
		local def = settings.TYPE_BY_CODE[rec.t]
		f.typeCode, f.typeName = rec.t, def and i18n.tr(def.name) or rec.t
	end
	return f
end

-- A place no other vehicle's name has: i when it is free. (The game can list the vehicles in another order than when
-- they got their numbers.)
local function freePlace(write, vehicles, i)
	local taken = {}
	for k, v in ipairs(vehicles) do
		if k ~= i then
			local place = writtenPlace(write, facts.name(v) or "", k, facts.vehicleInfo(v).model, #vehicles)
			if place then taken[place] = true end
		end
	end
	if not taken[i] then return i end
	for k = 1, #vehicles do if not taken[k] then return k end end
	return i
end

-- Does any vehicle pattern write the year?
local function writesYear(s)
	if blocks.has(s.vehicle.pax, "year") or blocks.has(s.vehicle.freight, "year") then return true end
	for _key, pattern in pairs(s.vehicle.roles or {}) do if blocks.has(pattern, "year") then return true end end
	return false
end

-- Checks the names that are due. A replaced vehicle gets its name by the pattern again. One seen for the first time
-- since the game was loaded can have been replaced before that: when its name is just what the mod writes, but for
-- another year, it gets the right year; any other name stays. A vehicle keeps the number it has. What can't be done
-- yet stays due. Returns true when it named some.
local function nameDue(entity, rec, vehicles)
	local s = store.settings()
	local todo, named = {}, false
	for i, v in ipairs(vehicles) do
		local d = due[v]
		if d and not s.vehicle.on then due[v] = nil
		elseif d and d.replaced then todo[#todo + 1] = i
		elseif d then
			-- (most names have their year: then nothing else is read)
			local year = writesYear(s) and facts.yearOf(d.bought)
			if year and not (facts.name(v) or ""):find(year, 1, true) then todo[#todo + 1] = i else due[v] = nil end
		end
	end
	-- the Auto-Rename dialog is open or was canceled: the record is that of a name the line does not have
	if #todo == 0 or rec.planned then return false end
	local f = readForVehicles(entity, rec)
	if f == nil then return false end
	local write, pattern = vehicleNamer(entity, f, rec, s, i18n.lang(), facts.name(entity))
	local numbered = blocks.has(pattern, "vehicle_number")
	for _k, i in ipairs(todo) do
		local v = vehicles[i]
		local d, info, old = due[v], facts.vehicleInfo(v), facts.name(v) or ""
		local place = writtenPlace(write, old, i, d.replaced and d.model or info.model, #vehicles)
		if place == nil and d.replaced then place = numbered and freePlace(write, vehicles, i) or i end
		local name = place and write(place, info) or old
		if place and numbered and rec.vnum then
			local numbers = numbersOf(rec)
			if numbers[tostring(v)] ~= place then
				numbers[tostring(v)] = place
				noteNumbers(rec, numbers)
				store.touch()
			end
		end
		if name ~= old then
			nameVehicle(v, name)
			undo.vehicleRenamed(entity, v, old, name)
			named = true
		end
		due[v] = nil
	end
	return named
end

-- Looks for replaced vehicles, a few per look, and paints and names them. Returns true when it named some, and true
-- as the second value while new vehicles are left to note: the line has another look in one of the next steps then.
local function followReplaced(entity, rec, vehicles)
	-- every new vehicle is noted before the checks go on, so one that is replaced before its turn is still found
	local noted, left = 0, false
	for _i, v in ipairs(vehicles) do
		if parts[v] == nil then
			if noted == naming.NOTES_PER_LOOK then left = true; break end
			local key, bought = facts.partsKey(v)
			parts[v] = key or false
			due[v] = key and { bought = bought } or nil
			noted = noted + 1
		end
	end
	-- (nothing to check right after they were noted)
	if noted == 0 then
		local at, replaced = partsAt[entity] or 0, {}
		for _k = 1, math.min(naming.PARTS_PER_LOOK, #vehicles) do
			at = at % #vehicles + 1
			local v = vehicles[at]
			local key, bought = facts.partsKey(v)
			if key and parts[v] and parts[v] ~= key then
				replaced[#replaced + 1] = v
				local before = due[v]
				due[v] = { bought = bought, replaced = true, model = before and before.model or facts.modelName(tonumber(parts[v]:match("^[^:]+"))) }
			end
			parts[v] = key or parts[v]
		end
		partsAt[entity] = at
		if #replaced > 0 and store.settings().colors.vehicle == "line" and not rec.colorLock then
			paint(replaced, currentColor(entity))
		end
	end
	return nameDue(entity, rec, vehicles), left
end

-- Paints a line's vehicles when the line has another color than they got from it. A new color counts
-- when two looks in a row find it: right after the mod colors a line, the game can still show the old one.
-- Returns true when it did.
local newColor = {}
local function followColor(entity, rec, vehicles)
	if rec.colorLock or store.settings().colors.vehicle ~= "line" then return false end
	local now = currentColor(entity)
	if now == nil or now == rec.vcol then newColor[entity] = nil; return false end
	if rec.vcol == nil then -- not painted by the mod yet: that waits for the next Save
		rec.vcol = now
		store.touch()
		return false
	end
	if newColor[entity] ~= now then newColor[entity] = now; return false end
	newColor[entity] = nil
	rec.vcol = now
	paint(vehicles, now)
	store.touch()
	return true
end

-- By line: the vehicles at the last look and their facts.vehicleSignature. While the game lists the same ones in the
-- same order, neither is made again.
local listed = {}
local function listedVehicles(entity)
	local last = listed[entity]
	local vehicles = facts.vehicles(entity, last and last.vehicles)
	if vehicles == nil then return nil end
	if last == nil or last.vehicles ~= vehicles then
		last = { vehicles = vehicles, sig = facts.vehicleSignature(vehicles) }
		listed[entity] = last
	end
	return vehicles, last.sig
end

--- Names and colors a line's vehicles again when one joined or left since the last time, or when the
-- Auto-Rename dialog renamed the line. A replaced vehicle is named and painted again (followReplaced). When only
-- the line's color changed, it paints them. The line
-- itself stays as it is. Returns true when it did, and whether the line needs another look soon (followReplaced).
function naming.followVehicles(entity)
	local rec = store.line(entity)
	if rec == nil or rec.n == nil or rec.sig == nil then return false end -- the mod has not named the line yet
	local vehicles, now = listedVehicles(entity)
	if vehicles == nil then return false end
	local applied = rec.planned and facts.name(entity) == rec.name
	if not applied then
		if now == rec.vsig then
			local named, again = followReplaced(entity, rec, vehicles)
			if again then return named, true end
			return followColor(entity, rec, vehicles) or named
		end
		if rec.vsig == nil then
			-- a dialog that was canceled (or is still open) names nothing; a record from revision 1 starts
			-- from the vehicles it has now, so names the player gave them stay
			if not rec.planned then rec.vsig = now; store.touch() end
			return false
		end
	end
	local f = readForVehicles(entity, rec)
	if f == nil then return false end
	naming.updateVehicles(entity, f, rec, store.settings(), i18n.lang(), facts.name(entity), nil, true)
	if applied then rec.planned = nil end
	store.touch()
	return true
end

--- Sets a line's role (line window). Renames it unless its name is locked.
function naming.setRole(entity, roleKey)
	local rec = store.line(entity) or {}
	rec.role, rec.guessed = roleKey, nil
	store.setLine(entity, rec)
	local result = naming.update(entity, { role = roleKey })
	store.flush()
	return result
end

naming.NICKNAME = 30 -- the longest nickname, in characters

--- Gives a line a nickname (empty: none) and names it again, unless its name is locked.
function naming.setNickname(entity, value)
	local rec = store.line(entity) or {}
	value = text.trim(value or "")
	rec.nick = value ~= "" and text.cut(value, naming.NICKNAME) or nil
	store.setLine(entity, rec)
	if rec.role then naming.update(entity, { force = true }) end -- a line the mod never named keeps its name
	store.flush()
end

--- Locks or unlocks a line's name or color. Unlocking the name renames the line right away.
function naming.setLock(entity, which, locked)
	local rec = store.line(entity) or {}
	if which == "color" then rec.colorLock = locked or nil
	elseif locked then rec.nameLock = true
	else unlockName(entity, rec) end
	store.setLine(entity, rec)
	naming.update(entity, { force = true })
	store.flush()
end

--- Up to max of the player's lines that use a pattern: those of a role, or (roleKey nil) those of a
-- kind that use the kind's default. For the studio's preview.
function naming.sample(s, kind, roleKey, max)
	local out = {}
	for _i, e in ipairs(facts.lines() or {}) do
		local f = naming.factsOf(e)
		if f and f.kind == kind then
			local r = naming.roleOf(e, f, store.line(e), s)
			local fits
			if roleKey then fits = r == roleKey else fits = r ~= nil and s.patterns.roles[r] == nil end
			if fits then out[#out + 1] = { entity = e, facts = f, role = r } end
			if #out >= max then break end
		end
	end
	return out
end

--- How many lines a Save with settings s would rename (lines with a locked name don't count).
function naming.countChanges(s, lang, limit)
	local n, seen = 0, 0
	local plan = naming.plan(s)
	for _i, e in ipairs(facts.lines() or {}) do
		seen = seen + 1
		if limit and seen > limit then return n, true end
		local rec = store.line(e)
		if not (rec and rec.nameLock) then
			local f = naming.factsOf(e)
			if f then
				local name = naming.nameFor(e, f, s, lang, { plan = plan })
				if name and name ~= "" and name ~= facts.name(e) then n = n + 1 end
			end
		end
	end
	return n, false
end

return naming
