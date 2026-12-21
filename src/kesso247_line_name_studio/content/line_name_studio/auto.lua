--- The work the mod does by itself, a few lines per game step so big saves never stall:
-- the rename queue after Save, new lines ("Name new lines by themselves") and lines whose stops or
-- cargo changed ("Follow stop and cargo changes"). Nothing runs before the first Save.
local MOD = "kesso247_line_name_studio"
local log = require(MOD .. "::/line_name_studio/log.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")

local auto = {}

auto.QUEUE_PER_STEP = 4 -- lines renamed per step while the queue runs
auto.SCAN_EVERY = 45 -- steps between two scans
auto.SCAN_LINES = 6 -- lines looked at per scan
auto.LIST_EVERY = 900 -- steps between two reads of the line list

local state = { queue = {}, queued = 0, done = 0, step = 0, lines = nil, listedAt = -1e9, cursor = 1, onDone = nil }

--- Renames every line in the queue, a few per step. onDone(count) runs when it is empty.
function auto.renameAll(entities, onDone)
	state.queue = {}
	for _i, e in ipairs(entities) do state.queue[#state.queue + 1] = e end
	state.queued, state.done, state.onDone = #state.queue, 0, onDone
	log.info("renaming " .. #state.queue .. " line(s)")
end

--- Progress of the queue: done, total (0, 0 when idle).
function auto.progress()
	if #state.queue == 0 then return 0, 0 end
	return state.done, state.queued
end

local function runQueue()
	facts.begin()
	local n = 0
	while n < auto.QUEUE_PER_STEP and #state.queue > 0 do
		local e = table.remove(state.queue, 1)
		local ok, err = pcall(naming.update, e, { force = true })
		if not ok then log.once("could not rename line " .. tostring(e) .. ": " .. tostring(err)) end
		state.done = state.done + 1
		n = n + 1
	end
	facts.finish()
	store.flush()
	if #state.queue == 0 then
		log.info("renamed " .. state.done .. " line(s)")
		local cb = state.onDone
		state.onDone = nil
		if cb then pcall(cb, state.done) end
	end
end

local function scan()
	local s = store.settings()
	if not (s.auto.nameNew or s.auto.follow) then return end
	if state.lines == nil or state.step - state.listedAt >= auto.LIST_EVERY then
		state.lines = facts.lines()
		state.listedAt = state.step
		store.prune(state.lines)
	end
	local lines = state.lines
	if #lines == 0 then return end
	facts.begin()
	for _k = 1, math.min(auto.SCAN_LINES, #lines) do
		if state.cursor > #lines then state.cursor = 1 end
		local e = lines[state.cursor]
		state.cursor = state.cursor + 1
		local rec = store.line(e)
		if rec == nil then
			if s.auto.nameNew and facts.isLine(e) then naming.update(e) end
		elseif s.auto.follow then
			local f = facts.line(e)
			if f and facts.signature(f) ~= rec.sig then naming.update(e, { facts = f }) end
		end
	end
	facts.finish()
	store.flush()
end

--- A new line was just made: look at it on the next scan, and read the line list again then.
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
