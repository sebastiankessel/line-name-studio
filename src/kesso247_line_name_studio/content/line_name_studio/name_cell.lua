--- The name in a Line Manager line row: the Direction block's text as an arrow, the full name as a
-- tooltip when it is cut, and a cut name that glides while the mouse is on it.
--
-- A name without an arrow is the game's own TextView until the mouse is on it, so the row keeps its
-- layout; a flat ruler under it tells how wide it is in pixels. The gliding name stands in a ScrollArea
-- exactly that wide. A name with an arrow is several pieces, which a full row would squeeze one by one, so it always has the ScrollArea.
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

local RULER = 32 -- pixels, as !lns-ruler in studio.css.lua; see glide.measure

--- Do other columns share the row (Line Manager Stats)? Then the name gets less room. Set by name_hook.
cell.isNarrow = function() return false end

local function widthOf(ref)
	if ref:hasExpired() then return nil end
	local node = ref:get()
	if node == nil then return nil end
	local w = node:getPosition(1, 0).x - node:getPosition(0, 0).x
	return w > 0 and w or nil
end

local function native(params, ref)
	local p = { meta = { class = params.class }, text = params.name, tooltipWhenClipped = params.name }
	if ref then return builtin.TextView(react.ref(ref), p) end
	return builtin.TextView(p)
end

local function row(children, class)
	return builtin.BoxLayout{ meta = { class = class }, orientation = builtin.type.Orientation.Horizontal, children = children }
end

local function ruler(ref)
	return builtin.Component(react.ref(ref), { meta = { class = "lns-ruler" } })
end

-- the name's pieces, side by side, and the ruler at the end
local function pieces(params, rulerRef)
	local out = {}
	local function add(t)
		if t ~= "" then out[#out + 1] = builtin.TextView{ meta = { class = params.class }, text = t } end
	end
	if params.arrow then
		add((params.arrow.before:gsub("%s+$", "")))
		out[#out + 1] = builtin.ImageView{ meta = { class = "lns-loop" }, path = arrows.ICONS[params.arrow.direction],
			scaling = builtin.type.ImageViewScaling.AutoFit }
		add((params.arrow.after:gsub("^%s+", "")))
	else
		add(params.name)
	end
	out[#out + 1] = ruler(rulerRef)
	return out
end

--- params: name, class, arrow (arrows.locate), rest (pixels: the width of the TextView it replaces,
-- or nil), moving. Its step callback does nothing once the name is measured and the mouse is elsewhere.
cell.View = react.RegisterRecipe("LnsNameView", function(params)
	local viewRef, stripRef, rulerRef = react.useNodeRef(), react.useNodeRef(), react.useNodeRef()
	local size = react.useState(nil) -- glide.measure's answer, with the name it is for
	local offset = react.useState(0)
	local run = react.useRef(nil) -- { name, steps, since }
	react.onStep(function()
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
				if r.steps < 3 then return end
				m = glide.measure(widthOf(viewRef), widthOf(stripRef), widthOf(rulerRef), RULER)
				if m == nil then return end
				if params.rest then m.view, m.distance = params.rest, math.max(0, m.full - params.rest) end
				m.name = params.name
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
	end)
	local ok, node = pcall(function()
		local m = size:old()
		if m and m.name ~= params.name then m = nil end
		local width = params.rest
		if width == nil and m and m.full + 1 < m.view then width = math.ceil(m.full) + 1 end
		local x = m and offset:old() or 0
		local shift = api.gui.StyleSheet.new()
		shift.padding = api.type.Vec4f.new(0, x, 0, -x)
		return row({
			builtin.ScrollArea(react.ref(viewRef), {
				meta = {
					-- a new name gets a new node: a node keeps its old inline width when it gets none
					localKey = "lns:" .. params.name,
					class = "lns-name-view" .. (cell.isNarrow() and ", lns-narrow" or ""),
					styleSheet = width and styleutil.makeStyle{ size = { width, -1 } } or nil,
					tooltip = m and m.distance > 1 and params.name or nil,
				},
				horizontalPolicy = builtin.type.ScrollBarPolicy.Simple,
				verticalPolicy = builtin.type.ScrollBarPolicy.AlwaysOff,
				disableMouseScrolling = true,
				disableGamepadNavigation = true,
				content = builtin.Component(react.ref(stripRef), {
					meta = { styleSheet = shift },
					layout = row(pieces(params, rulerRef), "lns-name-strip"),
				}),
			}),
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
	local rest = react.useRef(nil)
	react.onMouseEvent(function(evt)
		pcall(function()
			local T = api.gui.mouse.Event.Type
			if evt.type == T.Entered then
				local ok, w = pcall(function()
					local wide, ruled = widthOf(textRef), widthOf(rulerRef)
					return wide and ruled and wide / ruled * RULER or nil
				end)
				rest:set(ok and w or nil)
				hovered:set(true)
			elseif evt.type == T.Exited then
				hovered:set(false)
			end
		end)
		return false
	end)
	local ok, node = pcall(function()
		local show = store.settings().manager
		local arrow = show.arrows and arrows.locate(params.entity, params.name) or nil
		local moving = show.scroll and hovered:old()
		if arrow then
			return cell.View{ name = params.name, class = params.class, arrow = arrow, moving = moving }
		end
		if moving and rest:get() then
			return cell.View{ name = params.name, class = params.class, rest = rest:get(), moving = true }
		end
		return builtin.BoxLayout{ meta = { class = "lns-name-rest" }, orientation = builtin.type.Orientation.Vertical,
			children = { native(params, textRef), ruler(rulerRef) } }
	end)
	if not ok then
		log.once("could not set up a name: " .. tostring(node))
		node = native(params)
	end
	return row({ node }, "lns-name")
end)

return cell
