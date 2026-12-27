--- The first time the mod runs in a save that already has lines: every line gets both locks, so the mod
-- changes nothing the player made, and a small window says so and offers to take the locks off.
-- In every game that is new to the mod, also one without lines, the window offers to start with Kesso's choice or with
-- the settings the other games share; else the game has the mod's defaults. No offer when the player chose a setup for
-- new games: the game has that one already.
-- A save where the player already pressed Save and rename never sees it. Such a save gets another message
-- when its lines don't match the shared settings any more, because another game changed them.
local MOD = "kesso247_line_name_studio"
local req = ug_require or require
local react = req("::/gui/main/react.lua")
local builtin = req("::/gui/main/builtin.lua")
local gameGlobals = req("::/gui/main/game_react_globals.tl")

local log = require(MOD .. "::/line_name_studio/log.lua")
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")
local auto = require(MOD .. "::/line_name_studio/auto.lua")
local setups = require(MOD .. "::/line_name_studio/setups.lua")

local tr = i18n.tr
local welcome = {}

welcome.EVERY = 45 -- steps between two looks, until it is clear whether to show the window
welcome.EMPTY = 5 -- looks in a row without a line before the save counts as a new game (one can be a failed read)

local WIDTH = 640
local WRAP = 95 -- characters per line of text
local mode = "first" -- which message: "first", "empty" (no lines yet) or "changed"
local offer = nil -- { shared = other games share settings } while the player can choose what to start with
local step, decided, isOpen, count, empty = 0, false, false, 0, 0
local Window

local function close()
	if not isOpen then return end -- removing the window calls onClose again
	isOpen = false
	local windows = gameGlobals.getDefaultWindowApi()
	if windows then pcall(windows.removeAllWindows, Window) end
end

local function openStudio()
	close()
	require(MOD .. "::/line_name_studio/studio.lua").open()
end

local function unlockAndOpen()
	naming.unlockAll()
	log.info("first run: every line unlocked")
	openStudio()
end

local function renameNow()
	naming.clearCache()
	auto.renameAll(facts.lines() or {})
	close()
end

