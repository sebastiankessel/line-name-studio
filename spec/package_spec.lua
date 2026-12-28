-- Guards for the shipped folder: the rules of the TF3 manual and of Seb's other mods.
local json = require("json")
local mock = require("mock_game") -- ug_require and the GUI modules, for loading the scripts

local DIR = "src/" .. MOD_ID
local function load_json(p) return json.decode(read_file(DIR .. "/" .. p)) end
local function lines(s)
	local t = {}
	for l in s:gmatch("[^\n]+") do t[#t + 1] = l end
	return t
end

describe("mod.json", function()
	local mod = load_json("mod.json")
	it("names the folder as modId and has an integer revision", function()
		assert.equal(MOD_ID, mod.modId)
		assert.truthy(mod.modId:match("^[a-z0-9_]+$"))
		assert.equal("number", type(mod.revision))
		assert.equal(mod.revision, math.floor(mod.revision))
	end)
	it("sets both severities", function()
		assert.truthy(mod.severityAdd)
		assert.truthy(mod.severityRemove)
	end)
end)

describe("modinfo.json", function()
	local info = load_json("_metadata/modinfo.json")
	local entries = { en = info }
	for lang, l in pairs(info.localization) do entries[lang] = l end

	it("has the four languages", function()
		for _, lang in ipairs({ "es", "de", "zh_CN" }) do assert.truthy(info.localization[lang], lang) end
	end)
	it("keeps names, summaries and descriptions within the rules", function()
		for lang, e in pairs(entries) do
			assert.truthy(#e.name <= 32, lang .. " name too long")
			assert.truthy(e.name:match(" %d+%.%d+$"), lang .. " name lacks X.Y")
			assert.truthy(utf8.len(e.summary) <= 100, lang .. " summary too long")
			assert.falsy(e.summary:find("\n"), lang .. " summary has a line break")
			assert.falsy(e.description:find("\n"), lang .. " description has a line break")
			assert.truthy(e.description:sub(-17) == "<p>----------</p>", lang .. " description lacks the divider")
			assert.falsy(e.description:find("#description", 1, true), lang .. " links end in #description")
			for href in e.description:gmatch('href="([^"]+)"') do
				assert.truthy(href:match("^https://"), lang .. " link " .. href)
			end
		end
	end)
	-- 2026-12-25: v2.0.0 went out with a list that never closed
	it("closes every HTML tag, and puts lists and headings side by side", function()
		for lang, e in pairs(entries) do
			local open = {}
			for close, tag in e.description:gmatch("<(/?)(%w+)[^>]*>") do
				local top = open[#open]
				if close == "/" then
					assert.equal(top, tag, lang .. " closing tag")
					open[#open] = nil
				else
					if tag == "p" or tag == "h4" or tag == "ul" then assert.equal(nil, top, lang .. " <" .. tag .. "> inside another tag") end
					if tag == "li" then assert.equal("ul", top, lang .. " <li> outside a list") end
					open[#open + 1] = tag
				end
			end
			assert.equal(0, #open, lang .. " tags left open")
		end
	end)
	-- mod.io shows the singular as "vehí****": write "medio de transporte" or "unidad". The plural is fine
	it("avoids the Spanish word that mod.io censors", function()
		local es = info.localization.es
		for _, t in ipairs({ es.name, es.summary, es.description }) do assert.falsy((t:lower() .. " "):find("vehículo[^s]")) end
	end)
	-- Seb's rules (2026-12-21): the name shows only X.Y (2026-12-25: no "v", no parentheses), the full vX.Y.Z is only in the changelogs,
	-- and the first release (vX.0.0) has no changelog entry, so no changelog until a later version.
	-- 2026-12-24: only the latest version, with its type: vX.Y.Z (patch).
	it("shows vX.Y in the name, and the latest version first, with its type, in the changelogs", function()
		local headings = { en = "CHANGELOG", es = "REGISTRO DE CAMBIOS", de = "ÄNDERUNGEN", zh_CN = "更新日志" }
		local types = { -- major, minor, patch
			en = { "major", "minor", "patch" }, es = { "mayor", "menor", "parche" },
			de = { "Major", "Minor", "Patch" }, zh_CN = { "主版本", "次版本", "补丁" },
		}
		local shown = info.name:match(" (%d+%.%d+)$")
		local newest = read_file("CHANGELOG.md"):match("\n## (v[1-9]%d*%.%d+%.%d+)")
		assert.truthy(newest or shown == "1.0", "CHANGELOG.md lacks an entry for " .. tostring(shown))
		local kind = newest and (newest:match("%.0%.0$") and 1 or newest:match("%.0$") and 2 or 3)
		local _s, count = read_file("CHANGELOG.md"):gsub("\n## ", "")
		assert.equal(newest and 1 or 0, count, "versions in CHANGELOG.md")
		if newest then assert.truthy(read_file("CHANGELOG.md"):find("## " .. newest .. " (" .. types.en[kind] .. ")", 1, true)) end
		for lang, e in pairs(entries) do
			assert.equal(shown, e.name:match(" ([%d%.]+)$"), lang .. " name")
			assert.falsy(e.description:find("<strong>v1.0.0</strong>", 1, true), lang .. " lists the first release")
			local listed = e.description:match("<h4>" .. headings[lang] .. "</h4><p><strong>(v[^<]+)</strong></p><ul>")
			assert.equal(newest and newest .. " (" .. types[lang][kind] .. ")", listed, lang .. " changelog")
			-- 2026-12-27: Seb wants 2.2.0, 2.1.0 and 2.0.0 under the latest patch in the descriptions, and no older patch
			local versions = {}
			for v in e.description:gmatch("<strong>(v%d[%d%.]*)") do versions[#versions + 1] = v end
			assert.equal("v2.2.2 v2.2.0 v2.1.0 v2.0.0", table.concat(versions, " "), lang .. " versions listed")
			if newest then assert.equal(shown, newest:match("^v(%d+%.%d+)")) end
		end
	end)
	it("ends German and Chinese with the AI translation note, Spanish without it", function()
		assert.truthy(info.localization.de.description:find("Mit KI übersetzt", 1, true))
		assert.truthy(info.localization.zh_CN.description:find("AI 翻译", 1, true))
		-- Spanish only says that the mod's other languages are translated with AI
		assert.falsy(info.localization.es.description:find("<p>Traducido con IA", 1, true))
		assert.truthy(info.localization.es.description:find("Todos menos el inglés y el español están traducidos con IA", 1, true))
	end)
	it("has at most three tags, Script Mod among them", function()
		assert.truthy(#info.tags <= 3)
		local found = false
		for _, t in ipairs(info.tags) do if t == "Script Mod" then found = true end end
		assert.truthy(found)
	end)
	it("names Kesso247 as creator", function()
		assert.equal("Kesso247", info.authors[1].name)
		assert.equal("CREATOR", info.authors[1].role)
	end)
end)

describe("files", function()
	local files = lines(list_files(DIR))
	it("uses lowercase names without spaces, and no BOM", function()
		for _, f in ipairs(files) do
			assert.truthy(f:match("^[a-z0-9_./]+$") or f:match("^[a-z0-9_./]+@2x%.tga$") or f:match("^_metadata/[0-9]+%.png$"), "bad file name " .. f)
			local head = read_file(DIR .. "/" .. f):sub(1, 3)
			assert.falsy(head == "\239\187\191", "BOM in " .. f)
		end
	end)
	it("lists every content file in _content.json", function()
		local listed = load_json("_content.json").files
		local actual = lines(list_files(DIR .. "/content"))
		table.sort(listed)
		assert.same(actual, listed)
	end)
	it("ships no scripts or executables", function()
		for _, f in ipairs(files) do
			assert.falsy(f:match("%.sh$") or f:match("%.py$") or f:match("%.exe$") or f:match("%.js$"), f)
		end
	end)
	it("points the res files at recipes the script exports", function()
		mock.reset()
		for _, f in ipairs({ "button.res.lua", "panel.res.lua", "scheme_component.res.lua" }) do
			local code = read_file(DIR .. "/content/line_name_studio/" .. f)
			local script, field = code:match('([%w_]+%.script)@(%w+)')
			assert.truthy(script, f)
			local M = require(MOD_ID .. "::/line_name_studio/" .. script .. ".lua")
			assert.truthy(M[field], f .. " -> " .. tostring(script) .. "@" .. tostring(field))
		end
		local code = read_file(DIR .. "/content/line_name_studio/name_hook.res.lua")
		local script, fn = code:match('([%w_]+%.script)"'), code:match('doReplaceFn = "(%w+)"')
		assert.truthy(require(MOD_ID .. "::/line_name_studio/" .. script .. ".lua")[fn])
	end)
end)

describe("lua", function()
	it("declares no globals but data()", function()
		mock.reset()
		for _, f in ipairs(lines(list_files(DIR .. "/content"))) do
			if f:match("%.lua$") then
			local code = read_file(DIR .. "/content/" .. f)
			local env = setmetatable({}, {
				__index = _G,
				__newindex = function(t, k, v)
					if k ~= "data" then error("global '" .. tostring(k) .. "' in " .. f, 2) end
					rawset(t, k, v)
				end,
			})
			local chunk = assert(load(code, "@" .. f, "t", env))
			local ok, err = pcall(chunk)
			assert.truthy(ok, tostring(err))
			end
		end
	end)
	it("has every text in strings.json, and every game language", function()
		local strings = load_json("strings.json")
		for _, lang in ipairs({ "en", "de", "fr", "it", "es", "nl", "ja", "ko", "pl", "pt_BR", "ru", "zh_CN", "zh_TW" }) do
			assert.truthy(strings[lang], "no " .. lang)
			assert.truthy(strings[lang].LNS_LANGUAGE_CODE, "no language code in " .. lang)
		end
		for _, f in ipairs(lines(list_files(DIR .. "/content/line_name_studio"))) do
			if f:match("%.lua$") then
				local src = read_file(DIR .. "/content/line_name_studio/" .. f)
				src = src:gsub("%-%-[^\n]*", "") -- comments may show tr("key") as an example
				for key in src:gmatch('tr%("([^"]+)"') do
					assert.truthy(strings.en[key], "missing in strings.json: " .. key .. " (" .. f .. ")")
				end
			end
		end
	end)
end)

-- The game runs Lua 5.2, the specs run on 5.3: a file with 5.3 syntax passes every other spec and then does not load
-- in the game.
describe("the Lua of the shipped scripts", function()
	-- the code without its comments and strings
	local function bare(code)
		local out, i = {}, 1
		while i <= #code do
			local open = code:match("^%-%-%[(=*)%[", i)
			local long = open or code:match("^%[(=*)%[", i)
			local c = code:sub(i, i)
			if long then
				local _s, e = code:find("]" .. long .. "]", i, true)
				i = (e or #code) + 1
				out[#out + 1] = " "
			elseif code:sub(i, i + 1) == "--" then
				i = code:find("\n", i, true) or #code + 1
			elseif c == '"' or c == "'" then
				i = i + 1
				while i <= #code and code:sub(i, i) ~= c do i = i + (code:sub(i, i) == "\\" and 2 or 1) end
				i = i + 1
				out[#out + 1] = '""'
			else
				out[#out + 1] = c
				i = i + 1
			end
		end
		return table.concat(out)
	end
	local NEWER = { "//", "<<", ">>", "&", "|", "~[^=]", "%f[%w_]utf8%s*%.", "math%.tointeger", "math%.type", "math%.ult",
		"string%.pack", "string%.unpack", "table%.move", "<const>", "<close>" }
	local function newer(code)
		if code:find("\\u{", 1, true) then return "\\u{" end -- an escape of 5.3
		code = bare(code)
		for _i, p in ipairs(NEWER) do
			local found = code:match(p)
			if found then return found end
		end
		return nil
	end

	it("is no newer than the game's", function()
		local n = 0
		for _i, f in ipairs(lines(list_files(DIR))) do
			if f:match("%.lua$") then
				n = n + 1
				local found = newer(read_file(DIR .. "/" .. f))
				assert.is_nil(found, f .. " uses " .. tostring(found))
			end
		end
		assert.truthy(n > 30)
	end)
	it("is checked in code only, not in texts and comments", function()
		assert.equal("//", newer("return 7 // 2"))
		assert.equal("&", newer("return a & b"))
		assert.truthy(newer("return ~a"))
		assert.truthy(newer("return '\\u{2192}'"))
		assert.is_nil(newer("local s = \"::/x // y | z \\\" & \" -- a // b\nreturn s ~= 'a|b' --[[ x // y ]]"))
	end)
end)
