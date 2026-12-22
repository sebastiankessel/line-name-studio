--- Texts in the game's language. tr("key", { name = value }) translates through strings.json and
-- fills in {placeholders}. The language itself comes from strings.json too: each locale translates
-- the key "LNS_LANGUAGE_CODE" to its own code (en, es, de, ...), so it always matches the texts.
local i18n = {}

function i18n.tr(key, vars)
	local s = key
	if type(_) == "function" then
		local ok, t = pcall(_, key)
		if ok and type(t) == "string" and t ~= "" then s = t end
	end
	if vars then
		s = s:gsub("{(%w+)}", function(k)
			local v = vars[k]
			if v == nil then return "{" .. k .. "}" end
			return tostring(v)
		end)
	end
	return s
end

--- The game's language code: "en", "es", "de", "zh_CN", ...
function i18n.lang()
	local code = i18n.tr("LNS_LANGUAGE_CODE")
	if code ~= "LNS_LANGUAGE_CODE" and code:match("^%a%a[_%a]*$") then return code end
	local ok, key = pcall(function() return app.getUserProfile():getLanguage().code end)
	if ok and type(key) == "string" and key ~= "" then return key end
	return "en"
end

--- The game language's own name ("English", "Español").
function i18n.languageName()
	local name = i18n.tr("LNS_LANGUAGE_NAME")
	if name == "LNS_LANGUAGE_NAME" then return i18n.lang() end
	return name
end

return i18n
