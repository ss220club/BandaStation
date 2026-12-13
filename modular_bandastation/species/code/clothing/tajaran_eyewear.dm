/datum/element/tajaran_eyewear/proc/insert_glasses(obj/item/source, mob/living/user, obj/item/clothing/glasses/regular/glasses)
	SIGNAL_HANDLER

	if (!istype(glasses))
		return NONE
	if (locate(/obj/item/clothing/glasses/regular) in source)
		source.balloon_alert(user, "очки уже вставлены!")
		return ITEM_INTERACT_BLOCKING
	if (!LAZYFIND(glasses.clothing_traits, TRAIT_NEARSIGHTED_CORRECTED))
		source.balloon_alert(user, "нужны исправные очки!")
		return ITEM_INTERACT_BLOCKING
	if (!user.transferItemToLoc(glasses, source))
		return ITEM_INTERACT_BLOCKING
	source.balloon_alert(user, "очки вставлены")
	return ITEM_INTERACT_SUCCESS

/datum/element/tajaran_eyewear/proc/remove_glasses(obj/item/source, mob/user)
	SIGNAL_HANDLER

	var/obj/item/clothing/glasses/regular/glasses = locate() in source
	if (!glasses || !user.can_perform_action(source, NEED_DEXTERITY | NEED_HANDS))
		return NONE
	user.put_in_hands(glasses)
	return CLICK_ACTION_SUCCESS

/datum/element/tajaran_eyewear/proc/examine_glasses(obj/item/source, mob/user, list/examine_list)
	SIGNAL_HANDLER

	if (locate(/obj/item/clothing/glasses/regular) in source)
		examine_list += span_notice("Внутри установлены диоптрийные очки. [EXAMINE_HINT("Alt-Click")], чтобы вынуть их.")
	else
		examine_list += span_notice("Сюда можно вставить диоптрийные очки.")

/datum/element/tajaran_eyewear/proc/on_inserted(obj/item/source, atom/movable/arrived)
	SIGNAL_HANDLER

	var/mob/living/carbon/human/wearer = source.loc
	if (istype(arrived, /obj/item/clothing/glasses/regular) && istype(wearer) && wearer.glasses == source)
		ADD_TRAIT(wearer, TRAIT_NEARSIGHTED_CORRECTED, REF(source))

/datum/element/tajaran_eyewear/proc/on_removed(obj/item/source, atom/movable/gone)
	SIGNAL_HANDLER

	if (istype(gone, /obj/item/clothing/glasses/regular) && ishuman(source.loc))
		var/mob/living/carbon/human/wearer = source.loc
		REMOVE_TRAIT(wearer, TRAIT_NEARSIGHTED_CORRECTED, REF(source))

/datum/greyscale_config/tajaran_veil
	name = "Tajaran veil"
	icon_file = 'modular_bandastation/species/icons/obj/tajaran_eyewear.dmi'
	json_config = 'code/datums/greyscale/json_configs/bandastation/tajaran_veil.json'

/datum/greyscale_config/tajaran_veil/worn
	name = "Tajaran veil (worn)"
	icon_file = 'modular_bandastation/species/icons/mob/tajaran_eyewear.dmi'

/datum/greyscale_config/tajaran_visor
	name = "Tajaran visor"
	icon_file = 'modular_bandastation/species/icons/obj/tajaran_eyewear.dmi'
	json_config = 'code/datums/greyscale/json_configs/bandastation/tajaran_visor.json'

/datum/greyscale_config/tajaran_visor/worn
	name = "Tajaran visor (worn)"
	icon_file = 'modular_bandastation/species/icons/mob/tajaran_eyewear.dmi'

/obj/item/clothing/glasses/tajaran
	abstract_type = /obj/item/clothing/glasses/tajaran
	icon = 'icons/map_icons/clothing/_clothing.dmi'
	inhand_icon_state = "glasses"
	gender = NEUTER
	flags_1 = IS_PLAYER_COLORABLE_1

/obj/item/clothing/glasses/tajaran/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/tajaran_eyewear)

/obj/item/clothing/glasses/tajaran/veil
	name = "Tajaran veil"
	desc = "Традиционная адомайская вуаль из полупрозрачной ткани."
	greyscale_config = /datum/greyscale_config/tajaran_veil
	greyscale_config_worn = /datum/greyscale_config/tajaran_veil/worn
	icon_state = "/obj/item/clothing/glasses/tajaran/veil"
	post_init_icon_state = "tajblind"
	greyscale_colors = "#D3C2FF"

