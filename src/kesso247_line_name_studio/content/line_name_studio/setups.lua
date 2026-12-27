--- Setups: named copies of the settings that every game can load, one file each in the game's mod_presets folder, so
-- a player can also give one to somebody else. Town short names stay in each game (they belong to one map), and so
-- does the switch "Same settings in every game".
local MOD = "kesso247_line_name_studio"
local log = require(MOD .. "::/line_name_studio/log.lua")
local settings = require(MOD .. "::/line_name_studio/settings.lua")
local text = require(MOD .. "::/line_name_studio/text.lua")

local setups = {}

setups.DIR = "mod_presets"
setups.PREFIX = "kesso247_names_" -- of the files; what comes after it is any name
setups.DEFAULT_FILE = MOD .. "_default" -- { default = id or false }: the setup new games start with
setups.MODDER = "modder" -- the id of Kesso's choice; the id of the others is their file
setups.MODDER_NAME = "Kesso's choice" -- English key
--- The mod's own settings, for going back from a setup. Not in the list.
setups.NONE = { id = "none", fixed = true, v = settings.VERSION, settings = {} }
setups.NAME = 40 -- the longest name, in characters

local modder = { id = setups.MODDER, fixed = true, v = settings.VERSION, settings = require(MOD .. "::/line_name_studio/kessos_choice.lua") }

local function read(file)
	local ok, data = pcall(function() return app.loadUserdata(setups.DIR, file) end)
	if ok and type(data) == "table" then return data end
	return nil
end

local function write(file, data)
	local ok, err = pcall(function() app.saveUserdata(setups.DIR, file, data) end)
	if not ok then log.once("could not write " .. file .. ": " .. tostring(err)) end
	return ok
end

local function cleanName(name) return type(name) == "string" and text.trim(text.head(text.trim((name:gsub("%c", " "))), setups.NAME)) or "" end

