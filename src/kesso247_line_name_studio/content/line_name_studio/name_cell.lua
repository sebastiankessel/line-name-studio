--- The name in a Line Manager line row: the Direction block's text as an arrow, the full name as a
-- tooltip when it is cut, and a cut name that glides while the mouse is on it.
--
-- Every name starts as the game's own TextView, so the row gives it the room it gives any name. A flat
-- ruler under it tells how wide that is in pixels. The arrow's pieces, or a gliding name, first stand in a
-- ScrollArea of that width, where they are measured. A name that fits then leaves the ScrollArea and takes
-- its own width, so nothing can cut it; only a name that is too long stays in it.
local MOD = "kesso247_line_name_studio"
local req = ug_require or require
local react = req("::/gui/main/react.lua")
local builtin = req("::/gui/main/builtin.lua")
local styleutil = req("::/gui/main/styleutil.tl")
local log = require(MOD .. "::/line_name_studio/log.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local arrows = require(MOD .. "::/line_name_studio/arrows.lua")
local glide = require(MOD .. "::/line_name_studio/glide.lua")

local cell = {}

local RULER = 32 -- pixels; see glide.measure
local ARROW = 17 -- pixels an arrow at the end takes with its margin, as !lns-last in studio.css.lua
local TAIL = 4 -- pixels a long name glides further: a ScrollArea cut the last letter of a name that was
-- measured to fit it exactly (seen in the game)
local SETTLE = 3 -- steps until new pieces have their places

local function widthOf(ref)
	if ref:hasExpired() then return nil end
	local node = ref:get()
	if node == nil then return nil end
	local w = node:getPosition(1, 0).x - node:getPosition(0, 0).x
	return w > 0 and w or nil
end

local function native(params, ref, extra)
	local p = { meta = { class = params.class }, text = params.name .. (extra or ""), tooltipWhenClipped = params.name }
	if ref then return builtin.TextView(react.ref(ref), p) end
	return builtin.TextView(p)
end

local function row(children, class)
	return builtin.BoxLayout{ meta = { class = class }, orientation = builtin.type.Orientation.Horizontal, children = children }
end

-- A TextView with a size, like ui.gap: an empty Component keeps no width of its own in the game, and
-- then nothing can be measured.
local function ruler(ref)
	return builtin.TextView(react.ref(ref), { text = "", meta = { class = "lns-ruler",
		styleSheet = styleutil.makeStyle{ size = { RULER, 1 }, minSize = { RULER, 1 }, maxSize = { RULER, 1 } } } })
end

local function icon(direction, class)
	return builtin.ImageView{ meta = { class = class or "lns-loop" }, path = arrows.ICONS[direction],
		scaling = builtin.type.ImageViewScaling.AutoFit }
end

-- An arrow that ends the name stands next to the moving part, so it shows however long the name is.
local function isLast(arrow) return arrow ~= nil and not arrow.after:find("%S") end

-- the pieces of the name without an arrow at its end, side by side, and the ruler (when there is a ref for it)
local function pieces(params, rulerRef)
	local out = {}
	local function add(t)
		if t ~= "" then out[#out + 1] = builtin.TextView{ meta = { class = params.class }, text = t } end
	end
	if params.arrow then
		add((params.arrow.before:gsub("%s+$", "")))
		if not isLast(params.arrow) then out[#out + 1] = icon(params.arrow.direction) end
		add((params.arrow.after:gsub("^%s+", "")))
	else
		add(params.name)
	end
	if rulerRef then out[#out + 1] = ruler(rulerRef) end
	return out
end

--- params: name, class, arrow (arrows.locate), rest (pixels: the width of the TextView it replaces),
-- moving. Its step callback does nothing once the name is measured and the mouse is elsewhere.
cell.View = react.RegisterRecipe("LnsNameView", function(params)
	local viewRef, stripRef, rulerRef = react.useNodeRef(), react.useNodeRef(), react.useNodeRef()
	local size = react.useState(nil) -- glide.measure's answer, with the name it is for
	local offset = react.useState(0)
	local run = react.useRef(nil) -- { name, steps, since }
	local last = isLast(params.arrow)
	local known = size:old()
	-- measured and at rest: nothing to do on a step until the name, the mouse or the row changes (each draws it again)
	local idle = known ~= nil and known.name == params.name and not params.moving and run:get() ~= nil and run:get().since == nil
		and offset:old() == 0
	local space = last and math.max(1, params.rest - ARROW) or params.rest -- for the part that moves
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
				m = glide.measure(widthOf(viewRef), widthOf(stripRef), widthOf(rulerRef), RULER)
				if m == nil then return end
				m.view, m.distance = space, m.full > space and m.full - space + TAIL or 0
				m.name = params.name
				if m.distance > 1 then
					log.once(string.format("long names move: %.0f px of room, the first one needs %.0f", m.view, m.full))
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
				x = glide.offset(now - r.since, m.distance)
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
		local ending = last and icon(params.arrow.direction, "lns-last") or nil
		if m and m.distance == 0 then
			local out = pieces(params)
			out[#out + 1] = ending
			return row(out, "lns-name")
		end
		local x = m and offset:old() or 0
		local shift = api.gui.StyleSheet.new()
		shift.padding = api.type.Vec4f.new(0, x, 0, -x)
		return row({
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
					layout = row(pieces(params, rulerRef), "lns-name-strip"),
				}),
			}),
			ending,
		}, "lns-name")
	end)
	if ok then return node end
	log.once("could not draw a name: " .. tostring(node))
	return row({ native(params) }, "lns-name")
end)

