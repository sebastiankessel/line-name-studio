local numbering = require(MOD_ID .. "::/line_name_studio/numbering.lua")
local roles = require(MOD_ID .. "::/line_name_studio/roles.lua")
local guess = require(MOD_ID .. "::/line_name_studio/guess.lua")
local settings = require(MOD_ID .. "::/line_name_studio/settings.lua")
local blocks = require(MOD_ID .. "::/line_name_studio/blocks.lua")

describe("numbering", function()
	it("keeps numbers and fills the gaps per group", function()
		local r = numbering.assign({
			{ key = "10", group = "XF/TM", n = 2 },
			{ key = "11", group = "XF/TM" },
			{ key = "12", group = "XF/TM", n = 2 },
			{ key = "13", group = "XF/R" },
		})
		assert.equal(2, r["10"])
		assert.equal(1, r["11"])
		assert.equal(3, r["12"])
		assert.equal(1, r["13"])
	end)
end)

describe("roles", function()
	it("shows codes per language, with the player's edits", function()
		assert.equal("XF", roles.view("XF", "en").code)
		assert.equal("TF", roles.view("XF", "es").code)
		assert.equal("TF", roles.view("XF", "es_AR").code)
		assert.equal("UM", roles.view("XF", "de").code)
		assert.equal("ПВ", roles.view("XF", "ru").code)
		assert.equal("XF", roles.view("XF", "ja").code)
		assert.equal("TRF", roles.view("XF", "en", { XF = { code = "TRF" } }).code)
		assert.equal("e7c13a", roles.view("XF", "en").color)
	end)
	it("finds the role at the start of a line name", function()
		assert.equal("XF", roles.fromName("XF-TM-002 | Santa Cruz"))
		assert.equal("XF", roles.fromName("TF-TM-002 | Santa Cruz"))
		assert.equal("SH", roles.fromName("TS-B-001"))
		assert.is_nil(roles.fromName("XFR-1"))
		assert.is_nil(roles.fromName("Bus line 4"))
		assert.equal("XF", roles.fromName("ПВ-ТМ-002 | Казань"))
		assert.is_nil(roles.fromName("ПВЗ-1"))
		assert.equal("FR", roles.fromName("MY-1", { en = { FR = { code = "MY" } } }))
		assert.is_nil(roles.fromName("XF-1", nil, "pax"))
	end)
	it("picks dark text on light colors", function()
		assert.equal("161c24", roles.inkFor("e7c13a"))
		assert.equal("ffffff", roles.inkFor("2a2f8f"))
	end)
end)

