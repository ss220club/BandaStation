GLOBAL_LIST_INIT(neural_palettes, list(
	"blue" = list("id" = "blue", "core" = "#88c8ff", "cpu" = "#6aaff3", "ram" = "#62c5c8"),
	"green" = list("id" = "green", "core" = "#b6db9e", "cpu" = "#75c981", "ram" = "#d1d482"),
	"graphite" = list("id" = "graphite", "core" = "#c3d6e8", "cpu" = "#a2b8ce", "ram" = "#8fbfc5"),
	"amber" = list("id" = "amber", "core" = "#f1cb83", "cpu" = "#e7ac59", "ram" = "#c2d08e"),
	"violet" = list("id" = "violet", "core" = "#d1b8ff", "cpu" = "#bda1fa", "ram" = "#87cadd"),
))

/** Хранит оформление NT/OS в настройках игрока. */
/datum/preference/choiced/neural_palette
	savefile_key = "neural_palette"
	savefile_identifier = PREFERENCE_PLAYER

/datum/preference/choiced/neural_palette/init_possible_values()
	return list("default") + GLOB.neural_palettes

/datum/preference/choiced/neural_palette/create_default_value()
	return "default"

/datum/preference/choiced/neural_palette/should_show_on_page(preference_tab)
	return FALSE

/** Отдаёт личную палитру для окон и приборов ИИ. */
/client/proc/neural_palette()
	RETURN_TYPE(/list)
	var/preference = prefs.read_preference(/datum/preference/choiced/neural_palette)
	return GLOB.neural_palettes[preference] || GLOB.neural_palettes["blue"]

/** Передаёт личную палитру окнам NT/OS. */
/datum/tgui/proc/neural_palette_data()
	if(!uses_neural_shell())
		return null
	var/client/client = user.client
	var/list/saved_palette = client.neural_palette()
	var/list/palette = saved_palette.Copy()
	palette["import_legacy"] = client.prefs.read_preference(/datum/preference/choiced/neural_palette) == "default"
	return palette

/** Сохраняет выбор игрока, обновляет его окна NT/OS и приборы ИИ. */
/datum/tgui/proc/set_neural_palette(list/params)
	if(!user.client || !uses_neural_shell() || !islist(params))
		return
	process_status()
	if(status != UI_INTERACTIVE)
		return
	var/palette = params["palette"]
	if(!istext(palette) || !(palette in GLOB.neural_palettes))
		return
	var/datum/preferences/preferences = user.client.prefs
	var/preference = preferences.read_preference(/datum/preference/choiced/neural_palette)
	if(palette == preference || (params["import_legacy"] && preference != "default"))
		return
	if(!preferences.write_preference(GLOB.preference_entries[/datum/preference/choiced/neural_palette], palette))
		return
	preferences.save_preferences()
	if(isAI(user))
		var/datum/hud/ai/hud = user.hud_used
		hud?.update_neural_status()
	for(var/datum/tgui/ui as anything in user.tgui_open_uis)
		if(ui.uses_neural_shell())
			ui.send_update(list())
