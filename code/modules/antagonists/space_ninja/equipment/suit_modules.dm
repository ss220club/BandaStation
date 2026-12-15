/obj/item/mod/module/spider_clan
	abstract_type = /obj/item/mod/module/spider_clan
	icon = 'icons/mob/actions/actions_ninja.dmi'
	module_type = MODULE_USABLE
	removable = FALSE

/obj/item/mod/module/spider_clan/can_install(obj/item/mod/control/mod)
	return istype(mod.theme, /datum/mod_theme/ninja)

/// EMP bursts and successful captures collapse the ninja's active concealment.
/obj/item/mod/control/proc/cancel_clan_concealment()
	var/obj/item/mod/module/stealth/ninja/cloak = locate() in modules
	if(cloak?.active)
		cloak.deactivate()
	var/obj/item/mod/module/spider_clan/chameleon/disguise = locate() in modules
	disguise?.clear_disguise()
	var/obj/item/mod/module/spider_clan/spirit_form/spirit = locate() in modules
	if(spirit?.active)
		spirit.deactivate()

/obj/item/mod/module/spider_clan/smoke
	name = "Дымовая завеса"
	desc = "Выпускает облако густого дыма. В настройках можно включить малую завесу при использовании других способностей."
	icon_state = "smoke"
	use_energy_cost = 0.2 * STANDARD_CELL_CHARGE
	cooldown_time = 3 SECONDS
	/// Also release a smaller cloud when using mobility techniques.
	var/automatic = TRUE

/obj/item/mod/module/spider_clan/smoke/get_configuration()
	. = ..()
	.["automatic"] = add_ui_configuration("Автоматический дым", "bool", automatic)

/obj/item/mod/module/spider_clan/smoke/configure_edit(key, value)
	if(key == "automatic")
		automatic = !!text2num(value)

/obj/item/mod/module/spider_clan/smoke/on_use(mob/activator)
	drain_power(use_energy_cost)
	release_smoke(4, get_turf(mod.wearer))

/obj/item/mod/module/spider_clan/smoke/proc/auto_smoke(turf/location = get_turf(mod?.wearer), brief = FALSE)
	if(!automatic || !mod?.active || !mod.wearer || !COOLDOWN_FINISHED(src, cooldown_timer))
		return
	if(!drain_power(use_energy_cost / 4))
		return
	start_cooldown()
	release_smoke(2, location, brief)

/obj/item/mod/module/spider_clan/smoke/proc/release_smoke(radius, turf/location, brief = FALSE)
	var/obj/item/mod/control/pre_equipped/ninja/suit = mod
	var/smoke_type = /obj/effect/particle_effect/fluid/smoke/bad/spider_clan
	if(istype(suit))
		switch(suit.clan_color)
			if("red")
				smoke_type = /obj/effect/particle_effect/fluid/smoke/bad/spider_clan/red
			if("blue")
				smoke_type = /obj/effect/particle_effect/fluid/smoke/bad/spider_clan/blue
			if("purple")
				smoke_type = /obj/effect/particle_effect/fluid/smoke/bad/spider_clan/purple
	playsound(location, 'sound/effects/smoke.ogg', 50, TRUE)
	if(brief)
		// A single puff marks the split without hiding the decoys for most of their lifetime.
		var/obj/effect/particle_effect/fluid/smoke/puff = new smoke_type(location)
		puff.lifetime = 2 SECONDS
		puff.set_opacity(FALSE)
		puff.alpha = 128
		return
	do_smoke(radius, location = location, effect_type = smoke_type)

/obj/effect/particle_effect/fluid/smoke/bad/spider_clan
	color = COLOR_VIBRANT_LIME

/obj/effect/particle_effect/fluid/smoke/bad/spider_clan/red
	color = COLOR_RED

/obj/effect/particle_effect/fluid/smoke/bad/spider_clan/blue
	color = COLOR_BLUE

/obj/effect/particle_effect/fluid/smoke/bad/spider_clan/purple
	color = COLOR_VIOLET

/obj/item/mod/module/spider_clan/blink
	name = "Экстренная телепортация"
	desc = "Смещает вас в случайную точку в пределах восьми тайлов."
	icon_state = "emergency_blink"
	use_energy_cost = 0.3 * STANDARD_CELL_CHARGE
	cooldown_time = 3 SECONDS

/obj/item/mod/module/spider_clan/blink/on_use(mob/activator)
	var/turf/origin = get_turf(mod.wearer)
	if(!origin || !do_teleport(mod.wearer, origin, precision = 8, asoundin = 'sound/effects/phasein.ogg'))
		return
	drain_power(use_energy_cost)
	var/obj/item/mod/module/spider_clan/smoke/smoke = locate() in mod.modules
	smoke?.auto_smoke(origin)

