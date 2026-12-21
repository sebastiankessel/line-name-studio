--- UTF-8 helpers that don't need Lua's utf8 library (the game's Lua may not have it).
local text = {}

--- The characters of s, as a list of strings (one UTF-8 sequence each).
function text.chars(s)
	local out = {}
	for ch in tostring(s or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") do out[#out + 1] = ch end
	return out
end

--- The number of characters (not bytes) in s.
function text.len(s)
	local n = 0
	for _ in tostring(s or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = n + 1 end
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

return text
