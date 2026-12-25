--- The Settings tab: the switches (saved with Save), and two actions that run at once:
-- rename and recolor every line now, and unlock every line.
local MOD = "kesso247_line_name_studio"
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")
local auto = require(MOD .. "::/line_name_studio/auto.lua")
local undo = require(MOD .. "::/line_name_studio/undo.lua")
local list = require(MOD .. "::/line_name_studio/list_view.lua")
local log = require(MOD .. "::/line_name_studio/log.lua")
local client = require(MOD .. "::/line_name_studio/k247_client.lua")

local tr = i18n.tr
local M = {}

M.WIDTH, M.BODY_H = 1260, 560

local function section(title, rows)
	local out = { ui.text(title, ui.AMBER), ui.gap(1, 6) }
	for _i, r in ipairs(rows) do out[#out + 1] = r end
	out[#out + 1] = ui.gap(1, 20)
	return out
end

M.ICON_WINDOW = MOD .. "::/line_name_studio/new_window.tga"

-- opens K247 Control Panel on this mod's page; nothing without the panel
local function panelButton()
	if not client.ready() then return nil end
	return ui.button(ui.icon(M.ICON_WINDOW, 16, nil, ui.WHITE), function()
		if not client.open() then log.info("K247 Control Panel did not open") end
	end, { tooltip = tr("Open these switches in K247 Control Panel. There they take effect at once.") })
end

-- The locked lines, each with its two locks. A line whose lock was taken off here stays in the list, so a wrong
-- click can be taken back.
local function locksView(ctx, lines)
	local alive = {}
	for _i, l in ipairs(lines) do if facts.exists(l.entity) then alive[#alive + 1] = l end end
	local function lock(which, field, on, off, tip)
		return function(l)
			local locked = (store.line(l.entity) or {})[field] == true
			return ui.block({ size = { 220, -1 } }, ui.button(locked and on or off, function()
				naming.holdLock(l.entity, which, not locked)
				ctx.st.locks:set(lines)
				ctx.redraw()
			end, ui.lockLook(locked, tip)))
		end
	end
	return list.render(ctx.st, {
		items = alive,
		columns = 1,
		help = ui.wrap(#alive > 0 and tr("Click a lock to take it off or put it back. It takes effect at once. The line keeps its name and color until you press Rename and recolor all lines now.")
			or tr("No line is locked."), 150),
		tools = { ui.button(tr("Back to Settings"), function() list.reset(ctx.st); ctx.st.locks:set(nil) end) },
		fields = {
			list.text(tr("Line"), 640, function(l) return l.name end),
			list.cell(tr("Name"), 240, lock("name", "nameLock", tr("Name locked"), tr("Name auto"), tr("A locked name stays when the mod renames lines."))),
			list.cell(tr("Color"), 240, lock("color", "colorLock", tr("Color locked"), tr("Color auto"), tr("A locked color stays when the mod recolors lines."))),
		},
	})
end

function M.render(ctx)
	local lockedLines = ctx.st.locks:old()
	if lockedLines then return ui.scroll(locksView(ctx, lockedLines), M.WIDTH, M.BODY_H) end
	local d = ctx.d
	local rows = {}
	local function add(list) for _i, r in ipairs(list) do rows[#rows + 1] = r end end

	local panel = panelButton()
	if panel then
		rows[1] = ui.hbox({ panel, ui.gap(8, 1), ui.small("K247 Control Panel", ui.MUTED) })
		rows[2] = ui.gap(1, 14)
	end

	add(section(tr("Automatic"), {
		ui.toggle(tr("Name new lines by themselves"), d.auto.nameNew, function(on) ctx.update(function(x) x.auto.nameNew = on end) end,
			{ tooltip = tr("A line you build gets its role and name a moment later.") }),
		ui.gap(1, 6),
		ui.toggle(tr("Follow stop and cargo changes"), d.auto.follow, function(on) ctx.update(function(x) x.auto.follow = on end) end,
			{ tooltip = tr("A line gets a new name when its stops or its cargo change. Lines with Name locked keep theirs.") }),
		ui.gap(1, 6),
		ui.toggle(tr("Same settings in every game"), d.auto.shared, function(on) ctx.update(function(x) x.auto.shared = on end) end,
			{ tooltip = tr("Save also keeps these settings for your other games. Town short names stay in each game.") }),
	}))
	add(section(tr("Line Manager"), {
		ui.toggle(tr("Show the direction as an arrow"), d.manager.arrows, function(on) ctx.update(function(x) x.manager.arrows = on end) end,
			{ tooltip = tr("Draws the Direction block of a loop line as a round arrow in the Line Manager. The name itself keeps its text.") }),
		ui.gap(1, 6),
		ui.toggle(tr("Scroll long names under the mouse"), d.manager.scroll, function(on) ctx.update(function(x) x.manager.scroll = on end) end,
			{ tooltip = tr("A name that is too long for the Line Manager moves while the mouse is on it.") }),
		ui.gap(1, 6),
		ui.small(tr("These switches take effect when you press Save and rename all lines."), ui.MUTED),
	}))

	local done, total = auto.progress()
	add(section(tr("Refresh"), {
		ui.hbox({
			ui.button(tr("Rename and recolor all lines now"), function()
				naming.clearCache()
				auto.renameAll(facts.lines() or {})
				ctx.note({ text = tr("Renaming your lines, a few at a time."), color = ui.GREEN })
			end, { width = 320, enabled = total == 0 and store.started(),
				tooltip = tr("Goes through every line again with the settings your lines use now, also lines that already match. Changes you have not applied with Save and rename all lines are not used.") }),
			ui.gap(12, 1),
			ui.small(store.started() and tr("Uses the settings from your last Save and rename all lines.") or tr("Press Save once first."), ui.MUTED),
		}),
		ui.gap(1, 6),
		ui.hbox({
			ui.button(tr("Undo the last rename"), ctx.undo, { width = 320, enabled = total == 0 and undo.available() ~= nil,
				tooltip = ui.wrap(undo.help(), 80) }),
			ui.gap(12, 1),
			ui.small(undo.available() and tr("Lines it changed: {n}. A vehicle whose cars had different colors keeps its new color.", { n = undo.available() })
				or tr("There is no rename to undo."), ui.MUTED),
		}),
	}))

	local names, colors = naming.lockCounts()
	local confirm = ctx.st.confirm:old()
	add(section(tr("Locks"), {
		ui.small(tr("{names} lines have Name locked and {colors} have Color locked. A locked line keeps its name or color when the mod renames or recolors lines.",
			{ names = names, colors = colors }), ui.MUTED),
		ui.gap(1, 4),
		ui.small(tr("When you rename a line yourself, its name is locked."), ui.MUTED),
		ui.gap(1, 8),
		ui.hbox({
			ui.button(tr("Show locked lines"), ctx.showLocks, { width = 320, enabled = names + colors > 0,
				tooltip = tr("Lists the lines with a lock, so you can unlock them one by one.") }),
			ui.gap(12, 1),
			ui.button(confirm and tr("Click again to unlock every line") or tr("Unlock all lines"), function()
				if not confirm then ctx.st.confirm:set(true); return end
				ctx.st.confirm:set(false)
				naming.unlockAll()
				ctx.note({ text = tr("Every line is unlocked. Press Rename and recolor all lines now to apply your settings to them."), color = ui.GREEN })
			end, { width = 320, primary = confirm, enabled = names + colors > 0,
				tooltip = tr("Takes Name locked and Color locked off every line. This takes effect at once and does not wait for Save.") }),
			ui.gap(12, 1),
			confirm and ui.button(tr("Cancel"), function() ctx.st.confirm:set(false) end, { width = 110 }) or ui.gap(1, 1),
		}),
	}))
	return ui.scroll(ui.vbox(rows), M.WIDTH, M.BODY_H)
end

return M
