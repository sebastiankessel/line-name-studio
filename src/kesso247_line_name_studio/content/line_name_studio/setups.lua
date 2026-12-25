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
setups.MODDER = "modder" -- the id of Modder's choice; the id of the others is their file
setups.MODDER_NAME = "Modder's choice" -- English key
setups.NAME = 40 -- the longest name, in characters

local modder = { id = setups.MODDER, fixed = true, v = settings.VERSION, settings = require(MOD .. "::/line_name_studio/modders_choice.lua") }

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

local function cleanName(name) return type(name) == "string" and text.head(text.trim(name), setups.NAME) or "" end

local function readSetup(file)
	local data = read(file)
	if data == nil or type(data.settings) ~= "table" then
		log.once(file .. " is not a setup")
		return nil
	end
	local name = cleanName(data.name)
	return { id = file, name = name ~= "" and name or file:sub(#setups.PREFIX + 1), v = tonumber(data.v) or 1, settings = data.settings }
end

--- Modder's choice, then the player's own setups by name: { id, name (nil: Modder's choice), fixed, v, settings }.
-- Read from the folder each time, so a file the player put there shows.
function setups.list()
	local ok, files = pcall(function() return app.getAllUserdata(setups.DIR) end)
	if not ok then log.once("could not list the setups: " .. tostring(files)) end
	local own = {}
	for _i, file in ipairs(ok and type(files) == "table" and files or {}) do
		file = tostring(file):gsub("%.lua$", "")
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

-- a name or file nobody has yet: base, base 2, base 3 ...
local function free(base, sep, taken)
	local out, n = base, 1
	while taken[text.key(out)] do n = n + 1; out = base .. sep .. n end
	return out
end

--- Keeps settings s as a new setup. modderName: what the list calls Modder's choice. Returns its name, or nil when the
-- name is empty or the game did not write the file.
function setups.saveAs(name, s, modderName)
	name = cleanName(name)
	if name == "" then return nil end
	local names, files = { [text.key(modderName or setups.MODDER_NAME)] = true }, {}
	for _i, setup in ipairs(setups.list()) do
		if not setup.fixed then names[setup.key] = true end
	end
	local ok, all = pcall(function() return app.getAllUserdata(setups.DIR) end)
	-- also the files that are no setups: none is written over
	for _i, file in ipairs(ok and type(all) == "table" and all or {}) do files[text.key((tostring(file):gsub("%.lua$", "")))] = true end
	name = free(name, " ", names)
	local slug = text.key(name):gsub("[^a-z0-9]+", "_"):gsub("^_+", ""):gsub("_+$", "")
	local file = free(setups.PREFIX .. (slug ~= "" and slug or "setup"), "_", files)
	return write(file, pack(name, s)) and name or nil
end

--- Replaces what one of the player's setups holds.
function setups.overwrite(setup, s)
	if setup.fixed then return false end
	return write(setup.id, pack(setup.name, s))
end

--- Gives one of the player's setups another name; its file keeps its own.
function setups.rename(setup, name)
	name = cleanName(name)
	if setup.fixed or name == "" or name == setup.name then return false end
	return write(setup.id, { v = setup.v, name = name, savedAt = tonumber(os.time()) or 0, settings = setup.settings })
end

--- The id of the setup new games start with, or nil.
function setups.default()
	local data = read(setups.DEFAULT_FILE)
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
	local setup = id == setups.MODDER and modder or id:sub(1, #setups.PREFIX) == setups.PREFIX and readSetup(id) or nil
	if setup == nil then return nil end
	local s = setups.apply(settings.defaults(), setup)
	s.auto.shared = false
	return s
end

--- Opens the folder with the files.
function setups.openFolder()
	local ok, err = pcall(function() app.openUserDataSubFolder(setups.DIR) end)
	if not ok then log.once("could not open the folder: " .. tostring(err)) end
	return ok
end

return setups
