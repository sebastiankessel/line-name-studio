--- What the mod keeps: in the save (api.gui.game.getGuiSaveData) the settings and one record per
-- line; in the TF3 userdata folder (app.saveUserdata, mod_presets/<modid>) the settings every
-- game shares.
--
-- Save data: { v = 1, started = true once the player pressed Save, settings = {...},
--   lines = { [lineKey] = { role, guessed (the mod guessed the role: the sig it guessed from), t (type
--   code), n (number), g (the town the number counts in, nil: the whole map), nick (nickname), nameLock, colorLock, name (last name the mod wrote), prev (the name before it),
--   sig (stops and cargo when last named), vsig (its vehicles when they were last named), vnum (their numbers, in the order of vsig), vcol (the
--   line color they were last painted in, with Follow the line), planned (the Auto-Rename dialog asked for name; true until the line has it), load (what its vehicles are for:
--   pax, freight or both), ran (what its vehicles are: a type code),
--   light (was it light rail when it was named; nil: named before 2.1, which did not look) } }, sharedAt,
--   draft = settings the player saved without renaming (nil when there are none). Only the window reads
--   them: lines, new ones too, keep following settings until Save and rename.
--   undo = what the last rename of all lines changed (undo.lua) }
local MOD = "kesso247_line_name_studio"
local log = require(MOD .. "::/line_name_studio/log.lua")
local settings = require(MOD .. "::/line_name_studio/settings.lua")
local blocks = require(MOD .. "::/line_name_studio/blocks.lua")
local numbering = require(MOD .. "::/line_name_studio/numbering.lua")
local setups = require(MOD .. "::/line_name_studio/setups.lua")

local store = {}

store.SHARED_DIR = "mod_presets"
store.SHARED_FILE = MOD

local data = nil
local dirty = false

-- true when this game is new to the mod and started with the setup the player chose for new games. Not saved.
store.chosen = false

--- What the games with "Same settings in every game" share: { v, savedAt, settings }, or nil.
function store.others()
	if not setups.hasFile(store.SHARED_FILE) then return nil end -- reading a missing file writes an error to the game's log
	local ok, shared = pcall(function() return app.loadUserdata(store.SHARED_DIR, store.SHARED_FILE) end)
	if not ok or type(shared) ~= "table" or type(shared.settings) ~= "table" then return nil end
	return pcall(settings.adopt, settings.defaults(), shared.settings, tonumber(shared.v) or 1) and shared or nil
end

local function fresh()
	return { v = 1, started = false, settings = settings.normalize(nil), lines = {}, sharedAt = 0 }
end

--- The save data, read once per game session.
function store.data()
	if data then return data end
	local ok, stored = pcall(api.gui.game.getGuiSaveData, MOD)
	store.readFailed = not ok -- then the records below are not the save's: nothing may be written unasked
	if not ok then log.once("could not read the save data: " .. tostring(stored)) end
	if ok and type(stored) == "table" and stored.v then
		data = stored
		data.settings = settings.normalize(data.settings)
		data.draft = type(data.draft) == "table" and settings.normalize(data.draft) or nil
		data.lines = type(data.lines) == "table" and data.lines or {}
		data.sharedAt = tonumber(data.sharedAt) or 0
		if type(data.undo) == "table" and type(data.undo.lines) == "table" then
			data.undo.n = tonumber(data.undo.n) or 0
			data.undo.settings = data.undo.settings and settings.normalize(data.undo.settings) or nil
		else data.undo = nil end
	else
		data = fresh()
		local start = ok and setups.start()
		store.chosen = start and true or false
		-- without a setup for new games, a new game starts with the mod's defaults (Seb, 2026-12-27). It then keeps its
		-- settings to itself when other games share theirs, or its first Save would replace them.
		if ok and not start and store.others() then data.settings.auto.shared = false end
		if start then
			data.settings = start
			log.info("this game starts with the setup chosen for new games")
		end
	end
	store.adoptShared()
	return data
end

--- Writes the save data back (the game keeps it in the save file when the player saves).
function store.write()
	if data == nil then return false end
	local ok, err = pcall(api.gui.game.setGuiSaveData, MOD, data)
	if not ok then
		log.once("could not write the save data: " .. tostring(err))
		return false
	end
	dirty = false
	return true
end

--- Marks the data changed; store.flush() writes it (once per batch).
-- bumped on every change to the records, so views know when to count again
store.version = 0
function store.touch() dirty = true; store.version = store.version + 1 end
function store.flush() if dirty then store.write() end end

function store.settings() return store.data().settings end
function store.started() return store.data().started == true end

function store.key(entity) return tostring(entity) end

--- The record of a line (nil when the mod never saw it).
function store.line(entity) return store.data().lines[store.key(entity)] end

-- numbers given to lines that have no record yet (previews, the Auto-Rename dialog), so two such
-- lines in one group never get the same number. Not saved; a record replaces its entry.
local pending = {}

