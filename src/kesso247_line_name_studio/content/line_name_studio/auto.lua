--- The work the mod does by itself, spread so that no game step (one frame) has much of it and big saves never
-- stall: the rename queue after Save, new lines ("Name new lines by themselves") and lines whose stops or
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
auto.QUEUE_FRESH = 15 -- steps of the queue that share one reading of the towns, industries and hubs (facts.begin)
auto.SCAN_EVERY = 45 -- steps one scan takes: its work is spread over them (see scan)
auto.LOOK_STEPS = 30 -- of them, the steps that look at names, stops and vehicles; the ones after it name and follow lines
auto.SCAN_LINES = 6 -- lines looked at per scan
auto.SCAN_VEHICLES = 30 -- lines whose vehicles are checked per scan (a list, a color and a few vehicles each)
auto.SCAN_STOPS = 60 -- lines whose stop list is compared per scan (only a component read each)
auto.SCAN_NAMES = 60 -- lines whose name is compared per scan (only the name read each)
auto.WATCHED = 3 -- lines being built or edited: looked at on every scan
auto.LIST_EVERY = 900 -- steps between two clean-ups of records of removed lines

local state = { queue = {}, queued = 0, done = 0, step = 0, scan = nil, listedAt = -1e9, cursor = 1, vehicleCursor = 1, stopCursor = 1, nameCursor = 1, odd = {}, stops = {}, watched = {}, onDone = nil, skip = {} }

