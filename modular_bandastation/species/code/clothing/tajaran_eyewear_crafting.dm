/datum/crafting_recipe/tajaran_eyewear
	abstract_type = /datum/crafting_recipe/tajaran_eyewear
	category = CAT_EQUIPMENT
	time = 2 SECONDS
	tool_behaviors = list(TOOL_SCREWDRIVER, TOOL_WIRECUTTER)
	crafting_flags = CRAFT_SKIP_MATERIALS_PARITY

/datum/crafting_recipe/tajaran_eyewear/New()
	. = ..()
	for (var/ingredient in reqs)
		LAZYADD(blacklist, subtypesof(ingredient))

/datum/crafting_recipe/tajaran_eyewear/med_veil
	result = /obj/item/clothing/glasses/hud/health/tajaran_veil
	reqs = list(/obj/item/clothing/glasses/tajaran/veil = 1, /obj/item/clothing/glasses/hud/health = 1)

/datum/crafting_recipe/tajaran_eyewear/med_visor
	result = /obj/item/clothing/glasses/hud/health/tajaran_visor
	reqs = list(/obj/item/clothing/glasses/tajaran/visor = 1, /obj/item/clothing/glasses/hud/health = 1)

/datum/crafting_recipe/tajaran_eyewear/sec_veil
	result = /obj/item/clothing/glasses/hud/security/tajaran_veil
	reqs = list(/obj/item/clothing/glasses/tajaran/veil = 1, /obj/item/clothing/glasses/hud/security = 1)

/datum/crafting_recipe/tajaran_eyewear/sec_visor
	result = /obj/item/clothing/glasses/hud/security/tajaran_visor
	reqs = list(/obj/item/clothing/glasses/tajaran/visor = 1, /obj/item/clothing/glasses/hud/security = 1)

/datum/crafting_recipe/tajaran_eyewear/sci_veil
	result = /obj/item/clothing/glasses/science/tajaran_veil
	reqs = list(/obj/item/clothing/glasses/tajaran/veil = 1, /obj/item/clothing/glasses/science = 1)

/datum/crafting_recipe/tajaran_eyewear/sci_visor
	result = /obj/item/clothing/glasses/science/tajaran_visor
	reqs = list(/obj/item/clothing/glasses/tajaran/visor = 1, /obj/item/clothing/glasses/science = 1)

/datum/crafting_recipe/tajaran_eyewear/mes_veil
	result = /obj/item/clothing/glasses/meson/tajaran_veil
	reqs = list(/obj/item/clothing/glasses/tajaran/veil = 1, /obj/item/clothing/glasses/meson = 1)

/datum/crafting_recipe/tajaran_eyewear/mes_visor
	result = /obj/item/clothing/glasses/meson/tajaran_visor
	reqs = list(/obj/item/clothing/glasses/tajaran/visor = 1, /obj/item/clothing/glasses/meson = 1)

/datum/crafting_recipe/tajaran_eyewear/mat_visor
	result = /obj/item/clothing/glasses/material/tajaran_visor
	reqs = list(/obj/item/clothing/glasses/tajaran/visor = 1, /obj/item/clothing/glasses/material/mining = 1)

/datum/crafting_recipe/tajaran_eyewear/diag_veil
	result = /obj/item/clothing/glasses/hud/diagnostic/tajaran_veil
	reqs = list(/obj/item/clothing/glasses/tajaran/veil = 1, /obj/item/clothing/glasses/hud/diagnostic = 1)

/datum/crafting_recipe/tajaran_eyewear/diag_visor
	result = /obj/item/clothing/glasses/hud/diagnostic/tajaran_visor
	reqs = list(/obj/item/clothing/glasses/tajaran/visor = 1, /obj/item/clothing/glasses/hud/diagnostic = 1)

/datum/element/tajaran_visor_shape/Attach(obj/item/clothing/glasses/target)
	if (!istype(target))
		return ELEMENT_INCOMPATIBLE
	. = ..()
	RegisterSignal(target, COMSIG_ITEM_ATTACK_SELF, PROC_REF(on_use))
	RegisterSignal(target, COMSIG_ATOM_EXAMINE, PROC_REF(on_examine))
	if (!istype(target, /obj/item/clothing/glasses/tajaran/visor))
		RegisterSignal(target, COMSIG_ATOM_ON_CRAFT, PROC_REF(keep_visor_shape))

/datum/element/tajaran_visor_shape/Detach(obj/item/clothing/glasses/source, ...)
	UnregisterSignal(source, list(COMSIG_ITEM_ATTACK_SELF, COMSIG_ATOM_EXAMINE, COMSIG_ATOM_ON_CRAFT))
	return ..()

/datum/element/tajaran_visor_shape/proc/keep_visor_shape(obj/item/clothing/glasses/result, list/components, datum/crafting_recipe/recipe)
	SIGNAL_HANDLER

	var/obj/item/clothing/glasses/tajaran/visor/frame = locate() in components
	if (frame)
		apply_shape(result, frame.icon_state)

/datum/element/tajaran_visor_shape/proc/on_examine(obj/item/clothing/glasses/source, mob/user, list/examine_list)
	SIGNAL_HANDLER
	examine_list += span_notice("Используйте визор в руке, чтобы изменить форму оправы.")

/datum/element/tajaran_visor_shape/proc/on_use(obj/item/clothing/glasses/source, mob/user)
	SIGNAL_HANDLER
	INVOKE_ASYNC(src, PROC_REF(choose_shape), source, user)
	return COMPONENT_CANCEL_ATTACK_CHAIN

/datum/element/tajaran_visor_shape/proc/can_adjust(obj/item/clothing/glasses/visor, mob/user)
	return !QDELETED(visor) && !QDELETED(user) && user.get_active_held_item() == visor && user.can_perform_action(visor, NEED_DEXTERITY | NEED_HANDS)

/datum/element/tajaran_visor_shape/proc/choose_shape(obj/item/clothing/glasses/visor, mob/user)
	if (!can_adjust(visor, user))
		return

	var/list/choices = list()
	var/list/shapes = list()
	for (var/datum/atom_skin/skin as anything in valid_subtypesof(/datum/atom_skin/tajaran_visor))
		choices[skin::preview_name] = image(visor.icon, icon_state = skin::new_icon_state)
		shapes[skin::preview_name] = skin::new_icon_state

	var/choice = show_radial_menu(user, visor, choices, radius = 38, tooltips = TRUE, custom_check = CALLBACK(src, PROC_REF(can_adjust), visor, user))
	if (!istext(choice) || !shapes[choice] || !can_adjust(visor, user))
		return
	apply_shape(visor, shapes[choice])

/datum/element/tajaran_visor_shape/proc/apply_shape(obj/item/clothing/glasses/visor, shape)
	if (visor.icon_state == shape || !(shape in icon_states(visor.icon)))
		return
	visor.icon_state = shape
	visor.worn_icon_state = shape
	visor.update_appearance()
	visor.update_slot_icon()
