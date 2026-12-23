--- The Short names tab: Roles (code, visible name and color per game language, next to each role's
-- fixed help text), Types (code and visible name per game language), Towns (from the save, searchable
-- and paged), Words and Cargo. Every text with a default is a ui.ownField, so all of them work alike.
local MOD = "kesso247_line_name_studio"
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local roles = require(MOD .. "::/line_name_studio/roles.lua")
local engine = require(MOD .. "::/line_name_studio/engine.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")
local settings = require(MOD .. "::/line_name_studio/settings.lua")
local text = require(MOD .. "::/line_name_studio/text.lua")

local tr = i18n.tr
local M = {}

M.WIDTH, M.BODY_H = 1260, 560
-- Towns, Words and Cargo stand in two columns. Rows per column, so every list fits the window without
-- scrolling: measured in the game, a row with a text field is 40.4 high, and what sits above the rows
-- takes about 136 (Towns), 110 (Words) and 89 (Cargo) of the 560.
M.COLUMNS = 2
M.TOWN_ROWS, M.WORD_ROWS, M.CARGO_ROWS = 10, 10, 11

local function subTabs(ctx)
	local list = {
		{ value = "roles", label = tr("Roles") }, { value = "types", label = tr("Types") }, { value = "towns", label = tr("Towns") },
		{ value = "words", label = tr("Words") }, { value = "cargo", label = tr("Cargo") },
	}
	return ui.choices(list, ctx.st.shortTab:old(), function(v) ctx.st.shortTab:set(v); ctx.st.page:set(1) end, { width = 110 })
end

-- roles --------------------------------------------------------------------------------------------

