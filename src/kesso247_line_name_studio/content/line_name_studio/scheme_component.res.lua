function data()
	return {
		type = "rename_scheme_component",
		data = {
			schemeComponentNameRaw = "kesso247_line_name_studio",
			schemeComponentNameTranslated = _("Line Name Studio"),
			renameFnDefinition = {
				fileName = resolve("scheme_component.script@renameFn"),
				params = {},
			},
		},
	}
end