function store.setLine(entity, rec)
	local key = store.key(entity)
	store.data().lines[key] = rec
	pending[key] = nil
	store.touch()
end

--- Forgets lines that are gone (bulldozed or deleted).
-- An empty or missing list while records exist is a failed read, not "every line is gone": keep all.
function store.prune(alive)
	if alive == nil or (#alive == 0 and next(store.data().lines) ~= nil) then return 0 end
	local keep = {}
	for _i, e in ipairs(alive) do keep[store.key(e)] = true end
	for key in pairs(pending) do
		if not keep[key] then pending[key] = nil end
	end
	local removed = 0
	for key in pairs(store.data().lines) do
		if not keep[key] then store.data().lines[key] = nil; removed = removed + 1 end
	end
	local u = store.data().undo
	for key in pairs(u and u.lines or {}) do if not keep[key] then u.lines[key] = nil end end
	if removed > 0 then store.touch() end
	return removed
end

--- Does a record's number stand in a role, type and town? A locked name keeps showing its number, so that one stays
-- its own when the way of counting changes.
function store.holds(rec, role, typeCode, town)
	return rec ~= nil and rec.n ~= nil and rec.role == role and rec.t == typeCode and (rec.g == town or rec.nameLock == true)
end

--- The number a line gets in its role and type (and town, when they count in each town): the one it has if nobody
-- else in the group has it, else the smallest free one.
function store.numberFor(entity, role, typeCode, town)
	local key = store.key(entity)
	local rec = store.data().lines[key] or {}
	local group = numbering.group(role, typeCode, town)
	local used = {}
	for k, r in pairs(store.data().lines) do
		if k ~= key and r.n and numbering.group(r.role, r.t, r.g) == group then used[r.n] = true end
	end
	for k, p in pairs(pending) do
		if k ~= key and store.data().lines[k] == nil and p.group == group then used[p.n] = true end
	end
	if store.holds(rec, role, typeCode, town) and not used[rec.n] then return rec.n end
	local mine = pending[key]
	if store.data().lines[key] == nil and mine and mine.group == group and not used[mine.n] then return mine.n end
	local n = numbering.nextFree(used)
	if store.data().lines[key] == nil then pending[key] = { group = group, n = n } end
	return n
end

-- bumped when the Line Manager switches change, so the names there draw anew (name_cell.lua)
store.looks = 0
-- bumped by setSwitch, so an open window takes the switch (studio.lua)
store.switches = 0
-- studio.lua: function(section, key, on) that puts a switch into the edits no save button has taken yet
store.onSwitch = nil

-- With "Same settings in every game" on, the settings go to the shared file too.
local function share(d)
	if d.settings.auto.shared then
		local now = tonumber(os.time()) or 0
		local ok, err = pcall(function()
			app.saveUserdata(store.SHARED_DIR, store.SHARED_FILE, { v = settings.VERSION, savedAt = now, settings = settings.shared(d.settings) })
		end)
		if ok then
			d.sharedAt = now
			log.info("settings shared with every game")
		else
			log.once("could not share the settings: " .. tostring(err))
		end
	end
end

--- Saves new settings.
function store.saveSettings(s)
	local d = store.data()
	d.settings = settings.normalize(s)
	d.draft = nil
	d.started = true
	store.looks = store.looks + 1
	share(d)
	store.write()
end

--- Puts settings from before a rename back (undo.lua). The settings saved without renaming stay.
function store.restoreSettings(s, started)
	local d = store.data()
	d.settings = settings.normalize(s)
	d.started = started == true
	store.looks = store.looks + 1
	share(d) -- also after the first save: it had shared the settings that are undone now
	store.write()
end

-- One switch in the shared file; the rest of the file stays as the last Save wrote it. Turning sharing on takes the
-- file as seen: neither side replaces the other until the next Save, here or in another game.
local function shareSwitch(d, section, key, on)
	local turnedOn = section == "auto" and key == "shared"
	if turnedOn and not on or not d.settings.auto.shared then return end
	local ok, err = pcall(function()
		local file = app.loadUserdata(store.SHARED_DIR, store.SHARED_FILE)
		if type(file) ~= "table" or type(file.settings) ~= "table" then return end
		local at = tonumber(file.savedAt) or 0
		if turnedOn then
			d.sharedAt = math.max(at, d.sharedAt or 0)
			return
		end
		if type(file.settings[section]) ~= "table" then file.settings[section] = {} end
		file.settings[section][key] = on
		file.savedAt = math.max(tonumber(os.time()) or 0, at + 1)
		app.saveUserdata(store.SHARED_DIR, store.SHARED_FILE, file)
		if (d.sharedAt or 0) >= at then d.sharedAt = file.savedAt end
	end)
	if not ok then log.once("could not share a switch: " .. tostring(err)) end
end

-- studio.lua: function(fn) that makes a change in the edits no save button has taken yet
store.onEdit = nil

--- Adds a block, with a separator before it, at the end of the pattern a role uses. For the line window, so it
-- takes effect at once: in the settings in use and in the edits not applied yet.
function store.addBlock(roleKey, kind, id)
	local d = store.data()
	if store.readFailed then return end
	local function add(s)
		local p = settings.patternFor(s, roleKey, kind)
		if blocks.has(p, id) then return end
		p[#p + 1] = { b = "sep", text = " | " }
		p[#p + 1] = blocks.new(id)
	end
	add(d.settings)
	if d.draft then add(d.draft) end
	if d.undo and d.undo.settings then add(d.undo.settings) end
	if store.onEdit then store.onEdit(add) end
	if d.started then share(d) end
	store.write()
end

--- Sets one switch of the Options tab at once, from K247 Control Panel. Everything else stays: the edits not
-- applied yet get the same switch, and a game without a first Save still has none.
function store.setSwitch(section, key, on)
	local d = store.data()
	if store.readFailed then return end -- writing now would replace what the save has
	if type(on) ~= "boolean" or type(d.settings[section]) ~= "table" or type(d.settings[section][key]) ~= "boolean" then return end
	d.settings[section][key] = on
	if d.draft then
		d.draft[section][key] = on
		if settings.same(d.draft, d.settings) then d.draft = nil end
	end
	if d.undo and d.undo.settings then d.undo.settings[section][key] = on end -- undoing a rename is not about switches
	if store.onSwitch then store.onSwitch(section, key, on) end
	store.switches = store.switches + 1
	if section == "manager" then store.looks = store.looks + 1 end
	if d.started then shareSwitch(d, section, key, on) end
	store.write()
end

--- The settings saved without renaming, or nil.
function store.draft() return store.data().draft end

--- Keeps settings in the save without using them (nil, or the settings in use, forgets them).
-- Returns false when the game did not take them.
function store.saveDraft(s)
	local d = store.data()
	local before = d.draft
	d.draft = s and settings.normalize(s) or nil
	if d.draft and settings.same(d.draft, d.settings) then d.draft = nil end
	if store.write() then return true end
	d.draft = before
	return false
end

-- { colors = true when the colors differ } when this save, already named by the mod, took settings another
-- game changed: its lines do not match them yet. welcome.lua tells the player. Not saved.
store.changed = nil

--- Takes the shared settings when they are newer than this game's (once, when the data loads).
function store.adoptShared()
	local d = data
	if d == nil or not d.settings.auto.shared then return false end
	local ok, shared = pcall(function() return app.loadUserdata(store.SHARED_DIR, store.SHARED_FILE) end)
	if not ok or type(shared) ~= "table" or type(shared.settings) ~= "table" then return false end
	local at = tonumber(shared.savedAt) or 0
	if at <= (d.sharedAt or 0) then return false end
	local old = d.settings
	d.settings = settings.adopt(old, shared.settings, tonumber(shared.v) or 1)
	if d.started and not settings.same(old, d.settings) then
		store.changed = { colors = not settings.same(old.colors, d.settings.colors) }
	end
	-- a draft takes the newer shared fields too, except those the player changed in it
	if d.draft then
		for _i, k in ipairs(settings.SHARED) do
			if settings.same(d.draft[k], old[k]) then d.draft[k] = settings.copy(d.settings[k]) end
		end
		d.draft = settings.normalize(d.draft) -- a rule can point to an own role that is gone now
	end
	if d.undo then d.undo.settings = nil end -- the settings of the other game stay when the last rename is undone
	d.sharedAt = at
	store.touch()
	log.info("took the settings shared by your other games")
	return true
end

-- studio.lua: function(drop) that says whether the window has edits no save button has taken yet; drop: forgets them
store.onBegin = nil

--- Would startWith and startShared drop changes the player made?
function store.hasEdits() return store.draft() ~= nil or store.onBegin ~= nil and store.onBegin(false) end

-- other settings for a game that has not named a line yet: an open window shows them
local function begin(s)
	local d = store.data()
	if store.onBegin then store.onBegin(true) end
	d.settings, d.draft = settings.normalize(s), nil
	store.looks = store.looks + 1
	store.switches = store.switches + 1
	return store.write()
end

--- Starts this game with a setup (welcome.lua). Only before the first Save; no line changes. Returns whether it did.
function store.startWith(setup)
	if store.readFailed or store.started() then return false end
	return begin(setups.apply(store.settings(), setup))
end

--- Starts this game with the settings the other games share, and shares its own from now on. As startWith.
function store.startShared()
	if store.readFailed or store.started() then return false end
	local d, shared = store.data(), store.others()
	if shared == nil then return false end
	local s = settings.adopt(d.settings, shared.settings, tonumber(shared.v) or 1)
	s.auto.shared = true
	d.sharedAt = tonumber(shared.savedAt) or 0
	return begin(s)
end

--- For the specs: forget what was read.
function store.reset() data = nil; store.chosen = false; store.changed = nil; dirty = false; pending = {} end

return store