-- Runs job(line) for every line, a few per step. A job returns true when it changed the line's name. done() runs
-- when the queue is empty, then onDone(count).
local function start(what, entities, job, done, onDone)
	state.queue = {}
	for _i, e in ipairs(entities) do state.queue[#state.queue + 1] = e end
	state.what, state.job, state.after = what, job, done
	state.batch = 0
	state.scan = nil -- a scan that was under way starts over after the queue
	state.queued, state.done, state.renamed, state.onDone = #state.queue, 0, 0, onDone
	log.info(what .. ": " .. #state.queue .. " line(s)")
	if #state.queue == 0 then
		facts.finish()
		done()
		store.flush()
	end
end

--- Renames lines, a few per step. onDone(count) runs when all are done. was: undo.capture() from before the
-- settings changed (default: they didn't). repick: the new roles of some lines (naming.update).
function auto.renameAll(entities, onDone, was, repick)
	undo.begin(was)
	facts.begin() -- the batch stays open for the queue (runQueue)
	local ok, plan = pcall(naming.plan, store.settings(), repick)
	facts.rest()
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
	facts.begin()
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
	facts.rest() -- a window can have read a line in this batch since the last step
	state.batch = (state.batch or 0) + 1
	-- a station the player builds meanwhile must not stay unknown
	if state.batch > auto.QUEUE_FRESH then state.batch = 1; facts.begin() end
	local n = 0
	while n < auto.QUEUE_PER_STEP and #state.queue > 0 do
		local e = table.remove(state.queue, 1)
		try(state.what, e, function()
			if state.job(e) then state.renamed = state.renamed + 1 end
		end)
		state.done = state.done + 1
		n = n + 1
	end
	facts.rest()
	if #state.queue == 0 then facts.finish() end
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
		-- only what a change shows in; the towns, industries and hubs are read when there is one
		local seen = naming.outline(e)
		if seen and naming.signature(seen, rec) ~= rec.sig then
			watch(e)
			log.info("line " .. tostring(e) .. " changed: " .. tostring(naming.update(e)))
		end
	end)
end

-- Runs look(line) for the next lines in turn, at most n; cursor: the field of state that says where it is.
-- Stops when look returns true.
local function inTurn(list, cursor, n, look)
	for _k = 1, n do
		if state[cursor] > #list then state[cursor] = 1 end
		local e = list[state[cursor]]
		state[cursor] = state[cursor] + 1
		-- the list is from the start of the scan: a line can be gone by now
		if facts.exists(e) and look(e) then return end
	end
end

-- Finds the lines the player is editing now, so they don't wait for their turn in follow. A scan stops at
-- as many as the watch list holds; the next one goes on from there, so no edit is lost.
local function findEdited(list, n)
	local scan = state.scan
	if scan.edited == auto.WATCHED then return end
	inTurn(list, "stopCursor", n, function(e)
		local key = facts.stopsKey(e)
		if key == nil then return false end
		-- the first vehicle can tell passengers from freight, and so change the guess
		key = key .. (facts.hasVehicles(e) and "|vehicles" or "")
		if state.stops[e] and state.stops[e] ~= key then watch(e); scan.edited = scan.edited + 1 end
		state.stops[e] = key
		return scan.edited == auto.WATCHED
	end)
end

-- Locks the names the player changed by hand. A name counts when two looks in a row find it: right after
-- the mod renames a line, the game can still show an older name.
local function findRenamed(list, n)
	inTurn(list, "nameCursor", n, function(e)
		try("check the name of", e, function()
			local current = facts.name(e)
			if naming.noticeRename(e, state.odd[e] ~= current) then
				state.odd[e] = state.odd[e] ~= current and current or nil
			else
				state.odd[e] = nil
			end
		end)
	end)
end

-- Vehicles that joined or left a line, or whose line got another color. At most one line's vehicles are named per step.
local function followVehicles(list, n)
	local scan = state.scan
	if scan.vehicles == auto.SCAN_LINES then return end
	inTurn(list, "vehicleCursor", n, function(e)
		local changed = false
		try("name the vehicles of", e, function() changed = naming.followVehicles(e) end)
		if changed then scan.vehicles = scan.vehicles + 1 end
		return changed
	end)
end

local function nameNew(e)
	if (facts.stopCount(e) or 2) < 2 then return end -- a stop was removed since: it is being built again
	local result = nil
	try("name", e, function() result = naming.update(e) end)
	if result == nil then state.skip[e] = true -- not a line the mod can name
	else watch(e) end -- the player may still be adding stops
end

-- The lines a scan names or follows, one per step: new lines first (no record yet), then the watched lines, then a
-- few known lines in turn for stop and cargo changes.
local function lineJobs(list)
	local s = store.settings()
	local jobs, budget = {}, auto.SCAN_LINES
	if s.auto.nameNew then
		for _i, e in ipairs(list) do
			if budget == 0 then break end
			-- a line with one stop is still being built: too early for a role and a name
			local rec = store.line(e)
			if (rec == nil or rec.role == nil) and not state.skip[e] and (facts.stopCount(e) or 2) >= 2 then
				budget = budget - 1
				jobs[#jobs + 1] = { run = nameNew, line = e }
			end
		end
	end
	if s.auto.follow then
		local alive = {}
		for _i, e in ipairs(list) do alive[e] = true end
		for _i, e in ipairs(state.watched) do
			if alive[e] then jobs[#jobs + 1] = { run = follow, line = e } end
		end
		inTurn(list, "cursor", math.min(budget, #list), function(e) jobs[#jobs + 1] = { run = follow, line = e } end)
	end
	return jobs
end

-- One step of a scan. The first lists the lines, the next LOOK_STEPS look at some of them (cheap reads), and the
-- rest name or follow one line each. The scan over all steps does as much as its limits above say.
local function scan()
	local now = state.scan
	if now == nil then
		local list = facts.lines()
		-- nil: the game could not list the lines this time; the next scan asks again
		state.scan = { at = 1, list = list or {}, edited = 0, vehicles = 0 }
		if list and state.step - state.listedAt >= auto.LIST_EVERY then
			state.listedAt = state.step
			store.prune(list)
		end
		return
	end
	now.at = now.at + 1
	local last = now.at >= auto.SCAN_EVERY
	if last then state.scan = nil end -- the next step begins a new one, also when this one fails
	local list, look = now.list, now.at - 1
	if #list == 0 then return end
	if look <= auto.LOOK_STEPS then
		-- this step's share of limit lines
		local function share(limit)
			local n = math.min(limit, #list)
			return math.floor(n * look / auto.LOOK_STEPS) - math.floor(n * (look - 1) / auto.LOOK_STEPS)
		end
		findRenamed(list, share(auto.SCAN_NAMES))
		if store.settings().auto.follow then findEdited(list, share(auto.SCAN_STOPS)) end
		if naming.followsVehicles(store.settings()) then followVehicles(list, share(auto.SCAN_VEHICLES)) end
	else
		-- listed again: a line built since the scan began does not wait for the next one
		if now.jobs == nil then now.jobs, now.next = lineJobs(facts.lines() or list), 1; return end
		local job = now.jobs[now.next]
		if job then
			now.next = now.next + 1
			if facts.exists(job.line) then job.run(job.line) end
			store.flush() -- a name just sent must not be in the save without its record
		end
	end
	if last then store.flush() end
end

--- A new line was just made: look at the line list again on the next scan.
function auto.lineAdded()
	state.listedAt = -1e9
end

local function work()
	if #state.queue > 0 then
		runQueue()
	elseif store.started() then
		scan()
	end
end

--- Called on every game step (from the toolbar button). Never throws.
function auto.tick()
	state.step = state.step + 1
	local ok, err = pcall(work)
	if not ok then log.once("background work failed: " .. tostring(err)) end
end

return auto
