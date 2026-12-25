--- Line numbers: one count per role and type (XF-TM-001, XF-TM-002, XF-R-001, ...), on the whole map or in each
-- town (the Number block's Count option). A line keeps its number; a new line gets the smallest number its group doesn't use yet.
local numbering = {}

--- The group a number counts in. town: the town's key when numbers count in each town (numbering.NO_TOWN for a
-- line outside every town), nil when they count on the whole map.
function numbering.group(role, typeCode, town)
	return tostring(role or "-") .. "/" .. tostring(typeCode or "-") .. (town and "/" .. tostring(town) or "")
end
numbering.NO_TOWN = "0"

--- The smallest number from 1 up that isn't in used (a set of numbers).
function numbering.nextFree(used)
	local n = 1
	while used[n] do n = n + 1 end
	return n
end

--- Numbers for a list of entries { key, group, n } (n = the number the line has, or nil).
-- Entries keep their number when no earlier entry of the group has it; the rest get free numbers,
-- in the order of the list. Returns { [key] = n }.
function numbering.assign(entries)
	local used, result, waiting = {}, {}, {}
	for _i, e in ipairs(entries) do
		used[e.group] = used[e.group] or {}
		local n = tonumber(e.n)
		if n and n >= 1 and n == math.floor(n) and not used[e.group][n] then
			used[e.group][n] = true
			result[e.key] = n
		else
			waiting[#waiting + 1] = e
		end
	end
	for _i, e in ipairs(waiting) do
		local n = numbering.nextFree(used[e.group])
		used[e.group][n] = true
		result[e.key] = n
	end
	return result
end

--- Sorts entity keys as numbers when they are numbers, so the oldest lines come first.
function numbering.sortKeys(keys)
	table.sort(keys, function(a, b)
		local na, nb = tonumber(a), tonumber(b)
		if na and nb then return na < nb end
		return tostring(a) < tostring(b)
	end)
	return keys
end

return numbering
