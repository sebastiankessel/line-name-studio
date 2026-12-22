--- The Line names tab (the studio) and the Vehicle names tab, which is the same studio for vehicles.
-- Left: Passenger/Freight switch, the default pattern and that kind's roles. Middle: the name strip,
-- the arrows, the block palette, help and options for the selected block. Right: the preview.
local MOD = "kesso247_line_name_studio"
local req = ug_require or require
local builtin = req("::/gui/main/builtin.lua")
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local roles = require(MOD .. "::/line_name_studio/roles.lua")
local blocks = require(MOD .. "::/line_name_studio/blocks.lua")
local engine = require(MOD .. "::/line_name_studio/engine.lua")
local settings = require(MOD .. "::/line_name_studio/settings.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")
local text = require(MOD .. "::/line_name_studio/text.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")

local tr = i18n.tr
local M = {}

M.RAIL_W, M.MID_W, M.PREVIEW_W, M.BODY_H = 300, 590, 330, 560
local INNER = M.MID_W - 28 -- the middle column inside its scroll bar

local function flow(children, width)
	local ok, node = pcall(function() return builtin.FlowLayout{ children = children } end)
	if not ok then node = ui.hbox(children) end
	return ui.block({ size = { width, -1 } }, node)
end

--- The pattern table being edited, and whether it is the role's own.
local function patternsOf(d, mode) return mode == "vehicle" and d.vehicle or d.patterns end

local function current(d, mode, kind, target)
	local P = patternsOf(d, mode)
	if target and P.roles[target] then return P.roles[target], true end
	return P[kind], false
end

--- Changes the pattern being edited. A role on its kind's default gets its own pattern first.
local function edit(ctx, fn)
	local mode, kind, target = ctx.mode, ctx.st.kind:old(), ctx.st.target:old()
	ctx.update(function(d)
		local P = patternsOf(d, mode)
		local p
		if target then
			if P.roles[target] == nil then P.roles[target] = blocks.copy(P[kind]) end
			p = P.roles[target]
		else
			p = P[kind]
		end
		fn(p)
	end)
end

local function blockLabel(b, def)
	if b.b == "sep" then
		local t = b.text or ""
		if t:match("^%s*$") then return tr("space") end
		return text.trim(t)
	end
	if b.b == "text" then return "“" .. tostring(b.text or "") .. "”" end
	return tr(def and def.name or b.b)
end

-- left rail ----------------------------------------------------------------------------------------