--- params: entity, name, class (the game's own classes for this text).
cell.Name = react.RegisterRecipe("LnsLineName", function(params)
	local hovered = react.useState(false)
	local textRef, rulerRef = react.useNodeRef(), react.useNodeRef()
	local rest = react.useState(nil) -- { name, width, looks }: the room this name has, measured on the plain text
	local steps = react.useRef(nil)
	local looks = react.useState(store.looks) -- the Line Manager switches this name was drawn with
	local drawn = store.looks -- what is measured belongs to these switches, not to ones changed since
	local function measure()
		local wide, ruled = widthOf(textRef), widthOf(rulerRef)
		return wide and ruled and wide / ruled * RULER or nil
	end
	local function room()
		local r = rest:old()
		-- room measured for the look before does not count: an arrow needs more
		return r and r.name == params.name and r.looks == store.looks and r.width or nil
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
			local w = measure()
			if w then rest:set({ name = params.name, width = w, looks = drawn })
			elseif s.n == 120 then log.once("could not measure a name; names stay as the game draws them") end
		end)
		if not ok then log.once("could not measure a name: " .. tostring(err)) end
	end) end
	react.onMouseEvent(function(evt)
		pcall(function()
			local T = api.gui.mouse.Event.Type
			if evt.type == T.Entered then
				-- the row can have changed since: measure again while the plain text is there
				local ok, w = pcall(measure)
				if ok and w then rest:set({ name = params.name, width = w, looks = drawn }) end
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
			return cell.View{ name = params.name, class = params.class, arrow = arrow, rest = room(), moving = moving }
		end
		-- the arrow and its margins are wider than the text they replace (seen in the game with " | CW"):
		-- ask the row for more; what the name does not need goes back once its pieces are measured
		return builtin.BoxLayout{ meta = { class = "lns-name-rest" }, orientation = builtin.type.Orientation.Vertical,
			children = { native(params, textRef, arrow and ("\194\160"):rep(8) or nil), ruler(rulerRef) } }
	end)
	if not ok then
		log.once("could not set up a name: " .. tostring(node))
		node = native(params)
	end
	return row({ node }, "lns-name")
end)

return cell