-- the names of all files in the folder, also those of others, without ".lua"; and false when the game can't list them
local function files()
	local ok, all = pcall(function() return app.getAllUserdata(setups.DIR) end)
	if not ok then log.once("could not list the setups: " .. tostring(all)) end
	local out = {}
	for _i, file in ipairs(ok and type(all) == "table" and all or {}) do out[#out + 1] = (tostring(file):gsub("%.lua$", "")) end
	return out, ok and type(all) == "table"
end

-- the game writes an error to its log when it reads a file that is not there
local function exists(file)
	for _i, f in ipairs(files()) do if f == file then return true end end
	return false
end

local function readSetup(file)
	local data = read(file)
	if data == nil or type(data.settings) ~= "table" then
		log.once(file .. " is not a setup")
		return nil
	end
	-- the file can come from anybody: one the settings can't be read from must not break the window or a new game
	local ok, err = pcall(settings.adopt, settings.defaults(), data.settings, tonumber(data.v) or 1)
	if not ok then
		log.once(file .. " can't be read: " .. tostring(err))
		return nil
	end
	local name = cleanName(data.name)
	return { id = file, name = name ~= "" and name or file:sub(#setups.PREFIX + 1), v = tonumber(data.v) or 1, settings = data.settings }
end

--- The setup that is part of the mod.
function setups.kesso() return modder end

--- Is there a file in the folder? True also when the game can't say.
function setups.hasFile(file)
	local all, known = files()
	if not known then return true end
	for _i, f in ipairs(all) do if f == file then return true end end
	return false
end

--- Kesso's choice, then the player's own setups by name: { id, name (nil: Kesso's choice), fixed, v, settings }.
-- Reads every file, so the Personal Setups tab keeps the list until something changes.
function setups.list()
	local own = {}
	for _i, file in ipairs(files()) do
		local setup = file:sub(1, #setups.PREFIX) == setups.PREFIX and readSetup(file) or nil
		if setup then setup.key = text.key(setup.name); own[#own + 1] = setup end
	end
	table.sort(own, function(a, b)
		if a.key ~= b.key then return a.key < b.key end
		return a.id < b.id
	end)
	table.insert(own, 1, modder)
	return own
end

--- s with everything a setup holds taken from it. What the setup's file lacks gets its default.
function setups.apply(s, setup)
	local base = settings.defaults()
	base.towns = settings.copy(s.towns)
	local out = settings.adopt(base, setup.settings, setup.v)
	out.auto.shared = s.auto.shared
	return out
end

--- Are settings s those of a setup?
function setups.matches(s, setup) return settings.same(setups.apply(s, setup), settings.normalize(s)) end

local function pack(name, s)
	return { v = settings.VERSION, name = name, savedAt = tonumber(os.time()) or 0, settings = settings.shared(s) }
end

-- a name or file nobody has yet: base, base 2, base 3 ... max: its longest length
local function free(base, sep, taken, max)
	local out, n = base, 1
	while taken[text.key(out)] do
		n = n + 1
		local tail = sep .. n
		out = (max and text.trim(text.head(base, max - #tail)) or base) .. tail
	end
	return out
end

local function freeName(name, modderName, but)
	local names = { [text.key(modderName or setups.MODDER_NAME)] = true, [text.key(setups.MODDER_NAME)] = true }
	for _i, setup in ipairs(setups.list()) do
		if not setup.fixed and setup.id ~= but then names[setup.key] = true end
	end
	return free(name, " ", names, setups.NAME)
end

--- A name nobody has yet, to start from: base, base 2 ...
function setups.suggest(base, modderName) return freeName(base, modderName) end

--- Keeps settings s as a new setup. modderName: what the list calls Kesso's choice. Returns its name, or nil when the
-- name is empty or the game did not write the file.
function setups.saveAs(name, s, modderName)
	name = cleanName(name)
	if name == "" then return nil end
	name = freeName(name, modderName)
	-- also the files that are no setups: none is written over
	local taken, all, known = {}, files()
	if not known then return nil end
	for _i, file in ipairs(all) do taken[text.key(file)] = true end
	local slug = text.key(name):gsub("[^a-z0-9]+", "_"):gsub("^_+", ""):gsub("_+$", "")
	local file = free(setups.PREFIX .. (slug ~= "" and slug or "setup"), "_", taken)
	return write(file, pack(name, s)) and name or nil
end

-- a setup as its file is now: a click can come from a window drawn before the last change
local function current(setup) return exists(setup.id) and readSetup(setup.id) or setup end

--- Replaces what one of the player's setups holds.
function setups.overwrite(setup, s)
	if setup.fixed then return false end
	return write(setup.id, pack(current(setup).name, s))
end

--- Gives one of the player's setups another name; its file keeps its own. An empty name changes nothing.
function setups.rename(setup, name, modderName)
	name = cleanName(name)
	if setup.fixed then return false end
	setup = current(setup)
	if name == "" or name == setup.name then return true end
	name = freeName(name, modderName, setup.id)
	return write(setup.id, { v = setup.v, name = name, savedAt = tonumber(os.time()) or 0, settings = setup.settings })
end

--- The id of the setup new games start with, or nil.
function setups.default()
	local data = exists(setups.DEFAULT_FILE) and read(setups.DEFAULT_FILE)
	return data and type(data.default) == "string" and data.default or nil
end

--- Sets it (nil: none).
function setups.setDefault(id) return write(setups.DEFAULT_FILE, { default = id or false }) end

--- Deletes one of the player's setups. Games that use it keep their settings.
function setups.remove(setup)
	if setup.fixed then return false end
	local ok, err = pcall(function() app.removeUserdata(setups.DIR, setup.id) end)
	if not ok then log.once("could not delete " .. setup.id .. ": " .. tostring(err)); return false end
	if setups.default() == setup.id then setups.setDefault(nil) end
	return true
end

--- The settings a game that is new to the mod starts with, or nil when the player chose no setup for that (or its file
-- is gone). Such a game has its own settings from then on: it neither gives them to the others nor takes theirs.
function setups.start()
	local id = setups.default()
	if id == nil then return nil end
	local setup = id == setups.MODDER and modder or id:sub(1, #setups.PREFIX) == setups.PREFIX and exists(id) and readSetup(id) or nil
	if setup == nil then return nil end
	local s = setups.apply(settings.defaults(), setup)
	s.auto.shared = false
	return s
end

return setups
