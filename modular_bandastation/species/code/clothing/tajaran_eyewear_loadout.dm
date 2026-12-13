/datum/loadout_item/glasses/tajaran_veil
	name = "Таяранская вуаль"
	item_path = /obj/item/clothing/glasses/tajaran/veil

/datum/loadout_item/glasses/tajaran_visor
	name = "Таяранский визор"
	item_path = /obj/item/clothing/glasses/tajaran/visor
	reskin_datum = /datum/atom_skin/tajaran_visor

/datum/loadout_item/glasses/tajaran_visor/set_item_color(datum/preference_middleware/loadout/manager, mob/user)
	var/datum/preferences/preferences = manager.preferences
	var/list/loadout = preferences.read_preference(/datum/preference/loadout)
	if (!loadout?[item_path] || manager.menu || user.client?.prefs != preferences)
		return FALSE

	var/slot = preferences.default_slot
	var/previous_color = loadout[item_path][INFO_GREYSCALE]
	var/lens_color = tgui_color_picker(user, "Выберите цвет линз визора.", name, previous_color || item_path::greyscale_colors)
	if (!istext(lens_color) || !findtext(lens_color, GLOB.is_color))
		return FALSE
	if (QDELETED(user) || QDELETED(manager) || QDELETED(preferences))
		return FALSE
	if (manager.preferences != preferences || user.client?.prefs != preferences || preferences.default_slot != slot)
		return FALSE

	loadout = preferences.read_preference(/datum/preference/loadout)
	if (!loadout?[item_path] || loadout[item_path][INFO_GREYSCALE] != previous_color)
		return FALSE
	var/list/updated_loadout = loadout.Copy()
	var/list/details = loadout[item_path]
	updated_loadout[item_path] = details.Copy()
	updated_loadout[item_path][INFO_GREYSCALE] = lens_color
	return preferences.update_preference(GLOB.preference_entries[/datum/preference/loadout], updated_loadout)

/datum/atom_skin/tajaran_visor
	abstract_type = /datum/atom_skin/tajaran_visor
	greyscale_item_path = /obj/item/clothing/glasses/tajaran/visor

/datum/atom_skin/tajaran_visor/apply(atom/apply_to, mob/user)
	. = ..()
	if (isliving(apply_to.loc))
		var/mob/living/wearer = apply_to.loc
		wearer.update_worn_glasses()

/datum/atom_skin/tajaran_visor/a
	preview_name = "Форма A"
	new_icon_state = "tajvisor_a"

/datum/atom_skin/tajaran_visor/c
	preview_name = "Форма C"
	new_icon_state = "tajvisor_c"

/datum/atom_skin/tajaran_visor/f
	preview_name = "Форма F"
	new_icon_state = "tajvisor_f"

/datum/atom_skin/tajaran_visor/g
	preview_name = "Форма G"
	new_icon_state = "tajvisor_g"

/datum/preference/loadout/deserialize(input, datum/preferences/preferences)
	var/list/loadout = sanitize_loadout_list(migrate_tajaran_visor_loadout(input), preferences)
	for (var/item_path in list(/obj/item/clothing/glasses/tajaran/veil, /obj/item/clothing/glasses/tajaran/visor))
		var/list/details = loadout?[item_path]
		var/colors = details?[INFO_GREYSCALE]
		if (istext(colors) && length(colors) > 7)
			details[INFO_GREYSCALE] = copytext(colors, 1, 8)
	var/list/visor = loadout?[/obj/item/clothing/glasses/tajaran/visor]
	switch (visor?[INFO_RESKIN])
		if ("Форма B")
			visor[INFO_RESKIN] = /datum/atom_skin/tajaran_visor/f::preview_name
		if ("Форма D")
			visor[INFO_RESKIN] = /datum/atom_skin/tajaran_visor/g::preview_name
		if ("Форма E")
			visor[INFO_RESKIN] = /datum/atom_skin/tajaran_visor/a::preview_name
	return loadout

/proc/migrate_tajaran_visor_loadout(list/loadout)
	if (!islist(loadout))
		return loadout

	var/static/list/old_forms = list(
		"/obj/item/clothing/glasses/tajaran/visor/b" = /datum/atom_skin/tajaran_visor/f,
		"/obj/item/clothing/glasses/tajaran/visor/c" = /datum/atom_skin/tajaran_visor/c,
		"/obj/item/clothing/glasses/tajaran/visor/d" = /datum/atom_skin/tajaran_visor/g,
		"/obj/item/clothing/glasses/tajaran/visor/e" = /datum/atom_skin/tajaran_visor/a,
		"/obj/item/clothing/glasses/tajaran/visor/f" = /datum/atom_skin/tajaran_visor/f,
		"/obj/item/clothing/glasses/tajaran/visor/g" = /datum/atom_skin/tajaran_visor/g,
	)
	var/base_visor = /obj/item/clothing/glasses/tajaran/visor
	var/has_base_visor = (base_visor in loadout) || ("[base_visor]" in loadout)
	var/list/migrated
	for (var/saved_path in loadout)
		var/datum/atom_skin/skin = old_forms["[saved_path]"]
		if (!skin)
			continue

		migrated ||= loadout.Copy()
		migrated -= saved_path
		if (!has_base_visor)
			var/list/saved_details = loadout[saved_path]
			var/list/item_details = islist(saved_details) ? saved_details.Copy() : list()
			item_details[INFO_RESKIN] = skin::preview_name
			migrated[base_visor] = item_details
			has_base_visor = TRUE

	return migrated || loadout

/datum/quirk/item_quirk/nearsighted/give_item_to_holder(obj/item/quirk_item, list/valid_slots, flavour_text, default_location = "у ваших ног", notify_player = FALSE)
	var/mob/living/carbon/human/wearer = quirk_holder
	var/obj/item/clothing/glasses/tajaran/eyewear = wearer.glasses
	if (!istype(eyewear) || (locate(/obj/item/clothing/glasses/regular) in eyewear) || !HAS_TRAIT_FROM(eyewear, TRAIT_ITEM_OBJECTIVE_BLOCKED, "Loadout"))
		return ..()
	if (!ispath(quirk_item, /obj/item/clothing/glasses/regular) || !(LOCATION_EYES in valid_slots) || notify_player)
		return ..()

	var/obj/item/clothing/glasses/regular/glasses = new quirk_item(get_turf(wearer))
	glasses.forceMove(eyewear)
