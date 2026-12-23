--- The first time the mod runs in a save that already has lines: every line gets both locks, so the mod
-- changes nothing the player made, and a small window says so and offers to take the locks off.
-- A save where the player already pressed Save and rename never sees it.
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

local tr = i18n.tr
local welcome = {}

welcome.EVERY = 45 -- steps between two looks, until it is clear whether to show the window
welcome.EMPTY = 5 -- looks in a row without a line before the save counts as a new game (one can be a failed read)

local WIDTH = 640
local WRAP = 95 -- characters per line of text
local step, decided, isOpen, count, empty = 0, false, false, 0, 0
local Window

local function close()
	if not isOpen then return end -- removing the window calls onClose again
	isOpen = false
	local windows = gameGlobals.getDefaultWindowApi()
	if windows then pcall(windows.removeAllWindows, Window) end
end

local function unlockAndOpen()
	naming.unlockAll()
	log.info("first run: every line unlocked")
	close()
	require(MOD .. "::/line_name_studio/studio.lua").open()
end

welcome.Content = react.RegisterRecipe("Kesso247LineNameStudioWelcomeContent", function()
	local ok, node = pcall(function()
		local function line(s) return ui.text(ui.wrap(s, WRAP), ui.WHITE) end
		return ui.blockOf({ size = { WIDTH, -1 }, padding = { 10, 14, 14, 14 } }, {
			ui.text(tr("Line Name Studio is new in this game"), ui.AMBER),
			ui.gap(1, 10),
			line(tr("Your lines are locked ({n}). The mod won't change their names or colors.", { n = count })),
			ui.gap(1, 8),
			line(tr("Unlock them if you want the mod to name and color them too. Even then, nothing changes until you press Save and rename all lines.")),
			ui.gap(1, 8),
			line(tr("After your first save, new lines get their names and colors from the mod.")),
			ui.gap(1, 8),
			line(tr("You can lock or unlock one line in its window, or unlock all of them later under Settings, Locks.")),
			ui.gap(1, 16),
			ui.hbox({
				ui.button(tr("Keep them locked"), close, { primary = true, width = 200 }),
				ui.gap(10, 1),
				ui.button(tr("Unlock all and open the studio"), unlockAndOpen, { width = 290 }),
			}),
		}, true)
	end)
	if ok then return ui.hbox({ node }) end
	log.info("first-run window failed: " .. tostring(node))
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

local function look()
	local d = store.data()
	-- a record without a Save: the player already set a role or a lock in the line window
	if d.started or d.welcomed or next(d.lines) ~= nil then decided = true; return end
	local lines = facts.lines()
	local windows = gameGlobals.getDefaultWindowApi()
	if lines == nil or not windows then return end -- not ready yet: look again
	if #lines == 0 and empty + 1 < welcome.EMPTY then empty = empty + 1; return end
	decided = true
	d.welcomed = true
	if #lines == 0 then -- a new game: nothing to protect, also not when it is loaded again
		store.touch()
		store.write()
		return
	end
	count = naming.lockAll()
	log.info("first run in this save: locked " .. count .. " line(s)")
	isOpen = true
	windows.addSingletonWindow(Window, {})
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
