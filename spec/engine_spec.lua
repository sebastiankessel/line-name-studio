local engine = require(MOD_ID .. "::/line_name_studio/engine.lua")
local blocks = require(MOD_ID .. "::/line_name_studio/blocks.lua")

local function stop(name, town, key, industry, extra)
	local s = { name = name, town = town, townKey = key, industry = industry }
	for k, v in pairs(extra or {}) do s[k] = v end
	return s
end

local santaCruz = {
	kind = "freight", typeCode = "TM", typeName = "Tram",
	stops = { stop("SC Depot", "Santa Cruz", "1"), stop("SC Port", "Santa Cruz", "1"), stop("SC Mill", "Santa Cruz", "1"), stop("SC Yard", "Santa Cruz", "1") },
	cargos = { { key = "fuel", name = "Fuel" }, { key = "stone", name = "Stone" }, { key = "fish", name = "Fish" } },
}
local neuquen = {
	kind = "freight", typeCode = "R", typeName = "Rail",
	stops = { stop("Neuquén Oil Field", "Neuquén", "2", "Neuquén Oil Field"), stop("Cipolletti Depot", "Río Negro", "3", "Río Negro Refinery") },
	cargos = { { key = "oil", name = "Oil" }, { key = "fuel", name = "Fuel" } },
}

local function ctx(n, extra)
	local c = { roleCode = "XF", roleName = "Transfer", number = n, short = { towns = {}, words = {}, cargo = {} }, limit = 60 }
	for k, v in pairs(extra or {}) do c[k] = v end
	return c
end

describe("engine.render", function()
	local freight = blocks.defaultPattern("freight")
	local pax = blocks.defaultPattern("pax")

	it("writes the design's freight examples", function()
		assert.equal("XF-TM-002 | Santa Cruz | Fuel, Stone, Fish", (engine.render(freight, santaCruz, ctx(2))))
		assert.equal("XF-R-004 | Neuquén – Río Negro | Oil, Fuel", (engine.render(freight, neuquen, ctx(4))))
	end)

	it("writes a loop's direction as code or word, and leaves it out otherwise", function()
		local loop = { kind = "pax", typeCode = "B", stops = neuquen.stops, cargos = {},
			directionText = { code = "CW", word = "Clockwise" } }
		local p = { { b = "role" }, { b = "sep", text = "-" }, { b = "number", width = 3 }, { b = "sep", text = " " }, { b = "direction" } }
		assert.equal("XF-004 CW", (engine.render(p, loop, ctx(4))))
		p[5].as = "word"
		assert.equal("XF-004 Clockwise", (engine.render(p, loop, ctx(4))))
		loop.directionText = nil
		assert.equal("XF-004", (engine.render(p, loop, ctx(4))))
	end)

	it("drops an empty block with its separator", function()
		local noCargo = { kind = "freight", typeCode = "R", stops = neuquen.stops, cargos = {} }
		assert.equal("XF-R-004 | Neuquén – Río Negro", (engine.render(freight, noCargo, ctx(4))))
		local oneStop = { kind = "freight", typeCode = "R", stops = { neuquen.stops[1] }, cargos = neuquen.cargos }
		assert.equal("XF-R-004 | Oil, Fuel", (engine.render(freight, oneStop, ctx(4))))
		local noRole = ctx(4)
		noRole.roleCode = nil
		assert.equal("R-004 | Neuquén – Río Negro | Oil, Fuel", (engine.render(freight, neuquen, noRole)))
	end)

	it("writes towns once unless told otherwise", function()
		local p = blocks.copy(freight)
		p[7].once = false
		assert.equal("XF-TM-002 | Santa Cruz – Santa Cruz | Fuel, Stone, Fish", (engine.render(p, santaCruz, ctx(2))))
	end)

	it("writes the route as stops, town codes and industries", function()
		local p = blocks.copy(freight)
		p[7].source = "stops"
		assert.equal("XF-R-004 | Neuquén Oil Field – Cipolletti Depot | Oil, Fuel", (engine.render(p, neuquen, ctx(4))))
		p[7].source = "codes"
		local c = ctx(4)
		c.short.towns["2"] = { code = "NQN" }
		assert.equal("XF-R-004 | NQN – RN | Oil, Fuel", (engine.render(p, neuquen, c)))
		p[7].source = "industries"
		assert.equal("XF-R-004 | Neuquén Oil Field – Río Negro Refinery | Oil, Fuel", (engine.render(p, neuquen, ctx(4, { limit = 80 }))))
	end)

	it("hides industries on passenger lines", function()
		local p = { { b = "route", source = "industries" } }
		local paxLine = { kind = "pax", typeCode = "B", stops = neuquen.stops }
		assert.equal("Neuquén – Río Negro", (engine.render(blocks.clean(p, "pax"), paxLine, ctx(1)):gsub("%-001$", "")))
	end)

	it("uses short names", function()
		local p = blocks.copy(pax)
		p[7].short = true
		local line = { kind = "pax", typeCode = "S", stops = { stop("Rawson", "Chubut", "4"), stop("Pto. Deseado", "Santa Cruz", "1") } }
		local c = ctx(1, { roleCode = "IC" })
		c.short.words = { { from = "Santa", to = "Sta." } }
		assert.equal("IC-S-001 | Chubut – Sta. Cruz", (engine.render(p, line, c)))
		c.short.towns["1"] = { short = "S. Cruz" }
		assert.equal("IC-S-001 | Chubut – S. Cruz", (engine.render(p, line, c)))
	end)

	it("gets shorter by itself past the limit", function()
		local long = {
			kind = "pax", typeCode = "R",
			stops = { stop("A", "Ciudad Autónoma de Buenos Aires", "5"), stop("B", "Middle Town", "6"), stop("C", "San Carlos de Bariloche", "7") },
		}
		local p = blocks.copy(pax)
		p[7].span = "all"
		local name, info = engine.render(p, long, ctx(1, { roleCode = "IC", limit = 40 }))
		assert.truthy(info.length <= 40, name)
		assert.truthy(info.shortened > 0)
		local plain, plainInfo = engine.render(p, long, ctx(1, { roleCode = "IC", limit = 120 }))
		assert.equal(0, plainInfo.shortened)
		assert.equal("IC-R-001 | Ciudad Autónoma de Buenos Aires – Middle Town – San Carlos de Bariloche", plain)
	end)

	it("counts characters, not bytes", function()
		local _n, info = engine.render({ { b = "text", text = "Río" } }, {}, ctx(1))
		assert.equal(3, info.length)
	end)
end)