/obj/item/mod/module/spider_clan/clones
	name = "Энергетические клоны"
	desc = "Создаёт две боевые копии на двадцать секунд и смещает носителя и копии в пределах двух тайлов."
	icon_state = "ninja_clones"
	use_energy_cost = 0.8 * STANDARD_CELL_CHARGE
	cooldown_time = 8 SECONDS

/obj/item/mod/module/spider_clan/clones/on_use(mob/activator)
	var/mob/living/carbon/human/ninja = mod.wearer
	playsound(ninja, 'sound/effects/magic/blink.ogg', 50, TRUE)
	addtimer(CALLBACK(src, PROC_REF(spawn_clones), ninja), 1.5 SECONDS)

/obj/item/mod/module/spider_clan/clones/proc/spawn_clones(mob/living/carbon/human/ninja)
	if(QDELETED(ninja) || !mod?.active || mod.wearer != ninja || !isturf(ninja.loc))
		start_cooldown(0)
		return
	var/turf/origin = ninja.loc
	var/list/open_tiles = list()
	for(var/turf/open/tile in oview(2, ninja))
		if(tile.is_blocked_turf() || tile.is_transition_turf())
			continue
		// In teleport-proof areas the suit can still project onto reachable neighboring tiles.
		if(!(tile.loc == origin.loc && origin.Adjacent(tile)) && !check_teleport_valid(ninja, tile, original_destination = origin))
			continue
		open_tiles += tile
	if(length(open_tiles) < 2)
		ninja.balloon_alert(ninja, "нет места для клонов!")
		start_cooldown(0)
		return
	if(!drain_power(use_energy_cost))
		ninja.balloon_alert(ninja, "недостаточно заряда!")
		start_cooldown(0)
		return

	var/mob/living/priority_target
	for(var/mob/living/candidate in oview(5, ninja))
		if(candidate.stat == DEAD || !HAS_TRAIT(candidate, TRAIT_MINDSHIELD) || IS_SPACE_NINJA(candidate))
			continue
		if(!priority_target || get_dist(ninja, candidate) < get_dist(ninja, priority_target))
			priority_target = candidate
	var/turf/swap_tile = pick_n_take(open_tiles)
	var/turf/other_tile = pick(open_tiles)
	do_sparks(3, FALSE, ninja)
	if(try_swap(ninja, swap_tile, other_tile))
		swap_tile = origin
	for(var/turf/tile as anything in list(swap_tile, other_tile))
		var/mob/living/basic/illusion/spider_clan/clone = new(tile)
		clone.full_setup(ninja, priority_target, life = 20 SECONDS)
		clone.alpha = initial(clone.alpha)
	var/obj/item/mod/module/spider_clan/smoke/smoke = locate() in mod.modules
	smoke?.auto_smoke(origin, brief = TRUE)

/// Skip the swap if the wearer would lose sight of a copy or scatter far beyond the projections.
/obj/item/mod/module/spider_clan/clones/proc/try_swap(mob/living/carbon/human/ninja, turf/swap_tile, turf/other_tile)
	if(!(other_tile in view(4, swap_tile)) || !check_teleport_valid(ninja, swap_tile, original_destination = ninja.loc))
		return FALSE
	for(var/obj/item/carried as anything in ninja.get_all_contents_type(/obj/item))
		if(HAS_TRAIT(carried, TRAIT_BLUESPACE_INTERFERENCE))
			return FALSE
	return do_teleport(ninja, swap_tile, asoundin = 'sound/effects/phasein.ogg')

/mob/living/basic/illusion/spider_clan
	maxHealth = 20
	health = 20
	melee_damage_lower = 10
	melee_damage_upper = 10
	multiply_chance = 50

/obj/item/mod/module/spider_clan/spirit_form
	name = "Бестелесная форма"
	desc = "Сбрасывает оковы и позволяет проходить сквозь стены, пока есть заряд. Носитель по-прежнему уязвим."
	icon_state = "ninja_spirit_form"
	module_type = MODULE_TOGGLE
	active_power_cost = STANDARD_CELL_CHARGE * 0.2
	cooldown_time = 25 SECONDS

/obj/item/mod/module/spider_clan/spirit_form/activate(mob/activator)
	var/turf/location = get_turf(mod.wearer)
	if(!location || !check_teleport_valid(mod.wearer, location) || SSmapping.level_trait(location.z, ZTRAIT_NOPHASE))
		balloon_alert(activator, "фаза заблокирована!")
		return FALSE
	return ..()

/obj/item/mod/module/spider_clan/spirit_form/on_activation(mob/activator)
	var/mob/living/carbon/human/ninja = mod.wearer
	ninja.stop_pulling()
	ninja.uncuff()
	if(istype(ninja.loc, /obj/structure/closet))
		ninja.forceMove(get_turf(ninja))
	ADD_TRAIT(ninja, TRAIT_MOVE_PHASING, REF(src))
	ninja.add_filter("ninja_spirit", 1, color_matrix_filter("#00ff0040"))
	RegisterSignal(ninja, COMSIG_MOVABLE_PRE_MOVE, PROC_REF(check_destination))

