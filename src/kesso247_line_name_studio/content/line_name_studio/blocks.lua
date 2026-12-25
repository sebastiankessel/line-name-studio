--- The blocks a name is built from, their options and the ready patterns.
-- A pattern is a list of blocks: { b = "<block id>", <option> = <value>, ... }.
-- Texts are English keys; the window translates them.
local blocks = {}

-- the separator buttons add exactly the character shown, no spaces; "space" is its own button
blocks.SEPARATORS = { "-", "|", "/", "·", ">", "–", ":", ",", " " }
blocks.MAX_SEPARATOR = 5
blocks.ROUTE_JOIN = " – "

--- Options: list of { key, label, choices = { { value, label } } } (a switch), or kind = "number"
-- (min, max) or kind = "text" (max length; own = the text, an English key, that an empty one stands for). The first
-- choice is the default.
local SHORT = { key = "short", label = "Use short names", choices = { { false, "Off" }, { true, "On" } } }

blocks.LIST = {
	{ id = "role", name = "Role", help = "Puts the line's role in the name: its code, such as FR for Freight, or its visible name (pick under Options). You set codes and names on Roles and names, Roles.",
		empty = "Left out while the line has no role.",
		options = { { key = "as", label = "Write as", choices = { { "code", "Code" }, { "name", "Visible name" } } } } },
	{ id = "type", name = "Type", help = "Puts what runs on the line in the name: R rail, B bus, TM tram, LR light rail, T truck, S ship, A air, H helicopter. You can change these codes and names on Roles and names, Types.",
		empty = "Always filled in.",
		options = { { key = "as", label = "Write as", choices = { { "code", "Code" }, { "name", "Name" } } } } },
	{ id = "number", name = "Number", help = "A running number that keeps names apart: your first FR truck line gets 001, the next 002. Without it, two lines can get the same name.",
		empty = "Always filled in.", unique = true,
		options = {
			{ key = "count", label = "Count", choices = { { "map", "On the whole map" }, { "town", "In each town" } } },
			{ key = "style", label = "Write as", choices = { { "digits", "Digits" }, { "letters", "Letters" } } },
			{ key = "width", label = "Width", kind = "number", min = 1, max = 4, default = 3 },
		} },
	{ id = "route", name = "Route", help = "Where the line goes, from the first stop to the last, such as Chubut – Río Negro. Pick towns, stops or town codes under Options. It shortens itself when the name is over the length limit. On a line that goes out and back, the last stop is where it turns back.",
		empty = "Left out when the line has only one stop, together with the separator next to it.",
		options = {
			{ key = "source", label = "Write as", choices = { { "towns", "Towns" }, { "stops", "Stops" }, { "codes", "Town codes" }, { "industries", "Industries", freight = true } } },
			{ key = "span", label = "Between the ends", choices = { { "ends", "First and last only" }, { "all", "Every stop" } } },
			SHORT,
			{ key = "once", label = "Town name only once", choices = { { true, "On" }, { false, "Off" } } },
			{ key = "hub", label = "Shuttle lines: end at the nearest hub", choices = { { "near", "On" }, { "off", "Off" } } },
		} },
	{ id = "via", name = "Via", help = "The towns a line passes between its two ends, such as via Salta. A town at either end does not count. With more towns than you allow, the ones in the middle show. When the name is over the length limit, this block goes first.",
		empty = "Left out when the line passes no other town.",
		options = {
			{ key = "source", label = "Write as", choices = { { "towns", "Towns" }, { "stops", "Stops" }, { "codes", "Town codes" } } },
			{ key = "max", label = "Up to", kind = "number", min = 1, max = 3, default = 1 },
			SHORT,
			{ key = "word", label = "Word before", kind = "text", maxLength = 10, own = "via" },
		} },
	{ id = "nickname", name = "Nickname", help = "A name of your own for one line, such as Southern Arrow. You type it in the line's window, under the roles.",
		empty = "Left out while the line has no nickname, together with the separator next to it.", options = {} },
	{ id = "first_stop", name = "First stop", help = "The name of the line's first stop, such as Neuquén Plaza.",
		empty = "Always filled in.", options = { SHORT } },
	{ id = "last_stop", name = "Last stop", help = "The name of the line's last stop, such as Cipolletti Depot. On a line that goes out and back, the last stop is where it turns back.",
		empty = "Left out when the line has only one stop.", options = { SHORT } },
	{ id = "first_town", name = "First town", help = "The town of the line's first stop: its name, such as Buenos Aires, or its code, such as BA (pick under Options). You set short names and codes on Roles and names, Towns.",
		empty = "Left out when the first stop is outside every town.",
		options = { { key = "as", label = "Write as", choices = { { "name", "Name" }, { "code", "Code" } } }, SHORT } },
	{ id = "last_town", name = "Last town", help = "The town of the line's last stop: its name, such as Córdoba, or its code, such as COR (pick under Options). You set short names and codes on Roles and names, Towns. On a line that goes out and back, the last stop is where it turns back.",
		empty = "Left out when the line has only one stop, or the last stop is outside every town.",
		options = { { key = "as", label = "Write as", choices = { { "name", "Name" }, { "code", "Code" } } }, SHORT } },
	{ id = "first_industry", name = "First industry", help = "The industry or warehouse at the first stop, such as Oil well. Freight lines only.",
		empty = "Left out when the first stop serves no industry.", freight = true, options = { SHORT } },
	{ id = "last_industry", name = "Last industry", help = "The industry or warehouse at the last stop, such as Refinery. Freight lines only. On a line that goes out and back, the last stop is where it turns back.",
		empty = "Left out when the last stop serves no industry.", freight = true, options = { SHORT } },
	{ id = "cargo", name = "Cargo", help = "The goods the line carries, in stop order, such as Fuel, Crude Oil. Short names for goods are on Roles and names, Cargo.",
		empty = "Left out while the line carries nothing.", freight = true,
		options = { { key = "max", label = "Up to", kind = "number", min = 1, max = 6, default = 3 }, SHORT } },
	{ id = "direction", name = "Direction", help = "Which way a Local loop line runs: CW for clockwise, CCW for counterclockwise. A loop has three or more stops and visits none twice. Lines with another role show no direction. The mod keeps a space around it by itself.",
		empty = "Left out when the line is not Local or no loop, such as a line that goes out and back, together with its text before and after.",
		options = {
			{ key = "as", label = "Write as", choices = { { "code", "Code" }, { "word", "Word" } } },
			{ key = "before", label = "Text before, only when the direction shows (spaces count)", kind = "text", maxLength = 5, default = "" },
			{ key = "after", label = "Text after, only when the direction shows (spaces count)", kind = "text", maxLength = 5, default = "" },
		} },
	{ id = "text", name = "Text", help = "Your own words, such as to or via. Type them under Options.",
		empty = "Always filled in.",
		options = { { key = "text", label = "Text", kind = "text", maxLength = 20, default = "to" } } },
	{ id = "sep", name = "Separator", help = "Goes between two blocks, such as – or |. Pick one under Options or type your own, up to 5 characters (spaces count).",
		empty = "Dropped when the block next to it is left out, so names never get gaps like | |.", separator = true,
		options = { { key = "text", label = "Separator", kind = "text", maxLength = 5, default = "-" } } },
}