describe("engine helpers", function()
	it("formats numbers as digits and letters", function()
		assert.equal("002", engine.formatNumber(2, "digits", 3))
		assert.equal("1234", engine.formatNumber(1234, "digits", 2))
		assert.equal("A", engine.formatNumber(1, "letters", 1))
		assert.equal("Z", engine.formatNumber(26, "letters", 1))
		assert.equal("BA", engine.formatNumber(27, "letters", 1))
		assert.equal("AB", engine.formatNumber(2, "letters", 2))
	end)
	it("makes town codes", function()
		assert.equal("RN", engine.autoCode("Río Negro"))
		assert.equal("TDF", engine.autoCode("Tierra del Fuego"))
		assert.equal("COR", engine.autoCode("Córdoba"))
		assert.equal("НН", engine.autoCode("Нижний Новгород"))
		assert.equal("МОС", engine.autoCode("москва"))
	end)
	it("applies words, also of several parts", function()
		local words = { { from = "Buenos Aires", to = "Bs. As." }, { from = "Station", to = "Sta." } }
		assert.equal("Bs. As. Central Sta.", engine.applyWords("Buenos Aires Central Station", words))
		assert.equal("Stationary", engine.applyWords("Stationary", words))
	end)
end)

describe("text.diff", function()
	local text = require(MOD_ID .. "::/line_name_studio/text.lua")
	local function show(parts)
		local out = {}
		for _i, p in ipairs(parts) do out[#out + 1] = p.same and p.text or ("[" .. p.text .. "]") end
		return table.concat(out)
	end
	it("marks what goes and what comes", function()
		local old, new = text.diff("EXCHU-A-001 | Chubut – Córdoba", "EX-A-001 | Chubut Airport – Córdoba Airport")
		assert.equal("[EXCHU]-A-001 | Chubut – Córdoba", show(old))
		assert.equal("[EX]-A-001 | Chubut [Airport ]– Córdoba [Airport]", show(new))
	end)
	it("keeps an unchanged name whole", function()
		local old, new = text.diff("LC-TM-001", "LC-TM-001")
		assert.equal("LC-TM-001", show(old))
		assert.equal("LC-TM-001", show(new))
	end)
end)

describe("route: hubs and repeated town names", function()
	local function ctx() return { roleCode = "SH", roleKey = "SH", number = 1, short = { towns = {}, words = {} } } end
	local route = { { b = "route", source = "towns", span = "ends", once = true } }
	it("puts the hub of a bus line last, by its stop name, without the town twice", function()
		local f = { kind = "pax", typeCode = "B", stops = {
			stop("Camino de la Vía", "Mendoza", "7", nil, { hub = true, hubName = "Mendoza Airport" }), stop("Plaza", "Mendoza", "7") } }
		assert.equal("Mendoza – Airport", (engine.render(route, f, ctx())))
		local keep = { { b = "route", source = "towns", span = "ends", once = false } }
		assert.equal("Mendoza – Mendoza Airport", (engine.render(keep, f, ctx())))
		local off = { { b = "route", source = "towns", span = "ends", once = true, hub = "off" } }
		assert.equal("Mendoza", (engine.render(off, f, ctx())))
	end)
	it("drops the town from a workers stop name when the town is already there", function()
		local f = { kind = "pax", typeCode = "B", stops = {
			stop("Centro", "Córdoba", "3"), stop("Córdoba Aserradero", nil, nil, "Aserradero") } }
		assert.equal("Córdoba – Aserradero", (engine.render(route, f, ctx())))
	end)
	it("leaves other roles alone", function()
		local f = { kind = "pax", typeCode = "B", stops = {
			stop("Avenida Estación", "San Luis", "5", nil, { hub = true, hubName = "San Luis Station" }), stop("Plaza", "San Luis", "5") } }
		local c = ctx(); c.roleKey = "LC"
		assert.equal("San Luis", (engine.render(route, f, c)))
	end)
	it("drops the town from a stop block when the route shows it", function()
		local f = { kind = "pax", typeCode = "TM", stops = {
			stop("Centro", "Entre Ríos", "4"), stop("Entre Ríos Granja de cultivos", "Entre Ríos", "4") } }
		local p = { { b = "route", source = "towns", span = "ends", once = true }, { b = "sep", text = "-" }, { b = "last_stop" } }
		assert.equal("Entre Ríos-Granja de cultivos", (engine.render(p, f, ctx())))
		p[1].once = false
		assert.equal("Entre Ríos – Entre Ríos-Entre Ríos Granja de cultivos", (engine.render(p, f, ctx())))
	end)
	it("keeps a town's whole name when it starts with another town's", function()
		local function f(...) return { kind = "pax", typeCode = "R", stops = { ... } } end
		local station, hermoso = stop("Monte Station", "Monte", "7"), stop("Monte Hermoso Station", "Monte Hermoso", "8")
		local route = { { b = "route", source = "towns", span = "ends", once = true } }
		assert.equal("Monte – Monte Hermoso", (engine.render(route, f(station, hermoso), ctx())))
		assert.equal("Monte Hermoso – Monte", (engine.render(route, f(hermoso, station), ctx())))
		-- a stop's name loses its own town, not a piece of it
		route[1].source = "stops"
		assert.equal("Monte Station – Monte Hermoso Station", (engine.render(route, f(station, hermoso), ctx())))
		assert.equal("Monte – Monte Hermoso Station", (engine.render(route, f(stop("Monte", "Monte", "7"), hermoso), ctx())))
		assert.equal("Monte – Station Branch", (engine.render(route, f(stop("Monte", "Monte", "7"), stop("Monte Station Branch", "Monte", "7")), ctx())))
		-- with the player's own short names, too
		local c = ctx()
		c.short.towns = { ["8"] = { short = "Monte H." } }
		route[1].source, route[1].short = "towns", true
		assert.equal("Monte – Monte H.", (engine.render(route, f(station, hermoso), c)))
		local ends = { { b = "first_town" }, { b = "sep", text = " - " }, { b = "last_stop" } }
		assert.equal("Monte - Monte Hermoso Station", (engine.render(ends, f(station, hermoso), ctx())))
		assert.equal("Monte Hermoso - Monte Station", (engine.render(ends, f(hermoso, station), ctx())))
		assert.equal("Monte Hermoso - South", (engine.render(ends, f(hermoso, stop("Monte Hermoso South", "Monte Hermoso", "8")), ctx())))
	end)
	it("keeps a separator at the end", function()
		local f = { kind = "pax", typeCode = "B", stops = {} }
		local p = { { b = "line_name" }, { b = "sep", text = "(" }, { b = "vehicle_number", width = 2 }, { b = "sep", text = ")" } }
		assert.equal("EX-A-001(01)", (engine.render(p, f, { lineName = "EX-A-001", vehicleNumber = 1 })))
	end)
	it("leaves trains between two stations alone", function()
		local f = { kind = "pax", typeCode = "R", stops = {
			stop("Chubut Station", "Chubut", "1", nil, { hub = true }), stop("Córdoba Station", "Córdoba", "2", nil, { hub = true }) } }
		assert.equal("Chubut – Córdoba", (engine.render(route, f, ctx())))
	end)
end)

describe("the Direction block's own text", function()
	it("shows and goes with the direction", function()
		local f = { kind = "pax", typeCode = "B", stops = { stop("A", "A", "1"), stop("B", "B", "2"), stop("C", "C", "3") } }
		local function name(dir, rest)
			f.directionText = dir and { code = "CW", word = "Clockwise" } or nil
			local p = { { b = "role" }, { b = "sep", text = "-" }, { b = "number", width = 3 }, rest[1] }
			for i = 2, #rest do p[#p + 1] = rest[i] end
			return (engine.render(p, f, { roleCode = "LC", number = 1 }))
		end
		local before = { { b = "direction", before = " " }, { b = "sep", text = " | " }, { b = "route" } }
		assert.equal("LC-001 CW | A – C", name(true, before))
		assert.equal("LC-001 | A – C", name(false, before))
		local after = { { b = "sep", text = " - " }, { b = "direction", as = "word", after = " - " }, { b = "route" } }
		assert.equal("LC-001 - Clockwise - A – C", name(true, after))
		assert.equal("LC-001 - A – C", name(false, after))
	end)
	it("never touches the letters or digits next to it", function()
		local f = { kind = "pax", typeCode = "B", stops = { stop("A", "Tucumán", "1"), stop("B", "Salta", "2"), stop("C", "Jujuy", "3") },
			directionText = { code = "CW", word = "Clockwise" } }
		local function name(...) return (engine.render({ ... }, f, { roleCode = "LC", number = 1 })) end
		local dir, town, number = { b = "direction" }, { b = "first_town" }, { b = "number", width = 3 }
		assert.equal("Tucumán CW", name(town, dir))
		assert.equal("CW Tucumán", name(dir, town))
		assert.equal("001 CW Tucumán", name(number, dir, town))
		assert.equal("Tucumán-CW", name(town, { b = "sep", text = "-" }, dir)) -- a separator is enough
		assert.equal("Tucumán CW", name(town, { b = "sep", text = " " }, dir))
		assert.equal("Tucumán(CW)", name(town, { b = "direction", before = "(", after = ")" })) -- as typed
		assert.equal("Tucumán (CW", name(town, { b = "text", text = " (" }, dir))
		assert.equal("001Tucumán", name(number, town)) -- only the direction gets a space
		f.directionText = nil
		assert.equal("Tucumán", name(town, dir))
	end)
	it("shows only on Local lines", function()
		local f = { kind = "pax", typeCode = "B", stops = {}, directionText = { code = "CW", word = "Clockwise" } }
		local p = { { b = "number", width = 3 }, { b = "direction", before = " " }, { b = "sep", text = " | " }, { b = "text", text = "x" } }
		assert.equal("001 CW | x", (engine.render(p, f, { number = 1, roleKey = "LC" })))
		for _i, key in ipairs({ "RG", "IC", "SH", "WK", "EX" }) do
			assert.equal("001 | x", (engine.render(p, f, { number = 1, roleKey = key })))
		end
	end)
	it("is empty on blocks saved by earlier builds", function()
		local b = blocks.clean({ { b = "direction", as = "code" } }, "pax")[1]
		assert.equal("", blocks.option(b, "before"))
		assert.equal("", blocks.option(b, "after"))
	end)
end)

describe("vehicle blocks", function()
	it("writes model and year", function()
		local p = { { b = "line_name" }, { b = "sep", text = " " }, { b = "model" }, { b = "sep", text = " " }, { b = "year", digits = "2" } }
		local f = { kind = "pax", typeCode = "B", stops = {} }
		assert.equal("SH-B-001 Saurer 34", (engine.render(p, f, { lineName = "SH-B-001", model = "Saurer", year = "1934", vehicleNumber = 1 })))
	end)
end)

describe("town blocks", function()
	it("writes a town's name or code, and reads blocks saved by earlier builds", function()
		local f = { kind = "pax", typeCode = "B", stops = { stop("Plaza", "Buenos Aires", "9"), stop("Centro", "Córdoba", "3") } }
		local c = { number = 1, short = { towns = { ["9"] = { code = "BA" } }, words = {} } }
		assert.equal("Buenos Aires", (engine.render({ { b = "first_town", as = "name" } }, f, c)))
		assert.equal("BA", (engine.render({ { b = "first_town", as = "code" } }, f, c)))
		local old = blocks.clean({ { b = "last_town_code" }, { b = "first_stop", source = "town" } }, "pax", "line")
		assert.equal("last_town", old[1].b)
		assert.equal("code", old[1].as)
		assert.equal("first_town", old[2].b)
	end)
end)

describe("a line that goes out and back", function()
	local guess = require(MOD_ID .. "::/line_name_studio/guess.lua")
	local TOWN = { A = "Buenos Aires", B = "Mendoza", C = "San Luis", D = "Catamarca", E = "Salta" }

	-- "ABCDCB" -> a line with those stops; the group is what tells that two stops are the same station
	local function line(path, kind)
		local stops = {}
		for ch in path:gmatch(".") do
			stops[#stops + 1] = stop(TOWN[ch] .. " Stop", TOWN[ch], ch, TOWN[ch] .. " Works", { group = ch })
		end
		return { kind = kind or "pax", typeCode = "R", stops = stops, cargos = {} }
	end
	local function name(f, block, c) return (engine.render({ block }, f, c or ctx(2))) end
	local function far(path) return path:sub(guess.farEnd(line(path).stops), guess.farEnd(line(path).stops)) end

	it("finds where the line turns back", function()
		assert.equal("D", far("ABCDCB"))
		assert.equal("C", far("ABCB"))
		assert.equal("D", far("ABCDCBA")) -- the first station again at the end
		assert.equal("D", far("ABCDDCB")) -- the turning station twice in a row
		assert.equal("D", far("ABCDB")) -- the way back skips a station
		assert.equal("D", far("ABCDC"))
		assert.equal("B", far("ABA"))
		assert.equal(5, guess.farEnd(line("ABCBDBCB").stops)) -- a side trip on the way
	end)

	it("keeps the last stop for every other line", function()
		assert.equal("B", far("AB"))
		assert.equal("D", far("ABCD")) -- a loop, or a line with one stop a station
		assert.equal("A", far("ABCDA")) -- round, back at the first station
		assert.equal("C", far("ABCDBC")) -- not the way back
		assert.equal(2, guess.farEnd({ {}, {} }))
		assert.equal(0, guess.farEnd({}))
	end)

	it("names IC-R-002 as Seb did", function()
		local c = ctx(2, { roleCode = "IC", roleKey = "IC" })
		assert.equal("IC-R-002 | Buenos Aires – Catamarca", (engine.render(blocks.defaultPattern("pax"), line("ABCDCB"), c)))
	end)

	it("writes the turning point in the Last blocks", function()
		assert.equal("Catamarca Stop", name(line("ABCDCB"), { b = "last_stop" }))
		assert.equal("Catamarca", name(line("ABCDCB"), { b = "last_town" }))
		assert.equal("Catamarca Works", name(line("ABCDCB", "freight"), { b = "last_industry" }))
		assert.equal("Buenos Aires Stop", name(line("ABCDCB"), { b = "first_stop" }))
	end)

	it("writes every stop only on the way out", function()
		assert.equal("Buenos Aires – Mendoza – San Luis", name(line("ABCB"), { b = "route", span = "all", once = false }))
	end)

	it("puts the hub of a shuttle last, at either end", function()
		local c = ctx(2, { roleKey = "SH" })
		local f = line("ABCB")
		f.stops[3].hub, f.stops[3].hubName = true, "Airport"
		assert.equal("Buenos Aires – Airport", name(f, { b = "route" }, c))
		f = line("ABCB")
		f.stops[1].hub, f.stops[1].hubName = true, "Airport"
		assert.equal("San Luis – Airport", name(f, { b = "route" }, c))
		assert.equal("San Luis – Mendoza – Airport", name(f, { b = "route", span = "all" }, c))
	end)

	it("keeps the hub of a shuttle that passes it on the way", function()
		local c = ctx(2, { roleKey = "SH" })
		local f = line("ABCB")
		f.stops[2].hub, f.stops[2].hubName = true, "Station"
		f.stops[4].hub, f.stops[4].hubName = true, "Station"
		assert.equal("Buenos Aires – Station", name(f, { b = "route" }, c))
		assert.equal("Buenos Aires – San Luis – Station", name(f, { b = "route", span = "all" }, c))
		assert.equal("Buenos Aires – San Luis", name(f, { b = "route", hub = "off" }, c))
	end)
end)
