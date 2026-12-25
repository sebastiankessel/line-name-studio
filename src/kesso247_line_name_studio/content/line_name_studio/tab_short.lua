--- The Roles and names tab: Roles (code, visible name and color per game language, next to each role's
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
local tabRules = require(MOD .. "::/line_name_studio/tab_rules.lua")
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
	-- changes one of the player's own roles
	local function change(key, fn)
		ctx.update(function(x) for i, o in ipairs(x.ownRoles) do if o.key == key then fn(o, x, i); return end end end)
	end
	local function set(field)
		return function(r, v)
			if r.own then
				if v then change(r.key, function(o) o[field] = v end) end
			else setOwn(ctx, "roles", lang, r.key, field, v) end
		end
	end
	local function view(r) return naming.role(r.key, d, lang) end
	local function default(r) return roles.view(r.key, lang, nil, tr, d.ownRoles) end
	local seen, same = {}, false
	for _i, r in ipairs(roles.all(d.ownRoles)) do
		local code = view(r).code
		if seen[code] then same = true end
		seen[code] = true
	end
	-- the last column of an own role: what it works like, and Remove
	local function ownCell(r)
		local at = roles.BY_KEY[r.like].index
		local function turn(by)
			return function() change(r.key, function(o) o.like = roles.LIST[(at - 1 + by) % #roles.LIST + 1].key end) end
		end
		local like = naming.role(r.like, d, lang)
		return ui.hbox({
			ui.button("<", turn(-1), { width = 32 }), ui.gap(6, 1),
			ui.text(tr("Works like {role}", { role = like.code .. " " .. like.name }), ui.WHITE, { width = 250,
				tooltip = ui.wrap(tr("Makes it a passenger or a freight role. Like Local, it can show the direction; like Shuttle, its names end at the station, airport or port."), 60) }),
			ui.button(">", turn(1), { width = 32 }), ui.gap(12, 1),
			ui.button(tr("Rules"), function() list.reset(ctx.st); tabRules.show(ctx, r.key) end,
				{ width = 110, enabled = tabRules.canShow(d, r.key), tooltip = tr("Shows this role's rules. If it has none yet, this starts one.") }), ui.gap(6, 1),
			ui.button(tr("Remove"), function()
				change(r.key, function(_o, x, i)
					table.remove(x.ownRoles, i)
					x.patterns.roles[r.key], x.vehicle.roles[r.key] = nil, nil
					for k = #x.rules, 1, -1 do if x.rules[k].to == r.key then table.remove(x.rules, k) end end
				end)
			end, { width = 90, tooltip = tr("Removes this role and its rules. The mod picks another role for its lines when you save.") }),
		})
	end
	return {
		items = roles.all(d.ownRoles),
		columns = 1,
		group = function(r) return r.own and "own" or r.kind end,
		help = how:old() and tr("A role you click in the line window stays. So does one read from the code at the start of a line's older name.")
			or tr("Passenger roles first, then freight. Changing a code renames that role's lines."),
		tools = {
			resetButton(ctx, "roles", tr("Back to the default codes, names and colors for this language.")),
			ui.button(tr("How the mod picks a role"), function() how:set(not how:old()) end,
				{ primary = how:old(), tooltip = tr("Shows when a line gets each role by itself.") }),
			ui.button(tr("+ Add a role"), function()
				ctx.update(function(x)
					local used, n = {}, 1
					for _i, r in ipairs(roles.all(x.ownRoles)) do used[naming.role(r.key, x, lang).code] = true; used[r.key] = true end
					while used["R" .. n] do n = n + 1 end
					-- the key stays with the lines, so a removed role's key must not come back
					local key = "own" .. tostring(os.time())
					while used[key] do key = key .. "x" end
					x.ownRoles[#x.ownRoles + 1] = { key = key, like = "LC", code = "R" .. n, name = tr("New role"),
						color = naming.CARGO_PALETTE[(#x.ownRoles + 8) % #naming.CARGO_PALETTE + 1] }
				end)
				list.showLast(ctx.st, #roles.LIST + #d.ownRoles + 1, 1)
			end, { enabled = #d.ownRoles < roles.MAX_OWN, tooltip = tr("Adds a role of your own, up to {n}. Use it by hand in the line window, or with a rule.", { n = roles.MAX_OWN }) }),
		},
		fields = {
			list.cell(tr("Color"), 96, function(r)
				return ui.block({ size = { 96, -1 } }, ui.colorPicker(view(r).color, function(hex) set("color")(r, hex) end,
					tr("Color of {role} lines", { role = view(r).name }), { r.color }))
			end),
			list.own(tr("Code"), 86, 4, function(r) return view(r).code end, function(r) return default(r).code end, set("code")),
			list.own(tr("Visible name"), 206, 24, function(r) return view(r).name end, function(r) return default(r).name end, set("name")),
			how:old() and list.long(tr("A line gets this role when"), 120, function(r) return view(r).detect end)
				or list.cell(tr("Help (fixed, also shown in the line window)"), nil, function(r)
					return r.own and ownCell(r) or ui.text(view(r).help, ui.MUTED)
				end),
		},
		foot = { same and ui.small(tr("Two roles have the same code, so two lines can get the same name."), ui.AMBER) or nil },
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
			ui.small(tr("The type is the one most of the line's vehicles have. Light rail is a tram that can also run on train tracks. For a line that never had vehicles, the mod goes by its stops.")),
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
		{ value = "roles", label = tr("Roles") }, { value = "rules", label = tr("Rules") }, { value = "types", label = tr("Types") }, { value = "towns", label = tr("Towns") },
		{ value = "words", label = tr("Words") }, { value = "cargo", label = tr("Cargo") },
	}
	return ui.choices(tabs, ctx.st.shortTab:old(), function(v) ctx.st.shortTab:set(v); ctx.st.repick:set(false); list.reset(ctx.st) end, { width = 110 })
end

function M.render(ctx)
	if ctx.st.shortTab:old() == "rules" then
		return ui.scroll(ui.vbox({ subTabs(ctx), ui.gap(1, 12), tabRules.render(ctx) }), M.WIDTH, M.BODY_H)
	end
	local view = VIEWS[ctx.st.shortTab:old()] or rolesView
	-- a scroll area, like Colors and Settings: it keeps its content at the top. A block of this height
	-- puts a shorter list in the middle, so the list buttons moved up and down from list to list.
	return ui.scroll(ui.vbox({ subTabs(ctx), ui.gap(1, 12), list.render(ctx.st, view(ctx)) }), M.WIDTH, M.BODY_H)
end

return M