local function rolesView(ctx)
	local d, lang = ctx.d, ctx.lang
	local rows = {
		ui.hbox({
			ui.small(tr("Color"), ui.MUTED, { width = 96 }),
			ui.small(tr("Code"), ui.MUTED, { width = 96 }),
			ui.small(tr("Visible name"), ui.MUTED, { width = 216 }),
			ui.small(tr("Help (fixed, also shown in the line window)"), ui.MUTED),
		}),
		ui.gap(1, 4),
	}
	local function set(key, field, value)
		ctx.update(function(x)
			local list = x.roles[lang] or {}
			local e = list[key] or {}
			e[field] = value
			list[key] = next(e) and e or nil
			x.roles[lang] = next(list) and list or nil
		end)
	end
	local lastKind = nil
	for _i, r in ipairs(roles.LIST) do
		if lastKind and r.kind ~= lastKind then rows[#rows + 1] = ui.gap(1, 10) end
		lastKind = r.kind
		local view = naming.role(r.key, d, lang)
		local defaults = roles.view(r.key, lang, nil, tr)
		rows[#rows + 1] = ui.hbox({
			ui.block({ size = { 96, -1 } }, ui.colorPicker(view.color, function(hex) set(r.key, "color", hex) end,
				tr("Color of {role} lines", { role = view.name }), { r.color })),
			ui.ownField(view.code, defaults.code, function(v) set(r.key, "code", v) end, { width = 86, maxLength = 4 }),
			ui.gap(10, 1),
			ui.ownField(view.name, defaults.name, function(v) set(r.key, "name", v) end, { width = 206, maxLength = 24 }),
			ui.gap(10, 1),
			ui.text(view.help, ui.MUTED),
		})
		rows[#rows + 1] = ui.gap(1, 4)
	end
	rows[#rows + 1] = ui.gap(1, 8)
	rows[#rows + 1] = ui.hbox({
		ui.button(tr("Reset to defaults"), function() ctx.update(function(x) x.roles[lang] = nil end) end,
			{ tooltip = tr("Back to the default codes, names and colors for this language.") }),
		ui.gap(12, 1),
		ui.small(tr("Passenger roles first, then freight. Changing a code renames that role's lines.")),
	})
	return ui.vbox(rows)
end

-- types --------------------------------------------------------------------------------------------

local function typesView(ctx)
	local d, lang = ctx.d, ctx.lang
	local function set(code, field, value)
		ctx.update(function(x)
			local list = x.types[lang] or {}
			local e = list[code] or {}
			e[field] = value
			list[code] = next(e) and e or nil
			x.types[lang] = next(list) and list or nil
		end)
	end
	local rows = {
		ui.small(tr("What the Type block writes. Under its options you pick the code or the visible name.")),
		ui.gap(1, 8),
		ui.hbox({
			ui.small(tr("In the game"), ui.MUTED, { width = 200 }),
			ui.small(tr("Code"), ui.MUTED, { width = 160 }),
			ui.small(tr("Visible name"), ui.MUTED),
		}),
		ui.gap(1, 4),
	}
	for _i, t in ipairs(settings.TYPES) do
		local own = d.types[lang] and d.types[lang][t.code] or {}
		rows[#rows + 1] = ui.hbox({
			ui.text(tr(t.name), ui.WHITE, { width = 200 }),
			ui.ownField(own.code, t.code, function(v) set(t.code, "code", v) end, { width = 140, maxLength = 12 }),
			ui.gap(20, 1),
			ui.ownField(own.name, tr(t.name), function(v) set(t.code, "name", v) end, { width = 206, maxLength = 24 }),
		})
		rows[#rows + 1] = ui.gap(1, 4)
	end
	-- each type has its own count, so two types that read the same can give two lines the same name
	local seen, same = {}, false
	for _i, t in ipairs(settings.TYPES) do
		local code, name = settings.typeView(d, t.code, lang, tr)
		if seen["c" .. code] or seen["n" .. name] then same = true end
		seen["c" .. code], seen["n" .. name] = true, true
	end
	if same then
		rows[#rows + 1] = ui.small(tr("Two types have the same code or name, so two lines can get the same name."), ui.AMBER)
	end
	rows[#rows + 1] = ui.gap(1, 8)
	rows[#rows + 1] = ui.button(tr("Reset to defaults"), function() ctx.update(function(x) x.types[lang] = nil end) end,
		{ tooltip = tr("Back to the default codes and names for this language.") })
	return ui.vbox(rows)
end

-- towns --------------------------------------------------------------------------------------------

local townList = nil
function M.clearTowns() townList = nil end

local function pager(ctx, page, pages)
	if pages <= 1 then return ui.gap(1, 1) end
	return ui.hbox({
		ui.button("<", function() ctx.st.page:set(math.max(1, page - 1)) end, { enabled = page > 1, width = 40 }),
		ui.gap(8, 1),
		ui.text(tr("Page {page} of {pages}", { page = page, pages = math.max(1, pages) }), ui.MUTED),
		ui.gap(8, 1),
		ui.button(">", function() ctx.st.page:set(math.min(pages, page + 1)) end, { enabled = page < pages, width = 40 }),
	})
end

-- the page to show of n items, and how many pages there are
local function pageOf(ctx, n, per)
	local pages = math.max(1, math.ceil(n / per))
	return math.max(1, math.min(pages, ctx.st.page:old() or 1)), pages
end

--- The items of one page in columns, filled from the top: each column has its own head (head() makes
-- it, nil for none), and row(item, index in the whole list) makes a row.
local function columns(items, page, rowsPer, head, row)
	local start, cols = (page - 1) * rowsPer * M.COLUMNS, {}
	for c = 1, M.COLUMNS do
		local from = start + (c - 1) * rowsPer + 1
		if from > #items then break end
		local col = {}
		if head then col[1], col[2] = head(), ui.gap(1, 4) end
		for i = from, math.min(#items, from + rowsPer - 1) do
			col[#col + 1] = row(items[i], i)
			col[#col + 1] = ui.gap(1, 4)
		end
		if c > 1 then cols[#cols + 1] = ui.gap(40, 1) end
		cols[#cols + 1] = ui.vbox(col)
	end
	return ui.columns(cols)
end

local function townsView(ctx)
	local d = ctx.d
	townList = townList or facts.towns()
	local needle = text.key(ctx.st.search:old() or "")
	local list = {}
	for _i, t in ipairs(townList) do
		if needle == "" or text.key(t.name):find(needle, 1, true) then list[#list + 1] = t end
	end
	local page, pages = pageOf(ctx, #list, M.TOWN_ROWS * M.COLUMNS)
	local function set(key, field, value)
		ctx.update(function(x)
			local e = x.towns[key] or {}
			e[field] = value
			x.towns[key] = next(e) and e or nil
		end)
	end
	local rows = {
		ui.hbox({
			ui.field(ctx.st.search:old() or "", function(v) ctx.st.search:set(v); ctx.st.page:set(1) end,
				{ width = 260, placeholder = tr("Search towns"), live = true }),
			ui.gap(16, 1),
			ui.small(tr("{n} towns on this map", { n = #townList })),
			ui.gap(16, 1),
			pager(ctx, page, pages),
		}),
		ui.gap(1, 4),
		ui.small(tr("Until you change them, short names follow the Words list and codes are the first letters. Empty a field to go back to that.")),
		ui.gap(1, 8),
	}
	if #list > 0 then
		rows[#rows + 1] = columns(list, page, M.TOWN_ROWS, function()
			return ui.hbox({
				ui.small(tr("In the game"), ui.MUTED, { width = 230 }),
				ui.small(tr("Short name"), ui.MUTED, { width = 236 }),
				ui.small(tr("Code"), ui.MUTED),
			})
		end, function(t)
			local own = d.towns[t.key] or {}
			return ui.hbox({
				ui.text(t.name, ui.WHITE, { width = 230 }),
				ui.ownField(own.short, engine.applyWords(t.name, d.words), function(v) set(t.key, "short", v) end, { width = 210, maxLength = 40 }),
				ui.gap(20, 1),
				ui.ownField(own.code, engine.autoCode(t.name), function(v) set(t.key, "code", v) end, { width = 90, maxLength = 5 }),
			})
		end)
	end
	if #list == 0 then rows[#rows + 1] = ui.small(tr("No town matches.")) end
	return ui.vbox(rows)
end

-- words --------------------------------------------------------------------------------------------

local function wordsView(ctx)
	local d = ctx.d
	local perPage = M.WORD_ROWS * M.COLUMNS
	local page, pages = pageOf(ctx, #d.words, perPage)
	local rows = {
		ui.hbox({
			ui.small(ui.wrap(tr("Whole words that get shorter wherever short names are on: in stop, town and industry names. Station becomes Sta."), 120)),
			ui.gap(16, 1),
			ui.button(tr("+ Add a word"), function()
				ctx.update(function(x) x.words[#x.words + 1] = { from = tr("Word"), to = "" } end)
				ctx.st.page:set(math.ceil((#d.words + 1) / perPage))
			end),
			ui.gap(16, 1),
			pager(ctx, page, pages),
		}),
		ui.gap(1, 8),
	}
	rows[#rows + 1] = columns(d.words, page, M.WORD_ROWS, function()
		return ui.hbox({ ui.small(tr("Word"), ui.MUTED, { width = 256 }), ui.small(tr("Short"), ui.MUTED) })
	end, function(w, i)
		return ui.hbox({
			ui.field(w.from, function(v) ctx.update(function(x) if x.words[i] then x.words[i].from = text.trim(v) end end) end, { width = 230, maxLength = 30 }),
			ui.gap(20, 1),
			ui.field(w.to, function(v) ctx.update(function(x) if x.words[i] then x.words[i].to = text.trim(v) end end) end, { width = 150, maxLength = 12 }),
			ui.gap(10, 1),
			ui.button(tr("Remove"), function() ctx.update(function(x) table.remove(x.words, i) end) end, { width = 90, tooltip = tr("Remove this word") }),
		})
	end)
	return ui.vbox(rows)
end

-- cargo --------------------------------------------------------------------------------------------

local function cargoView(ctx)
	local d = ctx.d
	local all = facts.freightCargos()
	local page, pages = pageOf(ctx, #all, M.CARGO_ROWS * M.COLUMNS)
	local rows = {
		ui.hbox({ ui.small(tr("Short names for goods, used by the Cargo block when its short names are on.")), ui.gap(16, 1), pager(ctx, page, pages) }),
		ui.gap(1, 8),
	}
	rows[#rows + 1] = columns(all, page, M.CARGO_ROWS, nil, function(c)
		return ui.hbox({
			ui.text(c.name, ui.WHITE, { width = 250 }),
			ui.ownField(d.cargo[c.key], c.name, function(v)
				ctx.update(function(x) x.cargo[c.key] = v end)
			end, { width = 230, maxLength = 40 }),
		})
	end)
	return ui.vbox(rows)
end

function M.render(ctx)
	local which = ctx.st.shortTab:old()
	local body
	if which == "towns" then body = townsView(ctx)
	elseif which == "types" then body = typesView(ctx)
	elseif which == "words" then body = wordsView(ctx)
	elseif which == "cargo" then body = cargoView(ctx)
	else body = rolesView(ctx) end
	-- a scroll area, like Colors and Settings: it keeps its content at the top. A block of this height
	-- puts a shorter list in the middle, so the list buttons moved up and down from list to list.
	return ui.scroll(ui.vbox({ subTabs(ctx), ui.gap(1, 12), body }), M.WIDTH, M.BODY_H)
end

return M