local function rail(ctx)
	local d, mode, lang = ctx.d, ctx.mode, ctx.lang
	local kind, target = ctx.st.kind:old(), ctx.st.target:old()
	local P = patternsOf(d, mode)
	local rows = {}
	rows[#rows + 1] = ui.hbox({
		ui.button(ui.hbox({ ui.icon(ui.ICON_PERSON, 16), ui.gap(6, 1), ui.text(tr("Passenger")) }), function()
			ctx.st.kind:set("pax"); ctx.st.target:set(nil); ctx.st.sel:set(1)
		end, { primary = kind == "pax", width = 126 }),
		ui.gap(6, 1),
		ui.button(ui.hbox({ ui.icon(ui.ICON_CARGO, 16), ui.gap(6, 1), ui.text(tr("Freight")) }), function()
			ctx.st.kind:set("freight"); ctx.st.target:set(nil); ctx.st.sel:set(1)
		end, { primary = kind == "freight", width = 126 }),
	})
	rows[#rows + 1] = ui.gap(1, 10)
	local defaultLabel = kind == "pax" and tr("Passenger default") or tr("Freight default")
	rows[#rows + 1] = ui.button(ui.text(defaultLabel, target == nil and ui.WHITE or ui.MUTED), function()
		ctx.st.target:set(nil); ctx.st.sel:set(1)
	end, { primary = target == nil, width = M.RAIL_W - 12 })
	for _i, r in ipairs(roles.ofKind(kind)) do
		local view = naming.role(r.key, d, lang)
		local custom = P.roles[r.key] ~= nil
		rows[#rows + 1] = ui.gap(1, 4)
		rows[#rows + 1] = ui.button(ui.hbox({
			ui.block({ size = { 12, 12 }, backgroundColor = ui.rgba(view.color) }, ui.text("")),
			ui.gap(8, 1),
			ui.text(view.code .. " " .. view.name, ui.WHITE, { width = M.RAIL_W - 110 }),
			ui.small(custom and tr("Custom") or "", ui.AMBER),
		}), function()
			ctx.st.target:set(r.key); ctx.st.sel:set(1)
		end, { primary = target == r.key, width = M.RAIL_W - 12, tooltip = view.name .. ": " .. view.help })
	end
	rows[#rows + 1] = ui.gap(1, 10)
	local kindName = kind == "pax" and tr("Passenger default") or tr("Freight default")
	rows[#rows + 1] = ui.small(ui.wrap(tr("Custom roles have their own pattern. The others use {default}.", { default = kindName }), 30))
	return ui.blockOf({ size = { M.RAIL_W, M.BODY_H } }, rows, true)
end

-- the strip and the palette ------------------------------------------------------------------------

local function strip(ctx, pattern, sel)
	local _list, by = blocks.catalog(ctx.mode)
	local chips = {}
	for i, b in ipairs(pattern) do
		local def = by[b.b]
		chips[#chips + 1] = ui.chip(blockLabel(b, def), function() ctx.st.sel:set(i) end, {
			ring = i == sel, fill = i == sel and ui.SELECTED or ui.BLOCK, dashed = b.b == "sep",
			tooltip = def and tr(def.help) or nil,
		})
		chips[#chips + 1] = ui.gap(4, 1)
	end
	return ui.blockOf({ size = { INNER, -1 }, backgroundColor = ui.FIELD, padding = { 8, 8, 8, 8 }, borderColor = ui.EDGE, borderWidth = { 1, 1, 1, 1 } },
		{ flow(chips, INNER - 20) }, true)
end

local function controls(ctx, pattern, sel)
	local _list, by = blocks.catalog(ctx.mode)
	local b = pattern[sel]
	local def = b and by[b.b]
	local required = def and def.required
	local function move(delta)
		edit(ctx, function(p)
			local j = sel + delta
			if j < 1 or j > #p then return end
			p[sel], p[j] = p[j], p[sel]
		end)
		ctx.st.sel:set(math.max(1, math.min(#pattern, sel + delta)))
	end
	return ui.hbox({
		ui.text(tr("Selected: {block}", { block = b and blockLabel(b, def) or "-" }), ui.WHITE, { width = 230 }),
		ui.button("<", function() move(-1) end, { enabled = sel > 1, tooltip = tr("Move left"), width = 40 }),
		ui.gap(6, 1),
		ui.button(">", function() move(1) end, { enabled = sel < #pattern, tooltip = tr("Move right"), width = 40 }),
		ui.gap(6, 1),
		ui.button(tr("Remove"), function()
			edit(ctx, function(p) table.remove(p, sel) end)
			ctx.st.sel:set(math.max(1, sel - 1))
		end, { enabled = b ~= nil and not required, width = 90,
			tooltip = required and tr("Every name needs this block, so two names never match.") or tr("Remove the selected block") }),
	})
end

local function palette(ctx, pattern, sel)
	local kind = ctx.st.kind:old()
	local buttons = {}
	for _i, def in ipairs(blocks.palette(kind, ctx.mode)) do
		local tip = tr(def.name) .. ": " .. tr(def.help) .. " " .. tr(def.empty)
		buttons[#buttons + 1] = ui.chip("+ " .. tr(def.name), function()
			local at = math.min(#pattern, sel) + 1
			edit(ctx, function(p) table.insert(p, math.min(#p + 1, at), blocks.new(def.id, ctx.mode)) end)
			ctx.st.sel:set(at)
		end, { dashed = def.separator, tooltip = ui.wrap(tip, 60) })
		buttons[#buttons + 1] = ui.gap(4, 1)
	end
	return flow(buttons, INNER)
end

-- help and options for the selected block -----------------------------------------------------------

local function ctxFor(entity, f, d, lang, rolesKey)
	local rec = store.line(entity)
	local r = rolesKey or naming.roleOf(entity, f, rec, d)
	local view = r and naming.role(r, d, lang) or nil
	return {
		roleCode = view and view.code, roleName = view and view.name,
		number = store.numberFor(entity, r, f.typeCode),
		short = naming.short(d), limit = d.limit, lineName = facts.name(entity), vehicleNumber = 1,
	}
end

local function helpPanel(ctx, b, def, samples)
	local rows = {
		ui.text(tr(def.name), ui.AMBER),
		ui.gap(1, 4),
		ui.text(ui.wrap(tr(def.help), ui.charsFor(250)), ui.WHITE),
	}
	if #samples > 0 and not def.separator then
		rows[#rows + 1] = ui.gap(1, 6)
		rows[#rows + 1] = ui.small(tr("What it gives on your lines"))
		if b.b == "route" then
			local s = samples[1]
			local c = ctxFor(s.entity, s.facts, ctx.d, ctx.lang, s.role)
			for _i, src in ipairs({ { "towns", "Towns" }, { "stops", "Stops" }, { "codes", "Town codes" } }) do
				local copy = {}
				for k, v in pairs(b) do copy[k] = v end
				copy.source = src[1]
				local v = engine.blockValue(copy, s.facts, c)
				rows[#rows + 1] = ui.hbox({ ui.small(tr(src[2]) .. ":", ui.MUTED, { width = 110 }), ui.text(v or "—") })
			end
		else
			-- what the block gives on each of up to three lines, with the line it comes from, so the
			-- reader sees where a value comes from; equal values are shown once
			local seen = {}
			for i = 1, math.min(3, #samples) do
				local s = samples[i]
				local v = engine.blockValue(b, s.facts, ctxFor(s.entity, s.facts, ctx.d, ctx.lang, s.role))
				local key = v or ""
				if not seen[key] then
					seen[key] = true
					rows[#rows + 1] = ui.text(v or tr("(left out)"), v and ui.WHITE or ui.DIM)
					rows[#rows + 1] = ui.small(ui.wrap(tr("from {line}", { line = text.cut(facts.describe(s.facts), 70) }), ui.charsFor(250)), ui.MUTED)
				end
			end
		end
	end
	rows[#rows + 1] = ui.gap(1, 6)
	rows[#rows + 1] = ui.small(ui.wrap(tr(def.empty), ui.charsFor(250, true)))
	return ui.blockOf({ size = { 274, -1 }, backgroundColor = ui.PANEL, padding = { 8, 10, 8, 10 } }, rows, true)
end

local function optionsPanel(ctx, b, def, sel)
	local kind = ctx.st.kind:old()
	local rows = { ui.text(tr("Options"), ui.AMBER), ui.gap(1, 4) }
	local function set(key, value)
		edit(ctx, function(p) if p[sel] then p[sel][key] = value end end)
	end
	if def.separator then
		rows[#rows + 1] = ui.small(tr("Pick a common one or type your own, up to 5 characters, spaces count."))
		local seps = {}
		for _i, t in ipairs(blocks.SEPARATORS) do
			seps[#seps + 1] = ui.chip(t:match("^%s+$") and tr("space") or text.trim(t), function() set("text", t) end,
				{ ring = b.text == t, fill = b.text == t and ui.SELECTED or ui.BLOCK, tooltip = "“" .. t .. "”" })
			seps[#seps + 1] = ui.gap(4, 1)
		end
		rows[#rows + 1] = flow(seps, 250)
		rows[#rows + 1] = ui.gap(1, 6)
		rows[#rows + 1] = ui.hbox({ ui.small(tr("Your own"), ui.MUTED, { width = 80 }),
			ui.field(b.text, function(v) set("text", v) end, { width = 120, maxLength = blocks.MAX_SEPARATOR, live = true }) })
	end
	for _i, o in ipairs(def.options or {}) do
		if not def.separator then
			rows[#rows + 1] = ui.gap(1, 6)
			rows[#rows + 1] = ui.small(tr(o.label))
			local value = blocks.option(b, o.key, ctx.mode)
			if o.choices then
				local list = {}
				for _j, c in ipairs(blocks.choices(o, kind)) do list[#list + 1] = { value = c[1], label = tr(c[2]) } end
				rows[#rows + 1] = flow({ ui.choices(list, value, function(v) set(o.key, v) end) }, 250)
			elseif o.kind == "number" then
				local n = tonumber(value) or o.default
				rows[#rows + 1] = ui.stepper(n,
					function() set(o.key, math.max(o.min, n - 1)) end,
					function() set(o.key, math.min(o.max, n + 1)) end,
					{ canMinus = n > o.min, canPlus = n < o.max })
			elseif o.kind == "text" then
				rows[#rows + 1] = ui.field(value, function(v) set(o.key, v) end, { width = 200, maxLength = o.maxLength, live = true })
			end
		end
	end
	if #rows == 2 then rows[#rows + 1] = ui.small(tr("This block has no options.")) end
	return ui.blockOf({ size = { 274, -1 }, backgroundColor = ui.PANEL, padding = { 8, 10, 8, 10 } }, rows, true)
end

-- the preview --------------------------------------------------------------------------------------

-- the preview's text width (panel minus padding and scroll bar); long names go on two lines
local PREVIEW_TEXT_W = M.PREVIEW_W - 24 - 18
local PREVIEW_CHARS = ui.charsFor(PREVIEW_TEXT_W) - 2

local function preview(ctx, pattern, samples)
	local target = ctx.st.target:old()
	local kind = ctx.st.kind:old()
	local d, lang = ctx.d, ctx.lang
	local who = target and naming.role(target, d, lang).code or (kind == "pax" and tr("Passenger") or tr("Freight"))
	local rows = { ui.text(tr("Preview, your {who} lines", { who = who }), ui.AMBER), ui.gap(1, 8) }
	local longest = 0
	if #samples == 0 then
		rows[#rows + 1] = ui.small(ui.wrap(tr("No lines of this kind yet. Build one and it shows here."), 40))
	end
	-- each name as before (gray) and after (white, behind an arrow), so the change is plain to see
	local function beforeAfter(now, name, info, tooltip)
		longest = math.max(longest, info.length)
		rows[#rows + 1] = ui.small(ui.wrap(now ~= "" and now or "—", PREVIEW_CHARS), ui.MUTED)
		local same = now == name
		local shown = same and tr("→ no change") or ("→ " .. name)
		local color = same and ui.MUTED or (info.shortened > 0 and ui.AMBER or ui.WHITE)
		if info.shortened > 0 then tooltip = tooltip .. "\n" .. tr("Shortened to fit the length limit.") end
		rows[#rows + 1] = ui.text(ui.wrap(shown, PREVIEW_CHARS), color, { tooltip = tooltip })
		rows[#rows + 1] = ui.gap(1, 8)
	end
	for _i, s in ipairs(samples) do
		local c = ctxFor(s.entity, s.facts, d, lang, s.role)
		if ctx.mode == "vehicle" then
			c.lineName = naming.nameFor(s.entity, s.facts, d, lang, { role = s.role })
			local vehicles = facts.vehicles(s.entity)
			for v = 1, math.min(2, #vehicles) do
				c.vehicleNumber = v
				local name, info = engine.render(pattern, s.facts, c)
				beforeAfter(facts.name(vehicles[v]) or "", name, info, tr("on {line}", { line = c.lineName }))
			end
		else
			local name, info = engine.render(pattern, s.facts, c)
			beforeAfter(facts.name(s.entity) or "", name, info, facts.describe(s.facts))
		end
	end
	rows[#rows + 1] = ui.gap(1, 6)
	rows[#rows + 1] = ui.small(tr("Longest name: {n} of {limit} characters", { n = longest, limit = d.limit }))
	rows[#rows + 1] = ui.gap(1, 4)
	rows[#rows + 1] = ui.hbox({
		ui.small(tr("Length limit"), ui.MUTED, { width = 110 }),
		ui.stepper(d.limit,
			function() ctx.update(function(x) x.limit = math.max(20, x.limit - 5) end) end,
			function() ctx.update(function(x) x.limit = math.min(120, x.limit + 5) end) end,
			{ canMinus = d.limit > 20, canPlus = d.limit < 120 }),
	})
	return ui.blockOf({ size = { M.PREVIEW_W, M.BODY_H }, backgroundColor = ui.PANEL, padding = { 10, 12, 10, 12 } },
		{ ui.scroll(ui.vbox(rows), M.PREVIEW_W - 24, M.BODY_H - 20) }, true)
end

-- the tab ------------------------------------------------------------------------------------------

function M.render(ctx)
	local d, mode = ctx.d, ctx.mode
	local kind, target = ctx.st.kind:old(), ctx.st.target:old()
	local pattern, custom = current(d, mode, kind, target)
	local sel = math.max(1, math.min(#pattern, ctx.st.sel:old() or 1))
	local _list, by = blocks.catalog(mode)
	local b = pattern[sel]
	local def = b and by[b.b]
	local samples = naming.sample(d, kind, target, 5)

	local middle = {}
	if mode == "vehicle" then
		middle[#middle + 1] = ui.toggle(tr("Name vehicles too"), d.vehicle.on, function(on)
			ctx.update(function(x) x.vehicle.on = on end)
		end, { tooltip = tr("When this is off, vehicle names stay as they are.") })
		middle[#middle + 1] = ui.gap(1, 8)
	end
	if target then
		local view = naming.role(target, d, ctx.lang)
		middle[#middle + 1] = ui.hbox({
			ui.text(view.code .. " " .. view.name, ui.WHITE, { width = 200 }),
			ui.choices({
				{ value = true, label = tr("Custom pattern") },
				{ value = false, label = kind == "pax" and tr("Use Passenger default") or tr("Use Freight default") },
			}, custom, function(v)
				ctx.update(function(x)
					local P = patternsOf(x, mode)
					if v then P.roles[target] = P.roles[target] or blocks.copy(P[kind]) else P.roles[target] = nil end
				end)
			end),
		})
	else
		middle[#middle + 1] = ui.text(kind == "pax" and tr("Passenger default") or tr("Freight default"), ui.WHITE)
	end
	middle[#middle + 1] = ui.gap(1, 8)
	middle[#middle + 1] = strip(ctx, pattern, sel)
	middle[#middle + 1] = ui.gap(1, 6)
	middle[#middle + 1] = controls(ctx, pattern, sel)
	middle[#middle + 1] = ui.small(tr("Separators are blocks with lighter edges. Select one to change it."))
	middle[#middle + 1] = ui.gap(1, 10)
	middle[#middle + 1] = ui.small(tr("Add after the selected block (hover for help)"))
	middle[#middle + 1] = ui.gap(1, 4)
	middle[#middle + 1] = palette(ctx, pattern, sel)
	middle[#middle + 1] = ui.gap(1, 10)
	if def then
		middle[#middle + 1] = ui.columns({ helpPanel(ctx, b, def, samples), ui.gap(10, 1), optionsPanel(ctx, b, def, sel) })
	end

	return ui.columns({
		rail(ctx),
		ui.gap(14, 1),
		ui.block({ size = { M.MID_W, M.BODY_H } }, ui.scroll(ui.vbox(middle), M.MID_W, M.BODY_H)),
		ui.gap(14, 1),
		preview(ctx, pattern, samples),
	})
end

return M
