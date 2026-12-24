--- The Short names tab: Roles (code, visible name and color per game language, next to each role's
-- fixed help text), Types (code and visible name per game language), Towns (from the save), Words and
-- Cargo. All five are a list_view: each one here only says what its items and columns are.
local MOD = "kesso247_line_name_studio"
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local list = require(MOD .. "::/line_name_studio/list_view.lua")
local roles = require(MOD .. "::/line_name_studio/roles.lua")
local engine = require(MOD .. "::/line_name_studio/engine.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")
local settings = require(MOD .. "::/line_name_studio/settings.lua")
local text = require(MOD .. "::/line_name_studio/text.lua")

local tr = i18n.tr
local M = {}

M.WIDTH, M.BODY_H = 1260, 560

--- Sets one field of the player's own entry in a table of the settings (nil removes it), and leaves no
-- empty tables behind. lang: for a table that has one list per game language, else nil.
local function setOwn(ctx, name, lang, key, field, value)
	ctx.update(function(x)
		local entries = x[name]
		if lang then entries = entries[lang] or {} end
		local e = entries[key] or {}
		e[field] = value
		entries[key] = next(e) and e or nil
		if lang then x[name][lang] = next(entries) and entries or nil end
	end)
end

local function resetButton(ctx, name, tooltip)
	return ui.button(tr("Reset to defaults"), function() ctx.update(function(x) x[name][ctx.lang] = nil end) end, { tooltip = tooltip })
end

--- The Roles list. Its last column says what a role is for or, with the button next to the search, when the
-- mod picks it, so all nine rules can be read at once and the list keeps its height.
local function rolesView(ctx)
	local d, lang, how = ctx.d, ctx.lang, ctx.st.how
	local function set(field) return function(r, v) setOwn(ctx, "roles", lang, r.key, field, v) end end
	local function view(r) return naming.role(r.key, d, lang) end
	local function default(r) return roles.view(r.key, lang, nil, tr) end
	return {
		items = roles.LIST,
		columns = 1,
		group = function(r) return r.kind end,
		help = how:old() and tr("A role you click in the line window stays. So does one read from the code at the start of a line's older name.")
			or tr("Passenger roles first, then freight. Changing a code renames that role's lines."),
		tools = {
			resetButton(ctx, "roles", tr("Back to the default codes, names and colors for this language.")),
			ui.button(tr("How the mod picks a role"), function() how:set(not how:old()) end,
				{ primary = how:old(), tooltip = tr("Shows when a line gets each role by itself.") }),
		},
		fields = {
			list.cell(tr("Color"), 96, function(r)
				return ui.block({ size = { 96, -1 } }, ui.colorPicker(view(r).color, function(hex) set("color")(r, hex) end,
					tr("Color of {role} lines", { role = view(r).name }), { r.color }))
			end),
			list.own(tr("Code"), 86, 4, function(r) return view(r).code end, function(r) return default(r).code end, set("code")),
			list.own(tr("Visible name"), 206, 24, function(r) return view(r).name end, function(r) return default(r).name end, set("name")),
			how:old() and list.text(tr("A line gets this role when"), nil, function(r) return view(r).detect end)
				or list.text(tr("Help (fixed, also shown in the line window)"), nil, function(r) return view(r).help end, ui.MUTED),
		},
	}
end

local function typesView(ctx)
	local d, lang = ctx.d, ctx.lang
	local function own(field) return function(t) return ((d.types[lang] or {})[t.code] or {})[field] end end
	local function set(field) return function(t, v) setOwn(ctx, "types", lang, t.code, field, v) end end
	local function name(t) return tr(t.name) end
	-- each type has its own count, so two types that read the same can give two lines the same name
	local seen, same = {}, false
	for _i, t in ipairs(settings.TYPES) do
		local code, visible = settings.typeView(d, t.code, lang, tr)
		if seen["c" .. code] or seen["n" .. visible] then same = true end
		seen["c" .. code], seen["n" .. visible] = true, true
	end
	return {
		items = settings.TYPES,
		help = tr("What the Type block writes. Under its options you pick the code or the visible name."),
		tools = { resetButton(ctx, "types", tr("Back to the default codes and names for this language.")) },
		fields = {
			list.text(tr("In the game"), 200, name),
			list.own(tr("Code"), 140, 12, own("code"), function(t) return t.code end, set("code")),
			list.own(tr("Visible name"), 206, 24, own("name"), name, set("name")),
		},
		foot = {
			ui.gap(1, 8),
			ui.small(tr("The type is the one most of the line's vehicles have. For a line that never had vehicles, the mod goes by its stops.")),
			same and ui.small(tr("Two types have the same code or name, so two lines can get the same name."), ui.AMBER) or nil,
		},
	}
