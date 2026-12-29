/datum/loadout_item/glasses/tajaran_veil
	name = "Таяранская вуаль"
	item_path = /obj/item/clothing/glasses/tajaran/veil

/datum/loadout_item/glasses/tajaran_visor
	name = "Таяранский визор"
	item_path = /obj/item/clothing/glasses/tajaran/visor
	reskin_datum = /datum/atom_skin/tajaran_visor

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