describe("guess", function()
	local function s(town, industry, extra)
		local t = { name = "x", town = town, townKey = town, industry = industry }
		for k, v in pairs(extra or {}) do t[k] = v end
		return t
	end
	it("guesses passenger roles", function()
		assert.equal("LC", guess.role({ kind = "pax", typeCode = "B", stops = { s("A"), s("A") } }))
		assert.equal("SH", guess.role({ kind = "pax", typeCode = "B", stops = { s("A"), s("A", nil, { hub = true }) } }))
		assert.equal("RG", guess.role({ kind = "pax", typeCode = "B", stops = { s("A"), s("B") } }))
		local function at(town, x) return s(town, nil, { townX = x, townY = 0 }) end
		for _i, code in ipairs({ "B", "TM", "R", "S" }) do
			local function role(...) return guess.role({ kind = "pax", typeCode = code, stops = { ... } }) end
			assert.equal("RG", role(at("A", 0), at("B", 3999)))
			assert.equal("IC", role(at("A", 0), at("B", 4000)))
			-- the two farthest towns count, not the first and last
			assert.equal("IC", role(at("A", 0), at("B", 5000), at("C", 1000), at("B", 5000)))
			assert.equal("RG", role(at("A", 0), at("B", 2000), at("C", 1000), at("B", 2000)))
		end
		assert.equal("EX", guess.role({ kind = "pax", typeCode = "R", stops = { s("A"), s("B"), s("C") } }))
		assert.equal("WK", guess.role({ kind = "pax", typeCode = "B", stops = { s("A"), s(nil, "Mine") } }))
		-- the game counts a stop at an industry to the nearest town
		assert.equal("WK", guess.role({ kind = "pax", typeCode = "B", stops = { s("A"), s("A"), s("A", nil, { workplace = true }) } }))
		assert.equal("WK", guess.role({ kind = "pax", typeCode = "TM", stops = { s("A", nil, { workplace = true }), s("B") } }))
		-- a station next to a factory is still a shuttle's hub
		assert.equal("SH", guess.role({ kind = "pax", typeCode = "B", stops = { s("A"), s("A", nil, { workplace = true, hub = true }) } }))
		assert.equal("WK", guess.role({ kind = "pax", typeCode = "B", stops = { s("A"), s("A", nil, { workplace = true, workplaceNamed = true, hub = true }) } }))
		assert.equal("RG", guess.role({ kind = "pax", typeCode = "R", stops = { s("A"), s("B", nil, { workplace = true }) } }))
	end)
	it("guesses a shuttle when one end is a hub, also in another town", function()
		local function role(typeCode, ...) return guess.role({ kind = "pax", typeCode = typeCode, stops = { ... } }) end
		local function hub(town, group) return s(town, nil, { hub = true, group = group }) end
		-- RG-TM-014 in Seb's Argentina save: La Rioja to Catamarca's train station
		assert.equal("SH", role("TM", s("La Rioja"), s("La Rioja"), hub("Catamarca")))
		assert.equal("SH", role("B", hub("B"), s("A"), s("A")))
		-- the hub is where an out-and-back line turns, or its last stop on the way
		assert.equal("SH", role("TM", s("A", nil, { group = 1 }), s("A", nil, { group = 2 }), hub("B", 3), s("A", nil, { group = 2 })))
		assert.equal("SH", role("TM", s("A", nil, { group = 1 }), hub("B", 2), s("B", nil, { group = 3 }), hub("B", 2)))
		-- a hub on the way, or at both ends, of a line between towns; a train line
		assert.equal("RG", role("TM", s("A"), hub("A"), s("B")))
		assert.equal("RG", role("TM", hub("A"), hub("B")))
		assert.equal("RG", role("R", s("A"), hub("B")))
	end)
	it("calls a loop inside one town Local, also past a hub", function()
		local hub = { hub = true }
		local function role(typeCode, direction, ...) return guess.role({ kind = "pax", typeCode = typeCode, direction = direction, stops = { ... } }) end
		for _i, code in ipairs({ "B", "TM" }) do
			assert.equal("LC", role(code, "cw", s("A"), s("A", nil, hub), s("A"))) -- the hub on the way
			assert.equal("LC", role(code, "ccw", s("A", nil, hub), s("A"), s("A"))) -- the hub at the first stop
			assert.equal("LC", role(code, "ccw", s("A"), s("A"), s("A", nil, hub))) -- and at the last
			assert.equal("SH", role(code, nil, s("A"), s("A", nil, hub), s("A"))) -- no loop
			assert.equal("SH", role(code, "cw", s("A"), s("A"), s("B", nil, hub))) -- across towns
			assert.equal("WK", role(code, "cw", s("A"), s("A", nil, hub), s("A", nil, { workplace = true }))) -- Workers goes first
		end
	end)
	it("calls a loop inside one town a Shuttle when it takes people from homes to a hub", function()
		local function role(typeCode, direction, homes, ...)
			return guess.role({ kind = "pax", typeCode = typeCode, direction = direction, homesToHub = function() return homes end, stops = { ... } })
		end
		local hub = { hub = true }
		assert.equal("SH", role("B", "ccw", true, s("A"), s("A"), s("A", nil, hub)))
		assert.equal("LC", role("B", "ccw", false, s("A"), s("A"), s("A", nil, hub)))
		assert.equal("SH", role("B", nil, false, s("A"), s("A"), s("A", nil, hub))) -- no loop: as before
		assert.equal("WK", role("B", "ccw", true, s("A"), s("A", nil, hub), s("A", nil, { workplace = true })))
	end)
	it("gives a line the same role whichever end it was built from", function()
		local function both(expected, kind, ...)
			local there, back = { ... }, {}
			for i = #there, 1, -1 do back[#back + 1] = there[i] end
			for _i, stops in ipairs({ there, back }) do
				assert.equal(expected, guess.role({ kind = kind, typeCode = kind == "pax" and "B" or "T", stops = stops }))
			end
		end
		local function p(group, industry, extra) extra = extra or {}; extra.group = group; return s("A", industry, extra) end
		local mine, city = p(1, "Mine", { townGoods = false }), p(2, nil, { townGoods = true })
		local depot = p(3, "W1", { warehouse = true, townGoods = true })
		both("DL", "freight", mine, city)
		both("DL", "freight", mine, city, p(4, nil, { townGoods = true }))
		both("DL", "freight", depot, city)
		both("FR", "freight", mine, depot)
		both("FR", "freight", mine, p(5, "Mill", { townGoods = true })) -- a mill in the town that takes the goods
		both("DL", "freight", mine, p(5, "Farm", { townGoods = true, passing = true })) -- one that has nothing to do with them
		both("XF", "freight", depot, p(5, "Farm", { townGoods = false, passing = true }))
		both("XF", "freight", depot, p(6, "W2", { warehouse = true }))
		both("WK", "pax", p(1, nil), p(2, "Mine", { workplace = true, workplaceNamed = true }))
	end)
	it("calls a line inside one town Workers when a stop on the way has an industry's name", function()
		local function named(warehouse) return s("A", "Oil Well", { warehouse = warehouse, workplaceNamed = not warehouse }) end
		local function role(...) return guess.role({ kind = "pax", typeCode = "B", direction = "cw", stops = { ... } }) end
		assert.equal("WK", role(s("A"), named(), s("A")))
		assert.equal("LC", role(s("A"), named(true), s("A"))) -- a warehouse
		assert.equal("LC", role(s("A"), s("A", "Oil Well"), s("A"))) -- a street near one
		assert.equal("RG", role(s("A"), named(), s("B")))
	end)
	it("calls a plane or helicopter Express or Intercity by the distance, never Regional", function()
		local function role(code, km, limit)
			local far = s("B"); far.townX, far.townY = km * 1000, 0
			local near = s("A"); near.townX, near.townY = 0, 0
			return guess.role({ kind = "pax", typeCode = code, stops = { near, far } }, limit)
		end
		for _i, code in ipairs({ "A", "H" }) do
			assert.equal("IC", role(code, 3.5))
			assert.equal("EX", role(code, 4))
			assert.equal("IC", role(code, 5, 6000)) -- the player's distance
		end
		assert.equal("RG", role("R", 3.5))
		assert.equal("IC", role("S", 5))
	end)
	it("guesses freight roles", function()
		assert.equal("FR", guess.role({ kind = "freight", typeCode = "T", stops = { s(nil, "Mine"), s(nil, "Mill") } }))
		assert.equal("DL", guess.role({ kind = "freight", typeCode = "T", stops = { s(nil, "Mill"), s("A") } }))
		assert.equal("XF", guess.role({ kind = "freight", typeCode = "R", stops = { s(nil, "W1", { warehouse = true }), s(nil, "W2", { warehouse = true }) } }))
		-- the game gives every station a town: only town buildings make it Distribution
		local function to(first, last) return guess.role({ kind = "freight", typeCode = "T", stops = { first, last } }) end
		local warehouse = s("A", "W1", { warehouse = true })
		assert.equal("XF", to(warehouse, s("A", nil, { townGoods = false })))
		assert.equal("DL", to(warehouse, s("A", nil, { townGoods = true })))
		assert.equal("DL", to(warehouse, s("A"))) -- the game could not say
		assert.equal("XF", to(warehouse, s("A", "W2", { warehouse = true, townGoods = true })))
		assert.equal("FR", to(s("A", "Mine"), s("A", nil, { townGoods = false })))
		assert.equal("FR", to(s("A", "Mine"), warehouse))
		-- out and back past a roadside stop: the goods go where it turns
		local function p(group, extra) extra.group = group; return s("A", nil, extra) end
		assert.equal("DL", guess.role({ kind = "freight", typeCode = "T", stops = { s("A", "Mine", { group = 1 }), p(2, {}), p(3, { townGoods = true }), p(2, {}) } }))
		assert.equal("FR", guess.role({ kind = "freight", typeCode = "T", stops = { s("A", "Mine", { group = 1 }), p(2, {}), p(3, { townGoods = false }), p(2, {}) } }))
	end)
end)