end

local townList = nil
function M.clearTowns() townList = nil end

local function townsView(ctx)
	local d = ctx.d
	townList = townList or facts.towns()
	local function own(field) return function(t) return (d.towns[t.key] or {})[field] end end
	local function set(field) return function(t, v) setOwn(ctx, "towns", nil, t.key, field, v) end end
	return {
		items = townList,
		help = tr("Until you change them, short names follow the Words list and codes are the first letters. Empty a field to go back to that."),
		tools = { ui.small(tr("{n} towns on this map", { n = #townList })) },
		fields = {
			list.text(tr("In the game"), 230, function(t) return t.name end),
			list.own(tr("Short name"), 210, 40, own("short"), function(t) return engine.applyWords(t.name, d.words) end, set("short")),
			list.own(tr("Code"), 90, 5, own("code"), function(t) return engine.autoCode(t.name) end, set("code")),
		},
	}
end

local function wordsView(ctx)
	local words = ctx.d.words
	local function set(field)
		return function(_w, v, i) ctx.update(function(x) if x.words[i] then x.words[i][field] = text.trim(v) end end) end
	end
	return {
		items = words,
		help = tr("Whole words that get shorter wherever short names are on: in stop, town and industry names. Station becomes Sta."),
		tools = { ui.button(tr("+ Add a word"), function()
			ctx.update(function(x) x.words[#x.words + 1] = { from = tr("Word"), to = "" } end)
			list.showLast(ctx.st, #words + 1)
		end) },
		fields = {
			list.field(tr("Word"), 230, 30, function(w) return w.from end, set("from")),
			list.field(tr("Short"), 150, 12, function(w) return w.to end, set("to")),
			list.cell("", 106, function(_w, i)
				return ui.button(tr("Remove"), function() ctx.update(function(x) table.remove(x.words, i) end) end,
					{ width = 90, tooltip = tr("Remove this word") })
			end),
		},
	}
end

local function cargoView(ctx)
	local function name(c) return c.name end
	return {
		items = facts.freightCargos(),
		help = tr("Short names for goods, used by the Cargo block when its short names are on."),
		fields = {
			list.text(tr("In the game"), 250, name),
			list.own(tr("Short name"), 230, 40, function(c) return ctx.d.cargo[c.key] end, name,
				function(c, v) ctx.update(function(x) x.cargo[c.key] = v end) end),
		},
	}
end

local VIEWS = { roles = rolesView, types = typesView, towns = townsView, words = wordsView, cargo = cargoView }

local function subTabs(ctx)
	local tabs = {
		{ value = "roles", label = tr("Roles") }, { value = "types", label = tr("Types") }, { value = "towns", label = tr("Towns") },
		{ value = "words", label = tr("Words") }, { value = "cargo", label = tr("Cargo") },
	}
	return ui.choices(tabs, ctx.st.shortTab:old(), function(v) ctx.st.shortTab:set(v); list.reset(ctx.st) end, { width = 110 })
end

function M.render(ctx)
	local view = VIEWS[ctx.st.shortTab:old()] or rolesView
	-- a scroll area, like Colors and Settings: it keeps its content at the top. A block of this height
	-- puts a shorter list in the middle, so the list buttons moved up and down from list to list.
	return ui.scroll(ui.vbox({ subTabs(ctx), ui.gap(1, 12), list.render(ctx.st, view(ctx)) }), M.WIDTH, M.BODY_H)
end

return M
