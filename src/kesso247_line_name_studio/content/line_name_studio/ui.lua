--- Small GUI building blocks in TF3's own look, shared by the studio window and the line window
-- panel. What the game does with sizes (from Seb's other mods): a BoxLayout ignores a size, a
-- Component with a styleSheet keeps it, a TextView with a size makes a fixed gap, layouts never shrink
-- below their content, and TextViews don't wrap. Buttons use the game's rounded button art with this
-- mod's own fills and edges (classes "lns-", studio.css.lua): the game's "secondary" button has no
-- fill and a dark edge, so players took it for a label.
local MOD = "kesso247_line_name_studio"
local req = ug_require or require
local builtin = req("::/gui/main/builtin.lua")
local styleutil = req("::/gui/main/styleutil.tl")
local log = require(MOD .. "::/line_name_studio/log.lua")
local roles = require(MOD .. "::/line_name_studio/roles.lua")
local text = require(MOD .. "::/line_name_studio/text.lua")

local ui = {}

-- TF3's window colors (plan: panels #283037, fields #1d2127, edges #343b41, selected #4a5055,
-- buttons #405770) and text colors
local function rgba(hex, a)
	local r, g, b = roles.rgb(hex)
	return { r or 1, g or 1, b or 1, a or 1 }
end
ui.rgba = rgba
ui.PANEL = rgba("283037")
ui.FIELD = rgba("1d2127")
ui.EDGE = rgba("343b41")
ui.SELECTED = rgba("3a6390") -- as !lns-button-on
ui.BLOCK = rgba("434e59") -- as !lns-button
ui.WHITE = rgba("ffffff")
ui.MUTED = rgba("a7b0b8")
ui.DIM = rgba("7d8790")
ui.AMBER = rgba("f0b840")
ui.GREEN = rgba("70d49a")
ui.RED = rgba("ff8a7a")
ui.CLEAR = { 0, 0, 0, 0 }

function ui.style(def)
	local padding = def.padding
	def.padding = nil
	local s = styleutil.makeStyle(def)
	if padding then s.padding = api.type.Vec4f.new(padding[1], padding[2], padding[3], padding[4]) end
	return s
end

--- A TextView. Always passes a styleSheet (a node keeps an old inline one otherwise).
function ui.text(value, color, opts)
	opts = opts or {}
	local s = { color = color or ui.WHITE }
	if opts.width then s.size = { opts.width, -1 }; s.maxSize = { opts.width, -1 } end
	return builtin.TextView{
		text = tostring(value or ""),
		meta = { class = opts.class or "font-scale-body", styleSheet = ui.style(s), tooltip = opts.tooltip },
	}
end

function ui.small(value, color, opts)
	opts = opts or {}
	opts.class = "font-scale-small"
	return ui.text(value, color or ui.MUTED, opts)
end

--- A BoxLayout with one of this mod's alignment classes (studio.css.lua): lns-col, lns-row, lns-top.
function ui.layout(orientation, children, class)
	return builtin.BoxLayout{ orientation = orientation, children = children, meta = { class = class } }
end
--- Items side by side, their middles in line.
function ui.hbox(children) return ui.layout(builtin.type.Orientation.Horizontal, children, "lns-row") end
--- Items stacked, from the top, at the left.
function ui.vbox(children) return ui.layout(builtin.type.Orientation.Vertical, children, "lns-col") end
--- Columns or panels side by side, their tops in line.
function ui.columns(children) return ui.layout(builtin.type.Orientation.Horizontal, children, "lns-top") end

--- A Component around a layout: the only way to give a block a size, a padding, a border or a
-- background. def: size {w, h} (-1 = free), minSize, padding {top, right, bottom, left},
-- backgroundColor, borderColor, borderWidth {t, r, b, l}.
function ui.block(def, child, vertical)
	return ui.blockOf(def, { child }, vertical)
end

--- ui.block with several children (vertical = true stacks them).
function ui.blockOf(def, children, vertical)
	local s = {}
	if def.size then s.size = def.size; s.maxSize = def.size end
	if def.minSize then s.minSize = def.minSize end
	for _i, k in ipairs({ "backgroundColor", "borderColor", "borderWidth", "padding" }) do
		if def[k] then s[k] = def[k] end
	end
	-- For a block with a fixed height that is taller than its content, use ui.scroll: seen in the game,
	-- such a block still puts the content in the middle of its height.
	-- The content starts at the left of the block, whatever the block's size. A block's own
	-- layout always fills the block and shares the spare room out among its items (learned in the
	-- game: short lists floated or spread down the block). So the content sits in a FloatingLayout
	-- child anchored at h = 0, v = 0, at its own size, the way the game anchors its own overlays.
	local box = ui.layout(vertical and builtin.type.Orientation.Vertical or builtin.type.Orientation.Horizontal,
		children, vertical and "lns-col" or "lns-top")
	local ok, layout = pcall(function()
		return builtin.FloatingLayout{ children = {
			builtin.FloatingLayoutChild{ h = 0, v = 0, item = builtin.Component{ layout = box } },
		} }
	end)
	if not ok then layout = box end
	return builtin.Component{ meta = { styleSheet = ui.style(s), tooltip = def.tooltip, class = def.class }, layout = layout }
end

--- A fixed gap.
function ui.gap(w, h)
	local node = builtin.TextView{ text = "", meta = { styleSheet = ui.style{ size = { w, h }, maxSize = { w, h } } } }
	ui.WIDTH_OF[node] = w
	return node
end

local function safe(label, fn)
	return function(...)
		local ok, err = pcall(fn, ...)
		if not ok then log.info("'" .. tostring(label) .. "' failed: " .. tostring(err)) end
	end
end
ui.safe = safe

--- A button is this much wider than the width it is given (measured in the game).
ui.BUTTON_EXTRA = 16

--- A game button. opts: primary (filled blue: chosen, on, or the main action), enabled, tooltip,
-- width, height, padding, class, icon (left of a text label), iconColor.
function ui.button(label, onClick, opts)
	opts = opts or {}
	local meta = { class = opts.class or (opts.primary and "lns-button-on" or "lns-button"), enabled = opts.enabled ~= false, tooltip = opts.tooltip }
	if opts.width or opts.height or opts.padding then
		local size = (opts.width or opts.height) and { opts.width or -1, opts.height or -1 } or nil
		meta.styleSheet = ui.style{ size = size, maxSize = size, padding = opts.padding }
	end
	-- the text has an inline color, which the game's own gray for a disabled button can't override
	local color = opts.color or (opts.enabled == false and ui.DIM or ui.WHITE)
	local content = type(label) == "string" and ui.text(label, color) or label
	if opts.icon then content = ui.hbox({ ui.icon(opts.icon, 16, nil, opts.iconColor or color), ui.gap(4, 1), content }) end
	return builtin.Button{ meta = meta, content = content, onClick = safe(type(label) == "string" and label or "button", onClick) }
end

--- How a lock button looks: a closed amber lock on blue, or an open white one on gray, so the state shows
-- without the words. Options for ui.button. The game squeezes buttons in entity windows, so these bring their own padding.
function ui.lockLook(locked, tooltip)
	return { primary = locked, padding = { 6, 10, 6, 10 }, icon = locked and ui.ICON_LOCK or ui.ICON_UNLOCK,
		iconColor = locked and ui.AMBER or ui.WHITE, tooltip = tooltip }
end

--- Estimated widths of chips and gaps, for wrapping rows by hand (ui.wrapRow).
ui.WIDTH_OF = setmetatable({}, { __mode = "k" })

--- Items in rows no wider than width, broken by the estimated width of each item. Used instead
-- of the game's FlowLayout, which does not always lay itself out again when its items change.
function ui.wrapRow(children, width)
	local rows, cur, used = {}, {}, 0
	local function flush()
		if #cur > 0 then rows[#rows + 1] = ui.hbox(cur); rows[#rows + 1] = ui.gap(1, 4) end
		cur, used = {}, 0
	end
	for _i, c in ipairs(children) do
		local w = ui.WIDTH_OF[c] or 60
		if used > 0 and used + w > width then flush() end
		cur[#cur + 1] = c
		used = used + w
	end
	flush()
	if #rows > 0 then table.remove(rows) end
	return ui.vbox(rows)
end

--- A colored button: role buttons, blocks in the name strip. The fill is the button's own surface, so
-- it has the same rounded shape as ui.button and all of it is the click area. opts: fill (hex or
-- rgba), ink, ring (selected: white edge), check (a check mark before the label), dashed (a separator:
-- no fill until it is selected, a lighter edge), dim, tooltip.
function ui.chip(label, onClick, opts)
	opts = opts or {}
	local fill = opts.fill
	if type(fill) == "string" then fill = rgba(fill) end
	fill = fill or ui.BLOCK
	local ink = opts.ink
	if type(ink) == "string" then ink = rgba(ink) end
	ink = ink or ui.WHITE
	if opts.dim then
		-- white ink: a dark one can't be read on a see-through fill
		fill = { fill[1], fill[2], fill[3], (fill[4] or 1) * 0.4 }
		ink = { 1, 1, 1, 0.7 }
	end
	local content = ui.text(label, ink)
	if opts.check then content = ui.hbox({ ui.icon(ui.ICON_CHECK, 14, nil, ink), ui.gap(3, 1), content }) end
	local node = builtin.Button{
		meta = {
			class = opts.ring and "lns-chip-on" or opts.dim and "lns-chip-dim" or opts.dashed and "lns-chip-sep" or "lns-chip",
			tooltip = opts.tooltip, enabled = opts.enabled ~= false,
			-- the padding is inline too: the game has its own for buttons in entity windows
			styleSheet = ui.style{ backgroundColor1 = opts.dashed and not opts.ring and ui.CLEAR or fill, padding = { 6, 12, 6, 12 } },
		},
		content = content,
		onClick = safe(label, onClick),
	}
	-- the text, the padding (12 on each side) and some room to spare
	ui.WIDTH_OF[node] = text.width(label) * 7.5 + 32 + (opts.check and 26 or 0)
	return node
end

--- A switch: the game's own check box with its label. (The game's font has no ballot box glyphs.)
function ui.toggle(label, on, onChange, opts)
	opts = opts or {}
	local ok, node = pcall(function()
		return builtin.CheckBox{
			meta = { tooltip = opts.tooltip },
			value = on and 1 or 0,
			label = label,
			onValueChange = safe(label, function(v) onChange(v == 1) end),
		}
	end)
	if ok then return node end
	return ui.button((on and "[x] " or "[  ] ") .. label, function() onChange(not on) end,
		{ class = "lns-flat", tooltip = opts.tooltip, color = on and ui.WHITE or ui.MUTED })
end

--- A row of choice buttons; the chosen one is primary.
function ui.choices(list, value, onPick, opts)
	opts = opts or {}
	local row = {}
	for i, c in ipairs(list) do
		if i > 1 then row[#row + 1] = ui.gap(6, 1) end
		row[#row + 1] = ui.button(c.label, function() onPick(c.value) end,
			{ primary = c.value == value, tooltip = c.tooltip, width = opts.width })
	end
	return ui.hbox(row)
end

function ui.scroll(content, w, h)
	return builtin.ScrollArea{
		meta = { styleSheet = ui.style{ size = { w, h }, maxSize = { w, h } } },
		horizontalPolicy = builtin.type.ScrollBarPolicy.AlwaysOff,
		verticalPolicy = builtin.type.ScrollBarPolicy.AsNeededButAlwaysReserveSpace,
		-- a ScrollArea takes a Component, not a layout; a Component takes a layout
		content = builtin.Component{ layout = ui.vbox({ content }) },
	}
end

-- Text typed in a field that the game has not handed in yet: { value, apply }. Right-click and Esc
-- cancel a field without a value change, sometimes together with the whole window.
local typing = nil

--- Hands in what is being typed. The window calls it before it closes, opens or saves.
function ui.commitTyping()
	local t = typing
	typing = nil
	if t then t.apply(t.value) end
end

--- A text field. opts: width, placeholder, maxLength, tooltip, live (onChange while typing).
-- Leaving it in any way (Enter, a click elsewhere, right-click, Esc) keeps the text.
function ui.field(value, onChange, opts)
	opts = opts or {}
	local apply = safe("field", function(v) if type(v) == "string" then onChange(v) end end)
	local function handler(v)
		typing = nil
		apply(v)
	end
	local size = { opts.width or 160, 32 }
	return builtin.TextInputField{
		meta = { tooltip = opts.tooltip, class = "no-clear-button", styleSheet = ui.style{ size = size } },
		value = tostring(value or ""),
		placeholderText = opts.placeholder or "",
		maxLength = opts.maxLength or 40,
		acceptOnFocusLoss = true,
		resetValueOnCancel = false,
		onValueChange = handler,
		onTyping = opts.live and handler or function(v)
			-- back to the text it started with: nothing to hand in
			typing = v ~= (value or "") and { value = v, apply = apply } or nil
		end,
		onCancel = ui.commitTyping,
	}
end

--- A field for a text of the player's own that has a default: shows the default as real text, so it
-- can be edited. onChange gets nil for an empty text or the default itself.
function ui.ownField(own, default, onChange, opts)
	opts = opts or {}
	default = default or ""
	opts.placeholder = default
	return ui.field(own or default, function(v)
		v = text.trim(v)
		onChange(v ~= "" and v ~= default and v or nil)
	end, opts)
end

--- An image from the game (icons), tinted with color (default: as the game draws it).
function ui.icon(path, size, tooltip, color)
	local ok, node = pcall(function()
		return builtin.ImageView{
			meta = { tooltip = tooltip, styleSheet = ui.style{ size = { size, size }, maxSize = { size, size }, color = color } },
			path = path,
			scaling = builtin.type.ImageViewScaling.AutoFit,
		}
	end)
	if ok then return node end
	return ui.gap(size, size)
end

ui.ICON_PERSON = "::/gui/line_vehicle_mgmt/icons/symbol_person.tga"
ui.ICON_CARGO = "::/gui/line_vehicle_mgmt/icons/symbol_cargo.tga"
ui.ICON_LOCK = "::/gui/builtin/window/icons/lock.tga"
ui.ICON_UNLOCK = "::/gui/menu/icons/symbol_lock_unlocked.tga"
ui.ICON_CHECK = "::/gui/menu/icons/symbol_check.tga"
ui.ICON_PAINT = "::/gui/line_vehicle_mgmt/icons/symbol_paintbucket.tga"

--- The game's line color palette as Vec3f list (for color pickers), or {}.
local palette = nil
function ui.palette()
	if palette then return palette end
	palette = {}
	pcall(function()
		local data = api.gui.genericRep.get(api.gui.genericRep.find("::/gui/line_vehicle_mgmt/line_colors.gres")).data
		for _i, c in ipairs(data) do palette[#palette + 1] = api.type.Vec3f.new(c[1], c[2], c[3]) end
	end)
	return palette
end

--- A color picker button in the game's look. onPick(hex or nil for reset).
function ui.colorPicker(hex, onPick, tooltip, extra)
	local colors = {}
	for _i, c in ipairs(extra or {}) do
		local r, g, b = roles.rgb(c)
		if r then colors[#colors + 1] = api.type.Vec3f.new(r, g, b) end
	end
	for _i, c in ipairs(ui.palette()) do colors[#colors + 1] = c end
	local ok, node = pcall(function()
		return builtin.ColorChooserButton{
			meta = { tooltip = tooltip },
			colors = colors,
			image = ui.ICON_PAINT,
			onValueChange = safe("color", function(c)
				if c == nil or c.x < 0 then onPick(nil) else onPick(roles.hex(c.x, c.y, c.z)) end
			end),
			resetButton = false,
			innerResetButton = true,
		}
	end)
	local swatch = ui.block({ size = { 22, 22 }, backgroundColor = rgba(hex or "888888"), borderColor = ui.EDGE, borderWidth = { 1, 1, 1, 1 } }, ui.text(""))
	if ok then return ui.hbox({ swatch, ui.gap(6, 1), node }) end
	return swatch
end

-- About how many characters of body text fit in a width (Lato at the game's medium font size);
-- small text fits about a sixth more. Used to wrap text, since TextViews don't.
function ui.charsFor(width)
	-- measured in the game: about 46 characters of preview text in 288 points
	return math.floor(width / 6.6)
end

--- A name's pieces (text.diff) as one string, the pieces that go crossed out: each of their
-- characters gets the combining long stroke (U+0336), which the game's font draws over it.
function ui.struck(parts)
	local out = {}
	for _i, p in ipairs(parts) do
		if p.same then out[#out + 1] = p.text
		else
			for _j, ch in ipairs(text.chars(p.text)) do
				out[#out + 1] = ch == " " and ch or (ch .. "\204\182")
			end
		end
	end
	return table.concat(out)
end

--- A name's pieces as text on one or more lines: shared pieces in sameColor, new ones in
-- changedColor. Lines break between pieces at maxChars. The pieces sit edge to edge (lns-tight),
-- so no space shows where the name has none.
function ui.pieceLines(parts, sameColor, changedColor, maxChars, first)
	-- runs of pieces with the same color become one text, so the only joins are where the color
	-- changes: "SH-TM-001 (#01) | " in white, then "1927" in amber
	local lines, runs, len = {}, {}, 0
	local function flush()
		if #runs > 0 then
			local cur = {}
			for _i, r in ipairs(runs) do
				cur[#cur + 1] = ui.text(r.text, r.same and sameColor or changedColor, { class = "font-scale-body, lns-piece" })
			end
			-- the game styles a layout through the component that holds it ("!lns-tight > BoxLayout")
			lines[#lines + 1] = #cur == 1 and cur[1] or builtin.Component{ meta = { class = "lns-tight" },
				layout = builtin.BoxLayout{ orientation = builtin.type.Orientation.Horizontal, children = cur } }
		end
		runs, len = {}, 0
	end
	local function push(t, same)
		local last = runs[#runs]
		if last and last.same == same then last.text = last.text .. t
		else runs[#runs + 1] = { text = t, same = same } end
	end
	if first then push(first, true); len = text.len(first) end
	for _i, p in ipairs(parts) do
		local n = text.len(p.text)
		if len > 0 and len + n > maxChars then flush() end
		push(p.text, p.same and true or false)
		len = len + n
	end
	flush()
	return ui.vbox(lines)
end

--- A number with − and + buttons: "−  3  +".
function ui.stepper(n, onMinus, onPlus, opts)
	opts = opts or {}
	return ui.hbox({
		ui.button("−", onMinus, { enabled = opts.canMinus ~= false, width = 32 }),
		ui.gap(12, 1),
		ui.text(tostring(n)),
		ui.gap(12, 1),
		ui.button("+", onPlus, { enabled = opts.canPlus ~= false, width = 32 }),
	})
end

-- Chinese and Japanese have no spaces: a line can break between any two of their characters, but not
-- after an opening mark or before a closing one. Korean breaks at its spaces.
local OPENING, CLOSING = {}, {}
for _i, ch in ipairs(text.chars("「『（“‘")) do OPENING[ch] = true end
for _i, ch in ipairs(text.chars("」』）”’、。，．：；！？ー々ぁぃぅぇぉっゃゅょァィゥェォッャュョ")) do CLOSING[ch] = true end

local function wrapParts(word)
	local out, cur, after = {}, "", nil
	for _i, ch in ipairs(text.chars(word)) do
		local b = ch:byte(1)
		local free = b >= 0xE3 and b <= 0xE9 or b == 0xEF or OPENING[ch] or CLOSING[ch] or false
		if cur ~= "" and (free or after.free) and not CLOSING[ch] and not OPENING[after.ch] then
			out[#out + 1] = cur
			cur = ""
		end
		cur, after = cur .. ch, { ch = ch, free = free }
	end
	if cur ~= "" then out[#out + 1] = cur end
	return out
end

--- Splits a long text into lines about as wide as width letters (TextViews don't wrap).
function ui.wrap(value, width)
	local lines, line, used = {}, "", 0
	local function put(piece, space)
		local w = text.width(piece)
		if line == "" then line, used = piece, w
		elseif used + space + w <= width then line, used = line .. (" "):rep(space) .. piece, used + space + w
		else lines[#lines + 1] = line; line, used = piece, w end
	end
	for _i, word in ipairs(text.words(value)) do
		local parts = wrapParts(word)
		for i, part in ipairs(parts) do put(part, i == 1 and 1 or 0) end
	end
	if line ~= "" then lines[#lines + 1] = line end
	return table.concat(lines, "\n")
end

return ui
