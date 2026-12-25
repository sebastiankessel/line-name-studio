--- The work the mod does by itself, a few lines per game step so big saves never stall:
-- the rename queue after Save, new lines ("Name new lines by themselves") and lines whose stops or
-- cargo changed ("Follow stop and cargo changes"), names the player changed (they get
-- a lock), and vehicles that joined or left a line or whose line got another color (while the mod names
-- or colors vehicles). Nothing runs before the first Save.
local MOD = "kesso247_line_name_studio"
local log = require(MOD .. "::/line_name_studio/log.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")
local undo = require(MOD .. "::/line_name_studio/undo.lua")

local auto = {}

auto.QUEUE_PER_STEP = 4 -- lines renamed per step while the queue runs
auto.SCAN_EVERY = 45 -- steps between two scans
auto.SCAN_LINES = 6 -- lines looked at per scan
auto.SCAN_VEHICLES = 60 -- lines whose vehicle list is checked per scan (only a list read each)
auto.SCAN_STOPS = 60 -- lines whose stop list is compared per scan (only a component read each)
auto.SCAN_NAMES = 60 -- lines whose name is compared per scan (only the name read each)
auto.WATCHED = 3 -- lines being built or edited: looked at on every scan
auto.LIST_EVERY = 900 -- steps between two clean-ups of records of removed lines

local state = { queue = {}, queued = 0, done = 0, step = 0, lines = nil, listedAt = -1e9, cursor = 1, vehicleCursor = 1, stopCursor = 1, nameCursor = 1, odd = {}, stops = {}, watched = {}, onDone = nil, skip = {} }