/obj/item/clothing/glasses/tajaran/visor
	name = "Tajaran visor"
	desc = "Адомайский визор с линзами для коррекции цветовосприятия."
	greyscale_config = /datum/greyscale_config/tajaran_visor
	greyscale_config_worn = /datum/greyscale_config/tajaran_visor/worn
	icon_state = "/obj/item/clothing/glasses/tajaran/visor"
	post_init_icon_state = "tajvisor_a"
	greyscale_colors = "#6BD3EA"

/obj/item/clothing/glasses/tajaran/visor/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/tajaran_visor_shape)

/obj/item/clothing/glasses/tajaran/visor/c
	icon_state = "/obj/item/clothing/glasses/tajaran/visor/c"
	post_init_icon_state = "tajvisor_c"

/obj/item/clothing/glasses/tajaran/visor/f
	icon_state = "/obj/item/clothing/glasses/tajaran/visor/f"
	post_init_icon_state = "tajvisor_f"

/obj/item/clothing/glasses/tajaran/visor/g
	icon_state = "/obj/item/clothing/glasses/tajaran/visor/g"
	post_init_icon_state = "tajvisor_g"

/obj/item/clothing/glasses/hud/health/tajaran_veil
	name = "Tajaran medical veil"
	desc = "Показывает состояние здоровья людей и других гуманоидов."
	icon = 'icons/map_icons/clothing/_clothing.dmi'
	greyscale_config = /datum/greyscale_config/tajaran_veil
	greyscale_config_worn = /datum/greyscale_config/tajaran_veil/worn
	icon_state = "/obj/item/clothing/glasses/hud/health/tajaran_veil"
	post_init_icon_state = "tajblind"
	greyscale_colors = "#71CDB5"
	inhand_icon_state = "glasses"
	gender = NEUTER

/obj/item/clothing/glasses/hud/health/tajaran_veil/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/tajaran_eyewear)

/obj/item/clothing/glasses/hud/health/tajaran_visor
	name = "Tajaran medical visor"
	desc = "Показывает состояние здоровья людей и других гуманоидов."
	icon = 'icons/map_icons/clothing/_clothing.dmi'
	greyscale_config = /datum/greyscale_config/tajaran_visor
	greyscale_config_worn = /datum/greyscale_config/tajaran_visor/worn
	icon_state = "/obj/item/clothing/glasses/hud/health/tajaran_visor"
	post_init_icon_state = "tajvisor_a"
	greyscale_colors = "#71CDB5"
	inhand_icon_state = "glasses"
	gender = NEUTER

/obj/item/clothing/glasses/hud/health/tajaran_visor/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/tajaran_eyewear)
	AddElement(/datum/element/tajaran_visor_shape)

/obj/item/clothing/glasses/hud/security/tajaran_veil
	name = "Tajaran security veil"
	desc = "Показывает статус идентификации и записи службы безопасности."
	icon = 'icons/map_icons/clothing/_clothing.dmi'
	greyscale_config = /datum/greyscale_config/tajaran_veil
	greyscale_config_worn = /datum/greyscale_config/tajaran_veil/worn
	icon_state = "/obj/item/clothing/glasses/hud/security/tajaran_veil"
	post_init_icon_state = "tajblind"
	greyscale_colors = "#ED816C"
	inhand_icon_state = "glasses"
	gender = NEUTER

/obj/item/clothing/glasses/hud/security/tajaran_veil/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/tajaran_eyewear)

/obj/item/clothing/glasses/hud/security/tajaran_visor
	name = "Tajaran security visor"
	desc = "Показывает статус идентификации и записи службы безопасности."
	icon = 'icons/map_icons/clothing/_clothing.dmi'
	greyscale_config = /datum/greyscale_config/tajaran_visor
	greyscale_config_worn = /datum/greyscale_config/tajaran_visor/worn
	icon_state = "/obj/item/clothing/glasses/hud/security/tajaran_visor"
	post_init_icon_state = "tajvisor_a"
	greyscale_colors = "#ED816C"
	inhand_icon_state = "glasses"
	gender = NEUTER

/obj/item/clothing/glasses/hud/security/tajaran_visor/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/tajaran_eyewear)
	AddElement(/datum/element/tajaran_visor_shape)

/obj/item/clothing/glasses/science/tajaran_veil
	name = "Tajaran science veil"
	desc = "Анализирует реагенты и объекты, представляющие исследовательский интерес."
	icon = 'icons/map_icons/clothing/_clothing.dmi'
	greyscale_config = /datum/greyscale_config/tajaran_veil
	greyscale_config_worn = /datum/greyscale_config/tajaran_veil/worn
	icon_state = "/obj/item/clothing/glasses/science/tajaran_veil"
	post_init_icon_state = "tajblind"
	greyscale_colors = "#CA94DF"
	inhand_icon_state = "glasses"
	gender = NEUTER

