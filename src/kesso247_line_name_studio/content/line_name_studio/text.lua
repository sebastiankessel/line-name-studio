--- UTF-8 helpers that don't need Lua's utf8 library (the game's Lua may not have it).
local text = {}

--- The characters of s, as a list of strings (one UTF-8 sequence each).
function text.chars(s)
	local out = {}
	for ch in tostring(s or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") do out[#out + 1] = ch end
	return out
end

--- The number of characters (not bytes) in s. The combining long stroke (U+0336, the preview's
-- cross-out) takes no room, so it does not count.
function text.len(s)
	local n = 0
	for ch in tostring(s or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		if ch ~= "\204\182" then n = n + 1 end
	end
	return n
end

--- Is a character as wide as two letters: Chinese, Japanese, Korean and their punctuation?
function text.wide(ch)
	local b, c = ch:byte(1, 2)
	return b ~= nil and (b >= 0xE3 and b <= 0xED or b == 0xEF and c >= 0xBC or b >= 0xF0)
end

--- The width of s in letters.
function text.width(s)
	local n = text.len(s)
	for _i, ch in ipairs(text.chars(s)) do if text.wide(ch) then n = n + 1 end end
	return n
end

--- The first n characters of s.
function text.head(s, n)
	local chars = text.chars(s)
	if #chars <= n then return tostring(s or "") end
	return table.concat(chars, "", 1, math.max(0, n))
end

--- s cut to n characters, ending in "…" when it was cut.
function text.cut(s, n)
	if text.len(s) <= n then return s end
	if n <= 1 then return text.head(s, n) end
	return (text.head(s, n - 1):gsub("%s+$", "")) .. "…"
end

function text.trim(s)
	return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- accented letters -> plain ones, for codes made from names (Río Negro -> RN, Córdoba -> COR)
local FOLD = {
	["á"] = "a", ["à"] = "a", ["â"] = "a", ["ä"] = "a", ["ã"] = "a", ["å"] = "a",
	["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
	["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i",
	["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["ö"] = "o", ["õ"] = "o", ["ø"] = "o",
	["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u",
	["ñ"] = "n", ["ç"] = "c", ["ß"] = "ss", ["ý"] = "y", ["ÿ"] = "y",
	["Á"] = "A", ["À"] = "A", ["Â"] = "A", ["Ä"] = "A", ["Ã"] = "A", ["Å"] = "A",
	["É"] = "E", ["È"] = "E", ["Ê"] = "E", ["Ë"] = "E",
	["Í"] = "I", ["Ì"] = "I", ["Î"] = "I", ["Ï"] = "I",
	["Ó"] = "O", ["Ò"] = "O", ["Ô"] = "O", ["Ö"] = "O", ["Õ"] = "O", ["Ø"] = "O",
	["Ú"] = "U", ["Ù"] = "U", ["Û"] = "U", ["Ü"] = "U",
	["Ñ"] = "N", ["Ç"] = "C", ["Ý"] = "Y",
}

--- s with accents taken off the letters the table knows; other characters stay.
function text.fold(s)
	local out = {}
	for _i, ch in ipairs(text.chars(s)) do out[#out + 1] = FOLD[ch] or ch end
	return table.concat(out)
end

local function codepoint(ch)
	local a, b = ch:byte(1, 2)
	if #ch == 1 then return a end
	if #ch == 2 then return (a - 0xC0) * 64 + (b - 0x80) end
	return nil
end

local function encode(cp)
	if cp < 0x80 then return string.char(cp) end
	return string.char(0xC0 + math.floor(cp / 64), 0x80 + cp % 64)
end

--- Uppercase that also knows accented Latin letters and Cyrillic (Lua's string.upper doesn't).
function text.upper(s)
	local out = {}
	for _i, ch in ipairs(text.chars(s)) do
		local cp = codepoint(ch)
		if cp and cp < 0x80 then out[#out + 1] = ch:upper()
		elseif cp and ((cp >= 0xE0 and cp <= 0xFE and cp ~= 0xF7) or (cp >= 0x430 and cp <= 0x44F)) then out[#out + 1] = encode(cp - 0x20)
		elseif cp and cp >= 0x450 and cp <= 0x45F then out[#out + 1] = encode(cp - 0x50)
		else out[#out + 1] = ch end
	end
	return table.concat(out)
end

--- Is ch (one character) a letter? ASCII letters, and every character of another alphabet.
function text.isLetter(ch)
	if #ch == 1 then return ch:match("%a") ~= nil end
	local cp = codepoint(ch)
	return cp == nil or cp >= 0xC0
end

--- Lowercase for searching: ASCII lowercase of the folded text.
function text.key(s)
	return text.fold(s):lower()
end

--- s split into words (runs of non-space characters).
function text.words(s)
	local out = {}
	for w in tostring(s or ""):gmatch("%S+") do out[#out + 1] = w end
	return out
end

--- s split into pieces for comparing names: runs of letters and digits, and every other
-- character on its own; spaces stay with the piece before them. "XF-R-001 | Chubut" gives
-- "XF", "-", "R", "-", "001 ", "| ", "Chubut".
function text.pieces(s)
	local out, cur, curWord = {}, "", false
	for _i, ch in ipairs(text.chars(s)) do
		if ch == " " then
			cur = cur .. ch
			curWord = nil -- a space ends the piece after it
		else
			local word = text.isLetter(ch) or ch:match("%d") ~= nil
			if cur ~= "" and (curWord == nil or not word or not curWord) then
				out[#out + 1] = cur
				cur = ""
			end
			cur, curWord = cur .. ch, word
		end
	end
	if cur ~= "" then out[#out + 1] = cur end
	return out
end

--- What changed between two names: the pieces of each, with same = true for pieces the other
-- name also has (longest common run, spaces ignored when comparing).
function text.diff(old, new)
	local a, b = text.pieces(old), text.pieces(new)
	local function key(p) return (p:gsub("%s+$", "")) end
	local n, m = #a, #b
	local L = {}
	for i = 0, n do L[i] = {}; for j = 0, m do L[i][j] = 0 end end
	for i = n - 1, 0, -1 do
		for j = m - 1, 0, -1 do
			if key(a[i + 1]) == key(b[j + 1]) then L[i][j] = L[i + 1][j + 1] + 1
			else L[i][j] = math.max(L[i + 1][j], L[i][j + 1]) end
		end
	end
	local oldOut, newOut = {}, {}
	local i, j = 0, 0
	while i < n and j < m do
		if key(a[i + 1]) == key(b[j + 1]) then
			oldOut[#oldOut + 1] = { text = a[i + 1], same = true }
			newOut[#newOut + 1] = { text = b[j + 1], same = true }
			i, j = i + 1, j + 1
		elseif L[i + 1][j] >= L[i][j + 1] then
			oldOut[#oldOut + 1] = { text = a[i + 1], same = false }
			i = i + 1
		else
			newOut[#newOut + 1] = { text = b[j + 1], same = false }
			j = j + 1
		end
	end
	for k = i + 1, n do oldOut[#oldOut + 1] = { text = a[k], same = false } end
	for k = j + 1, m do newOut[#newOut + 1] = { text = b[k], same = false } end
	return oldOut, newOut
end

return text
