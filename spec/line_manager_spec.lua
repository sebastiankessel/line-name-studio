-- Line names in the Line Manager: the arrow, the full name and the gliding name.
local mock = require("mock_game")

local DIR = MOD_ID .. "::/line_name_studio/"
local function mod(name) return require(DIR .. name .. ".lua") end

-- the kinds of a node tree, depth first, texts by their text; without the hidden text and picture that measure a row
local function hidden(node) return node.meta ~= nil and ((node.meta.class or ""):find("lns-twin", 1, true)
	or (node.meta.class or ""):find("lns-ruler", 1, true)) ~= nil end
local function flat(node, out)
	out = out or {}
	if type(node) ~= "table" then return out end
	if node.__kind == "TextView" then if node.text ~= "" and not hidden(node) then out[#out + 1] = (node.text:gsub("\194\160", "")) end
	elseif node.__kind == "ImageView" and not hidden(node) then out[#out + 1] = node.path:match("loop_%w+") end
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

-- line 20 is a loop: three stops in a triangle. Turns clockwise when flipped.
local function loop(w, name, flipped, mode)
	local p = w.components[302][8].catchmentAreas[1].position
	p.x, p.y = 500, flipped and -900 or 900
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
	-- passenger lines get a number, their town, and the direction with this text around it
	local function pattern(before, after, as)
		local s = mod("settings").defaults()
		s.patterns.pax = { { b = "role", as = "code" }, { b = "sep", text = "-" }, { b = "type", as = "code" }, { b = "sep", text = "-" },
			{ b = "number", width = 3 } }
		if before then table.insert(s.patterns.pax, { b = "direction", as = as or "code", before = before, after = after or "" }) end
		mod("store").saveSettings(s)
	end
	it("finds a direction only with the text the block writes around it", function()
		mock.reset()
		local a = mod("arrows")
		assert.equal(1, #a.places("LC-B-001 CW | Neuquén", "CW"))
		assert.equal(0, #a.places("LC-B-001 CCW | Neuquén", "CW"))
		assert.equal(0, #a.places("CWmbran", "CW"))
		assert.equal(0, #a.places("ÑCW", "CW"))
		assert.equal(2, #a.places("LC-H-001 H | X", "H"))
		assert.equal(1, #a.places("LC-H-001 H | X", "H", " "))
		assert.equal(1, #a.places("Misiones | CW", "CW", " | "))
		assert.equal(0, #a.places("Misiones CW", "CW", " | "))
		assert.equal(1, #a.places("Misiones (CW) x", "CW", " (", ")"))
		assert.equal(0, #a.places("Misiones (CW x", "CW", " (", ")"))
		assert.equal(1, #a.places("CW | Misiones", "CW", " ", " | ")) -- the name's ends lose their spaces
		assert.equal(1, #a.places("Misiones CW", "CW", " ", " "))
	end)
	it("keeps the text before and after in the name", function()
		local w = mock.reset()
		loop(w, "LC-B-001 | CCW | Santa Cruz")
		pattern(" | ")
		assert.same({ direction = "ccw", before = "LC-B-001 | ", after = " | Santa Cruz" }, mod("arrows").locate(20, "LC-B-001 | CCW | Santa Cruz"))
	end)
	it("shows no arrow for a direction written in another way, or with no Direction block", function()
		local w = mock.reset()
		loop(w, "Misiones CW", true)
		pattern(" | ")
		assert.is_nil(mod("arrows").locate(20, "Misiones CW"))
		pattern(" ")
		assert.equal("cw", mod("arrows").locate(20, "Misiones CW").direction)
		pattern(" ", "", "word")
		assert.is_nil(mod("arrows").locate(20, "Misiones CW"))
		assert.equal("Misiones ", mod("arrows").locate(20, "Misiones Clockwise").before)
		pattern(nil)
		assert.is_nil(mod("arrows").locate(20, "Misiones CW"))
	end)
	it("finds a direction with no text around it, after the space the name gets there", function()
		local w = mock.reset()
		loop(w, "Ring", true)
		local s = mod("settings").defaults()
		s.patterns.pax = { { b = "role", as = "code" }, { b = "sep", text = " | " }, { b = "first_town" }, { b = "direction", as = "code", before = "", after = "" } }
		mod("store").saveSettings(s)
		mod("naming").update(20, { role = "LC" })
		assert.equal("LC | Santa Cruz CW", w.names[20])
		assert.same({ direction = "cw", before = "LC | Santa Cruz ", after = "" }, mod("arrows").locate(20, w.names[20]))
	end)
	it("shows no arrow for the other direction, or for a line that is no loop", function()
		local w = mock.reset()
		loop(w, "LC-B-001 CW | X")
		pattern(" ")
		assert.is_nil(mod("arrows").locate(20, "LC-B-001 CW | X"))
		assert.is_nil(mod("arrows").locate(12, "Line CW"))
		assert.is_nil(mod("arrows").locate(999, "Line CW"))
	end)
	it("looks again when the stops change and the name does not", function()
		local w = mock.reset()
		loop(w, "Ring CW", true)
		pattern(" ")
		assert.equal("cw", mod("arrows").locate(20, "Ring CW").direction)
		w.addLine(20, "Ring CW", { 202, 201, 200 }, w.MODES.BUS, { 0 })
		assert.is_nil(mod("arrows").locate(20, "Ring CW"))
	end)
	it("shows no arrow on a line that is not Local, also right after a role click", function()
		local w = mock.reset()
		loop(w, "LC-B-001", true)
		pattern(" ")
		mod("naming").update(20, { force = true })
		local name = w.names[20]
		assert.equal("cw", mod("arrows").locate(20, name).direction)
		mod("naming").setLock(20, "name", true)
		mod("naming").setRole(20, "RG")
		assert.equal(name, w.names[20]) -- locked: the text stays, as text
		assert.is_nil(mod("arrows").locate(20, name))
	end)
	it("does not take the vehicle type for the direction (H: a helicopter and Horario)", function()
		local w = mock.reset()
		_ = function(s) return ({ CW = "B", CCW = "AB" })[s] or s end -- luacheck: ignore 121
		loop(w, "LC-B-001", true)
		pattern(" ")
		assert.is_nil(mod("arrows").locate(20, "LC-B-001 | X"))
		mod("naming").update(20, { role = "LC" })
		local name = w.names[20]
		assert.truthy(name:match("%-B%-%d+ B$"), name)
		assert.equal(name:sub(1, -2), mod("arrows").locate(20, name).before)
		pattern("-") -- now the type matches too: the pattern tells which one it is
		mod("naming").update(20, { role = "LC" })
		name = w.names[20]
		assert.truthy(name:match("%-B%-%d+%-B$"), name)
		assert.equal(name:sub(1, -2), mod("arrows").locate(20, name).before)
		pattern("") -- no text around it: a lone type code in a name of the player's own is no direction
		assert.is_nil(mod("arrows").locate(20, "LC-B-001 | Centro"))
		assert.is_nil(mod("arrows").locate(20, "X-B-B")) -- a name of the player's own with it twice: no guess
	end)
end)

describe("the name in a row", function()
	local function withDirection()
		local s = mod("settings").defaults()
		s.patterns.pax = { { b = "role", as = "code" }, { b = "direction", as = "code", before = " | " } }
		return s
	end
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
		mock.widths = { TextView = 0.13, view = 0.13, strip = 0.232, ruler = 0.032 }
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
		mock.widths = { TextView = 0.2, view = 0.27, strip = 0.332, ruler = 0.032 } -- a view not laid out yet
		mock.render(Name, PARAMS)
		mock.mouse({ type = 1 })
		assert.truthy(math.abs(first(mock.render(Name, PARAMS), "ScrollArea").meta.styleSheet.size[1] - 200) < 0.001)
		for _i = 1, 3 do mock.step() end
		mock.time = 0.7 + 104 / 45 + 0.5
		mock.step()
		assert.equal(-104, first(mock.render(Name, PARAMS), "ScrollArea").content.meta.styleSheet.padding[4])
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
	it("draws the direction as an arrow, with the text before it and the room the text had", function()
		local w = mock.reset()
		local Name = mod("name_cell").Name
		loop(w, "LC-B-001 | CW | X", true)
		mod("store").saveSettings(withDirection())
		local p = { entity = 20, name = "LC-B-001 | CW | X", class = "font-scale-body, " }
		mock.widths = { TextView = 0.3, ruler = 0.032, view = 0.3, strip = 0.232 }
		assert.same({ "LC-B-001 | CW | X" }, flat(mock.render(Name, p))) -- plain until its room is known
		local measure = mock.steps[1]
		for _i = 1, 3 do measure() end
		local node = mock.render(Name, p)
		assert.same({ "LC-B-001 |", "loop_cw", "| X" }, flat(node))
		assert.truthy(math.abs(first(node, "ScrollArea").meta.styleSheet.size[1] - 300) < 0.001)
		for _i = 1, 3 do mock.step() end
		node = mock.render(Name, p)
		assert.is_nil(first(node, "ScrollArea")) -- it fits: its own width, nothing to cut it
		assert.same({ "LC-B-001 |", "loop_cw", "| X" }, flat(node))
		local s = withDirection()
		s.manager.arrows = false
		mod("store").saveSettings(s)
		assert.same({ "LC-B-001 | CW | X" }, flat(mock.render(Name, p)))
	end)
	it("keeps an arrow at the end of a long name out of the part that moves", function()
		local w = mock.reset()
		local Name = mod("name_cell").Name
		loop(w, "LC-B-001 | CW", true)
		mod("store").saveSettings(withDirection())
		local p = { entity = 20, name = "LC-B-001 | CW", class = "" }
		mock.widths = { TextView = 0.24, ruler = 0.032, view = 0.22, strip = 0.332 }
		mock.render(Name, p)
		for _i = 1, 3 do mock.steps[1]() end
		local node = mock.render(Name, p)
		assert.same({ "LC-B-001 |", "loop_cw" }, flat(node))
		local area = first(node, "ScrollArea")
		assert.same({ "LC-B-001 |" }, flat(area))
		assert.truthy(math.abs(area.meta.styleSheet.size[1] - 223) < 0.001) -- 240 without the arrow's 17
		mock.mouse({ type = 1 })
		mock.render(Name, p)
		for _i = 1, 3 do mock.step() end
		mock.time = 0.7 + 81 / 45 + 0.5
		mock.step()
		assert.equal(-81, first(mock.render(Name, p), "ScrollArea").content.meta.styleSheet.padding[4])
	end)
	it("lets a name that fits, with its arrow at the end, take its own width", function()
		local w = mock.reset()
		local Name = mod("name_cell").Name
		loop(w, "LC-B-001 | CW", true)
		mod("store").saveSettings(withDirection())
		local p = { entity = 20, name = "LC-B-001 | CW", class = "" }
		mock.widths = { TextView = 0.174, ruler = 0.032, view = 0.157, strip = 0.032 + 0.156 }
		mock.render(Name, p)
		for _i = 1, 3 do mock.steps[1]() end
		mock.render(Name, p)
		for _i = 1, 3 do mock.step() end
		for _i = 1, 2 do -- also with the mouse on it
			local node = mock.render(Name, p)
			assert.is_nil(first(node, "ScrollArea"))
			assert.same({ "LC-B-001 |", "loop_cw" }, flat(node))
			mock.mouse({ type = 1 })
		end
	end)
	it("runs nothing on each frame once it is drawn, and still follows the switches", function()
		local w = mock.reset()
		local Name = mod("name_cell").Name
		mock.render(Name, PARAMS)
		assert.equal(0, #mock.steps) -- a name without an arrow: most rows
		loop(w, "LC-B-001 | CW | X", true)
		mod("store").saveSettings(withDirection())
		local p = { entity = 20, name = "LC-B-001 | CW | X", class = "" }
		mock.hooks.list = {}
		mock.widths = { TextView = 0.3, ruler = 0.032, view = 0.3, strip = 0.232 }
		mock.render(Name, p)
		for _i = 1, 3 do mock.step() end
		mock.render(Name, p)
		for _i = 1, 3 do mock.step() end
		assert.same({ "LC-B-001 |", "loop_cw", "| X" }, flat(mock.render(Name, p)))
		assert.equal(0, #mock.steps) -- measured and at rest
		mod("store").setSwitch("manager", "arrows", false)
		for _i, fn in ipairs(mock.timers) do fn() end
		assert.same({ "LC-B-001 | CW | X" }, flat(mock.render(Name, p)))
		mod("store").setSwitch("manager", "arrows", true)
		for _i, fn in ipairs(mock.timers) do fn() end
		mock.render(Name, p)
		assert.equal(1, #mock.steps) -- its room is measured again
		mod("store").setSwitch("manager", "scroll", false)
		mock.mouse({ type = 1 }) -- before the timer: this width is the old look's
		mock.render(Name, p)
		assert.equal(1, #mock.steps)
	end)
	-- An arrow name of 300 pixels (without an arrow at its end), drawn and measured in a row with this much room.
	-- After that, mock.widths says what the row gives: twin while the name is cut, TextView while it fits.
	local LONG = { entity = 20, name = "LC-B-001 | CW | X", class = "font-scale-body, " }
	local Name
	local function drawn(room, name)
		local w = mock.reset()
		Name = mod("name_cell").Name
		LONG.name = name or "LC-B-001 | CW | X"
		loop(w, LONG.name, true)
		mod("store").saveSettings(withDirection())
		mock.widths = { TextView = room, twin = room, view = room, ruler = 0.032, strip = 0.332, ImageView = room }
		mock.render(Name, LONG)
		for _i = 1, 3 do mock.step() end
		mock.render(Name, LONG)
		for _i = 1, 3 do mock.step() end
		return mock.render(Name, LONG)
	end
	-- the timers of the row, n times, with the row drawn again after each
	local function wait(n)
		local node
		for _i = 1, n or 4 do
			for _j, fn in ipairs(mock.timers) do fn() end
			mod("looks").run() -- the step of the button
			node = mock.render(Name, LONG)
		end
		return node
	end
	local function near(expected, value) assert.truthy(value and math.abs(value - expected) < 0.01, tostring(value) .. " instead of " .. expected) end
	local function areaWidth(node)
		local area = first(node, "ScrollArea")
		return area and area.meta.styleSheet.size[1]
	end
	local function shift(node) return first(node, "ScrollArea").content.meta.styleSheet.padding[4] end

	it("takes the new room when the row grows, without a hover", function()
		near(200, areaWidth(drawn(0.2)))
		mock.widths.twin = 0.25
		near(250, areaWidth(wait()))
		mock.widths.twin, mock.widths.TextView = 0.4, 0.4
		local node = wait()
		assert.is_nil(first(node, "ScrollArea")) -- it fits now
		assert.same({ "LC-B-001 |", "loop_cw", "| X" }, flat(node))
	end)
	it("takes less room when the row shrinks, without a hover", function()
		assert.is_nil(first(drawn(0.4), "ScrollArea")) -- it fits
		mock.widths.TextView, mock.widths.twin = 0.25, 0.25 -- its pieces are squeezed
		near(250, areaWidth(wait()))
		mock.widths.twin = 0.15 -- and again while it is cut
		near(150, areaWidth(wait()))
	end)
	it("glides to the end of the name after the row grew with the mouse on it", function()
		drawn(0.2)
		mock.mouse({ type = 1 })
		mock.render(Name, LONG)
		mock.step()
		mock.widths.twin = 0.25
		near(250, areaWidth(wait()))
		mock.time = 0.7 + 54 / 45 + 0.5
		mock.step()
		near(-54, shift(mock.render(Name, LONG))) -- 300 - 250, and the tail of 4
		mock.widths.twin, mock.widths.TextView = 0.4, 0.4
		assert.is_nil(first(wait(), "ScrollArea"))
	end)
	it("glides to the end of the name after the row shrank with the mouse on it", function()
		drawn(0.4)
		mock.mouse({ type = 1 })
		mock.render(Name, LONG)
		mock.widths.TextView, mock.widths.twin = 0.15, 0.15
		near(150, areaWidth(wait()))
		mock.step()
		mock.time = 0.7 + 154 / 45 + 0.5
		mock.step()
		near(-154, shift(mock.render(Name, LONG)))
	end)
	it("follows the room with an arrow at its end too", function()
		near(183, areaWidth(drawn(0.2, "LC-B-001 | CW")))
		mock.widths.twin = 0.25
		near(233, areaWidth(wait()))
		mock.widths.twin, mock.widths.ImageView = 0.4, 0.317
		local node = wait()
		assert.is_nil(first(node, "ScrollArea"))
		assert.same({ "LC-B-001 |", "loop_cw" }, flat(node))
		mock.widths.twin, mock.widths.ImageView = 0.2, 0.2
		near(183, areaWidth(wait()))
	end)
	it("glides to the last letter: the rulers are pictures, and long where there is room for it", function()
		drawn(0.2)
		mock.mouse({ type = 1 })
		mock.render(Name, LONG)
		mock.step()
		mock.time = 0.7 + 104 / 45 + 0.5
		mock.step()
		near(-104, shift(mock.render(Name, LONG))) -- a text as ruler gave 200 as 189 and 300 as 284, so 99
	end)
	it("looks at the rows from the step of the button", function()
		mock.reset()
		local button = require(DIR .. "button.script.lua").ModButton
		mock.render(button, {})
		local n = 0
		mod("looks").add(function() error("one that fails") end)
		mod("looks").add(function() n = n + 1 end)
		for _i = 1, 2 do for _j, fn in ipairs(mock.steps) do fn() end end
		assert.equal(1, n)
	end)
	it("does not measure a text that is gone when the mouse comes", function()
		drawn(0.2)
		mock.widths.TextView = 0.5 -- the game answers for another node (seen in the game: 32 pixels)
		mock.mouse({ type = 1 })
		near(200, areaWidth(mock.render(Name, LONG)))
	end)
	it("waits until the row has settled, and is never drawn as plain text in between", function()
		drawn(0.2)
		mock.widths.twin = 0.1 -- one reading while the row is being laid out
		near(200, areaWidth(wait(1)))
		mock.widths.twin = 0.25
		for _i = 1, 4 do assert.same({ "LC-B-001 |", "loop_cw", "| X" }, flat(wait(1))) end
		near(250, areaWidth(wait(1)))
	end)
	it("does not go back and forth when the row gives the hidden text more than the name", function()
		drawn(0.4)
		mock.widths.TextView = 0.25 -- squeezed, while the hidden text still gets 400
		near(250, areaWidth(wait()))
		for _i = 1, 6 do near(250, areaWidth(wait(1))) end
		mock.widths.TextView, mock.widths.twin = 0.45, 0.45 -- the row did change
		assert.is_nil(first(wait(), "ScrollArea"))
	end)
	it("gets its room back when the row shrank and grew to the same width again", function()
		drawn(0.4)
		mock.widths.TextView, mock.widths.twin = 0.25, 0.25
		near(250, areaWidth(wait()))
		mock.widths.TextView, mock.widths.twin = 0.4, 0.4
		assert.is_nil(first(wait(), "ScrollArea"))
	end)
	it("tries once more, and only once, when the row grew back before the hidden text was read", function()
		drawn(0.4)
		mock.widths.TextView = 0.25
		near(250, areaWidth(wait(2)))
		local fits = 0
		for _i = 1, 60 do if first(wait(1), "ScrollArea") == nil then fits = fits + 1 end end
		assert.equal(2, fits) -- drawn whole for two looks, then squeezed again
		mock.widths.TextView = 0.4
		mock.hooks.list = {}
		drawn(0.4)
		mock.widths.TextView = 0.25
		wait(2)
		mock.widths.TextView = 0.4
		assert.is_nil(first(wait(14), "ScrollArea"))
	end)
	it("runs nothing on each frame after its room changed either", function()
		drawn(0.2)
		assert.equal(0, #mock.steps)
		mock.widths.twin = 0.25
		wait()
		assert.equal(0, #mock.steps)
		mock.widths.twin, mock.widths.TextView = 0.4, 0.4
		wait()
		assert.equal(0, #mock.steps)
	end)
	it("has the hidden text only while an arrow name is cut", function()
		local function twins(node)
			if type(node) ~= "table" then return 0 end
			local n = node.__kind == "TextView" and hidden(node) and 1 or 0
			for _i, c in ipairs(node.children or {}) do n = n + twins(c) end
			return n + twins(node.content) + twins(node.layout)
		end
		assert.equal(1, twins(drawn(0.2)))
		assert.equal(0, twins(drawn(0.4)))
		mock.hooks.list = {}
		assert.equal(0, twins(mock.render(Name, PARAMS)))
		mock.mouse({ type = 1 })
		assert.equal(0, twins(mock.render(Name, PARAMS)))
	end)
	it("stays plain text when nothing can be measured", function()
		local w = mock.reset()
		loop(w, "X | CW", true)
		mod("store").saveSettings(withDirection())
		local p = { entity = 20, name = "X | CW", class = "" }
		mock.render(mod("name_cell").Name, p)
		for _i = 1, 200 do mock.step() end
		assert.same({ "X | CW" }, flat(mock.render(mod("name_cell").Name, p)))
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
