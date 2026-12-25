--- The panel in the game's line window, under the line name: a row of passenger role buttons and a
-- row of freight role buttons (with the game's icons), the role's help line and the two locks.
-- Roles that don't fit the line are dimmed but still work.
local MOD = "kesso247_line_name_studio"
local req = ug_require or require
local react = req("::/gui/main/react.lua")
local builtin = req("::/gui/main/builtin.lua")

local log = require(MOD .. "::/line_name_studio/log.lua")
local ui = require(MOD .. "::/line_name_studio/ui.lua")
local i18n = require(MOD .. "::/line_name_studio/i18n.lua")
local roles = require(MOD .. "::/line_name_studio/roles.lua")
local blocks = require(MOD .. "::/line_name_studio/blocks.lua")
local settings = require(MOD .. "::/line_name_studio/settings.lua")
local store = require(MOD .. "::/line_name_studio/store.lua")
local facts = require(MOD .. "::/line_name_studio/facts.lua")
local naming = require(MOD .. "::/line_name_studio/naming.lua")

local tr = i18n.tr
local OWN_W = 380
local panel = {}

-- what the panel read about a line, kept for a few seconds (the line window redraws often)
local seen = {}
local function lineFacts(entity, version, whole)
	local e = seen[entity]
	local now = os.clock()
	if e == nil or e.version ~= version or now - e.at > 3 or (whole and not e.whole) then
		-- a line with a role needs only its kind here, which is much less to read
		e = { facts = (whole and naming.read or naming.outline)(entity), at = now, version = version, whole = whole }
		seen[entity] = e
	end
	return e.facts
end

local function body(entity, version, bump)
	local s = store.settings()
	local lang = i18n.lang()
	local rec = store.line(entity) or {}
	local roleKey = roles.get(rec.role, s.ownRoles) and rec.role or nil
	local f = lineFacts(entity, version, roleKey == nil)
	local guessed = false
	if roleKey == nil and f then roleKey, guessed = naming.roleOf(entity, f, rec, s), true end
	-- without a role yet (one stop) nothing says passengers or freight: dim no role
	local kind = roleKey and f and f.kind or nil

	local function roleButton(r)
		local view = naming.role(r.key, s, lang)
		local chosen = rec.role == r.key
		return ui.chip(view.code, function()
			local result = naming.setRole(entity, r.key)
			log.info("line " .. tostring(entity) .. " set to " .. r.key .. " (" .. tostring(result) .. ")")
			bump()
		end, {
			fill = view.color, ink = roles.inkFor(view.color), ring = chosen, check = chosen, dim = kind ~= nil and r.kind ~= kind,
			tooltip = view.name .. ": " .. view.help,
		})
	end

	-- two rows, passenger then freight: nine chips in one row are wider than the line window
	local function roleRow(kindKey, icon, label)
		local row, own = { ui.icon(icon, 18, label), ui.gap(8, 1) }, {}
		for _i, r in ipairs(roles.ofKind(kindKey, s.ownRoles)) do
			local to = r.own and own or row
			to[#to + 1] = roleButton(r)
			to[#to + 1] = ui.gap(6, 1)
		end
		if #own == 0 then return ui.hbox(row) end
		-- the player's own roles go below, in rows no wider than the widest row of the mod's own
		return ui.vbox({ ui.hbox(row), ui.gap(1, 4), ui.hbox({ ui.gap(26, 1), ui.wrapRow(own, OWN_W) }) })
	end
	local paxRow = roleRow("pax", ui.ICON_PERSON, tr("Passenger roles"))
	local freightRow = roleRow("freight", ui.ICON_CARGO, tr("Freight roles"))

	local helpLine
	if roleKey then
		local view = naming.role(roleKey, s, lang)
		-- a TextView does not wrap: a guess shows only the role's name, so long languages still fit
		local line = view.name .. ": " .. view.help
		if guessed then line = tr("No role yet. Suggested: {role}", { role = view.name }) end
		helpLine = ui.text(line, guessed and ui.MUTED or ui.WHITE)
	else
		helpLine = ui.text(tr("No role yet. Click one."), ui.MUTED)
	end

	local nameLocked, colorLocked = rec.nameLock == true, rec.colorLock == true
	-- a closed amber lock on blue, or an open white one on gray: the state shows without the words
	local function lockLook(locked, tooltip)
		-- the game squeezes buttons in entity windows, so these bring their own padding
		return { primary = locked, padding = { 6, 10, 6, 10 }, icon = locked and ui.ICON_LOCK or ui.ICON_UNLOCK, iconColor = locked and ui.AMBER or ui.WHITE, tooltip = tooltip }
	end
	-- Game colors on the Colors tab: a role click changes no line color, and the window says so. The lock
	-- button stays on a locked line and while the mod colors vehicles: it protects their colors.
	local gameColors = s.colors.line == "game" and not colorLocked
		and ui.text(tr("Line colors") .. ": " .. tr("Game colors"), ui.MUTED) or nil
	local noButton = gameColors and s.colors.vehicle == "game"
	local locks = ui.hbox({
		ui.button(nameLocked and tr("Name locked") or tr("Name auto"), function()
			naming.setLock(entity, "name", not nameLocked)
			bump()
		end, lockLook(nameLocked, nameLocked
			and tr("Name locked: a role click keeps your own name. Click to let the mod name this line again.")
			or tr("Name auto: the mod names this line. Click to keep its name as it is."))),
		ui.gap(8, 1),
		noButton and gameColors or ui.button(colorLocked and tr("Color locked") or tr("Color auto"), function()
			naming.setLock(entity, "color", not colorLocked)
			bump()
		end, lockLook(colorLocked, colorLocked
			and tr("Color locked: the line keeps its color. Click to let the role set it.")
			or tr("Color auto: the role sets the color. Click to keep the color as it is."))),
	})

	-- the nickname, and an offer to add its block when the line's name has no place for it
	local nick = ui.hbox({
		ui.small(tr("Nickname"), ui.MUTED),
		ui.gap(8, 1),
		ui.field(rec.nick or "", function(v)
			if v == (rec.nick or "") then return end
			naming.setNickname(entity, v)
			bump()
		end, { width = 220, maxLength = naming.NICKNAME, tooltip = tr("A name of your own for this line. The Nickname block puts it in the name.") }),
	})
	local offer
	if rec.nick and roleKey and not blocks.has(settings.patternFor(s, roleKey, f and f.kind), "nickname") then
		offer = ui.button(tr("Add the Nickname block to the names"), function()
			store.addBlock(roleKey, f and f.kind, "nickname")
			if not nameLocked then naming.update(entity, { force = true }) end
			store.flush()
			bump()
		end, { padding = { 6, 10, 6, 10 }, tooltip = ui.wrap(tr("These names have no Nickname block yet. This adds it at the end of the pattern this line uses. Lines without a nickname keep their names."), 60) })
	end

	local rows = {
		paxRow,
		ui.gap(1, 4),
		freightRow,
		ui.gap(1, 6),
		helpLine,
		ui.gap(1, 6),
		locks,
		ui.gap(1, 6),
		nick,
	}
	if offer then
		rows[#rows + 1] = ui.gap(1, 4)
		rows[#rows + 1] = offer
	end
	if gameColors and not noButton then
		rows[#rows + 1] = ui.gap(1, 4)
		rows[#rows + 1] = gameColors
	end
	return ui.blockOf({ padding = { 6, 8, 8, 8 } }, rows, true)
end

function panel.render(params)
	-- hooks first, always the same
	local version = react.useState(0)
	local ok, node = pcall(function()
		if type(params) ~= "table" or params.ownershipState == "Foreign" then return builtin.BoxLayout{} end
		local entity = params.entityId
		if entity == nil or not facts.isLine(entity) then return builtin.BoxLayout{} end
		local inner = body(entity, version:old(), function() version:set(version:old() + 1) end)
		return builtin.BoxLayout{ children = { inner } }
	end)
	if ok then return node end
	log.info("line window panel failed: " .. tostring(node))
	return builtin.BoxLayout{}
end

return panel