describe("settings", function()
	it("fills everything in from nothing", function()
		local n = settings.normalize(nil)
		assert.equal("role", n.colors.line)
		assert.truthy(#n.patterns.freight > #n.patterns.pax)
		assert.truthy(n.auto.nameNew)
	end)
	it("repairs broken values", function()
		local n = settings.normalize({ colors = { line = "nope" }, limit = 5, patterns = { pax = { { b = "unknown" } } }, roles = { en = { XF = { code = "TRF", color = "zz" }, QQ = {} } } })
		assert.equal("role", n.colors.line)
		assert.equal(20, n.limit)
		assert.equal("number", n.patterns.pax[1].b)
		assert.equal("TRF", n.roles.en.XF.code)
		assert.is_nil(n.roles.en.XF.color)
		assert.is_nil(n.roles.en.QQ)
	end)
	it("drops freight blocks from passenger patterns and cuts long separators", function()
		local p = blocks.clean({ { b = "cargo" }, { b = "sep", text = "<<<<<<<<" }, { b = "number" } }, "pax")
		assert.equal(2, #p)
		assert.equal("<<<<<", p[1].text)
	end)
	it("keeps a pattern without a number, but not one with nothing to show", function()
		local p = blocks.clean({ { b = "role" }, { b = "sep", text = "-" }, { b = "route" } }, "pax")
		assert.equal(3, #p)
		assert.falsy(blocks.keepsApart(p))
		assert.equal("number", blocks.clean({ { b = "sep", text = "-" } }, "pax")[2].b)
		assert.truthy(blocks.keepsApart(blocks.clean({ { b = "vehicle_number" } }, "pax", "vehicle"), "vehicle"))
	end)
	it("keeps the player's vehicle type names", function()
		local n = settings.normalize({ types = { en = { T = { code = "Truck", name = "" }, QQ = { code = "x" } }, es = { T = {} } } })
		assert.equal("Truck", n.types.en.T.code)
		assert.is_nil(n.types.en.T.name)
		assert.is_nil(n.types.en.QQ)
		assert.is_nil(n.types.es)
		assert.equal("Truck", settings.shared(n).types.en.T.code)
	end)
	it("uses a role's own pattern or its kind's default", function()
		local n = settings.normalize({ patterns = { roles = { XF = { { b = "number" } } } } })
		local p, custom = settings.patternFor(n, "XF")
		assert.truthy(custom)
		assert.equal(1, #p)
		local q, own = settings.patternFor(n, "FR")
		assert.falsy(own)
		assert.equal(n.patterns.freight, q)
	end)
	it("shares everything but the towns", function()
		local n = settings.normalize({ towns = { ["1"] = { code = "SC" } }, limit = 50 })
		local shared = settings.shared(n)
		assert.is_nil(shared.towns)
		local other = settings.adopt(settings.normalize({ towns = { ["2"] = { code = "X" } } }), shared)
		assert.equal(50, other.limit)
		assert.equal("X", other.towns["2"].code)
	end)
end)
