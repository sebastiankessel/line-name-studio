--- A small stand-in for the parts of the TF3 engine and GUI this mod uses, for the specs.
-- mock.reset() builds a world with a few lines and installs `api`, `app`, `_` and `ug_require`.
-- The GUI is fake: builtin widgets return plain tables, recipes are plain functions, hooks keep
-- their state per recipe call order.
local mock = {}

local CT = { LINE = 1, STATION_GROUP = 2, INDUSTRY = 3, WAREHOUSE = 4, TOWN = 5, COLOR = 6, TRANSPORT_VEHICLE = 7, STATION = 8, PERSON_CAPACITY = 9, TOWN_BUILDING = 11, TRANSPORT_NETWORK = 12, BASE_EDGE = 13, STOCK_LIST = 14 }
local MODES = { TRAM = 10, TRAIN = 11, BUS = 12, TRUCK = 13, SHIP = 14, TRAM_TRACK = 15, ELECTRIC_TRAM_TRACK = 16 }
local CARRIER = { ROAD = 0, RAIL = 1, TRAM = 2 }

-- cargo ids from 0: passengers, then goods
local CARGO = { [0] = "passengers", [1] = "fuel", [2] = "stone", [3] = "fish", [4] = "oil" }

function mock.reset()
	local w = { components = {}, names = {}, s2t = {}, catch = {}, people = {}, cargoStations = {}, modes = {}, offers = {}, vehicles = {}, sent = {}, save = {}, userdata = {} }
	mock.world = w
	local function add(e, ct, c) w.components[e] = w.components[e] or {}; w.components[e][ct] = c end
	local function name(e, n) w.names[e] = n end

	-- towns 100.. ; station groups 200.. with one station each (300..)
	w.centers = { [100] = { x = 0, y = 10 }, [101] = { x = 3000, y = 0 }, [102] = { x = 3000, y = 4000 } } -- the towns' centers
	add(900, CT.TOWN_BUILDING, {})
	name(100, "Santa Cruz"); add(100, CT.TOWN, {})
	name(101, "Neuquén"); add(101, CT.TOWN, {})
	name(102, "Río Negro"); add(102, CT.TOWN, {})
	local function group(id, n, town, industry)
		name(id, n)
		add(id, CT.STATION_GROUP, { stations = { id + 100 } })
		-- stations sit 1 km apart, except Neuquén Central Station, 100 m from the Oil Field train stop
		local x = id == 205 and 3100 or (id - 200) * 1000
		add(id + 100, CT.STATION, { catchmentAreas = { { position = { x = x, y = 0 } } } })
		w.s2t[id + 100] = town
		if industry then
			name(id + 500, industry)
			add(id + 500, CT.INDUSTRY, {})
			w.catch[id + 100] = { id + 500 }
		else
			w.catch[id + 100] = { 900 } -- a town building that takes goods
		end
	end
	group(200, "SC Depot", 100); group(201, "SC Port", 100); group(202, "SC Mill", 100)
	group(203, "Neuquén Oil Field", 101, "Neuquén Oil Field"); group(204, "Cipolletti Depot", 102, "Río Negro Refinery")
	group(205, "Neuquén Central Station", 101); group(206, "Neuquén Plaza", 101)

	-- a farm in the countryside that the game still counts to a town: its stop catches the farm's jobs
	group(207, "Neuquén Cotton Farm", 101)
	name(707, "Neuquén Cotton Farm"); add(707, CT.INDUSTRY, {}); add(707, CT.PERSON_CAPACITY, { type = 2 })
	add(800, CT.PERSON_CAPACITY, { type = 0 }) -- a house
	w.people[305], w.people[306], w.people[307] = { 800 }, { 800 }, { 707 }

	local function load(ids)
		local l = {}
		for _i, id in ipairs(ids) do l[id + 1] = true end
		return l
	end
	local function line(e, n, stops, mode, ids)
		name(e, n)
		local list = {}
		for _i, g in ipairs(stops) do list[#list + 1] = { stationGroup = g, station = 0, stopConfig = { load = load(ids) } } end
		add(e, CT.LINE, { stops = list })
		add(e, CT.COLOR, { color = { x = 0.5, y = 0.5, z = 0.5 } })
		w.modes[e] = { [mode] = true }
		w.vehicles[e] = { e + 1000, e + 1001 }
		name(e + 1000, "Vehicle A"); name(e + 1001, "Vehicle B")
	end
	line(10, "XF-TM-002 | Santa Cruz", { 200, 201, 202 }, MODES.TRAM, { 1, 2, 3 })
	line(11, "Line 11", { 203, 204 }, MODES.TRAIN, { 4, 1 })
	line(12, "Bus line", { 205, 206 }, MODES.BUS, { 0 })
	-- setIndustry(industry, takes, makes): the cargo ids it needs and produces, as the game's stock list says it
	w.setIndustry = function(e, takes, makes)
		local stocks, input, output = {}, {}, {}
		for i, id in ipairs(takes) do stocks[i] = { cargoType = id }; input[i] = 1 end
		for _i, id in ipairs(makes) do output[id] = 1 end
		add(e, CT.INDUSTRY, { stockList = e + 5000 })
		add(e + 5000, CT.STOCK_LIST, { stocks = stocks, rules = { { input = { input }, output = output } } })
	end
	w.addLine = line -- addLine(entity, name, stopGroups, mode, cargoIds)
	w.MODES = MODES
	-- setLoad(line, cargoIds): its two vehicles can carry these; nil sells every vehicle
	w.setLoad = function(e, ids)
		w.vehicles[e] = ids and { e + 1000, e + 1001 } or {}
		if ids == nil then return end
		local caps = { 0, 0, 0, 0, 0 }
		for _i, id in ipairs(ids) do caps[id + 1] = 10 end
		for _i, v in ipairs(w.vehicles[e]) do add(v, CT.TRANSPORT_VEHICLE, { config = { allCaps = caps } }) end
	end

	-- setParts(vehicle, { x or { x, modelId } ... }): its parts, painted gray x (-1 = not painted)
	w.setParts = function(v, parts, bought)
		local list = {}
		for i, p in ipairs(parts) do
			local x, model = p, 1
			if type(p) == "table" then x, model = p[1], p[2] end
			list[i] = { part = { modelId = model, color = { x = x, y = x, z = x } }, purchaseTime = bought or 0 }
		end
		add(v, CT.TRANSPORT_VEHICLE, { config = { allCaps = {} }, transportVehicleConfig = { vehicles = list } })
	end

	-- setLevel(stationGroup, z, edgeType, own): its vehicles stop at height z (the ground is at w.ground, 50), on an edge
	-- of that type; own: the station's own network has that edge, as for trams
	w.ground, w.nodes = 50, {}
	w.setLevel = function(g, z, edgeType, own, nextType) -- nextType: another edge there, of that type
		local node, edge = { entity = g + 5000, index = 0 }, g + 6000
		w.components[g + 100][CT.STATION].terminals = { { vehicleNodeId = node } }
		local e = { conns = { { entity = 1, index = 0 }, node }, geometry = { params = { pos = { { x = 0, y = 0 }, { x = 9, y = 9 } } }, height = { x = -500, y = z } } }
		add(node.entity, CT.TRANSPORT_NETWORK, { edges = own and { e } or {} })
		if not own then
			add(edge, CT.TRANSPORT_NETWORK, { edges = { e } })
			add(edge, CT.BASE_EDGE, { type = edgeType })
			w.nodes[node.entity] = { ports = { { edgeId = { entity = edge, index = 0 } } } }
			if nextType then
				add(edge + 1000, CT.TRANSPORT_NETWORK, { edges = { e } })
				add(edge + 1000, CT.BASE_EDGE, { type = nextType })
				table.insert(w.nodes[node.entity].ports, 1, { edgeId = { entity = edge + 1000, index = 0 } })
			end
		end
	end

	-- setType(line, mode, other, carrier): what its two vehicles are (other: a second mode they have)
	w.CARRIER = CARRIER
	w.setType = function(e, mode, other, carrier)
		w.vehicles[e] = { e + 1000, e + 1001 }
		for _i, v in ipairs(w.vehicles[e]) do add(v, CT.TRANSPORT_VEHICLE, { carrier = carrier, config = { allCaps = {}, transportModes = { [mode] = true, [other or mode] = true } } }) end
	end

	local function comp(e, ct) return w.components[e] and w.components[e][ct] or nil end

	api = { -- luacheck: ignore 121
		type = {
			ComponentType = CT,
			enum = { TransportMode = MODES, Carrier = CARRIER, BaseEdgeType = { NORMAL = 0, BRIDGE = 1, TUNNEL = 2 }, LandUseType = { RESIDENTIAL = 0, COMMERCIAL = 1, INDUSTRIAL = 2 } },
			Vec2f = { new = function(x, y) return { x = x, y = y } end },
			Vec3f = { new = function(x, y, z) return { x = x, y = y, z = z } end },
			Vec4f = { new = function(a, b, c, d) return { a, b, c, d } end },
		},
		engine = {
			getComponent = comp,
			entityExists = function(e) return w.components[e] ~= nil end,
			forEachEntityWithComponent = function(fn, ct)
				local ids = {}
				for e, c in pairs(w.components) do if c[ct] then ids[#ids + 1] = e end end
				table.sort(ids)
				for _i, e in ipairs(ids) do fn(e) end
			end,
			terrain = { getHeightAt = function(_p) return w.ground end },
			system = {
				transportNetworkSystem = { getTpNetData = function() return { getNodeData = function(_s, node) return w.nodes[node.entity] end } end },
				lineSystem = { getLinesForPlayer = function()
					local out = {}
					for e, c in pairs(w.components) do if c[CT.LINE] then out[#out + 1] = e end end
					table.sort(out)
					return out
				end },
				-- w.offers[stationGroup] = { mode, ... }: what can stop there
				stationGroupSystem = { getCarriers = function(g) return { {}, w.offers[g] } end },
				stationSystem = { getStation2TownMap = function() return w.s2t end },
				catchmentAreaSystem = { getStationCatchables = function(st, cargo) return (cargo and w.catch or w.people)[st] or {} end },
				transportVehicleSystem = { getLineVehicles = function(e) return w.vehicles[e] or {} end },
			},
			util = {
				getEntityName = function(e) return w.names[e] end,
				getPlayer = function() return 7 end,
				line = { getLineTransportModesUnion = function(e) return w.modes[e] or {} end },
				town = { getTownDistrictCenter = function(e, _use) return w.centers[e] end },
				station = { isStationOfType = function(st, cargo) return cargo == true and w.cargoStations[st] == true end },
			},
		},
		res = { cargoTypeRep = {
			get = function(id)
				local n = CARGO[id]
				if not n then return nil end
				return { name = n:gsub("^%l", string.upper), cargoClasses = id == 0 and { "PASSENGERS" } or {} }
			end,
			getName = function(id) return CARGO[id] and ("::/cargos/" .. CARGO[id] .. "/" .. CARGO[id] .. ".cargo") or nil end,
		} },
		cmd = {
			makeEntitySetNameCmd = function(e, n) return { kind = "name", e = e, name = n } end,
			makeEntitySetColorCmd = function(e, c) return { kind = "color", e = e, color = c } end,
			sendCommand = function(cmd)
				w.sent[#w.sent + 1] = cmd
				if cmd.kind == "name" then w.names[cmd.e] = cmd.name end
				if cmd.kind == "color" then
					local tv = w.components[cmd.e] and w.components[cmd.e][CT.TRANSPORT_VEHICLE]
					if tv and tv.transportVehicleConfig then -- the game paints a vehicle's parts
						for _i, p in ipairs(tv.transportVehicleConfig.vehicles) do p.part.color = cmd.color end
					else
						add(cmd.e, CT.COLOR, { color = cmd.color })
					end
				end
			end,
		},
		gui = {
			game = {
				getGuiSaveData = function(id) return w.save[id] end,
				setGuiSaveData = function(id, data) w.save[id] = data end,
			},
			genericRep = { find = function() return 1 end, get = function() return { data = { { 0.1, 0.2, 0.3 } } } end },
		},
	}
	app = { -- luacheck: ignore 121
		saveUserdata = function(dir, file, data) w.userdata[dir .. "/" .. file] = data end,
		loadUserdata = function(dir, file) return w.userdata[dir .. "/" .. file] end,
		removeUserdata = function(dir, file) w.userdata[dir .. "/" .. file] = nil end,
		getAllUserdata = function(dir)
			local out = {}
			for path in pairs(w.userdata) do if path:sub(1, #dir + 1) == dir .. "/" then out[#out + 1] = path:sub(#dir + 2) end end
			return out
		end,
	}
	_ = function(s) return s end -- luacheck: ignore 121

	-- the fake GUI
	local hooks = { list = {}, i = 0 }
	mock.hooks = hooks
	local function widget(kind)
		return function(ref, params)
			if not (type(ref) == "table" and ref.__ref) then ref, params = nil, ref end
			params = params or {}
			params.__kind = kind
			-- a referenced node is as wide as mock.widths says: its kind's width, in screen units
			-- and follows it when it changes, as a row does without being drawn again
			if ref then
				local class = params.meta and params.meta.class or ""
				local isRuler = class:find("lns-ruler", 1, true) ~= nil
				local key = class:find("lns-twin", 1, true) and "twin" or params.content and "view" or params.layout and "strip"
					or isRuler and "ruler" or kind
				local w = (mock.widths or {})[key]
				-- widths.ruler is for 32 pixels, and widths.strip has one of those at its end
				local more = 0
				local function longer(node) return (node.meta.styleSheet.size[1] / 32 - 1) * ((mock.widths or {}).ruler or 0) end
				if isRuler then
					-- a text comes out wider than its size (seen in the game: 32 pixels as 33.8), a picture does not
					more = longer(params) + (kind == "TextView" and 0.0018 or 0)
				elseif key == "strip" then
					local kids = params.layout.children
					more = longer(kids[#kids])
				end
				ref.__ref:set(w and { getPosition = function(_s, h)
					if mock.restricted then error("API is currently restricted") end
					return { x = 0.1 + h * ((mock.widths[key] or w) + more) }
				end } or nil)
			end
			return params
		end
	end
	local builtin = setmetatable({ type = {
		Orientation = { Horizontal = 1, Vertical = 2 },
		ScrollBarPolicy = { AlwaysOff = 1, AsNeededButAlwaysReserveSpace = 2, Simple = 3, AsNeeded = 4 },
		ImageViewScaling = { AutoFit = 1 },
	} }, { __index = function(t, k) local f = widget(k); rawset(t, k, f); return f end })
	local react = {
		RegisterRecipe = function(_name, fn) return fn end,
		RegisterPluginRecipe = function(_point, _name, fn) return fn end,
		RegisterWrapperRecipe = function(_name, _base, fn) return fn end,
		useState = function(initial)
			hooks.i = hooks.i + 1
			local slot = hooks.list[hooks.i]
			if slot == nil then slot = { value = initial }; hooks.list[hooks.i] = slot end
			return { old = function() return slot.value end, set = function(_s, v) slot.value = v end }
		end,
		useRef = function()
			hooks.i = hooks.i + 1
			local slot = hooks.list[hooks.i] or { value = nil }
			hooks.list[hooks.i] = slot
			return { get = function() return slot.value end, set = function(_s, v) slot.value = v end }
		end,
		useNodeRef = function()
			hooks.i = hooks.i + 1
			local slot = hooks.list[hooks.i] or {}
			hooks.list[hooks.i] = slot
			return { hasExpired = function() return slot.value == nil end, get = function() return slot.value end,
				set = function(_s, v) slot.value = v end }
		end,
		ref = function(r) return { __ref = r } end,
		onMouseEvent = function(fn) mock.mouse = fn end,
		GetRecipeId = function(fn) return mock.recipeIds[fn] end,
		getCurrentRecipeName = function() return mock.recipeName end,
		onStep = function(fn)
			mock.step = fn -- the innermost recipe's
			mock.steps[#mock.steps + 1] = fn -- all of them, the outermost recipe's first
		end,
		onStepTimer = function(fn)
			mock.timers[#mock.timers + 1] = function() -- the game tells no places here
				mock.restricted = true
				local ok, err = pcall(fn)
				mock.restricted = false
				if not ok then error(err, 0) end
			end
		end,
		onEvent = function() end,
	}
	-- the Line Manager's pieces, and the game's table of replaced recipes
	mock.recipeName, mock.time, mock.widths, mock.steps, mock.timers = nil, 0, {}, {}, {}
	local line_react_util = {}
	_react = { recipeReplace = {}, originalRecipeFn = {} } -- luacheck: ignore 121
	mock.recipeIds = {}
	local function recipe(id, original)
		if id ~= 1 then _react.originalRecipeFn[id] = original end -- the game does not promise one for a builtin
		local fn = function(...) return (_react.recipeReplace[id] or original)(...) end
		mock.recipeIds[fn] = id
		return fn
	end
	rawset(builtin, "TextView", recipe(1, widget("TextView")))
	line_react_util.ColorWidget = recipe(2, widget("ColorWidget"))
	line_react_util.ManagerNotificationWidget = recipe(3, widget("Notifications"))
	mock.replacementApi = { ReplaceRecipe = function(fn, new) _react.recipeReplace[mock.recipeIds[fn]] = new end }
	mock.builtin, mock.line_react_util = builtin, line_react_util
	api.util = { getApplicationTime = function() return mock.time end }
	api.gui.StyleSheet = { new = function() return {} end }
	api.gui.mouse = { Event = { Type = { Entered = 1, Exited = 2, Pressed = 3 } } }

	local windows = { opened = 0 }
	windows.addSingletonWindow = function(window) windows.opened, windows.last = windows.opened + 1, window end
	windows.removeAllWindows = function() end
	mock.windows = windows
	local modules = {
		["::/gui/main/react.lua"] = react,
		["::/gui/main/builtin.lua"] = builtin,
		["::/gui/line_vehicle_mgmt/line_react_util.tl"] = line_react_util,
		["::/gui/main/styleutil.tl"] = { makeStyle = function(t) return t end },
		["::/gui/main/game_react_globals.tl"] = { getDefaultWindowApi = function() return windows end },
		["::/gui/main/main_mod_button_area.tl"] = { MainModButtonAreaExtension = "point" },
		["::/gui/entity_window/line/line_eow.script.tl"] = { LineEowExtensionPoint = "point" },
		["::/gui/main/stylesheetutil.lua"] = { makeAdder = function(result) return function(sel, st) result[#result + 1] = { sel, st } end end },
	}
	ug_require = function(path) -- luacheck: ignore 121
		local m = modules[path]
		if m == nil then error("mock has no module " .. tostring(path)) end
		return m
	end
	package.preload["::/gui/main/stylesheetutil.lua"] = function() return modules["::/gui/main/stylesheetutil.lua"] end
	-- the mod's modules load fresh each reset
	for k in pairs(package.loaded) do
		if k:match("^" .. MOD_ID .. "::") then package.loaded[k] = nil end
	end
	return w
end

--- Renders a recipe like the game: hooks start from the first slot on each call.
function mock.render(fn, params)
	mock.hooks.i, mock.step, mock.steps, mock.timers = 0, nil, {}, {}
	return fn(params)
end

--- Every TextView text in a fake node tree, joined with newlines.
function mock.texts(node, out)
	out = out or {}
	if type(node) ~= "table" then return table.concat(out, "\n") end
	if node.__kind == "TextView" and node.text and node.text ~= "" then out[#out + 1] = node.text end
	for k, v in pairs(node) do
		if type(v) == "table" and k ~= "meta" then mock.texts(v, out) end
	end
	return table.concat(out, "\n")
end

--- The first Button whose texts contain label.
function mock.find(node, label)
	if type(node) ~= "table" then return nil end
	if node.__kind == "Button" and mock.texts(node.content or {}):find(label, 1, true) then return node end
	for k, v in pairs(node) do
		if type(v) == "table" and k ~= "meta" then
			local f = mock.find(v, label)
			if f then return f end
		end
	end
	return nil
end

--- For spec/loop_spec.lua: an entity with components by name, a station group with these stations.
function mock.entity(e, components)
	local own = {}
	for k, c in pairs(components) do own[CT[k]] = c end
	mock.world.components[e] = own
end

function mock.station_group(e, stations) mock.entity(e, { STATION_GROUP = { stations = stations } }) end

return mock
