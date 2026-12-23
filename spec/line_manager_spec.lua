-- Line names in the Line Manager: the arrow, the full name and the gliding name.
local mock = require("mock_game")

local DIR = MOD_ID .. "::/line_name_studio/"
local function mod(name) return require(DIR .. name .. ".lua") end

-- the kinds of a node tree, depth first, texts by their text
local function flat(node, out)
	out = out or {}
	if type(node) ~= "table" then return out end
	if node.__kind == "TextView" then out[#out + 1] = node.text
	elseif node.__kind == "ImageView" then out[#out + 1] = node.path:match("loop_%w+") end
	for _i, c in ipairs(node.children or {}) do flat(c, out) end
	flat(node.content, out)
	flat(node.layout, out)
	return out
end
local function first(node, kind)
	if type(node) ~= "table" then return nil end
	if node.__kind == kind then return node end
	for _i, c in ipairs(node.children or {}) do
		local f = first(c, kind)
		if f then return f end
	end
	return first(node.content, kind) or first(node.layout, kind)
end

-- line 20 is a loop: three stops that are not on one straight line. Turns clockwise when flipped.
local function loop(w, name, flipped, mode)
	w.components[302][8].catchmentAreas[1].position.y = flipped and -900 or 900
	w.addLine(20, name, { 200, 201, 202 }, mode or w.MODES.BUS, { 0 })
end

describe("glide", function()
	it("waits, moves to the end, waits and starts over", function()
		mock.reset()
		local g = mod("glide")
		assert.equal(0, g.offset(0.5, 90))
		assert.equal(45, g.offset(g.WAIT_START + 1, 90))
		assert.equal(90, g.offset(g.WAIT_START + 2.5, 90))
		assert.equal(0, g.offset(g.WAIT_START + 2 + g.WAIT_END + 0.1, 90))
	end)
	it("leaves a name that fits alone", function()
		mock.reset()
		local g = mod("glide")
		assert.equal(0, g.offset(3, 0))
		assert.equal(0, g.offset(3, 1))
		assert.equal(0, g.offset(3, nil))
	end)
	it("turns measured widths into pixels with the ruler", function()
		mock.reset()
		local m = mod("glide").measure(0.13, 0.24, 0.04, 40)
		assert.truthy(math.abs(m.distance - 70) < 0.001)
		assert.truthy(math.abs(m.full - 200) < 0.001)
		assert.is_nil(mod("glide").measure(0, 0.24, 0.04, 40))
		assert.is_nil(mod("glide").measure(0.13, 0.24, nil, 40))
	end)
end)

describe("arrows", function()
	it("finds a direction only where it stands on its own", function()
		mock.reset()
		local a = mod("arrows")
		assert.equal(1, #a.places("LC-B-001 CW | Neuquén", "CW"))
		assert.equal(0, #a.places("LC-B-001 CCW | Neuquén", "CW"))
		assert.equal(0, #a.places("CWmbran", "CW"))
		assert.equal(0, #a.places("ÑCW", "CW"))
		assert.equal(1, #a.places("CW", "CW"))
		assert.equal(2, #a.places("LC-H-001 H | X", "H"))
	end)
	it("splits the name of a loop at its direction", function()
		local w = mock.reset()
		loop(w, "LC-B-001 CCW | Santa Cruz")
		local found = mod("arrows").locate(20, "LC-B-001 CCW | Santa Cruz")
		assert.same({ direction = "ccw", before = "LC-B-001 ", after = " | Santa Cruz" }, found)
	end)
	it("shows no arrow for the other direction, or for a line that is no loop", function()
		local w = mock.reset()
		loop(w, "LC-B-001 CW | X")
		assert.is_nil(mod("arrows").locate(20, "LC-B-001 CW | X"))
		assert.is_nil(mod("arrows").locate(11, "Line CW"))
		assert.is_nil(mod("arrows").locate(999, "Line CW"))
	end)
	it("does not take the helicopter type for Horario", function()
		local w = mock.reset()
		_ = function(s) return ({ CW = "B", CCW = "AB" })[s] or s end -- luacheck: ignore 121
		loop(w, "LC-B-001 | X", true)
		assert.is_nil(mod("arrows").locate(20, "LC-B-001 | X")) -- a name from before the mod
		mod("naming").update(20, { role = "LC" })
		assert.truthy(w.names[20]:match("%-B%-"))
		assert.is_nil(mod("arrows").locate(20, w.names[20]))
	end)
	it("finds the direction in a name the mod wrote with earlier settings", function()
		local w = mock.reset()
		loop(w, "Ring", true)
		local store = mod("store")
		local function pattern(before)
			local s = mod("settings").defaults()
			s.patterns.pax = { { b = "role", as = "code" }, { b = "sep", text = "-" }, { b = "number", width = 3 }, { b = "sep", text = " | " },
				{ b = "route", source = "towns", span = "ends", once = true } }
			if before then table.insert(s.patterns.pax, { b = "direction", as = "code", before = before }) end
			store.saveSettings(s)
		end
		pattern(" ")
		mod("naming").update(20, { role = "LC" })
		local name = w.names[20]
		assert.truthy(name:match("%a CW$"), name)
		assert.equal(name, store.line(20).name)
		for _i, before in ipairs({ " | ", false }) do -- another text before it, then no Direction block at all
			pattern(before)
			assert.same({ direction = "cw", before = name:sub(1, -3), after = "" }, mod("arrows").locate(20, name))
		end
	end)
	it("does not take a town's code for a direction", function()
		local w = mock.reset()
		loop(w, "001 | CW", true)
		w.names[100] = "Cedar Woods"
		assert.is_nil(mod("arrows").locate(20, "001 | CW"))
	end)
	it("does not take a number in letters for a direction", function()
		local w = mock.reset()
		_ = function(s) return ({ CW = "H", CCW = "AH" })[s] or s end -- luacheck: ignore 121
		loop(w, "H Ring", true)
		mod("store").setLine(20, { role = "LC", n = 8 })
		assert.is_nil(mod("arrows").locate(20, "H Ring"))
	end)
	it("shows no arrow for a stop whose name reads like a direction", function()
		local w = mock.reset()
		loop(w, "Ring", true)
		w.names[200] = "CW"
		local s = mod("settings").defaults()
		s.patterns.pax = { { b = "number", width = 3 }, { b = "sep", text = " " }, { b = "first_stop" } }
		mod("store").saveSettings(s)
		mod("naming").update(20, { role = "LC" })
		assert.equal("001 CW", w.names[20])
		assert.is_nil(mod("arrows").locate(20, w.names[20]))
		mod("store").saveSettings(mod("settings").defaults()) -- the pattern changed since
		assert.is_nil(mod("arrows").locate(20, w.names[20]))
	end)
	it("looks again when the stops change and the name does not", function()
		local w = mock.reset()
		loop(w, "Ring CW", true)
		assert.equal("cw", mod("arrows").locate(20, "Ring CW").direction)
		w.addLine(20, "Ring CW", { 202, 201, 200 }, w.MODES.BUS, { 0 })
		assert.is_nil(mod("arrows").locate(20, "Ring CW"))
	end)
	it("asks the pattern when the same text stands twice (H: a helicopter and Horario)", function()
		local w = mock.reset()
		_ = function(s) return ({ CW = "B", CCW = "AB" })[s] or s end -- luacheck: ignore 121
		loop(w, "LC-B-001", true)
		local store = mod("store")
		local s = mod("settings").defaults()
		s.patterns.pax = { { b = "role", as = "code" }, { b = "sep", text = "-" }, { b = "type", as = "code" }, { b = "sep", text = "-" },
			{ b = "number", width = 3 }, { b = "direction", before = " " } }
		store.saveSettings(s)
		mod("naming").update(20, { role = "LC" })
		local name = w.names[20]
		assert.truthy(name:match("%-B%-%d+ B$"), name)
		local found = mod("arrows").locate(20, name)
		assert.equal("cw", found.direction)
		assert.equal(name:sub(1, -2), found.before)
		-- a name of the player's own with the text twice: no guess
		assert.is_nil(mod("arrows").locate(20, "B | B"))
	end)
end)

describe("the name in a row", function()
	local PARAMS = { entity = 11, name = "Line 11", class = "font-scale-body, " }
	it("is the game's own text, with the full name as a tooltip when it is cut", function()
		mock.reset()
		local node = mock.render(mod("name_cell").Name, PARAMS)
		local t = first(node, "TextView")
		assert.equal("Line 11", t.text)
		assert.equal("Line 11", t.tooltipWhenClipped)
		assert.is_nil(first(node, "ScrollArea"))
	end)
	it("glides while the mouse is on it, and stops when it leaves", function()
		mock.reset()
		local Name = mod("name_cell").Name
		mock.widths = { TextView = 0.13, view = 0.13, strip = 0.232, Component = 0.032 }
		mock.render(Name, PARAMS)
		mock.mouse({ type = 1 })
		mock.render(Name, PARAMS)
		for _i = 1, 3 do mock.step() end
		mock.time = 1.7 -- a second of moving
		mock.step()
		local node = mock.render(Name, PARAMS)
		local area = first(node, "ScrollArea")
		assert.equal("Line 11", area.meta.tooltip)
		assert.equal("lns:Line 11", area.meta.localKey)
		assert.truthy(math.abs(area.meta.styleSheet.size[1] - 130) < 0.001) -- as wide as the text was
		assert.equal(-45, area.content.meta.styleSheet.padding[4])
		mock.mouse({ type = 2 })
		assert.is_nil(first(mock.render(Name, PARAMS), "ScrollArea"))
	end)
	it("has the right width from the first moment, and glides to the end of the name", function()
		mock.reset()
		local Name = mod("name_cell").Name
		mock.widths = { TextView = 0.2, view = 0.27, strip = 0.332, Component = 0.032 } -- a view not laid out yet
		mock.render(Name, PARAMS)
		mock.mouse({ type = 1 })
		assert.truthy(math.abs(first(mock.render(Name, PARAMS), "ScrollArea").meta.styleSheet.size[1] - 200) < 0.001)
		for _i = 1, 3 do mock.step() end
		mock.time = 0.7 + 100 / 45 + 0.5
		mock.step()
		assert.equal(-100, first(mock.render(Name, PARAMS), "ScrollArea").content.meta.styleSheet.padding[4])
	end)
	it("stays still with the switch off", function()
		mock.reset()
		local s = mod("settings").defaults()
		s.manager.scroll = false
		mod("store").saveSettings(s)
		mock.widths = { TextView = 0.13 }
		local Name = mod("name_cell").Name
		mock.render(Name, PARAMS)
		mock.mouse({ type = 1 })
		assert.is_nil(first(mock.render(Name, PARAMS), "ScrollArea"))
	end)
	it("draws the direction as an arrow, unless the switch is off", function()
		local w = mock.reset()
		loop(w, "LC-B-001 CW | X", true)
		local p = { entity = 20, name = "LC-B-001 CW | X", class = "font-scale-body, " }
		assert.same({ "LC-B-001", "loop_cw", "| X" }, flat(mock.render(mod("name_cell").Name, p)))
		local s = mod("settings").defaults()
		s.manager.arrows = false
		mod("store").saveSettings(s)
		mock.hooks.list = {}
		assert.same({ "LC-B-001 CW | X" }, flat(mock.render(mod("name_cell").Name, p)))
	end)
	it("falls back to the plain text when something fails", function()
		mock.reset()
		mod("store").settings = function() error("broken") end
		assert.same({ "Line 11" }, flat(mock.render(mod("name_cell").Name, PARAMS)))
	end)
end)

describe("the hook", function()
	-- what the game does in one line row, and in a depot row (no color button)
	local function lineRow(entity, name)
		mock.recipeName = "LineAndDepotListEntry"
		mock.hooks.i = 0
		mock.line_react_util.ColorWidget{ entity = entity }
		if name then return mock.builtin.TextView{ meta = { class = "font-scale-body, " }, text = name } end
	end
	local function install() return require(DIR .. "name_hook.script.lua").install(mock.replacementApi) end

	it("replaces the line's name and leaves every other text direct", function()
		mock.reset()
		install()
		assert.is_nil(_react.recipeReplace[1])
		local node = lineRow(11, "Line 11")
		assert.equal("BoxLayout", node.__kind)
		assert.equal("Line 11", first(node, "TextView").tooltipWhenClipped)
		assert.is_nil(_react.recipeReplace[1])
		assert.equal("TextView", mock.builtin.TextView{ text = "Line 11" }.__kind)
	end)
	it("keeps the game's text for depots, texts outside the row and names that just changed", function()
		mock.reset()
		install()
		lineRow(11, nil) -- being renamed: no text is drawn
		mock.recipeName = "SomethingElse"
		assert.equal("TextView", mock.builtin.TextView{ text = "Line 11" }.__kind)
		mock.recipeName = "LineAndDepotListEntry"
		assert.equal("TextView", mock.builtin.TextView{ text = "Depot" }.__kind)
		assert.is_nil(_react.recipeReplace[1])
		assert.equal("TextView", lineRow(11, "Old name").__kind)
	end)
	it("works on top of another mod's color button and text", function()
		mock.reset()
		local colors, texts = 0, 0
		_react.recipeReplace[2] = function(p) colors = colors + 1; return p end
		local theirs = function(p) texts = texts + 1; p.__kind = "Theirs"; return p end
		_react.recipeReplace[1] = theirs
		install()
		lineRow(11, "Line 11")
		assert.equal(1, colors)
		assert.equal(theirs, _react.recipeReplace[1])
		mock.recipeName = "SomethingElse"
		assert.equal("Theirs", mock.builtin.TextView{ text = "x" }.__kind)
	end)
	it("gives the name less room when other columns share the row", function()
		mock.reset()
		install()
		assert.falsy(mod("name_cell").isNarrow())
		_react.recipeReplace[3] = function() end
		assert.truthy(mod("name_cell").isNarrow())
	end)
	it("changes nothing in a game it does not know", function()
		mock.reset()
		mock.recipeIds = {}
		install()
		assert.equal("TextView", lineRow(11, "Line 11").__kind)
	end)
end)

describe("the switches", function()
	it("are on by default, are kept, and go to the other games", function()
		mock.reset()
		local settings = mod("settings")
		assert.same({ arrows = true, scroll = true }, settings.normalize({ v = 1 }).manager)
		local s = settings.normalize({ manager = { arrows = false } })
		assert.same({ arrows = false, scroll = true }, s.manager)
		assert.same(s.manager, settings.shared(s).manager)
		-- shared settings from an older version have none: this game's stay
		assert.same(s.manager, settings.adopt(s, { limit = 50 }).manager)
	end)
end)
