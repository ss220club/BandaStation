/**
 * # Ninja Mask
 *
 * Space ninja's mask.  Other than looking cool, doesn't do anything.
 *
 * A mask which only spawns as a part of space ninja's starting kit.  Functions as a gas mask.
 *
 */
/obj/item/clothing/mask/gas/ninja
	name = "ninja mask"
	desc = "A close-fitting nano-enhanced mask that acts both as an air filter and a post-modern fashion statement."
	icon = 'icons/obj/antags/ninja/accessories.dmi'
	icon_state = "ninja_mask_new_green"
	worn_icon = 'icons/obj/antags/ninja/mod_worn.dmi'
	inhand_icon_state = "sechailer"
	strip_delay = 12 SECONDS
	resistance_flags = LAVA_PROOF | FIRE_PROOF | ACID_PROOF
	flags_inv = HIDEFACIALHAIR | HIDEFACE | HIDESNOUT
	flags_cover = MASKCOVERSMOUTH | PEPPERPROOF
	pepper_tint = FALSE

/obj/item/clothing/mask/gas/ninja/plasmaman
	starting_filter_type = /obj/item/gas_filter/plasmaman

/obj/item/clothing/under/syndicate/ninja
	name = "ninja suit"
	desc = "A nano-enhanced jumpsuit designed for maximum comfort and tacticality."
	icon_state = "ninja_suit"
	strip_delay = 12 SECONDS
	resistance_flags = LAVA_PROOF | FIRE_PROOF | ACID_PROOF
	can_adjust = FALSE

/obj/item/clothing/glasses/night/spider_clan
	name = "визор клана Паука"
	desc = "Переключается между ночным видением, тепловизором и защитой от вспышек."
	actions_types = list(/datum/action/item_action/toggle_mode)
	glass_colour_type = null
	var/visor_mode = "ночное видение"

/obj/item/clothing/glasses/night/spider_clan/ui_action_click(mob/living/user)
	if(user.get_item_by_slot(ITEM_SLOT_EYES) != src)
		return
	switch(visor_mode)
		if("ночное видение")
			visor_mode = "тепловизор"
			color_cutoffs = null
			attach_clothing_traits(TRAIT_THERMAL_VISION)
		if("тепловизор")
			visor_mode = "защита от вспышек"
			detach_clothing_traits(TRAIT_THERMAL_VISION)
			flash_protect = FLASH_PROTECTION_FLASH
		if("защита от вспышек")
			visor_mode = initial(visor_mode)
			color_cutoffs = initial(color_cutoffs)
			flash_protect = initial(flash_protect)
	user.update_sight()
	update_appearance(UPDATE_ICON_STATE)
	var/obj/item/mod/control/pre_equipped/ninja/suit = user.get_item_by_slot(ITEM_SLOT_BACK)
	if(istype(suit))
		suit.update_clan_optics()
	balloon_alert(user, visor_mode)

/obj/item/clothing/glasses/night/spider_clan/proc/display_mode()
	switch(visor_mode)
		if("тепловизор")
			return "thermals"
		if("защита от вспышек")
			return "flashprotection"
	return "nightvision"

/obj/item/clothing/glasses/night/spider_clan/update_icon_state()
	. = ..()
	switch(visor_mode)
		if("тепловизор")
			icon_state = "securityhudnight"
		if("защита от вспышек")
			icon_state = "healthhudnight"

/// Keep the sealed helmet and the separate gas mask in the currently selected visor mode.
/obj/item/mod/control/pre_equipped/ninja/proc/update_clan_optics()
	if(!wearer)
		return
	var/list/parts = splittext(skin, "_")
	var/datum/mod_part/helmet = get_part_datum_from_slot(ITEM_SLOT_HEAD)
	if(length(parts) != 5)
		if(helmet)
			helmet.part_item.worn_icon_state = null
			wearer.update_clothing(ITEM_SLOT_HEAD)
		return
	var/obj/item/clothing/glasses/night/spider_clan/visor = wearer.glasses
	var/mode = istype(visor) ? visor.display_mode() : "nightvision"
	var/obj/item/clothing/mask/gas/ninja/mask = wearer.wear_mask
	if(istype(mask))
		var/mask_color = clan_color
		switch(mode)
			if("thermals")
				mask_color = "red"
			if("flashprotection")
				mask_color = "blue"
		mask.icon_state = "ninja_mask_[parts[2]]_[mask_color]"
	if(helmet)
		helmet.part_item.worn_icon_state = helmet.sealed && mode != "nightvision" ? "ninja_[parts[2]]_[parts[4]]_[mode]" : null
	wearer.update_clothing(ITEM_SLOT_HEAD | ITEM_SLOT_MASK | ITEM_SLOT_EYES)

/obj/item/mod/control/pre_equipped/ninja/seal_part(obj/item/clothing/part, is_sealed)
	. = ..()
	if(part.slot_flags & ITEM_SLOT_HEAD)
		update_clan_optics()

/obj/item/mod/control/pre_equipped/ninja/proc/on_optics_changed(mob/source, obj/item/item)
	SIGNAL_HANDLER
	if(istype(item, /obj/item/clothing/glasses/night/spider_clan) || istype(item, /obj/item/clothing/mask/gas/ninja))
		update_clan_optics()
	else if(istype(item, /obj/item/radio/headset/spider_clan))
		var/obj/item/radio/headset/spider_clan/headset = item
		headset.icon_state = "headset_[clan_color]"