/obj/item/mod/module/spider_clan/spirit_form/proc/check_destination(mob/living/source, atom/new_loc)
	SIGNAL_HANDLER
	var/turf/destination = get_turf(new_loc)
	if(!destination || !check_teleport_valid(source, destination, original_destination = get_turf(source)) || SSmapping.level_trait(destination.z, ZTRAIT_NOPHASE))
		deactivate()
		return COMPONENT_MOVABLE_BLOCK_PRE_MOVE

/obj/item/mod/module/spider_clan/spirit_form/on_deactivation(mob/activator, display_message = TRUE, deleting = FALSE)
	UnregisterSignal(mod.wearer, COMSIG_MOVABLE_PRE_MOVE)
	REMOVE_TRAIT(mod.wearer, TRAIT_MOVE_PHASING, REF(src))
	mod.wearer.remove_filter("ninja_spirit")
	start_cooldown()

/obj/item/mod/module/spider_clan/shuriken
	name = "Энергетический сюрикеномёт"
	desc = "Выпускает очередь из трёх энергетических сюрикенов. Они обжигают и изматывают цель."
	icon_state = "shuriken"
	module_type = MODULE_ACTIVE
	use_energy_cost = 0.06 * STANDARD_CELL_CHARGE
	cooldown_time = 1 SECONDS

/obj/item/mod/module/spider_clan/shuriken/on_select_use(atom/target)
	if(target == mod.wearer || !(target in view(mod.wearer)) || !..())
		return FALSE
	drain_power(use_energy_cost)
	var/mob/living/carbon/human/shooter = mod.wearer
	for(var/index in 0 to 2)
		addtimer(CALLBACK(src, PROC_REF(fire_star), shooter, get_turf(target)), index * 2)
	return TRUE

/obj/item/mod/module/spider_clan/shuriken/proc/fire_star(mob/living/carbon/human/shooter, turf/target)
	if(!active || !mod?.active || !target || !shooter || shooter != mod.wearer || shooter.incapacitated || !isturf(shooter.loc) || shooter.z != target.z)
		return
	var/obj/projectile/beam/spider_shuriken/star = new(shooter.loc)
	star.aim_projectile(target, shooter)
	star.firer = shooter
	playsound(shooter, 'sound/items/weapons/punchmiss.ogg', 30, TRUE)
	INVOKE_ASYNC(star, TYPE_PROC_REF(/obj/projectile, fire))

/obj/projectile/beam/spider_shuriken
	name = "энергетический сюрикен"
	icon = 'icons/obj/weapons/thrown.dmi'
	icon_state = "eshuriken"
	damage = 5
	stamina = 10
	range = 8

/obj/item/mod/module/spider_clan/autodust
	name = "Автосжигание"
	desc = "При включении обращает погибшего носителя в пыль. Можно настроить срабатывание при критическом состоянии."
	icon_state = "dust"
	module_type = MODULE_TOGGLE
	var/trigger_on_crit = FALSE

/obj/item/mod/module/spider_clan/autodust/get_configuration()
	. = ..()
	.["critical"] = add_ui_configuration("Сжечь при критическом состоянии", "bool", trigger_on_crit)

/obj/item/mod/module/spider_clan/autodust/configure_edit(key, value)
	if(key == "critical")
		trigger_on_crit = !!text2num(value)

/obj/item/mod/module/spider_clan/autodust/on_activation(mob/activator)
	RegisterSignal(mod.wearer, COMSIG_MOB_STATCHANGE, PROC_REF(check_condition))

/obj/item/mod/module/spider_clan/autodust/on_deactivation(mob/activator, display_message = TRUE, deleting = FALSE)
	UnregisterSignal(mod.wearer, COMSIG_MOB_STATCHANGE)

/obj/item/mod/module/spider_clan/autodust/proc/check_condition(mob/living/carbon/human/source, new_stat)
	SIGNAL_HANDLER
	if(new_stat == DEAD || (trigger_on_crit && (new_stat == SOFT_CRIT || new_stat == HARD_CRIT)))
		INVOKE_ASYNC(src, PROC_REF(incinerate), source)

/obj/item/mod/module/spider_clan/autodust/proc/incinerate(mob/living/carbon/human/ninja)
	if(QDELETED(ninja) || !active || mod?.wearer != ninja || (ninja.stat != DEAD && !(trigger_on_crit && (ninja.stat == SOFT_CRIT || ninja.stat == HARD_CRIT))))
		return
	deactivate(display_message = FALSE)
	ninja.visible_message(span_warning("[ninja] сгорает в ослепительной вспышке!"))
	ninja.log_message("activated the Spider Clan auto-dust protocol.", LOG_GAME)
	ninja.dust()
