/*
 * Крылья растения для под-человека.
 *
 * Новый орган /obj/item/organ/wings/angel/plant повторяет функциональность
 * ангельских крыльев (полёт, TRAIT_HOLY, открытие/закрытие), но рисуется
 * листьями с отдельным слоем цветков/бутонов/ягод. Основной слой красится в
 * цвет мутанта куклы, слой цветков по умолчанию — в противоположный цвет
 * (та же инверсия, что у цветов pod-волос), а после выпивания зелья полёта
 * под-человек один раз получает окно выбора цвета цветков.
 *
 * Зелье полёта (/datum/reagent/flightpotion) выдаёт крылья из
 * chest.wing_types. У /obj/item/bodypart/chest/pod он равен null, поэтому
 * модуль задаёт списку pod-груди plant-крылья в Initialize(). Обычные люди
 * по-прежнему получают ангельские крылья — правок code/ нет.
 */

// ---------------------------------------------------------------------------
// Спрайт-датумы крыльев (closed/open) для списков FEATURE_WINGS.
// ---------------------------------------------------------------------------

/datum/sprite_accessory/wings/plant
	name = "Plant"
	icon = 'modular_bandastation/plant_wings/icons/plant_wings_main.dmi'
	icon_state = "plant"
	color_src = MUTANT_COLOR
	dimension_x = 46
	center = TRUE
	dimension_y = 34
	locked = TRUE

/datum/sprite_accessory/wings_open/plant
	name = "Plant"
	icon = 'modular_bandastation/plant_wings/icons/plant_wings_main.dmi'
	icon_state = "plant"
	color_src = MUTANT_COLOR
	dimension_x = 46
	center = TRUE
	dimension_y = 34
	locked = TRUE

// ---------------------------------------------------------------------------
// Оверлей крыльев: основной слой + цветки поверх него.
// ---------------------------------------------------------------------------

/datum/bodypart_overlay/mutant/wings/functional/plant
	/// Выбранный игроком цвет цветков; null — противоположный цвет мутанта.
	var/flower_color
	/// Отдельный DMI только с цветками/бутонами/ягодами.
	var/flower_icon = 'modular_bandastation/plant_wings/icons/plant_wings_overlay.dmi'

/datum/bodypart_overlay/mutant/wings/functional/plant/color_image(image/overlay, obj/item/bodypart/limb, layer_index)
	return

/datum/bodypart_overlay/mutant/wings/functional/plant/proc/get_flower_color()
	if(!isnull(flower_color))
		return flower_color
	var/base_color = dye_color || draw_color
	if(!base_color)
		return null
	var/list/rgb_list = rgb2num(base_color)
	if(!rgb_list || length(rgb_list) < 3)
		return null
	return rgb(255 - rgb_list[1], 255 - rgb_list[2], 255 - rgb_list[3])

/datum/bodypart_overlay/mutant/wings/functional/plant/get_image(obj/item/bodypart/limb, layer_index, layer_real)
	var/mutable_appearance/main_wing = ..()
	if(!main_wing)
		return null
	main_wing.color = dye_color || draw_color

	var/mutable_appearance/icon_holder = mutable_appearance(layer = layer_real)
	icon_holder.overlays += main_wing

	var/state = build_icon_state(layer_index, limb)
	if(!isnull(flower_icon) && !isnull(state))
		var/mutable_appearance/flowers = mutable_appearance(flower_icon, state, layer = layer_real)
		if(sprite_datum?.center)
			center_image(flowers, sprite_datum.dimension_x, sprite_datum.dimension_y)
		flowers.color = get_flower_color()
		icon_holder.overlays += flowers

	return icon_holder

/datum/bodypart_overlay/mutant/wings/functional/plant/icon_render_key(obj/item/bodypart/limb)
	. = ..()
	. += "[get_flower_color()]"

// ---------------------------------------------------------------------------
// Орган: функционально равен ангельским крыльям.
// ---------------------------------------------------------------------------

/obj/item/organ/wings/angel/plant
	name = "plant wings"
	desc = "Крылья из листьев и цветков."
	dna_block = null
	restyle_flags = NONE
	bodypart_overlay = /datum/bodypart_overlay/mutant/wings/functional/plant
	sprite_accessory_override = /datum/sprite_accessory/wings_open/plant
	/// Окно выбора цвета цветков показывается только один раз.
	var/flower_color_prompted = FALSE

/obj/item/organ/wings/angel/plant/on_mob_insert(mob/living/carbon/receiver, special, movement_flags)
	. = ..()
	if(!flower_color_prompted)
		INVOKE_ASYNC(src, TYPE_PROC_REF(/obj/item/organ/wings/angel/plant, prompt_flower_color), receiver)

/obj/item/organ/wings/angel/plant/proc/get_default_flower_color(mob/living/carbon/human/user)
	if(!user || !user.dna)
		return COLOR_WHITE
	var/mutant_color = user.dna.features[FEATURE_MUTANT_COLOR]
	var/list/rgb_list = rgb2num(mutant_color)
	if(length(rgb_list) < 3)
		return COLOR_WHITE
	return rgb(255 - rgb_list[1], 255 - rgb_list[2], 255 - rgb_list[3])

/obj/item/organ/wings/angel/plant/proc/prompt_flower_color(mob/living/carbon/human/user)
	if(flower_color_prompted || QDELETED(src) || QDELETED(user))
		return
	if(!user.client)
		return
	flower_color_prompted = TRUE

	var/default_color = get_default_flower_color(user)
	var/picked = tgui_color_picker(user, "Выберите цвет цветков на крыльях.", "Цветки крыльев", default_color)
	if(QDELETED(src) || QDELETED(user) || owner != user)
		return
	if(isnull(picked))
		return
	var/clean_color = sanitize_hexcolor(picked, 6, TRUE, null)
	if(isnull(clean_color))
		return
	set_flower_color(clean_color)

/obj/item/organ/wings/angel/plant/proc/set_flower_color(new_color)
	var/datum/bodypart_overlay/mutant/wings/functional/plant/plant_overlay = bodypart_overlay
	if(!isdatum(plant_overlay))
		return FALSE
	plant_overlay.flower_color = new_color
	if(owner)
		owner.update_body_parts()
	else
		bodypart_owner?.update_icon_dropped()
	return TRUE

// ---------------------------------------------------------------------------
// Pod-грудь получает plant-крылья в список типов для зелья полёта.
// ---------------------------------------------------------------------------

/obj/item/bodypart/chest/pod/Initialize(mapload)
	. = ..()
	wing_types = list(/obj/item/organ/wings/angel/plant)
