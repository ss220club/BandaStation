/// A hijacked crew cyborg retains its brain, player and battery when changing chassis.
/obj/item/robot_model/spider_clan
	name = "Диверсант клана Паука"
	cyborg_icon = 'icons/obj/antags/ninja/borg.dmi'
	cyborg_base_icon = "ninja"
	model_select_icon = "malf"
	model_traits = list(TRAIT_PUSHIMMUNE, TRAIT_NEGATES_GRAVITY)
	canDispose = TRUE
	basic_modules = list(
		/obj/item/energy_katana/spider_clan/borg,
		/obj/item/gun/energy/spider_shuriken,
		/obj/item/borg_chameleon/spider_clan,
		/obj/item/pinpointer/syndicate_cyborg/spider_clan,
		/obj/item/assembly/flash/cyborg,
		/obj/item/restraints/handcuffs/cable/zipties,
		/obj/item/borg/cyborg_omnitool/engineering,
		/obj/item/weldingtool/largetank/cyborg,
		/obj/item/extinguisher/mini,
		/obj/item/construction/rcd/borg/syndicate,
		/obj/item/pipe_dispenser,
		/obj/item/analyzer,
		/obj/item/stack/sheet/iron,
		/obj/item/stack/sheet/glass,
		/obj/item/stack/rods/cyborg,
		/obj/item/stack/cable_coil,
		/obj/item/healthanalyzer/advanced,
		/obj/item/reagent_containers/borghypo/syndicate,
		/obj/item/shockpaddles/syndicate/cyborg,
		/obj/item/borg/cyborg_omnitool/medical,
		/obj/item/borg/apparatus/organ_storage,
		/obj/item/emergency_bed/silicon,
		/obj/item/stack/medical/wrap/gauze,
		/obj/item/stack/medical/bone_gel,
	)

	/// Only an installed chassis grants protection, never a cancelled transformation.
	var/clan_chassis_active = FALSE

/obj/item/robot_model/spider_clan/proc/activate_clan_chassis()
	if(clan_chassis_active)
		return
	clan_chassis_active = TRUE
	robot.set_brute_loss(0)
	robot.set_fire_loss(0)
	MODIFY_PHYSIOLOGY(robot, BRUTE, 0.7)
	MODIFY_PHYSIOLOGY(robot, BURN, 0.7)
	robot.set_spider_clan_hud(TRUE, /datum/atom_hud/alternate_appearance/basic/has_antagonist/spider_clan/cyborg)

/obj/item/robot_model/spider_clan/Destroy()
	if(clan_chassis_active && !QDELETED(robot))
		MODIFY_PHYSIOLOGY(robot, BRUTE, 1 / 0.7)
		MODIFY_PHYSIOLOGY(robot, BURN, 1 / 0.7)
		robot.set_spider_clan_hud(FALSE)
	return ..()

/// Refresh both current and newly acquired markers when a ninja or a patched cyborg joins or leaves.
/mob/living/proc/set_spider_clan_hud(enabled, marker_type = /datum/atom_hud/alternate_appearance/basic/has_antagonist/spider_clan)
	if(enabled)
		var/image/marker = image('icons/mob/huds/antag_hud.dmi', src, "ninja")
		SET_PLANE_EXPLICIT(marker, ABOVE_GAME_PLANE, src)
		add_alt_appearance(marker_type, "spider_clan", marker)
	else
		remove_alt_appearance("spider_clan")
	for(var/datum/atom_hud/alternate_appearance/basic/has_antagonist/spider_clan/hud in GLOB.has_antagonist_huds)
		if(enabled)
			hud.apply_to_new_mob(src)
		else if(hud.hud_users_all_z_levels[src])
			hud.hide_from(src, absolute = TRUE)

/// The marker above an operative is private to ninjas.
/datum/atom_hud/alternate_appearance/basic/has_antagonist/spider_clan
	antag_datum_type = /datum/antagonist/ninja

/datum/atom_hud/alternate_appearance/basic/has_antagonist/spider_clan/mobShouldSee(mob/viewer)
	// Ghosts keep a reference to their former body's mind.
	return viewer.mind?.current == viewer && ..()

/// The whole clan can identify a patched cyborg, including other patched cyborgs.
/datum/atom_hud/alternate_appearance/basic/has_antagonist/spider_clan/cyborg/mobShouldSee(mob/viewer)
	return !isnull(viewer.alternate_appearances?["spider_clan"])

/obj/item/borg_chameleon/spider_clan
	disguise_model = /obj/item/robot_model/service
	disguise_hat_offset = /obj/item/robot_model/service::hat_offset

/obj/item/pinpointer/syndicate_cyborg/spider_clan
	name = "локатор клана Паука"
	desc = "Показывает направление до ближайшего действующего наёмника клана."
	target_antag = /datum/antagonist/ninja

/obj/item/radio/borg/spider_clan
	keyslot = /obj/item/encryptionkey/spider_clan

/obj/item/radio/borg/spider_clan/Initialize(mapload)
	. = ..()
	set_frequency(FREQ_SPIDER_CLAN)

/obj/item/energy_katana/spider_clan/borg
	name = "встроенная энергетическая катана"
	desc = "Укороченный клинок для манипулятора киборга. Пространственного привода нет."
	desc_controls = null
	icon_state = "energy_katana_red"
	inhand_icon_state = "energy_katana_red"
	worn_icon_state = "energy_katana_red"
	force = 30
	armour_penetration = 40

/obj/item/energy_katana/spider_clan/borg/ranged_interact_with_atom_secondary(atom/interacting_with, mob/living/user, list/modifiers)
	return NONE

/obj/item/energy_katana/spider_clan/borg/attack_self(mob/user, modifiers)
	return

/obj/item/gun/energy/spider_shuriken
	name = "эмиттер энергетических сюрикенов"
	desc = "Метает энергетические звёзды за счёт заряда батареи киборга."
	icon = 'icons/mob/actions/actions_ninja.dmi'
	icon_state = "shuriken"
	can_charge = FALSE
	use_cyborg_cell = TRUE
	automatic_charge_overlays = FALSE
	ammo_type = list(/obj/item/ammo_casing/energy/spider_shuriken)

/obj/item/ammo_casing/energy/spider_shuriken
	projectile_type = /obj/projectile/beam/spider_shuriken
	select_name = "сюрикен"
	e_cost = LASER_SHOTS(20, STANDARD_CELL_CHARGE)
