--- Styles for this mod's own classes only (lns-*) and its own window. Stylesheets run without
-- api.engine, so nothing here reads settings.
local ssu = require("::/gui/main/stylesheetutil.lua")

function data()
	local result = {}
	local add = ssu.makeAdder(result)
	-- the window opens in the middle of the screen
	add("Window#kesso247-lns-window, Window#kesso247-lns-welcome", { anchorPoint = { 0.5, 0.5 }, gravity = { 0.5, 0.5 } })
	-- alignment: an inline styleSheet has no gravity, so our layouts carry classes. Without them the
	-- game centers children: columns floated to the middle of the window, table rows drifted apart.
	add("!lns-col > *", { gravity = { 0, 0 } }) -- stacked: from the top, at the left
	add("!lns-top > *", { gravity = { 0, 0 } }) -- side by side, tops in line (columns, panels)
	add("!lns-row > *", { gravity = { 0, 0.5 } }) -- side by side, middles in line (a row of items)
	-- Learned in the game: a BoxLayout shares any room it has to spare out among its items, and a
	-- layout that fills its block spread a short list down the whole block. So every layout of ours
	-- keeps its own size and sits at the top left of whatever holds it.
	add("BoxLayout!lns-col, BoxLayout!lns-top, BoxLayout!lns-row", { gravity = { 0, 0 } })
	-- pieces of one name in the preview: edge to edge, no gap and no padding between them
	add("BoxLayout!lns-tight, !lns-tight > BoxLayout, !lns-tight BoxLayout", { innerSpacing = { 0, 0 } })
	add("TextView!lns-piece", { padding = { 0, 0, 0, 0 }, margin = { 0, 0, 0, 0 } })
	-- line names in the Line Manager (name_cell.lua), which gives each one its width
	add("BoxLayout!lns-name, BoxLayout!lns-name-strip", { gravity = { 0, 0.5 }, innerSpacing = { 0, 0 } })
	add("BoxLayout!lns-name > *, BoxLayout!lns-name-strip > *", { gravity = { 0, 0.5 } })
	add("BoxLayout!lns-name-rest", { gravity = { 0, 0.5 }, innerSpacing = { 0, 0 } })
	add("BoxLayout!lns-name-rest > *", { gravity = { 0, 0 } })
	-- No bar under the name. ScrollBarPolicy.Simple draws a thin line that these rules don't reach (seen in the
	-- game), so name_cell.lua uses AsNeeded.
	add("ScrollArea!lns-name-view ScrollBar", { visibility = "transparent" })
	add("ScrollArea!lns-name-view ScrollBar!horizontal", { size = { -1, 0 }, minSize = { 0, 0 }, maxSize = { -1, 0 }, margin = { 0, 0, 0, 0 } })
	add("ImageView!lns-loop", { size = { 14, 14 }, margin = { 0, 3, 0, 3 }, padding = { 0, 0, 0, 0 } })
	add("ImageView!lns-last", { size = { 14, 14 }, margin = { 0, 0, 0, 3 }, padding = { 0, 0, 0, 0 } })
	add("TextView!lns-twin", { size = { -1, 1 }, alphaScale = 0, gravity = { 0, 0 }, margin = { 0, 0, 0, 0 }, padding = { 0, 1, 0, 1 } })
	add("ImageView!lns-ruler", { alphaScale = 0, margin = { 0, 0, 0, 0 }, padding = { 0, 0, 0, 0 } })
	-- Buttons (ui.button). A fill lighter than the window and an edge around it, so a button looks like
	-- one before the mouse is on it. Fixed colors, from the game's palette, so they never go missing.
	local button = { fill = { 0.263, 0.306, 0.349, 1 }, edge = { 0.451, 0.537, 0.627, 1 } }
	local on = { fill = { 0.227, 0.388, 0.565, 1 }, edge = { 0.498, 0.698, 0.902, 1 } }
	local bright, white = { 0.616, 0.765, 0.918, 1 }, { 1, 1, 1, 1 }
	add("Button!lns-button", { backgroundColor1 = button.fill, borderColor = button.edge })
	add("Button!lns-button:hover", { backgroundColor1 = { 0.322, 0.376, 0.431, 1 }, borderColor = bright })
	add("Button!lns-button:active", { backgroundColor1 = { 0.169, 0.200, 0.231, 1 }, borderColor = bright })
	add("Button!lns-button-on", { backgroundColor1 = on.fill, borderColor = on.edge })
	add("Button!lns-button-on:hover", { backgroundColor1 = { 0.267, 0.455, 0.659, 1 }, borderColor = white })
	add("Button!lns-button-on:active", { backgroundColor1 = { 0.180, 0.310, 0.451, 1 }, borderColor = white })
	add("Button!lns-button:disabled, Button!lns-button-on:disabled", { backgroundColor1 = { 0.169, 0.192, 0.216, 1 }, borderColor = { 0.239, 0.271, 0.302, 1 } })
	-- colored buttons (ui.chip): the fill is inline, so the mouse shows on the edge
	add("Button!lns-chip, Button!lns-chip-on, Button!lns-chip-dim, Button!lns-chip-sep", { borderColor = button.edge })
	add("Button!lns-chip-dim", { borderColor = { 0.337, 0.404, 0.471, 1 } })
	add("Button!lns-chip-sep", { borderColor = bright })
	add("Button!lns-chip-on, Button!lns-chip:hover, Button!lns-chip-on:hover, Button!lns-chip-dim:hover, Button!lns-chip-sep:hover", { borderColor = white })
	add("Button!lns-chip:active, Button!lns-chip-on:active, Button!lns-chip-dim:active, Button!lns-chip-sep:active", { borderColor = bright })
	local ok, colors = pcall(function()
		return api.gui.genericRep.get(api.gui.genericRep.find("::/gui/main/default_colors.gres")).data
	end)
	if ok and colors then
		-- the toolbar button: filled like the other buttons up there (a plain Button has no fill)
		add("Button!lns-toolbar", { backgroundColor1 = colors.BaseDark })
		add("Button!lns-toolbar:hover", { backgroundColor1 = colors.BaseDarkMedium })
		-- switches and tabs: no button frame of their own (their content draws the look)
		add("Button!lns-flat, Button!lns-tab", { backgroundColor1 = colors.Invisible, borderColor = colors.Invisible })
		add("Button!lns-flat:hover, Button!lns-tab:hover", { backgroundColor1 = colors.Invisible, borderColor = colors.BaseVeryLight })
		add("Button!lns-tab-on", { backgroundColor1 = { 0.157, 0.188, 0.216, 1 }, borderColor = colors.Invisible })
	end
	return result
end