--- Blocks for vehicle names (Vehicle names tab).
blocks.VEHICLE_LIST = {
	{ id = "line_name", name = "Line name", help = "The whole name of the vehicle's line, such as FR-TM-001.", empty = "Always filled in.", options = {} },
	{ id = "role", name = "Role", help = "The role of the vehicle's line: its code, such as FR, or its visible name (pick under Options).", empty = "Left out while the line has no role.",
		options = { { key = "as", label = "Write as", choices = { { "code", "Code" }, { "name", "Visible name" } } } } },
	{ id = "type", name = "Type", help = "What the vehicle is: R rail, B bus, TM tram, LR light rail, T truck, S ship, A air, H helicopter. You can change these codes and names on Roles and names, Types.",
		empty = "Always filled in.", options = { { key = "as", label = "Write as", choices = { { "code", "Code" }, { "name", "Name" } } } } },
	{ id = "town", name = "Town", help = "The town the line's name starts with: its first stop's, or on a Shuttle line the town it serves. Its name, such as Salta, or its code, such as SAL (pick under Options).",
		empty = "Left out when that stop is outside every town.",
		options = { { key = "as", label = "Write as", choices = { { "code", "Code" }, { "name", "Name" } } }, SHORT } },
	{ id = "line_number", name = "Line number", help = "The number of the vehicle's line, such as 001 in FR-TM-001.", empty = "Always filled in.",
		options = { { key = "style", label = "Write as", choices = { { "digits", "Digits" }, { "letters", "Letters" } } },
			{ key = "width", label = "Width", kind = "number", min = 1, max = 4, default = 3 } } },
	{ id = "vehicle_number", name = "Vehicle number", help = "The vehicle's place on its line: 01 for the first, 02 for the next. Without it, two vehicles can get the same name.",
		empty = "Always filled in.", unique = true,
		options = { { key = "width", label = "Width", kind = "number", min = 1, max = 4, default = 2 } } },
	{ id = "model", name = "Model", help = "The vehicle's model, as the game's vehicle list names it. For a train, the first car or engine.",
		empty = "Left out when the game gives the model no name." },
	{ id = "year", name = "Year", help = "The year the vehicle was bought, such as 1934. For a train, its oldest car.",
		empty = "Always filled in.", options = { { key = "digits", label = "Digits", choices = { { "4", "1934" }, { "2", "34" } } } } },
	{ id = "text", name = "Text", help = "Your own words. Type them under Options.", empty = "Always filled in.",
		options = { { key = "text", label = "Text", kind = "text", maxLength = 20, default = "#" } } },
	{ id = "sep", name = "Separator", help = "Goes between two blocks, such as – or |. Pick one under Options or type your own, up to 5 characters (spaces count).",
		empty = "Dropped when the block next to it is left out.", separator = true,
		options = { { key = "text", label = "Separator", kind = "text", maxLength = 5, default = "/" } } },
}

