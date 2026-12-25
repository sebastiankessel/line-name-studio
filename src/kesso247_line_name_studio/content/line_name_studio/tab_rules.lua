--- The Rules list on the Roles and names tab: the player's own rules for picking a role (rules.lua). Left the rules in
-- the order they are checked, right the one being edited and the lines it fits. Pick every role again opens a list of
-- the lines that get another role, where the player can leave lines out.
local MOD = "kesso247_line_name_studio"
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local roles = require(MOD .. "::/line_name_studio/roles.lua")
local list = require(MOD .. "::/line_name_studio/list_view.lua")
local rules = require(MOD .. "::/line_name_studio/rules.lua")
local settings = require(MOD .. "::/line_name_studio/settings.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local auto = require(MOD .. "::/line_name_studio/auto.lua")

local tr = i18n.tr
local M = {}

local LIST_W, EDIT_W = 440, 740
local FEW = 4 -- names shown of the lines a rule fits

-- the texts of a condition --------------------------------------------------------------------------

local function choicesOf(k)
	local out = {}
	if k == "type" then
		for _i, t in ipairs(settings.TYPES) do
			out[#out + 1] = { value = t.code, label = tr(t.name) }
			if t.code == "TM" then
				out[#out + 1] = { value = rules.LIGHT_RAIL, label = tr("Light rail") }
				out[#out + 1] = { value = rules.TRAM_OR_LIGHT_RAIL, label = tr("Tram or light rail") }
			end
		end
	elseif k == "kind" then
		out = { { value = "pax", label = tr("Passenger") }, { value = "freight", label = tr("Freight") } }
	elseif k == "level" then
		out = { { value = "under", label = tr("Underground") }, { value = "ground", label = tr("On the ground") }, { value = "over", label = tr("Elevated") } }
	elseif k == "cargo" then
		for _i, c in ipairs(facts.freightCargos()) do out[#out + 1] = { value = c.key, label = c.name } end
	end
	return out
end

local function labelOf(list, value)
	for _i, c in ipairs(list) do if c.value == value then return c.label end end
	return "?"
end

local function number(v) return (string.format("%.1f", tonumber(v) or 0):gsub("%.0$", "")) end

local function opText(op)
	if op == "max" then return tr("at most") elseif op == "is" then return tr("exactly") end
	return tr("at least")
end
local function atText(at)
	if at == "first" then return tr("First stop") elseif at == "last" then return tr("Last stop") end
	return at == "all" and tr("All stops") or tr("Any stop")
end

--- A condition in words: "Vehicle type: Tram".
local function describe(c)
	local def = rules.BY_K[c.k]
	local name = tr(def.name)
	if def.form == "number" then return name .. ": " .. opText(c.op) .. " " .. number(c.v) end
	if def.form == "yesno" then return name .. ": " .. (c.no and tr("No") or tr("Yes")) end
	if def.form == "words" then
		return atText(c.at) .. ": " .. (c.no and tr("does not contain") or tr("contains")) .. " “" .. tostring(c.v) .. "”"
	end
	if def.at then name = atText(c.at) end
	return name .. ": " .. (c.no and tr("is not") .. " " or "") .. labelOf(choicesOf(c.k), c.v)
end

-- counts, worked out once per draft -------------------------------------------------------------------

local counted = { d = nil, version = -1, fits = {}, repick = nil }
local function counts(d)
	if counted.d ~= d or counted.version ~= store.version then counted = { d = d, version = store.version, fits = {}, repick = nil } end
	return counted
end
local function fitting(d, i)
	local c = counts(d)
	if c.fits[i] == nil then
		local n, names = naming.fitting(d.rules[i], d, FEW)
		c.fits[i] = { n = n, names = names }
	end
	return c.fits[i]
end

-- the parts -------------------------------------------------------------------------------------------

local function changeRule(ctx, i, fn)
	ctx.update(function(x) if x.rules[i] then fn(x.rules[i], x) end end)
end

local function conditionRow(ctx, i, k)
	local d = ctx.d
	local c = d.rules[i].when[k]
	local def = rules.BY_K[c.k]
	local function set(key, value) changeRule(ctx, i, function(r) if r.when[k] then r.when[k][key] = value end end) end
	local rows = { ui.hbox({
		ui.text(tr(def.name), ui.AMBER, { width = EDIT_W - 150 }),
		ui.button(tr("Remove"), function() changeRule(ctx, i, function(r) table.remove(r.when, k) end) end, { width = 90 }),
	}), ui.gap(1, 4) }
	local function yesNo(yes, no)
		return ui.choices({ { value = false, label = yes }, { value = true, label = no } }, c.no == true, function(v) set("no", v or nil) end)
	end
	local function atChoice()
		local list = {}
		for i, at in ipairs({ "any", "all", "first", "last" }) do list[i] = { value = at, label = atText(at) } end
		return ui.choices(list, c.at, function(v) set("at", v) end)
	end
	if def.at then rows[#rows + 1] = atChoice(); rows[#rows + 1] = ui.gap(1, 4) end
	if def.form == "number" then
		rows[#rows + 1] = ui.hbox({
			ui.choices({ { value = "min", label = opText("min") }, { value = "max", label = opText("max") }, { value = "is", label = opText("is") } },
				c.op, function(v) set("op", v) end),
			ui.gap(16, 1),
			ui.stepper(number(c.v), function() set("v", math.max(def.min, c.v - def.step)) end, function() set("v", math.min(def.max, c.v + def.step)) end,
				{ canMinus = c.v > def.min, canPlus = c.v < def.max }),
		})
	elseif def.form == "yesno" then
		rows[#rows + 1] = yesNo(tr("Yes"), tr("No"))
	elseif def.form == "words" then
		rows[#rows + 1] = yesNo(tr("contains"), tr("does not contain"))
		rows[#rows + 1] = ui.gap(1, 4)
		rows[#rows + 1] = ui.field(c.v, function(v) set("v", v) end, { width = 260, maxLength = 40, live = true })
	else
		rows[#rows + 1] = yesNo(tr("is"), tr("is not"))
		rows[#rows + 1] = ui.gap(1, 4)
		local chips = {}
		for _i, o in ipairs(choicesOf(c.k)) do
			chips[#chips + 1] = ui.chip(o.label, function() set("v", o.value) end, { ring = o.value == c.v, fill = o.value == c.v and ui.SELECTED or ui.BLOCK })
			chips[#chips + 1] = ui.gap(6, 1)
		end
		rows[#rows + 1] = ui.wrapRow(chips, EDIT_W - 40)
	end
	return ui.blockOf({ size = { EDIT_W, -1 }, backgroundColor = ui.PANEL, padding = { 8, 10, 8, 10 } }, rows, true)
end

local function editor(ctx, i)
	local d, lang = ctx.d, ctx.lang
	local rule = d.rules[i]
	local function move(by)
		return function()
			ctx.update(function(x)
				if x.rules[i + by] then x.rules[i], x.rules[i + by] = x.rules[i + by], x.rules[i] end
			end)
			ctx.st.rule:set(i + by)
		end
	end
	local rows = {
		ui.hbox({
			ui.text(tr("Rule {n} of {total}", { n = i, total = #d.rules }), ui.WHITE, { width = 180 }),
			ui.button(tr("Check earlier"), move(-1), { enabled = i > 1, width = 140 }), ui.gap(8, 1),
			ui.button(tr("Check later"), move(1), { enabled = i < #d.rules, width = 140 }), ui.gap(8, 1),
			ui.button(tr("Remove this rule"), function()
				ctx.update(function(x) table.remove(x.rules, i) end)
				ctx.st.rule:set(math.max(1, i - 1))
			end, { width = 160 }),
		}),
		ui.gap(1, 10),
		ui.text(tr("Lines get this role:"), ui.AMBER),
		ui.gap(1, 4),
	}
	local chips = {}
	for _i, r in ipairs(roles.all(d.ownRoles)) do
		local view = naming.role(r.key, d, lang)
		chips[#chips + 1] = ui.chip(view.code, function() changeRule(ctx, i, function(x) x.to = r.key end) end,
			{ fill = view.color, ink = roles.inkFor(view.color), ring = rule.to == r.key, check = rule.to == r.key, dim = rule.to ~= r.key, tooltip = view.name .. ": " .. view.help })
		chips[#chips + 1] = ui.gap(6, 1)
	end
	rows[#rows + 1] = ui.wrapRow(chips, EDIT_W)
	rows[#rows + 1] = ui.gap(1, 4)
	local target = naming.role(rule.to, d, lang)
	rows[#rows + 1] = ui.small(target.kind == "pax" and tr("{role} is a passenger role, so only passenger lines can get it.", { role = target.name })
		or tr("{role} is a freight role, so only freight lines can get it.", { role = target.name }))
	rows[#rows + 1] = ui.gap(1, 10)
	rows[#rows + 1] = ui.text(tr("When all of this is true:"), ui.AMBER)
	rows[#rows + 1] = ui.gap(1, 4)
	for k = 1, #rule.when do
		rows[#rows + 1] = conditionRow(ctx, i, k)
		rows[#rows + 1] = ui.gap(1, 6)
	end
	if #rule.when < rules.MAX_CONDITIONS then
		local add = {}
		for _i, def in ipairs(rules.CONDITIONS) do
			add[#add + 1] = ui.chip("+ " .. tr(def.name), function()
				changeRule(ctx, i, function(r)
					local c = rules.new(def.k)
					if def.k == "cargo" then c.v = (facts.freightCargos()[1] or {}).key end
					r.when[#r.when + 1] = c
				end)
			end)
			add[#add + 1] = ui.gap(6, 1)
		end
		rows[#rows + 1] = ui.wrapRow(add, EDIT_W)
		rows[#rows + 1] = ui.gap(1, 10)
	end
	local complete = #rule.when > 0
	for _i, c in ipairs(rule.when) do if not rules.complete(c) then complete = false end end
	if complete then
		local fit = fitting(d, i)
		rows[#rows + 1] = ui.text(tr("Lines that fit now: {n}", { n = fit.n }), ui.GREEN)
		for _i, name in ipairs(fit.names) do rows[#rows + 1] = ui.small(name) end
		if fit.n > #fit.names then rows[#rows + 1] = ui.small("…") end
	else
		rows[#rows + 1] = ui.text(tr("This rule does nothing yet. Add a condition and fill it in."), ui.AMBER)
	end
	return ui.vbox(rows)
end

local function ruleList(ctx, at)
	local d, lang = ctx.d, ctx.lang
	local rows = {}
	for i, r in ipairs(d.rules) do
		local view = naming.role(r.to, d, lang)
		local parts = {}
		for k, c in ipairs(r.when) do parts[k] = describe(c) end
		rows[#rows + 1] = ui.button(ui.hbox({
			ui.block({ size = { 12, 12 }, backgroundColor = ui.rgba(view.color) }, ui.text("")),
			ui.gap(8, 1),
			ui.vbox({
				ui.text(i .. ". " .. view.code .. " " .. view.name, ui.WHITE, { width = LIST_W - 70 }),
				ui.small(ui.wrap(#parts > 0 and table.concat(parts, "; ") or tr("No conditions yet"), 60), ui.MUTED),
			}),
		}), function() ctx.st.rule:set(i) end, { primary = i == at, width = LIST_W - 20 })
		rows[#rows + 1] = ui.gap(1, 4)
	end
	if #d.rules == 0 then
		rows[#rows + 1] = ui.small(ui.wrap(tr("No rules yet. For example: trams with Subway in a stop's name become a role of your own."), 62))
	end
	rows[#rows + 1] = ui.gap(1, 6)
	rows[#rows + 1] = ui.small(ui.wrap(tr("A line that fits none of your rules gets its role as described under Roles, How the mod picks a role."), 62))
	return ui.block({ size = { LIST_W, -1 } }, ui.vbox(rows))
end

--- Can the list show a rule of this role? Not when it has none and the list is full.
function M.canShow(d, role)
	for _i, r in ipairs(d.rules) do if r.to == role then return true end end
	return #d.rules < rules.MAX
end

--- Opens the list at the first rule of a role, and starts one when the role has none.
function M.show(ctx, role)
	local d = ctx.d
	ctx.st.shortTab:set("rules")
	ctx.st.repick:set(false)
	for i, r in ipairs(d.rules) do if r.to == role then ctx.st.rule:set(i); return end end
	if #d.rules >= rules.MAX then return end
	ctx.st.rule:set(#d.rules + 1)
	ctx.update(function(x) x.rules[#x.rules + 1] = { to = role, when = {} } end)
end

-- The lines that get another role when every role is picked again. off: { [entity] = true }, the ones that keep theirs.
local function review(ctx, off)
	local d, lang = ctx.d, ctx.lang
	local c = counts(d)
	c.repick = c.repick or naming.listRepicked(d)
	local lines, n = c.repick, 0
	for _i, l in ipairs(lines) do if not off[l.entity] then n = n + 1 end end
	local function leave() list.reset(ctx.st); ctx.st.repick:set(false) end
	local function setOff(fn)
		local new = {}
		for e in pairs(off) do new[e] = true end
		fn(new)
		ctx.st.repick:set({ off = new })
	end
	local function column(label, width, value, color)
		return { label = label, space = width, value = value, cell = function(l)
			return ui.text(value(l), off[l.entity] and ui.DIM or color, { width = width })
		end }
	end
	local function roleText(key)
		local view = key and naming.role(key, d, lang)
		return view and view.code .. "  " .. view.name or "–"
	end
	local _done, total = auto.progress()
	local tools = {}
	if #lines > 0 then
		tools[1] = ui.button(tr("Change these roles: {n}", { n = n }), function()
			-- the roles the list shows, also when a line changed since it was drawn
			local picked = {}
			for _i, l in ipairs(lines) do if not off[l.entity] then picked[l.entity] = l.to end end
			leave()
			ctx.repick(picked)
		end, { primary = true, enabled = n > 0 and total == 0 })
	end
	tools[#tools + 1] = ui.button(tr("Cancel"), leave, { width = 110 })
	if #lines > 0 then
		tools[#tools + 1] = ui.button(n > 0 and tr("Uncheck all") or tr("Check all"), function()
			setOff(function(new) for _i, l in ipairs(lines) do new[l.entity] = n > 0 or nil end end)
		end)
	end
	return list.render(ctx.st, {
		items = lines,
		columns = 1,
		help = ui.wrap(#lines > 0 and tr("These lines get another role. Uncheck the ones that should keep theirs. The button also saves your settings and renames your lines. You can undo it.")
			or tr("Every line already has the role your rules give it, or its name is locked."), 150),
		tools = tools,
		fields = {
			list.cell(tr("Change"), 90, function(l)
				return ui.block({ size = { 90, -1 } }, ui.toggle("", not off[l.entity], function(on)
					setOff(function(new) new[l.entity] = not on or nil end)
				end))
			end),
			column(tr("Line"), 580, function(l) return l.name end, ui.WHITE),
			column(tr("Role now"), 260, function(l) return roleText(l.from) end, ui.WHITE),
			column(tr("New role"), 260, function(l) return roleText(l.to) end, ui.AMBER),
		},
	})
end

function M.render(ctx)
	local d = ctx.d
	local reviewing = ctx.st.repick:old()
	if reviewing then return review(ctx, reviewing.off) end
	local at = math.max(1, math.min(#d.rules, ctx.st.rule:old() or 1))
	local _done, total = auto.progress()
	local km = d.intercity / 1000
	local function setKm(v) return function() ctx.update(function(x) x.intercity = v * 1000 end) end end
	local rows = {
		ui.hbox({
			ui.button(tr("+ Add a rule"), function()
				-- for the role of the selected rule: after the Rules button of a role, that role
				local to = d.rules[at] and d.rules[at].to
				ctx.update(function(x) x.rules[#x.rules + 1] = { to = to or x.ownRoles[1] and x.ownRoles[1].key or "LC", when = {} } end)
				ctx.st.rule:set(#d.rules + 1)
			end, { enabled = #d.rules < rules.MAX }),
			ui.gap(16, 1),
			ui.button(tr("Pick every role again"), function()
				list.reset(ctx.st)
				ctx.st.repick:set({ off = {} })
			end, { enabled = total == 0,
				tooltip = ui.wrap(tr("Shows the lines that would get another role, also roles you chose by hand. You pick which ones change. Lines with Name locked keep theirs."), 70) }),
			ui.gap(24, 1),
			ui.small(tr("Intercity starts at this distance in km:")),
			ui.gap(8, 1),
			ui.stepper(number(km), setKm(math.max(1, km - 0.5)), setKm(math.min(20, km + 0.5)), { canMinus = km > 1, canPlus = km < 20 }),
		}),
		ui.gap(1, 4),
		ui.small(tr("The mod checks your rules from the top, and the first one that fits gives a line its role. New lines follow them after you save; Pick every role again uses them for all lines.")),
		ui.gap(1, 10),
	}
	local columns = { ruleList(ctx, at) }
	if d.rules[at] then
		columns[2] = ui.gap(30, 1)
		columns[3] = editor(ctx, at)
	end
	rows[#rows + 1] = ui.columns(columns)
	return ui.vbox(rows)
end

return M
