--- One step back: what the last rename of all lines changed, so the player can take it back. The step stays in
-- the save (store.data().undo) until the next rename:
--   { settings (before the rename; nil when another game changed them since), started (had the player saved
--     before?), n (lines), lines = { [lineKey] = {
--       rec (the line's record before, false when it had none), role (its role after),
--       was, now (its name before and after; now is nil when it kept its name),
--       color = { was, now } (hex), v = { [vehicle] = { n = { was, now } (name), c = { was, now } (paint) } } } } }
-- The game's own reset of a vehicle's paint is the color -1; a vehicle whose cars had different colors can't get
-- them back, because the game paints a whole vehicle.
local MOD = "kesso247_line_name_studio"
local log = require(MOD .. "::/line_name_studio/log.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local roles = require(MOD .. "::/line_name_studio/roles.lua")
local settings = require(MOD .. "::/line_name_studio/settings.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")

local undo = {}

function undo.help()
	return i18n.tr("Gives lines and vehicles the names, colors, roles and numbers from before, and brings the old settings back. The settings you undo stay in this window as unsaved changes. Lines you built, renamed or locked since then stay as they are.")
end

local step, before = nil, nil -- the step being recorded, and everything as it was when it began

--- Everything as it is now. Taken before new settings are saved.
function undo.capture()
	local d = store.data()
	return { settings = settings.copy(d.settings), started = d.started == true, lines = settings.copy(d.lines) }
end

--- A rename of all lines begins. was: undo.capture() from before it (default: now).
function undo.begin(was)
	before = was or undo.capture()
	step = { settings = before.settings, started = before.started, n = 0, lines = {} }
end

--- Runs fn, which names one line, and notes what it changes in the game.
function undo.record(entity, fn)
	if step == nil then return fn() end
	local key = store.key(entity)
	local old = before.lines[key]
	local entry = { rec = old or false, was = facts.name(entity) }
	local touched = false
	facts.onWrite = function(kind, e, value, now)
		touched = true
		if e == entity then
			if kind == "name" then entry.now = value else entry.color = { was = now, now = value } end
		else
			entry.v = entry.v or {}
			local v = entry.v[store.key(e)] or {}
			entry.v[store.key(e)] = v
			if kind == "name" then v.n = { was = now, now = value } else v.c = { was = facts.paintOf(e), now = value } end
		end
	end
	local ok, result = pcall(fn)
	facts.onWrite = nil
	local rec = store.line(entity) or {}
	entry.role = rec.role
	old = old or {}
	for _i, k in ipairs({ "role", "t", "n", "g", "guessed" }) do if rec[k] ~= old[k] then touched = true end end
	if touched then
		step.lines[key] = entry
		step.n = step.n + 1
		store.data().undo = step -- from now on the step before this one is gone
		store.touch()
	end
	if not ok then error(result, 0) end
	return result
end

--- Did the last rename leave a step of its own?
undo.fresh = false

--- The rename is done. One that changed nothing leaves the step before it.
function undo.finish()
	if step and step.n == 0 and not settings.same(step.settings, store.settings()) then
		store.data().undo = step
		store.touch()
	end
	undo.fresh = store.data().undo == step
	step, before = nil, nil
end

--- Can the last rename be undone? Returns the number of lines it changed, or nil.
function undo.available()
	local u = store.data().undo
	return u and u.n or nil
end

-- { was, now } when the two differ, else nil
local function pair(was, now)
	if was == now then return nil end
	return { was = was, now = now }
end

--- What the last rename changed, for a list, sorted by the lines' new names: { { entity, name (now), was (the name before),
-- renamed, role = { was, now }, color = { was, now }, vehicles = { { entity, name, was, renamed, color } } } }.
-- A part that did not change is nil. Colors are hex; a vehicle's can also be "none" (no paint of its own),
-- or was = nil when its cars had different colors. Lines where only a number behind the scenes changed are left out.
function undo.changes()
	local u = store.data().undo
	local out = {}
	for key, entry in pairs(u and u.lines or {}) do
		local vehicles = {}
		for vkey, v in pairs(entry.v or {}) do
			local e = tonumber(vkey) or vkey
			local renamed = v.n and pair(v.n.was, v.n.now) ~= nil or false
			local color = v.c and pair(v.c.was, v.c.now) or nil
			if renamed or color then
				local name = v.n and v.n.now or facts.name(e)
				vehicles[#vehicles + 1] = { entity = e, name = name, was = v.n and v.n.was or name, renamed = renamed, color = color }
			end
		end
		table.sort(vehicles, function(a, b)
			local x, y = tostring(a.name), tostring(b.name)
			if x ~= y then return x < y end
			return tostring(a.entity) < tostring(b.entity)
		end)
		local item = {
			entity = tonumber(key) or key,
			name = entry.now or entry.was, was = entry.was,
			renamed = entry.now ~= nil and entry.now ~= entry.was,
			role = pair(entry.rec and entry.rec.role or nil, entry.role),
			color = entry.color and pair(entry.color.was, entry.color.now) or nil,
			vehicles = vehicles,
		}
		if item.renamed or item.role or item.color or #vehicles > 0 then out[#out + 1] = item end
	end
	table.sort(out, function(a, b)
		local x, y = tostring(a.name), tostring(b.name)
		if x ~= y then return x < y end
		return tostring(a.entity) < tostring(b.entity)
	end)
	return out
end

--- Puts the settings back and returns the lines to give back (undo.restore), and the settings that were undone
-- (nil when they did not change).
function undo.start()
	local u = store.data().undo
	if u == nil then return {}, nil end
	local undone = nil
	if u.settings and not settings.same(u.settings, store.settings()) then undone = settings.copy(store.settings()) end
	store.restoreSettings(u.settings or store.settings(), u.started)
	u.settings = nil
	local list = {}
	for key in pairs(u.lines) do list[#list + 1] = tonumber(key) or key end
	table.sort(list, function(a, b) return tostring(a) < tostring(b) end)
	return list, undone
end

local function currentHex(entity)
	local r, g, b = facts.color(entity)
	return r and roles.hex(r, g, b) or nil
end

local function paint(entity, hex)
	if hex == "none" then facts.setColor(entity, -1, -1, -1); return end
	local r, g, b = roles.rgb(hex)
	if r then facts.setColor(entity, r, g, b) end
end

-- Has something still the value the rename gave it (or, for a moment, the one before)?
local function untouched(now, pair) return now ~= nil and (now == pair.now or now == pair.was) end

--- The mod gave a vehicle another name after the rename (it was replaced): Undo still gives it the one from before.
function undo.vehicleRenamed(line, vehicle, from, to)
	local u = store.data().undo
	local entry = u and u.lines[store.key(line)]
	local v = entry and entry.v and entry.v[store.key(vehicle)]
	if v and v.n and untouched(from, v.n) then v.n.now = to; store.touch() end
end

local function restoreVehicles(entry, colors)
	for key, v in pairs(entry.v or {}) do
		local e = tonumber(key) or key
		if v.n and v.n.was and untouched(facts.name(e), v.n) then facts.setName(e, v.n.was) end
		if colors and v.c and v.c.was and untouched(facts.paintOf(e), v.c) then paint(e, v.c.was) end
	end
end

--- Gives one line back what the rename changed. A line that was renamed, locked or given another role since then
-- stays as it is. Returns true when its name went back.
function undo.restore(entity)
	local u = store.data().undo
	local key = store.key(entity)
	local entry = u and u.lines[key]
	if entry == nil then return false end
	u.lines[key] = nil
	store.touch()
	local now, rec = facts.name(entity), store.line(entity) or {}
	local old = entry.rec or {}
	if now == nil then return false end -- the line is gone
	if not untouched(now, { was = entry.was, now = entry.now }) or rec.role ~= entry.role or (rec.nameLock and not old.nameLock) then return false end

	local back = settings.copy(old)
	-- what the player set since, and what the vehicles are, is not part of the rename
	for _i, k in ipairs({ "nameLock", "colorLock", "nick", "load", "ran" }) do back[k] = rec[k] end
	back.planned = nil
	if old.role == nil and store.started() then
		-- the mod had not named this line yet: without a role it would name it again at once
		for _i, k in ipairs({ "role", "guessed", "t", "n", "g", "light", "sig", "vsig", "vnum", "vcol" }) do back[k] = rec[k] end
		back.name = entry.was
	end
	if entry.now then
		facts.setName(entity, entry.was)
		if back.name then back.name, back.prev = entry.was, entry.now end -- the game can show the undone name for a moment
	end
	if old.nameLock and not rec.nameLock then back.name, back.prev = rec.name, rec.prev end -- unlocked since: no new lock
	local colors = not (rec.colorLock and not old.colorLock)
	if colors and entry.color and entry.color.was and untouched(currentHex(entity), entry.color) then
		paint(entity, entry.color.was)
		if back.vcol then back.vcol = entry.color.was end
	elseif entry.color then
		back.vcol = rec.vcol
	end
	restoreVehicles(entry, colors)
	-- a line built since then can have the number: this one gets a free one, and the name that goes with it
	local taken = false
	for k, r in pairs(store.data().lines) do
		if k ~= key and back.n and r.n == back.n and r.role == back.role and r.t == back.t and r.g == back.g then taken = true end
	end
	if taken then back.n = nil end
	store.setLine(entity, next(back) and back or nil)
	if taken and entry.now and not back.nameLock then
		require(MOD .. "::/line_name_studio/naming.lua").update(entity, { force = true })
	end
	return entry.now ~= nil
end

--- Every line is back: the step is used up.
function undo.done()
	store.data().undo = nil
	store.touch()
	log.info("the last rename was undone")
end

return undo