local function index(list)
	local by = {}
	for i, b in ipairs(list) do b.order = i; by[b.id] = b end
	return by
end
blocks.BY_ID = index(blocks.LIST)
blocks.VEHICLE_BY_ID = index(blocks.VEHICLE_LIST)

function blocks.catalog(mode)
	if mode == "vehicle" then return blocks.VEHICLE_LIST, blocks.VEHICLE_BY_ID end
	return blocks.LIST, blocks.BY_ID
end

--- The blocks that fit a kind: passenger roles don't get the freight-only ones.
function blocks.palette(kind, mode)
	local list = blocks.catalog(mode)
	local out = {}
	for _i, b in ipairs(list) do
		if not (b.freight and kind == "pax") then out[#out + 1] = b end
	end
	return out
end

--- The choices of an option that fit a kind (Route's Industries only on freight).
function blocks.choices(option, kind)
	local out = {}
	for _i, c in ipairs(option.choices or {}) do
		if not (c.freight and kind == "pax") then out[#out + 1] = c end
	end
	return out
end

--- The value of an option on a block, or its default.
function blocks.option(block, key, mode)
	local _list, by = blocks.catalog(mode)
	local def = by[block.b]
	if block[key] ~= nil then return block[key] end
	for _i, o in ipairs(def and def.options or {}) do
		if o.key == key then
			if o.choices then return o.choices[1][1] end
			return o.default
		end
	end
	return nil
end

--- A new block of an id, with its default options.
function blocks.new(id, mode)
	local _list, by = blocks.catalog(mode)
	local def = by[id]
	local b = { b = id }
	for _i, o in ipairs(def and def.options or {}) do
		if o.choices then b[o.key] = o.choices[1][1] else b[o.key] = o.default end
	end
	return b
end

local function sep(t) return { b = "sep", text = t } end

--- The ready patterns: what the studio opens with on the first launch.
function blocks.defaultPattern(kind, mode)
	if mode == "vehicle" then
		return { { b = "role", as = "code" }, sep("-"), { b = "type", as = "code" }, sep("-"),
			{ b = "line_number", style = "digits", width = 3 }, sep(" (#"), { b = "vehicle_number", width = 2 }, sep(") | "),
			{ b = "year", digits = "4" } }
	end
	local p = {
		{ b = "role", as = "code" }, sep("-"), { b = "type", as = "code" }, sep("-"), { b = "number", style = "digits", width = 3 },
		sep(" | "), { b = "route", source = "towns", span = "ends", short = false, once = true },
	}
	if kind == "freight" then
		p[#p + 1] = sep(" | ")
		p[#p + 1] = { b = "cargo", max = 3, short = false }
	end
	return p
end

--- A copy of a pattern (patterns are lists of flat tables).
function blocks.copy(pattern)
	local out = {}
	for i, b in ipairs(pattern or {}) do
		local c = {}
		for k, v in pairs(b) do c[k] = v end
		out[i] = c
	end
	return out
end

--- Blocks saved by an earlier build, as they are now: a town code block is a town block written
-- as a code, and a stop block written as its town is a town block.
function blocks.migrate(b)
	if type(b) ~= "table" then return b end
	if b.b == "first_town_code" or b.b == "last_town_code" then
		return { b = b.b == "first_town_code" and "first_town" or "last_town", as = "code" }
	end
	if (b.b == "first_stop" or b.b == "last_stop") and b.source == "town" then
		return { b = b.b == "first_stop" and "first_town" or "last_town", as = "name", short = b.short }
	end
	return b
end

--- Does a pattern have a block?
function blocks.has(pattern, id)
	for _i, b in ipairs(pattern or {}) do if b.b == id then return true end end
	return false
end

--- Does the Number block of a line pattern count in each town?
function blocks.perTown(pattern)
	for _i, b in ipairs(pattern or {}) do if b.b == "number" then return b.count == "town" end end
	return false
end

--- A pattern whose numbers count in each town needs the town, or two lines get the same name. False when a line
-- pattern lacks it, or when a vehicle pattern does; line = the line's own pattern then.
function blocks.showsTown(pattern, line)
	if not blocks.perTown(line or pattern) then return true end
	if line then return not blocks.has(pattern, "line_number") or blocks.has(pattern, "town") or blocks.has(pattern, "line_name") end
	return blocks.has(pattern, "route") or blocks.has(pattern, "first_town")
end

--- Does a pattern have the block that keeps two names apart (Number, or Vehicle number)?
function blocks.keepsApart(pattern, mode)
	local _list, by = blocks.catalog(mode)
	for _i, b in ipairs(pattern) do if by[b.b] and by[b.b].unique then return true end end
	return false
end

--- The pattern with blocks that don't fit the kind or mode left out.
function blocks.clean(pattern, kind, mode)
	local _list, by = blocks.catalog(mode)
	local out = {}
	for _i, b in ipairs(pattern or {}) do
		b = blocks.migrate(b)
		local def = type(b) == "table" and by[b.b] or nil
		if def and not (def.freight and kind == "pax") then
			local c = {}
			for k, v in pairs(b) do c[k] = v end
			if def.separator then
				c.text = tostring(c.text or "")
				local chars = {}
				for ch in c.text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
				if #chars > blocks.MAX_SEPARATOR then c.text = table.concat(chars, "", 1, blocks.MAX_SEPARATOR) end
			end
			if c.b == "route" and c.source == "industries" and kind == "pax" then c.source = "towns" end
			out[#out + 1] = c
		end
	end
	-- a name needs something in it: a pattern of separators only gets its number back
	local content = false
	for _i, b in ipairs(out) do if not by[b.b].separator then content = true end end
	if not content then out[#out + 1] = blocks.new(mode == "vehicle" and "vehicle_number" or "number", mode) end
	return out
end

return blocks
