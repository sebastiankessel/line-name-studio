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
auto.LOOK_STEPS = 30 -- of them, the steps that look at names, stops and vehicles; the ones after it list, name and follow lines
auto.SCAN_LINES = 6 -- lines looked at per scan
auto.SCAN_VEHICLES = 15 -- lines whose vehicles are checked per scan (a list, a color and a few vehicles each)
auto.SCAN_STOPS = 30 -- lines whose stop list is compared per scan (only a component read each)
auto.SCAN_NAMES = 30 -- lines whose name is compared per scan (only the name read each)
auto.WATCHED = 3 -- lines being built or edited: looked at on every scan
auto.LIST_EVERY = 900 -- steps between two clean-ups of records of removed lines

local state = { queue = {}, queued = 0, done = 0, step = 0, scan = nil, list = {}, left = {}, listedAt = -1e9, cursor = 1, vehicleCursor = 1, stopCursor = 1, nameCursor = 1, odd = {}, stops = {}, watched = {}, onDone = nil, skip = {} }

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

-- Names a line again when its stops or cargo changed. Returns true while it needs another step.
local function follow(e, job)
	local rec = store.line(e)
	if rec == nil then return end
	local more = false
	try("follow", e, function()
		-- a line with many vehicles takes several steps
		job.census = facts.census(e, job.census, facts.VEHICLES_PER_STEP)
		if not job.census.done then more = true; return end
		-- only what a change shows in; the towns, industries and hubs are read when there is one
		local seen = naming.outline(e, job.census)
		if seen and naming.signature(seen, rec) ~= rec.sig then
			watch(e)
			log.info("line " .. tostring(e) .. " changed: " .. tostring(naming.update(e)))
		end
	end)
	return more
end

-- Runs look(line) for the next lines in turn, at most n; cursor: the field of state that says where it is.
-- Stops when look returns true; when its second value is true too, the next call begins with the same line.
local function inTurn(list, cursor, n, look)
	for _k = 1, n do
		if state[cursor] > #list then state[cursor] = 1 end
		local e = list[state[cursor]]
		state[cursor] = state[cursor] + 1
		-- the list is from the last scan: a line can be gone by now
		if facts.exists(e) then
			local stop, again = look(e)
			if again then state[cursor] = state[cursor] - 1 end
			if stop or again then return end
		end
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
			if naming.noticeRename(e, state.odd[e] ~= current, current) then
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
	-- a line with many new vehicles goes on in the next step, so it holds up the others less
	if state.again then n = math.max(n, 1); state.again = false end
	inTurn(list, "vehicleCursor", n, function(e)
		local changed, again = false, false
		try("name the vehicles of", e, function() changed, again = naming.followVehicles(e) end)
		if changed then scan.vehicles = scan.vehicles + 1 end
		state.again = again
		return changed, again
	end)
end

local function nameNew(e)
	if (facts.stopCount(e) or 2) < 2 then return end -- a stop was removed since: it is being built again
	local result = nil
	try("name", e, function() result = naming.update(e) end)
	if result == nil then state.skip[e] = true -- not a line the mod can name
	else watch(e) end -- the player may still be adding stops
end

-- Finds lines to name: new ones (no record yet), at most as many as a scan may do. Looks through a part of the list per
-- step. Returns true when it is through.
local function findNew(now, list)
	if not store.settings().auto.nameNew then return true end
	local from = now.looked or 0
	local to = math.min(from + facts.listShare(#list), #list)
	for i = from + 1, to do
		if #now.jobs == auto.SCAN_LINES then return true end
		local e = list[i]
		-- a line with one stop is still being built: too early for a role and a name
		local rec = store.line(e)
		if (rec == nil or rec.role == nil) and not state.skip[e] and (facts.stopCount(e) or 2) >= 2 then
			now.jobs[#now.jobs + 1] = { run = nameNew, line = e }
		end
	end
	now.looked = to
	return to >= #list
end

-- Adds the lines to follow after the new ones: the watched lines, what the last scan had no time for, then a few known
-- lines in turn for stop and cargo changes. Those are inTurn: they can wait for the next scan.
local function addFollows(now, list)
	local left = state.left
	state.left = {}
	if not store.settings().auto.follow then return end
	local budget, has = auto.SCAN_LINES - #now.jobs, {}
	local function add(job)
		if has[job.line] then return end
		has[job.line] = true
		now.jobs[#now.jobs + 1] = job
	end
	for _i, e in ipairs(state.watched) do add({ run = follow, line = e }) end
	for _i, job in ipairs(left) do
		if budget > 0 then budget = budget - 1; add(job) else state.left[#state.left + 1] = job end
	end
	inTurn(list, "cursor", math.min(budget, #list), function(e) add({ run = follow, line = e, inTurn = true }) end)
end

-- The parts of a scan after the looks, one step each: list the lines, clean up now and then, find the new ones, and
-- then name or follow one line per step. The list is this fresh, so a line built during the scan is named in it.
local function listLines(now)
	local part, done = facts.linesStep(now.part)
	now.part = part
	-- nil: the game could not list the lines this time; the last list goes on
	if part and not done then return end
	if part then state.list = part.lines end
	now.listed = true
	now.prune = part ~= nil and state.step - state.listedAt >= auto.LIST_EVERY
end

local function doJob(now)
	local job = now.jobs[now.next]
	if job == nil then return end
	local more = facts.exists(job.line) and job.run(job.line, job)
	if not more then now.next = now.next + 1 end
	store.flush() -- a name just sent must not be in the save without its record
end

-- One step of a scan. The first LOOK_STEPS look at some of the lines (cheap reads), the rest are the parts above. The
-- scan over all steps does as much as its limits above say. New and watched lines are always done before the next scan
-- begins, also when that takes more steps than SCAN_EVERY.
local function scan()
	local now = state.scan
	if now == nil then
		-- no list yet: nothing to look at, so the scan begins with listing the lines
		now = { at = #state.list == 0 and auto.LOOK_STEPS or 0, edited = 0, vehicles = 0, jobs = {}, next = 1 }
		state.scan = now
	end
	now.at = now.at + 1
	local list, look = state.list, now.at
	if look <= auto.LOOK_STEPS then
		if #list == 0 then return end
		-- this step's share of limit lines
		local function share(limit)
			local n = math.min(limit, #list)
			return math.floor(n * look / auto.LOOK_STEPS) - math.floor(n * (look - 1) / auto.LOOK_STEPS)
		end
		findRenamed(list, share(auto.SCAN_NAMES))
		if store.settings().auto.follow then findEdited(list, share(auto.SCAN_STOPS)) end
		if naming.followsVehicles(store.settings()) then followVehicles(list, share(auto.SCAN_VEHICLES)) end
		return
	end
	if now.at >= auto.SCAN_EVERY then
		-- on an error below the next step begins a new scan
		state.scan = nil
	end
	if not now.listed then listLines(now)
	elseif now.prune then
		now.prune = false
		state.listedAt = state.step
		store.prune(list)
	elseif not now.found then
		if findNew(now, list) then now.found = true; addFollows(now, list) end
	else doJob(now) end
	if now.at < auto.SCAN_EVERY then return end
	local job = now.jobs[now.next]
	if not now.found or (job and not job.inTurn) then state.scan = now; return end
	for i = now.next, #now.jobs do table.insert(state.left, i - now.next + 1, now.jobs[i]) end
	store.flush()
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