/obj/item/clothing/glasses/science/tajaran_veil/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/tajaran_eyewear)

/obj/item/clothing/glasses/science/tajaran_visor
	name = "Tajaran science visor"
	desc = "Анализирует реагенты и объекты, представляющие исследовательский интерес."
	icon = 'icons/map_icons/clothing/_clothing.dmi'
	greyscale_config = /datum/greyscale_config/tajaran_visor
	greyscale_config_worn = /datum/greyscale_config/tajaran_visor/worn
	icon_state = "/obj/item/clothing/glasses/science/tajaran_visor"
	post_init_icon_state = "tajvisor_a"
	greyscale_colors = "#CA94DF"
	inhand_icon_state = "glasses"
	gender = NEUTER

/obj/item/clothing/glasses/science/tajaran_visor/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/tajaran_eyewear)
	AddElement(/datum/element/tajaran_visor_shape)

/obj/item/clothing/glasses/meson/tajaran_veil
	name = "Tajaran engineering veil"
	desc = "Показывает структуру стен и рельефа. Защищён от сварочных вспышек."
	icon = 'icons/map_icons/clothing/_clothing.dmi'
	greyscale_config = /datum/greyscale_config/tajaran_veil
	greyscale_config_worn = /datum/greyscale_config/tajaran_veil/worn
	icon_state = "/obj/item/clothing/glasses/meson/tajaran_veil"
	post_init_icon_state = "tajblind"
	greyscale_colors = "#A8CC76"
	inhand_icon_state = "glasses"
	gender = NEUTER
	flash_protect = FLASH_PROTECTION_WELDER_SENSITIVE

/obj/item/clothing/glasses/meson/tajaran_veil/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/tajaran_eyewear)

/obj/item/clothing/glasses/meson/tajaran_visor
	name = "Tajaran engineering visor"
	desc = "Показывает структуру стен и рельефа. Защищён от сварочных вспышек."
	icon = 'icons/map_icons/clothing/_clothing.dmi'
	greyscale_config = /datum/greyscale_config/tajaran_visor
	greyscale_config_worn = /datum/greyscale_config/tajaran_visor/worn
	icon_state = "/obj/item/clothing/glasses/meson/tajaran_visor"
	post_init_icon_state = "tajvisor_a"
	greyscale_colors = "#A8CC76"
	inhand_icon_state = "glasses"
	gender = NEUTER
	flash_protect = FLASH_PROTECTION_WELDER_SENSITIVE

/obj/item/clothing/glasses/meson/tajaran_visor/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/tajaran_eyewear)
	AddElement(/datum/element/tajaran_visor_shape)

/obj/item/clothing/glasses/material/tajaran_visor
	name = "Tajaran material scanner visor"
	desc = "Помогает замечать руду и предметы сквозь породу."
	icon = 'icons/map_icons/clothing/_clothing.dmi'
	greyscale_config = /datum/greyscale_config/tajaran_visor
	greyscale_config_worn = /datum/greyscale_config/tajaran_visor/worn
	icon_state = "/obj/item/clothing/glasses/material/tajaran_visor"
	post_init_icon_state = "tajvisor_a"
	greyscale_colors = "#9BC3ED"
	inhand_icon_state = "glasses"
	gender = NEUTER

/obj/item/clothing/glasses/material/tajaran_visor/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/tajaran_eyewear)
	AddElement(/datum/element/tajaran_visor_shape)

/obj/item/clothing/glasses/hud/diagnostic/tajaran_visor
	name = "Tajaran diagnostic visor"
	desc = "Показывает состояние ИИ, киборгов и другой техники. Защищён от сварочных вспышек."
	icon = 'icons/map_icons/clothing/_clothing.dmi'
	greyscale_config = /datum/greyscale_config/tajaran_visor
	greyscale_config_worn = /datum/greyscale_config/tajaran_visor/worn
	icon_state = "/obj/item/clothing/glasses/hud/diagnostic/tajaran_visor"
	post_init_icon_state = "tajvisor_a"
	greyscale_colors = "#FFAD65"
	inhand_icon_state = "glasses"
	gender = NEUTER
	flash_protect = FLASH_PROTECTION_WELDER_SENSITIVE

/obj/item/clothing/glasses/hud/diagnostic/tajaran_visor/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/tajaran_eyewear)
	AddElement(/datum/element/tajaran_visor_shape)
