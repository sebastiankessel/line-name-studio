--- The one list behind every list on the Roles and names tab, the locked lines and the lines that get another role. A list only says what its items and columns
-- are; the search field, the page buttons, the heads, the two columns and the sizes are made here, so
-- a change here reaches all of them.
local MOD = "kesso247_line_name_studio"
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local text = require(MOD .. "::/line_name_studio/text.lua")

local tr = i18n.tr
local list = {}

-- Rows in one column of a page, so every list fits the window without scrolling: measured in the game,
-- a row with a text field is 40.4 high, and the tab's buttons, the search, the help and the heads take
-- about 136 of the 560.
list.ROWS = 10
-- A text field is this much wider than the width it is given (measured in the game).
local FIELD_EXTRA = 6
local GAP = 20

-- columns ------------------------------------------------------------------------------------------
-- A column: label (its head), space (its width up to the next column; nil for the last one),
-- cell(item, index) and value(item), the text the search looks at (nil: not searched).

--- Any widget.
function list.cell(label, space, cell)
	return { label = label, space = space, cell = cell }
end

--- A text that can't be changed.
function list.text(label, width, value, color)
	return { label = label, space = width, value = value, cell = function(item)
		return ui.text(value(item), color or ui.WHITE, { width = width })
	end }
end

--- A longer text that can't be changed, for the last column: small, on two lines when it has more than
-- maxChars characters. Two small lines are no higher than a text field.
function list.long(label, maxChars, value)
	return { label = label, value = value, cell = function(item) return ui.small(ui.wrap(value(item), maxChars), ui.WHITE) end }
end

local function fieldColumn(label, width, value, field)
	return { label = label, space = width + FIELD_EXTRA + GAP, value = value, cell = function(item, index)
		return ui.hbox({ field(item, index), ui.gap(GAP, 1) })
	end }
end

--- A text field. set(item, value, index).
function list.field(label, width, maxLength, value, set)
	return fieldColumn(label, width, value, function(item, index)
		return ui.field(value(item), function(v) set(item, v, index) end, { width = width, maxLength = maxLength })
	end)
end

--- A text field with a default (ui.ownField). own(item) is the player's own text or nil, default(item)
-- the text without it. set(item, value or nil).
function list.own(label, width, maxLength, own, default, set)
	return fieldColumn(label, width, function(item) return own(item) or default(item) end, function(item)
		return ui.ownField(own(item), default(item), function(v) set(item, v) end, { width = width, maxLength = maxLength })
	end)
end

-- the list -----------------------------------------------------------------------------------------

-- What the search found: { needle, n (items in the list), heads (its columns), hit (by key(item), else by index) }. It stays
-- until the search, the list, its columns or the number of items changes, so a row stays in place while its texts are edited.
local memory = nil

--- Back to the first page without a search, for another list.
function list.reset(st)
	memory = nil
	st.page:set(1)
	st.search:set("")
end

--- Shows the last page of a list that gets its n-th item, without a search that could hide it.
function list.showLast(st, n, columns)
	st.search:set("")
	st.page:set(math.ceil(n / (list.ROWS * (columns or 2))))
end

-- the items the search finds, each with its index in the whole list
local function found(items, columns, needle, key)
	local function id(item, i) return key and key(item) or i end
	local function matches(item)
		for _i, c in ipairs(columns) do
			if c.value and text.key(c.value(item)):find(needle, 1, true) then return true end
		end
		return false
	end
	local heads = {}
	for i, c in ipairs(columns) do heads[i] = c.label end
	heads = table.concat(heads, "|")
	if needle == "" then memory = nil
	elseif memory == nil or memory.needle ~= needle or memory.n ~= #items or memory.heads ~= heads then
		memory = { needle = needle, n = #items, heads = heads, hit = {} }
		for i, item in ipairs(items) do memory.hit[id(item, i)] = matches(item) end
	end
	local out = {}
	for i, item in ipairs(items) do
		if memory == nil or memory.hit[id(item, i)] then out[#out + 1] = { item = item, index = i } end
	end
	return out
end

local function pager(st, page, pages)
	return ui.hbox({
		ui.button("<", function() st.page:set(math.max(1, page - 1)) end, { enabled = page > 1, width = 40 }),
		ui.gap(8, 1),
		ui.text(tr("Page {page} of {pages}", { page = page, pages = pages }), ui.MUTED),
		ui.gap(8, 1),
		ui.button(">", function() st.page:set(math.min(pages, page + 1)) end, { enabled = page < pages, width = 40 }),
	})
end

-- the rows from..to under their heads
local function block(hits, from, to, spec)
	local heads = {}
	for _i, c in ipairs(spec.fields) do heads[#heads + 1] = ui.small(c.label, ui.MUTED, { width = c.space }) end
	local col, last = { ui.hbox(heads), ui.gap(1, 4) }, nil
	for i = from, to do
		local hit = hits[i]
		local group = spec.group and spec.group(hit.item)
		if i > from and group ~= last then col[#col + 1] = ui.gap(1, 10) end
		last = group
		local cells = {}
		for _i, c in ipairs(spec.fields) do cells[#cells + 1] = c.cell(hit.item, hit.index) end
		col[#col + 1] = ui.hbox(cells)
		col[#col + 1] = ui.gap(1, 4)
	end
	return ui.vbox(col)
end

--- A whole list. st: the window's page and search states. spec:
--   items, fields (columns, see above), help (a line under the search),
--   columns (blocks of rows side by side, 2 unless given),
--   key(item) (what tells an item from the others, for lists that sort themselves anew while they are searched),
--   search (false: no search field),
--   group(item) (a gap where it changes), tools (widgets next to the search), foot (widgets below).
function list.render(st, spec)
	local search = spec.search ~= false and st.search:old() or ""
	local needle = text.key(text.trim(search))
	local hits = found(spec.items, spec.fields, needle, spec.key)
	local columns = spec.columns or 2
	local per = list.ROWS * columns
	local pages = math.max(1, math.ceil(#hits / per))
	local page = math.max(1, math.min(pages, st.page:old() or 1))

	local top = {}
	local function add(node)
		if #top > 0 then top[#top + 1] = ui.gap(16, 1) end
		top[#top + 1] = node
	end
	if spec.search ~= false then
		add(ui.field(search, function(v) st.search:set(v); st.page:set(1) end, { width = 260, placeholder = tr("Search"), live = true }))
	end
	for _i, node in ipairs(spec.tools or {}) do add(node) end
	if pages > 1 then add(pager(st, page, pages)) end

	local rows = { ui.hbox(top), ui.gap(1, 4), ui.small(spec.help), ui.gap(1, 8) }
	if #hits > 0 then
		local blocks = {}
		for c = 1, columns do
			local from = (page - 1) * per + (c - 1) * list.ROWS + 1
			if from > #hits then break end
			if c > 1 then blocks[#blocks + 1] = ui.gap(40, 1) end
			blocks[#blocks + 1] = block(hits, from, math.min(#hits, from + list.ROWS - 1), spec)
		end
		rows[#rows + 1] = ui.columns(blocks)
	elseif needle ~= "" then
		rows[#rows + 1] = ui.small(tr("Nothing matches."))
	end
	for _i, node in ipairs(spec.foot or {}) do rows[#rows + 1] = node end
	return ui.vbox(rows)
end

return list