local function changedRows(line)
	local rows = {
		ui.text(tr("Your naming settings changed in another game"), ui.AMBER),
		ui.gap(1, 10),
		line(tr("This game now uses the new settings, but its lines still have the names from before. Lines that get a new name: {n}.", { n = count })),
	}
	if store.changed and store.changed.colors then
		rows[#rows + 1] = ui.gap(1, 8)
		rows[#rows + 1] = line(tr("The colors changed too. Renaming also updates them."))
	end
	rows[#rows + 1] = ui.gap(1, 8)
	rows[#rows + 1] = line(tr("Locked lines stay as they are. You can also rename later with Save and rename all lines."))
	rows[#rows + 1] = ui.gap(1, 16)
	rows[#rows + 1] = ui.hbox({
		ui.button(tr("Rename now"), renameNow, { primary = true, width = 180 }),
		ui.gap(10, 1),
		ui.button(tr("Open the studio"), openStudio, { width = 180 }),
		ui.gap(10, 1),
		ui.button(tr("Later"), close, { width = 120 }),
	})
	return rows
end

-- what to start with; picked: the state with the message of the choice made, or { sure } while a button asks for a
-- second click because the player changed something in the studio already
local function offerRows(line, picked)
	if offer == nil then return {} end
	local done = picked:old()
	local sure = done and done.sure
	if done and not sure then return { ui.gap(1, 14), ui.text(ui.wrap(done.text, WRAP), done.color) } end
	local function choose(id, label, start, message)
		return ui.button(sure == id and tr("Drop my changes") or label, function()
			if store.started() then
				picked:set({ text = tr("You already saved settings in this game. To load a setup, use the Personal Setups tab."), color = ui.AMBER })
			elseif sure ~= id and store.hasEdits() then
				picked:set({ sure = id })
			elseif start() then
				log.info("this game starts with a choice from the first message")
				picked:set({ text = message, color = ui.GREEN })
			else
				picked:set({ text = tr("Could not save your changes. See stdout.txt."), color = ui.RED })
			end
		end, { width = 420, primary = sure == id })
	end
	local name = tr("Kesso's choice")
	local rows = {
		ui.gap(1, 14),
		line(tr("Do you want to start with {name}, the setup the author of this mod plays with? Otherwise the mod starts with its default settings. You can change this later on the Personal Setups tab.", { name = name })),
		ui.gap(1, 8),
		choose("kesso", tr("Yes, load {name}", { name = name }), function() return store.startWith(setups.kesso()) end,
			tr("{name} is loaded. Your lines change when you press Save and rename all lines.", { name = name })),
	}
	if offer.shared then
		rows[#rows + 1] = ui.gap(1, 6)
		rows[#rows + 1] = choose("shared", tr("Use the settings of my other games"), store.startShared,
			tr("This game has the settings of your other games. Your lines change when you press Save and rename all lines."))
	end
	return rows
end

local function emptyRows(line, picked)
	local rows = {
		ui.text(tr("Line Name Studio is new in this game"), ui.AMBER),
		ui.gap(1, 10),
		line(tr("After your first save, new lines get their names and colors from the mod.")),
	}
	for _i, r in ipairs(offerRows(line, picked)) do rows[#rows + 1] = r end
	rows[#rows + 1] = ui.gap(1, 16)
	if picked:old() and not picked:old().sure then
		rows[#rows + 1] = ui.hbox({
			ui.button(tr("Open the studio"), openStudio, { primary = true, width = 200 }),
			ui.gap(10, 1),
			ui.button(tr("Close"), close, { width = 120 }),
		})
	else
		rows[#rows + 1] = ui.button(tr("No, start with the default settings"), close, { width = 420 })
	end
	return rows
end

welcome.Content = react.RegisterRecipe("Kesso247LineNameStudioWelcomeContent", function()
	local picked = react.useState(nil)
	local ok, node = pcall(function()
		local function line(s) return ui.text(ui.wrap(s, WRAP), ui.WHITE) end
		if mode == "changed" then return ui.blockOf({ size = { WIDTH, -1 }, padding = { 10, 14, 14, 14 } }, changedRows(line), true) end
		if mode == "empty" then return ui.blockOf({ size = { WIDTH, -1 }, padding = { 10, 14, 14, 14 } }, emptyRows(line, picked), true) end
		local rows = {
			ui.text(tr("Line Name Studio is new in this game"), ui.AMBER),
			ui.gap(1, 10),
			line(tr("Your lines are locked ({n}). The mod won't change their names or colors.", { n = count })),
			ui.gap(1, 8),
			line(tr("Unlock them if you want the mod to name and color them too. Even then, nothing changes until you press Save and rename all lines.")),
			ui.gap(1, 8),
			line(tr("After your first save, new lines get their names and colors from the mod.")),
			ui.gap(1, 8),
			line(tr("You can lock or unlock one line in its window, or unlock all of them later under Tools, Locks.")),
		}
		for _i, r in ipairs(offerRows(line, picked)) do rows[#rows + 1] = r end
		rows[#rows + 1] = ui.gap(1, 16)
		rows[#rows + 1] = ui.hbox({
			ui.button(tr("Keep them locked"), close, { primary = true, width = 200 }),
			ui.gap(10, 1),
			ui.button(tr("Unlock all and open the studio"), unlockAndOpen, { width = 290 }),
		})
		return ui.blockOf({ size = { WIDTH, -1 }, padding = { 10, 14, 14, 14 } }, rows, true)
	end)
	if ok then return ui.hbox({ node }) end
	log.info("message window failed: " .. tostring(node))
	return ui.vbox({ ui.text(tr("Line Name Studio hit an error. See stdout.txt."), ui.RED) })
end)

Window = react.RegisterWrapperRecipe("Kesso247LineNameStudioWelcome", builtin.Window, function()
	return builtin.Window{
		id = "kesso247-lns-welcome",
		title = tr("Line Name Studio"),
		closable = true,
		movable = true,
		initialX = 0.5,
		initialY = 0.5,
		onClose = close,
		content = builtin.BoxLayout{
			orientation = builtin.type.Orientation.Vertical,
			children = { welcome.Content({}) },
		},
	}
end)
welcome.Window = Window

local function show(which, windows)
	mode, isOpen = which, true
	windows.addSingletonWindow(Window, {})
end

--- Another game changed the shared settings: say so when lines here would get other names or colors.
local function lookChanged()
	local lines = facts.lines()
	local windows = gameGlobals.getDefaultWindowApi()
	if lines == nil or not windows then return end
	if #lines == 0 and empty + 1 < welcome.EMPTY then empty = empty + 1; return end
	decided = true
	count = naming.countChanges(store.settings(), i18n.lang())
	log.info("settings changed in another game: " .. count .. " line(s) would get a new name")
	if count > 0 or (store.changed.colors and #lines > 0) then show("changed", windows) end
end

local function look()
	local d = store.data()
	if store.readFailed then decided = true; return end
	if d.started and store.changed then return lookChanged() end
	-- a record without a Save: the player already set a role or a lock in the line window
	if d.started or d.welcomed or next(d.lines) ~= nil then decided = true; return end
	local lines = facts.lines()
	local windows = gameGlobals.getDefaultWindowApi()
	if lines == nil or not windows then return end -- not ready yet: look again
	if #lines == 0 and empty + 1 < welcome.EMPTY then empty = empty + 1; return end
	decided = true
	d.welcomed = true
	offer = not store.chosen and { shared = store.others() ~= nil } or nil
	if #lines == 0 then -- a new game: nothing to protect, also not when it is loaded again
		store.touch()
		store.write()
		if offer then show("empty", windows) end
		return
	end
	count = naming.lockAll()
	log.info("first run in this save: locked " .. count .. " line(s)")
	show("first", windows)
end

--- Called on every game step. Never throws.
function welcome.tick()
	if decided then return end
	step = step + 1
	if step % welcome.EVERY ~= 0 then return end
	local ok, err = pcall(look)
	if not ok then
		decided = true
		log.once("the first-run message failed: " .. tostring(err))
	end
end

return welcome
