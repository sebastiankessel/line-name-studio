--- The Settings tab: the switches (saved with Save), and two actions that run at once:
-- rename and recolor every line now, and unlock every line.
local MOD = "kesso247_line_name_studio"
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")
local auto = require(MOD .. "::/line_name_studio/auto.lua")

local tr = i18n.tr
local M = {}

M.WIDTH, M.BODY_H = 1260, 560

--- How many lines have a lock: names, colors.
local function lockCounts()
	local names, colors = 0, 0
	for _k, rec in pairs(store.data().lines or {}) do
		if rec.nameLock then names = names + 1 end
		if rec.colorLock then colors = colors + 1 end
	end
	return names, colors
end

local function unlockAll()
	for _k, rec in pairs(store.data().lines or {}) do
		rec.nameLock, rec.colorLock = nil, nil
	end
	store.touch()
	store.write()
	naming.clearCache()
end

local function section(title, rows)
	local out = { ui.text(title, ui.AMBER), ui.gap(1, 6) }
	for _i, r in ipairs(rows) do out[#out + 1] = r end
	out[#out + 1] = ui.gap(1, 20)
	return out
end

function M.render(ctx)
	local d = ctx.d
	local rows = {}
	local function add(list) for _i, r in ipairs(list) do rows[#rows + 1] = r end end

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
	}))

	local names, colors = lockCounts()
	local confirm = ctx.st.confirm:old()
	add(section(tr("Locks"), {
		ui.small(tr("{names} lines have Name locked and {colors} have Color locked. A locked line keeps its name or color when the mod renames or recolors lines.",
			{ names = names, colors = colors }), ui.MUTED),
		ui.gap(1, 8),
		ui.hbox({
			ui.button(confirm and tr("Click again to unlock every line") or tr("Unlock all lines"), function()
				if not confirm then ctx.st.confirm:set(true); return end
				ctx.st.confirm:set(false)
				unlockAll()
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
