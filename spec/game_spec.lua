local mock = require("mock_game")

local function load()
	mock.reset()
	return {
		store = require(MOD_ID .. "::/line_name_studio/store.lua"),
		naming = require(MOD_ID .. "::/line_name_studio/naming.lua"),
		facts = require(MOD_ID .. "::/line_name_studio/facts.lua"),
		auto = require(MOD_ID .. "::/line_name_studio/auto.lua"),
		studio = require(MOD_ID .. "::/line_name_studio/studio.lua"),
		panel = require(MOD_ID .. "::/line_name_studio/panel.lua"),
	}
end

describe("facts", function()
	it("reads stops, towns, industries, cargo and type", function()
		local m = load()
		local f = m.facts.line(11)
		assert.equal("freight", f.kind)
		assert.equal("R", f.typeCode)
		assert.equal("Neuquén", f.stops[1].town)
		assert.equal("Río Negro Refinery", f.stops[2].industry)
		assert.equal("Oil", f.cargos[2].name)
		local p = m.facts.line(12)
		assert.equal("pax", p.kind)
		assert.equal("B", p.typeCode)
		assert.truthy(p.stops[1].hub)
	end)
end)

describe("naming", function()
	it("names a line from its facts and keeps the role its name starts with", function()
		local m = load()
		assert.equal("renamed", m.naming.update(10))
		assert.equal("XF-TM-001 | Santa Cruz | Fuel, Stone, Fish", mock.world.names[10])
		assert.equal("same", m.naming.update(10))
	end)
	it("locks a name the player changed by hand", function()
		local m = load()
		m.naming.update(11)
		mock.world.names[11] = "My own name"
		assert.equal("locked", m.naming.update(11))
		assert.equal("My own name", mock.world.names[11])
		assert.truthy(m.store.line(11).nameLock)
	end)
	it("numbers lines per role and type", function()
		local m = load()
		m.naming.setRole(10, "FR")
		m.naming.setRole(11, "FR")
		assert.truthy(mock.world.names[10]:find("^CA%-") or mock.world.names[10]:find("^FR%-TM%-001"))
		assert.truthy(mock.world.names[11]:find("^FR%-R%-001"))
	end)
	it("sets the role color", function()
		local m = load()
		m.naming.setRole(12, "SH")
		local c = mock.world.components[12][6].color
		assert.truthy(math.abs(c.x - 0x1a / 255) < 0.01)
	end)
end)

describe("studio window", function()
	it("renders every tab and saves", function()
		local m = load()
		m.studio.open()
		assert.equal(1, mock.windows.opened)
		local win = mock.render(m.studio.Window, {})
		local content = win.content.children[1]
		assert.equal("table", type(content))
		local Content = nil
		-- the window's content is the already rendered Content node
		local texts = mock.texts(content)
		assert.truthy(texts:find("Line names", 1, true), texts)
		assert.truthy(texts:find("Freight default", 1, true), texts)
		assert.falsy(texts:find("hit an error", 1, true), texts)
		local save = mock.find(content, "Save and rename")
		assert.truthy(save, texts)
		save.onClick()
		assert.truthy(m.store.started())
		for _i = 1, 10 do m.auto.tick() end
		assert.equal("XF-TM-001 | Santa Cruz | Fuel, Stone, Fish", mock.world.names[10])
		assert.truthy(mock.world.names[11]:find(" | Neuquén – Río Negro", 1, true), mock.world.names[11])
		-- the other tabs
		for _i, label in ipairs({ "Vehicle names", "Short names", "Colors" }) do
			local again = mock.render(m.studio.Window, {}).content.children[1]
			local tab = mock.find(again, label)
			assert.truthy(tab, label)
			tab.onClick()
			local after = mock.texts(mock.render(m.studio.Window, {}).content.children[1])
			assert.falsy(after:find("hit an error", 1, true), label .. ": " .. after)
		end
	end)
end)

describe("line window panel", function()
	it("shows the roles and sets one", function()
		local m = load()
		local node = mock.render(m.panel.render, { entityId = 12, ownershipState = "Player" })
		local texts = mock.texts(node)
		assert.truthy(texts:find("SH", 1, true), texts)
		assert.truthy(texts:find("Name auto", 1, true), texts)
		mock.find(node, "RG").onClick()
		assert.equal("RG", m.store.line(12).role)
		assert.truthy(mock.world.names[12]:find("^RG%-B%-001"), mock.world.names[12])
		mock.find(mock.render(m.panel.render, { entityId = 12, ownershipState = "Player" }), "Name auto").onClick()
		assert.truthy(m.store.line(12).nameLock)
	end)
end)
