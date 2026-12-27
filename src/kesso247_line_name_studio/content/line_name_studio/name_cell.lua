--- The name in a Line Manager line row: the Direction block's text as an arrow, the full name as a
-- tooltip when it is cut, and a cut name that glides while the mouse is on it.
--
-- Every name starts as the game's own TextView, so the row gives it the room it gives any name. A flat
-- ruler under it tells how wide that is in pixels. The arrow's pieces, or a gliding name, first stand in a
-- ScrollArea of that width, where they are measured. A name that fits then leaves the ScrollArea and takes
-- its own width, so nothing can cut it; only a name that is too long stays in it.
--
-- The room of a row can change later, when another mod shows or hides its columns. Then the plain text is gone
-- and the ScrollArea has a fixed width, so a cut arrow name has a hidden text under it that gets the room the
-- plain name would get (seen in the game: 643, 503 and 643 pixels as the columns changed). A name that fits has
-- none, or it would take more room than it needs: there the squeezed pieces tell.
local MOD = "kesso247_line_name_studio"
local req = ug_require or require
local react = req("::/gui/main/react.lua")
local builtin = req("::/gui/main/builtin.lua")
local styleutil = req("::/gui/main/styleutil.tl")
local log = require(MOD .. "::/line_name_studio/log.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local arrows = require(MOD .. "::/line_name_studio/arrows.lua")
local glide = require(MOD .. "::/line_name_studio/glide.lua")
local looks = require(MOD .. "::/line_name_studio/looks.lua")

local cell = {}

local RULER = 32 -- pixels; see glide.measure
local LONG = 320 -- the same inside the ScrollArea, where it takes no room from the row: long, so it measures better
local ARROW = 17 -- pixels an arrow at the end takes with its margin, as !lns-last in studio.css.lua
local TAIL = 4 -- pixels a long name glides further: a ScrollArea cut the last letter of a name that was
-- measured to fit it exactly (seen in the game)
local SETTLE = 3 -- steps until new pieces have their places
local LOOK = 0.5 -- seconds between two looks at the room of a row
local AGAIN = 12 -- looks until a room that did not hold the name is tried once more

local function widthOf(ref)
	if ref:hasExpired() then return nil end
	local node = ref:get()
	if node == nil then return nil end
	local w = node:getPosition(1, 0).x - node:getPosition(0, 0).x
	return w > 0 and w or nil
end

-- the arrow and its margins are wider than the text they replace (seen in the game with " | CW"): a name with
-- an arrow asks the row for this much more
local MORE = ("\194\160"):rep(8)

local function near(a, b) return math.abs(a - b) <= 1 end

local function native(params, ref, extra)
	local p = { meta = { class = params.class }, text = params.name .. (extra or ""), tooltipWhenClipped = params.name }
	if ref then return builtin.TextView(react.ref(ref), p) end
	return builtin.TextView(p)
end

local function row(children, class)
	return builtin.BoxLayout{ meta = { class = class }, orientation = builtin.type.Orientation.Horizontal, children = children }
end

-- A picture that is never seen. An empty Component keeps no width of its own in the game, and an empty TextView
-- comes out almost 2 pixels wider than its size: long names stopped 5% short of their end (seen in the game).
local function ruler(ref, long)
	local size = { long or RULER, 1 }
	return builtin.ImageView(react.ref(ref), { path = arrows.ICONS.cw, scaling = builtin.type.ImageViewScaling.AutoFit,
		meta = { class = "lns-ruler", styleSheet = styleutil.makeStyle{ size = size, minSize = size, maxSize = size } } })
end

-- the plain name, one pixel high and never seen, for the room the row gives it
local function twin(ref, params)
	local class = (params.class or ""):gsub("[%s,]+$", "")
	return builtin.TextView(react.ref(ref), { meta = { class = class .. (class ~= "" and ", " or "") .. "lns-twin" },
		text = params.name .. MORE })
end

local function icon(direction, class, ref)
	local p = { meta = { class = class or "lns-loop" }, path = arrows.ICONS[direction],
		scaling = builtin.type.ImageViewScaling.AutoFit }
	if ref then return builtin.ImageView(react.ref(ref), p) end
	return builtin.ImageView(p)
end

-- An arrow that ends the name stands next to the moving part, so it shows however long the name is.
local function isLast(arrow) return arrow ~= nil and not arrow.after:find("%S") end

-- The pieces of the name side by side, as functions that take a ref or nil. Without an arrow at its end.
local function pieces(params)
	local out = {}
	local function add(t)
		if t == "" then return end
		out[#out + 1] = function(ref)
			local p = { meta = { class = params.class }, text = t }
			if ref then return builtin.TextView(react.ref(ref), p) end
			return builtin.TextView(p)
		end
	end
	if params.arrow then
		add((params.arrow.before:gsub("%s+$", "")))
		if not isLast(params.arrow) then
			out[#out + 1] = function(ref) return icon(params.arrow.direction, nil, ref) end
		end
		add((params.arrow.after:gsub("^%s+", "")))
	else
		add(params.name)
	end
	return out
end

--- params: name, class, arrow (arrows.locate), rest and raw (the width of the TextView it replaces, in pixels and as
-- the game tells it),
-- moving. No step once the name is measured and the mouse is elsewhere; an arrow name looks at its room on a timer.
cell.View = react.RegisterRecipe("LnsNameView", function(params)
	local viewRef, stripRef, rulerRef = react.useNodeRef(), react.useNodeRef(), react.useNodeRef()
	local twinRef, firstRef, lastRef = react.useNodeRef(), react.useNodeRef(), react.useNodeRef()
	local size = react.useState(nil) -- glide.measure's answer, with the name it is for
	local found = react.useState(nil) -- { name, from, width }: the room seen since, in place of params.rest (from)
	local seen = react.useRef(nil) -- a new room, until a second look finds the same
	local tried = react.useRef(nil) -- { width, looks, again }: a room the name did not get when it took its own width
	local offset = react.useState(0)
	local run = react.useRef(nil) -- { name, steps, since }
	local last = isLast(params.arrow)
	local known = size:old()
	-- measured and at rest: nothing to do on a step until the name, the mouse or the row changes (each draws it again)
	local idle = known ~= nil and known.name == params.name and not params.moving and run:get() ~= nil and run:get().since == nil
		and offset:old() == 0
	local f = found:old()
	local rest = f and f.name == params.name and f.from == params.rest and f.width
		or known and known.name == params.name and params.raw / known.unit or params.rest
	local space = last and math.max(1, rest - ARROW) or rest -- for the part that moves
	-- from the room of now, so a new room needs no new measuring
	local function distanceOf(m) return m.full > space + 0.5 and m.full - space + TAIL or 0 end
	local function look()
		local ok, err = pcall(function()
			local m = size:old()
			if m == nil or m.name ~= params.name then return end
			-- only nodes that are shown now: for others the game can answer with the width of another node
			local now, t = nil, tried:get()
			if distanceOf(m) == 0 then
				local ending = (last or #pieces(params) > 1) and lastRef or firstRef
				if firstRef:hasExpired() or ending:hasExpired() then return end
				local a, b = firstRef:get(), ending:get()
				if a == nil or b == nil then return end
				local w = (b:getPosition(1, 0).x - a:getPosition(0, 0).x) / m.unit
				if w > 0 and w < m.full + (last and ARROW or 0) - 2 then now = w end
			else
				local wide, ruled = widthOf(twinRef), widthOf(rulerRef)
				if not (wide and ruled) then return end
				local w = wide / ruled * LONG
				if t and near(w, t.width) then
					t.looks = t.looks + 1
					if t.looks >= AGAIN and not t.again then
						t.again = true
						now = w
					end
				else
					if t then tried:set(nil) end
					if not near(w, rest) then now = w end
				end
			end
			local before = seen:get()
			if now and t and t.again and distanceOf(m) > 0 and near(now, t.width) then before = now end -- looked at long enough
			if now == nil or before == nil or not near(before, now) then
				-- one look can come while the row is being laid out
				seen:set(now)
				return
			end
			seen:set(nil)
			if distanceOf(m) == 0 then
				tried:set({ width = rest, looks = 0, again = t ~= nil and t.again and near(t.width, rest) })
			end
			found:set({ name = params.name, from = params.rest, width = now })
		end)
		if not ok then log.once("could not look at the room of a name: " .. tostring(err)) end
	end
	if params.arrow then react.onStepTimer(function() looks.add(look) end, LOOK) end
	if not idle then react.onStep(function()
		local ok, err = pcall(function()
			local r = run:get()
			if r == nil or r.name ~= params.name then
				r = { name = params.name, steps = 0 }
			end
			local m = size:old()
			if m == nil or m.name ~= params.name then
				-- the first steps can come before the new pieces have their places
				r.steps = r.steps + 1
				run:set(r)
				if r.steps < SETTLE then return end
				m = glide.measure(widthOf(viewRef), widthOf(stripRef), widthOf(rulerRef), LONG)
				if m == nil then return end
				m.name = params.name
				if distanceOf(m) > 1 then
					log.once(string.format("long names move: %.0f px of room, the first one needs %.0f and is drawn %.0f wide",
						space, m.full, m.view))
				end
				size:set(m)
			end
			local x = 0
			if params.moving then
				local now = api.util.getApplicationTime()
				if r.since == nil then
					r.since = now
					run:set(r)
				end
				x = glide.offset(now - r.since, distanceOf(m))
			elseif r.since then
				r.since = nil
				run:set(r)
			end
			if x ~= offset:old() then offset:set(x) end
		end)
		if not ok then log.once("could not move a name: " .. tostring(err)) end
	end) end
	local ok, node = pcall(function()
		local m = size:old()
		if m and m.name ~= params.name then m = nil end
		local parts = pieces(params)
		if m and distanceOf(m) == 0 then
			if last then parts[#parts + 1] = function(ref) return icon(params.arrow.direction, "lns-last", ref) end end
			local out = {}
			for i, make in ipairs(parts) do
				out[i] = make(params.arrow and (i == 1 and firstRef or i == #parts and lastRef) or nil)
			end
			return row(out, "lns-name")
		end
		local strip = {}
		for i, make in ipairs(parts) do strip[i] = make() end
		strip[#strip + 1] = ruler(rulerRef, LONG)
		local x = m and math.min(offset:old(), distanceOf(m)) or 0
		local shift = api.gui.StyleSheet.new()
		shift.padding = api.type.Vec4f.new(0, x, 0, -x)
		local shown = row({
			builtin.ScrollArea(react.ref(viewRef), {
				meta = {
					-- a new name gets a new node: a node keeps its old inline width when it gets none
					localKey = "lns:" .. params.name,
					class = "lns-name-view",
					styleSheet = styleutil.makeStyle{ size = { space, -1 }, maxSize = { space, -1 } },
					tooltip = m and params.name or nil,
				},
				horizontalPolicy = builtin.type.ScrollBarPolicy.AsNeeded,
				verticalPolicy = builtin.type.ScrollBarPolicy.AlwaysOff,
				disableMouseScrolling = true,
				disableGamepadNavigation = true,
				content = builtin.Component(react.ref(stripRef), {
					meta = { styleSheet = shift },
					layout = row(strip, "lns-name-strip"),
				}),
			}),
			last and icon(params.arrow.direction, "lns-last") or nil,
		}, "lns-name")
		if not params.arrow then return shown end
		return builtin.BoxLayout{ meta = { class = "lns-name-rest" }, orientation = builtin.type.Orientation.Vertical,
			children = { shown, twin(twinRef, params) } }
	end)
	if ok then return node end
	log.once("could not draw a name: " .. tostring(node))
	return row({ native(params) }, "lns-name")
end)

--- params: entity, name, class (the game's own classes for this text).
cell.Name = react.RegisterRecipe("LnsLineName", function(params)
	local hovered = react.useState(false)
	local textRef, rulerRef = react.useNodeRef(), react.useNodeRef()
	local rest = react.useState(nil) -- { name, width, raw, looks }: the room this name has, measured on the plain text
	local steps = react.useRef(nil)
	local looks = react.useState(store.looks) -- the Line Manager switches this name was drawn with
	local plain = false -- does this drawing have the plain text?
	local drawn = store.looks -- what is measured belongs to these switches, not to ones changed since
	local function measure()
		local wide, ruled = widthOf(textRef), widthOf(rulerRef)
		if wide and ruled then return wide / ruled * RULER, wide end
	end
	local function room()
		local r = rest:old()
		-- room measured for the look before does not count: an arrow needs more
		return r and r.name == params.name and r.looks == store.looks and r or nil
	end
	-- Every row of the Line Manager has one of these, so nothing here runs on each frame unless it has to: the
	-- switches are looked at twice a second, and only an arrow that waits for its room gets a step.
	react.onStepTimer(function()
		if looks:old() ~= store.looks then looks:set(store.looks) end
	end, 0.5)
	local okArrow, arrow = pcall(function()
		return store.settings().manager.arrows and arrows.locate(params.entity, params.name) or nil
	end)
	if not okArrow then
		log.once("could not look for an arrow: " .. tostring(arrow))
		arrow = nil
	end
	if arrow and not room() then react.onStep(function()
		local ok, err = pcall(function()
			if room() or drawn ~= store.looks then return end -- the timer draws it again
			local s = steps:get()
			if s == nil or s.name ~= params.name or s.looks ~= drawn then s = { name = params.name, looks = drawn, n = 0 } end
			if s.n > 120 then return end
			s.n = s.n + 1
			steps:set(s)
			if s.n < SETTLE then return end
			local w, raw = measure()
			if w then rest:set({ name = params.name, width = w, raw = raw, looks = drawn })
			elseif s.n == 120 then log.once("could not measure a name; names stay as the game draws them") end
		end)
		if not ok then log.once("could not measure a name: " .. tostring(err)) end
	end) end
	react.onMouseEvent(function(evt)
		pcall(function()
			local T = api.gui.mouse.Event.Type
			if evt.type == T.Entered then
				-- the row can have changed since: measure again while the plain text is there (cell.View looks for itself)
				local ok, w, raw = pcall(function() if plain then return measure() end end)
				if ok and w then rest:set({ name = params.name, width = w, raw = raw, looks = drawn }) end
				hovered:set(true)
			elseif evt.type == T.Exited then
				hovered:set(false)
			end
		end)
		return false
	end)
	local ok, node = pcall(function()
		local moving = store.settings().manager.scroll and hovered:old()
		if (arrow or moving) and room() then
			return cell.View{ name = params.name, class = params.class, arrow = arrow, rest = room().width,
				raw = room().raw, moving = moving }
		end
		plain = true
		-- what an arrow name does not need of MORE goes back once its pieces are measured
		return builtin.BoxLayout{ meta = { class = "lns-name-rest" }, orientation = builtin.type.Orientation.Vertical,
			children = { native(params, textRef, arrow and MORE or nil), ruler(rulerRef) } }
	end)
	if not ok then
		log.once("could not set up a name: " .. tostring(node))
		node = native(params)
	end
	return row({ node }, "lns-name")
end)

return cell
