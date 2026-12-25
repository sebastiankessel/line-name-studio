--- Is a stop underground, on the ground or elevated? The game has no such field. What it does say: whether the street
-- or track at the stop is a bridge or a tunnel, how high the vehicles stop there, and how high the ground is.
-- Only read when a rule asks for it (rules.lua), and kept for a while, at most until the next batch (facts.begin).
local MOD = "kesso247_line_name_studio"
local log = require(MOD .. "::/line_name_studio/log.lua")

local levels = {}

levels.NEAR = 3 -- meters above or below the ground that still count as on the ground
levels.FRESH = 60 -- seconds a level is kept

local function component(entity, kind)
	-- asking about an entity that is gone can end the game, and pcall can't stop that
	if entity == nil or not api.engine.entityExists(entity) then return nil end
	return api.engine.getComponent(entity, api.type.ComponentType[kind])
end

-- does a link of an edge (conns) lead to this node?
local function isNode(c, node) return c ~= nil and c.entity == node.entity and c.index == node.index end

local function pointOf(edge, last)
	local g = edge.geometry
	local p = g.params.pos[last and 2 or 1]
	return { x = p.x, y = p.y, z = last and g.height.y or g.height.x }
end

--- Where vehicles stop at a terminal: { x, y, z }, and the street or track there. As in Easy Platform Choices: the
-- station's own network has it, or else (rail, street stops) the network of the whole map. The bridge or tunnel type
-- only when everything at the stop has it: a platform can end where a tunnel begins.
local function stopPoint(terminal)
	local node = terminal.vehicleNodeId
	if node == nil or not api.engine.entityExists(node.entity) then return nil end
	local point, own = nil, component(node.entity, "TRANSPORT_NETWORK")
	for _i, e in ipairs(own and own.edges or {}) do
		local first, last = isNode(e.conns[1], node), isNode(e.conns[2], node)
		if first or last then point = pointOf(e, last); break end
	end
	local net = api.engine.system.transportNetworkSystem.getTpNetData()
	local data = net and net:getNodeData(node)
	local way, mixed = nil, false
	for _i, port in ipairs(data and data.ports or {}) do
		local id = port.edgeId
		local tn = id and component(id.entity, "TRANSPORT_NETWORK")
		local e = tn and tn.edges and tn.edges[id.index + 1]
		if e then
			point = point or pointOf(e, not isNode(e.conns[1], node))
			local edge = component(id.entity, "BASE_EDGE")
			local kind = edge and edge.type or "none"
			if way ~= nil and way ~= kind then mixed = true end
			way = kind
		end
	end
	return point, not mixed and way or nil
end

local function read(station, terminalIndex)
	local st = component(station, "STATION")
	local terminal = st and st.terminals and (st.terminals[terminalIndex + 1] or st.terminals[1])
	if terminal == nil then return nil end
	local point, way = stopPoint(terminal)
	local kinds = api.type.enum.BaseEdgeType
	if way and kinds and way == kinds.TUNNEL then return "under", nil, "tunnel" end
	if way and kinds and way == kinds.BRIDGE then return "over", nil, "bridge" end
	if point == nil then return nil end
	local above = point.z - api.engine.terrain.getHeightAt(api.type.Vec2f.new(point.x, point.y))
	return above > levels.NEAR and "over" or above < -levels.NEAR and "under" or "ground", above
end

local known = {} -- [station:terminal] = { level, at }

--- "under", "ground" or "over" for a stop, nil when the game can't say. name: only for the log.
function levels.of(station, terminalIndex, name)
	if station == nil then return nil end
	local key = tostring(station) .. ":" .. tostring(terminalIndex or 0)
	local k = known[key]
	if k and os.clock() - k.at < levels.FRESH then return k.level end
	local ok, level, above, way = pcall(read, station, terminalIndex or 0)
	if not ok then
		log.once("could not read the level of a stop: " .. tostring(level))
		level = nil
	elseif level ~= "ground" or math.abs(above) > 1.5 then
		-- the ones a player could disagree with
		log.once(("level of %s: %s (%s)"):format(tostring(name), tostring(level), way or above and ("%.1f m"):format(above) or "no position"))
	end
	if level then known[key] = { level = level, at = os.clock() } end -- one the game could not give is asked again
	return level
end

function levels.forget() known = {} end

return levels
