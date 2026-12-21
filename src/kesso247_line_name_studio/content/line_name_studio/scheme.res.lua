-- "Line Name Studio" in the Line Manager's own Auto-Rename dialog: names lines like Save does.
function data()
	return {
		type = "rename_scheme",
		data = {
			schemeNameRaw = "kesso247_line_name_studio",
			schemeNameTranslated = _("Line Name Studio"),
			sortKey = 40,
			formatString = "{key1}",
			formatParams = { ["key1"] = "kesso247_line_name_studio" },
		},
	}
end