-- Runs job(line) for every line, a few per step. A job returns true when it changed the line's name. done() runs
-- when the queue is empty, then onDone(count).
local function start(what, entities, job, done, onDone)
	state.queue = {}
	for _i, e in ipairs(entities) do state.queue[#state.queue + 1] = e end
	state.what, state.job, state.after = what, job, done
	state.queued, state.done, state.renamed, state.onDone = #state.queue, 0, 0, onDone
	log.info(what .. ": " .. #state.queue .. " line(s)")
	if #state.queue == 0 then done(); store.flush() end
end

--- Renames lines, a few per step. onDone(count) runs when all are done. was: undo.capture() from before the
-- settings changed (default: they didn't). repick: pick every role again too.
function auto.renameAll(entities, onDone, was, repick)
	undo.begin(was)
	facts.begin()
	local ok, plan = pcall(naming.plan, store.settings(), repick)
	facts.finish()
	if not ok then
		log.once("could not work out the numbers of all lines: " .. tostring(plan))
		plan = nil
	end
	start("rename", entities, function(e)
		return undo.record(e, function() return naming.update(e, { force = true, plan = plan, repick = repick }) end) == "renamed"
	end, undo.finish, onDone)
end

--- Takes the last rename back, a few lines per step. Returns the settings that were undone (nil when it changed none).
function auto.undoLast()
	local list, undone = undo.start()
	naming.clearCache()
	start("undo", list, undo.restore, undo.done)
	return undone
end

--- What the queue does, or did last: "rename" or "undo".
function auto.what() return state.what end

--- Progress of the queue: done, total (0, 0 when idle).
function auto.progress()
	if #state.queue == 0 then return 0, 0 end
	return state.done, state.queued
end

--- How many lines got a new name in the last queue.
function auto.renamed() return state.renamed or 0 end

local function try(what, e, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then log.once("could not " .. what .. " line " .. tostring(e) .. ": " .. tostring(err)) end
end

local function runQueue()
	facts.begin()
	local n = 0
	while n < auto.QUEUE_PER_STEP and #state.queue > 0 do
		local e = table.remove(state.queue, 1)
		try(state.what, e, function()
			if state.job(e) then state.renamed = state.renamed + 1 end
		end)
		state.done = state.done + 1
		n = n + 1
	end
	facts.finish()
	if #state.queue == 0 and state.after then state.after() end
	store.flush()
	if #state.queue == 0 then
		log.info(state.what .. ": " .. state.renamed .. " of " .. state.done .. " line(s) got another name")
		local cb = state.onDone
		state.onDone = nil
		if cb then pcall(cb, state.done) end
	end
end

-- Watched lines were just named or edited; the newest is first.
local function watch(e)
	for i, x in ipairs(state.watched) do
		if x == e then table.remove(state.watched, i); break end
	end
	table.insert(state.watched, 1, e)
	state.watched[auto.WATCHED + 1] = nil
end

local function follow(e)
	local rec = store.line(e)
	if rec == nil then return end
	try("follow", e, function()
		local f = naming.read(e)
		if f and facts.signature(f) ~= rec.sig then
			watch(e)
			log.info("line " .. tostring(e) .. " changed: " .. tostring(naming.update(e, { facts = f })))
		end
	end)
end

-- Finds the lines the player is editing now, so they don't wait for their turn in follow. It stops at
-- as many as the watch list holds; the next scan goes on from there, so no edit is lost.
local function findEdited(list)
	local found = 0
	for _k = 1, math.min(auto.SCAN_STOPS, #list) do
		if found == auto.WATCHED then break end
		if state.stopCursor > #list then state.stopCursor = 1 end
		local e = list[state.stopCursor]
		state.stopCursor = state.stopCursor + 1
		local key = facts.stopsKey(e)
		if key then
			-- the first vehicle can tell passengers from freight, and so change the guess
			key = key .. (#(facts.vehicles(e) or {}) > 0 and "|vehicles" or "")
			if state.stops[e] and state.stops[e] ~= key then watch(e); found = found + 1 end
			state.stops[e] = key
		end
	end
end

-- Locks the names the player changed by hand. A name counts when two looks in a row find it: right after
-- the mod renames a line, the game can still show an older name.
local function findRenamed(list)
	for _k = 1, math.min(auto.SCAN_NAMES, #list) do
		if state.nameCursor > #list then state.nameCursor = 1 end
		local e = list[state.nameCursor]
		state.nameCursor = state.nameCursor + 1
		try("check the name of", e, function()
			local current = facts.name(e)
			if naming.noticeRename(e, state.odd[e] ~= current) then
				state.odd[e] = state.odd[e] ~= current and current or nil
			else
				state.odd[e] = nil
			end
		end)
	end
end

-- New lines first (no record yet), then the watched lines, then a few known lines in turn for stop and
-- cargo changes, then vehicles.
local function scan()
	local s = store.settings()
	local vehicles = naming.followsVehicles(s)
	local list = facts.lines()
	if list == nil then return end -- the game could not list the lines this time
	state.lines = list
	if state.step - state.listedAt >= auto.LIST_EVERY then
		state.listedAt = state.step
		store.prune(list)
	end
	if #list == 0 then return end
	facts.begin()
	local ok, err = pcall(function()
		findRenamed(list)
		local budget = auto.SCAN_LINES
		if s.auto.nameNew then
			for _i, e in ipairs(list) do
				if budget == 0 then break end
				-- a line with one stop is still being built: too early for a role and a name
				local rec = store.line(e)
				if (rec == nil or rec.role == nil) and not state.skip[e] and (facts.stopCount(e) or 2) >= 2 then
					budget = budget - 1
					local result = nil
					try("name", e, function() result = naming.update(e) end)
					if result == nil then state.skip[e] = true -- not a line the mod can name
					else watch(e) end -- the player may still be adding stops
				end
			end
		end
		if s.auto.follow then
			findEdited(list)
			local alive = {}
			for _i, e in ipairs(list) do alive[e] = true end
			for _i, e in ipairs({ table.unpack(state.watched) }) do
				if alive[e] then follow(e) end
			end
			for _k = 1, math.min(budget, #list) do
				if state.cursor > #list then state.cursor = 1 end
				local e = list[state.cursor]
				state.cursor = state.cursor + 1
				follow(e)
			end
		end
		if vehicles then
			local changed = 0
			for _k = 1, math.min(auto.SCAN_VEHICLES, #list) do
				if changed == auto.SCAN_LINES then break end
				if state.vehicleCursor > #list then state.vehicleCursor = 1 end
				local e = list[state.vehicleCursor]
				state.vehicleCursor = state.vehicleCursor + 1
				try("name the vehicles of", e, function()
					if naming.followVehicles(e) then changed = changed + 1 end
				end)
			end
		end
	end)
	facts.finish()
	store.flush()
	if not ok then error(err, 0) end
end

--- A new line was just made: look at the line list again on the next scan.
function auto.lineAdded()
	state.listedAt = -1e9
end

--- Called on every game step (from the toolbar button). Never throws.
function auto.tick()
	state.step = state.step + 1
	local ok, err = pcall(function()
		if #state.queue > 0 then
			runQueue()
		elseif state.step % auto.SCAN_EVERY == 0 and store.started() then
			scan()
		end
	end)
	if not ok then log.once("background work failed: " .. tostring(err)) end
end

return auto
