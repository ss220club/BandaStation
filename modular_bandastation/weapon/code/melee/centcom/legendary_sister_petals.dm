#define SISTER_PETAL_RANGE 7
#define SISTER_PETAL_RISE_TIME (0.8 SECONDS)
#define SISTER_PETAL_FLIGHT_TIME (0.4 SECONDS)
#define SISTER_PETAL_WAVE_INTERVAL (0.4 SECONDS)

/datum/action/cooldown/legendary_sword/sister_petals
	name = "Серебряная метель"
	desc = "Выберите место в пределах семи клеток. Из земли по обе стороны от вас поднимутся призрачные копии Светлой Сестры. Два ряда мечей рассыплются на белые лепестки. Через 1,2 секунды по области 3×3 пройдут три волны. Они наносят 20, 30 и 40 урона всем, кроме вас. Из метели можно выйти, от неё защищают броня и укрытия. Если погасить или выпустить меч, метель прервётся."
	button_icon = 'modular_bandastation/weapon/icons/melee/sister_petals_action.dmi'
	button_icon_state = "sister_petals"
	required_bond = 100
	click_to_activate = TRUE
	cooldown_time = 75 SECONDS

/datum/action/cooldown/legendary_sword/sister_petals/Activate(atom/target)
	var/mob/living/user = owner
	if(!saber?.can_use_legendary_ability(user, required_bond) || HAS_TRAIT(user, TRAIT_PACIFISM))
		return FALSE
	var/turf/center = get_turf(target)
	if(!(isturf(target) || isturf(target?.loc)) || !isturf(user.loc) || !isopenturf(center) || center.z != user.z || get_dist(user, center) > SISTER_PETAL_RANGE || user.is_blind() || !sister_petals_clear_path(user.loc, center))
		user.balloon_alert(user, "нужна видимая клетка в пределах семи шагов!")
		return FALSE
	if(!user.apply_status_effect(/datum/status_effect/sister_petals, saber, required_bond, center))
		return FALSE
	StartCooldown()
	return TRUE

/// Rays pass over people. Transparent solid cover and directional borders still stop the blades.
/proc/sister_petals_clear_path(turf/origin, turf/destination)
	if(!isopenturf(origin) || !isopenturf(destination) || origin.z != destination.z || !is_in_sight(origin, destination))
		return FALSE
	var/turf/previous = origin
	for(var/turf/tile as anything in get_line(origin, destination) - origin)
		if(tile.is_blocked_turf(exclude_mobs = TRUE) || !tile.Adjacent(previous))
			return FALSE
		previous = tile
	return TRUE

/datum/status_effect/sister_petals
	parent_type = /datum/status_effect/legendary_sword_sequence
	id = "sister_petals"
	tick_interval = STATUS_EFFECT_NO_TICK
	var/turf/center
	var/list/markers = list()
	var/list/blades = list()
	var/static/list/wave_damage = list(20, 30, 40)
	var/static/list/wave_sounds = list(
		'modular_bandastation/weapon/sound/melee/sister_petals_wave.ogg',
		'modular_bandastation/weapon/sound/melee/sister_petals_wave2.ogg',
		'modular_bandastation/weapon/sound/melee/sister_petals_finale.ogg',
	)
	var/current_wave = 0
	var/phase_timer

/datum/status_effect/sister_petals/on_apply(obj/item/dualsaber/legendary_saber/saber, required_bond, turf/center)
	src.center = center
	if(!..(saber, required_bond))
		return FALSE
	RegisterSignal(owner, COMSIG_MOVABLE_MOVED, PROC_REF(check_position))
	RegisterSignal(owner, SIGNAL_ADDTRAIT(TRAIT_PACIFISM), TYPE_PROC_REF(/datum/status_effect/legendary_sword_sequence, stop_sequence))

	for(var/turf/tile as anything in RANGE_TURFS(1, center))
		if(sister_petals_clear_path(owner.loc, tile) && sister_petals_clear_path(center, tile))
			var/direction = get_dir(center, tile)
			markers += new /obj/effect/temp_visual/sister_petals/mark(tile, direction ? "mark_edge" : "mark", direction)
	var/facing = owner.loc == center ? owner.dir : angle2dir(delta_to_angle(center.x - owner.x, center.y - owner.y))
	var/list/stride = dir2offset(facing)
	for(var/side in list(turn(facing, 90), turn(facing, -90)))
		var/turf/flank = get_step(owner, side)
		if(!flank)
			continue
		for(var/offset in -2 to 2)
			var/turf/tile = locate(flank.x + offset * stride[1], flank.y + offset * stride[2], flank.z)
			if(!sister_petals_clear_path(owner.loc, tile) || !sister_petals_clear_path(tile, center))
				continue
			var/obj/effect/temp_visual/sister_petals/rise/blade = new(tile, "rise[abs(offset)]")
			// Keep the tall blades clear of each other and the wielder.
			if(!stride[1])
				blade.pixel_x += (tile.y - flank.y) * 5
			else if(!stride[2])
				blade.pixel_y += (flank.y - owner.y) * 12
			blades += blade
	owner.visible_message(span_warning("По обе стороны от [owner.declent_ru(GENITIVE)] из земли поднимаются призрачные копии Светлой Сестры!"), span_notice("Светлая Сестра отзывается звоном. Из земли по обе стороны от вас поднимаются её копии."))
	playsound(owner, 'modular_bandastation/weapon/sound/melee/sister_petals_rise.ogg', 45, FALSE)
	phase_timer = addtimer(CALLBACK(src, PROC_REF(release_petals)), SISTER_PETAL_RISE_TIME, TIMER_STOPPABLE)
	return TRUE

/datum/status_effect/sister_petals/on_remove()
	UnregisterSignal(owner, list(COMSIG_MOVABLE_MOVED, SIGNAL_ADDTRAIT(TRAIT_PACIFISM)))
	deltimer(phase_timer)
	QDEL_LIST(markers)
	QDEL_LIST(blades)
	center = null
	return ..()

/datum/status_effect/sister_petals/can_continue()
	return ..() && isopenturf(center) && owner.z == center.z && get_dist(owner, center) <= SISTER_PETAL_RANGE && !owner.is_blind() && sister_petals_clear_path(owner.loc, center)

/datum/status_effect/sister_petals/proc/check_position()
	SIGNAL_HANDLER
	if(!can_continue())
		qdel(src)

/// The blades burst into petals, arc upwards and converge on the original target.
/datum/status_effect/sister_petals/proc/release_petals()
	phase_timer = null
	if(!can_continue())
		qdel(src)
		return
	playsound(owner, 'modular_bandastation/weapon/sound/melee/sister_petals_flight.ogg', 42, FALSE)
	for(var/obj/effect/temp_visual/sister_petals/blade as anything in blades)
		if(QDELETED(blade))
			continue
		var/dx = (center.x - blade.x) * ICON_SIZE_X
		var/dy = (center.y - blade.y) * ICON_SIZE_Y
		blade.icon_state = pick("flight", "flight_wide", "flight_spiral")
		blade.layer = ABOVE_MOB_LAYER
		blade.transform = matrix().Turn(delta_to_angle(dx, dy) - 90)
		flick(blade.icon_state, blade)
		animate(blade, pixel_x = blade.base_pixel_x + round(dx * 0.35), pixel_y = blade.base_pixel_y + round(dy * 0.35) + 12, time = SISTER_PETAL_FLIGHT_TIME / 2, easing = SINE_EASING | EASE_IN)
		animate(pixel_x = blade.base_pixel_x + dx, pixel_y = blade.base_pixel_y + dy, time = SISTER_PETAL_FLIGHT_TIME / 2)
	phase_timer = addtimer(CALLBACK(src, PROC_REF(strike_wave)), SISTER_PETAL_FLIGHT_TIME, TIMER_STOPPABLE)

/datum/status_effect/sister_petals/proc/strike_wave()
	phase_timer = null
	if(!can_continue())
		qdel(src)
		return
	QDEL_LIST(blades)
	current_wave++
	var/damage = wave_damage[current_wave]
	playsound(center, wave_sounds[current_wave], 40, FALSE)
	var/list/struck = list()
	for(var/obj/effect/temp_visual/sister_petals/mark/marker as anything in markers)
		var/turf/tile = get_turf(marker)
		if(!sister_petals_clear_path(owner.loc, tile) || !sister_petals_clear_path(center, tile))
			continue
		// Each direction holds one tile of the same vortex. Cover cuts out that tile.
		var/direction = get_dir(center, tile)
		new /obj/effect/temp_visual/sister_petals/swarm(tile, direction ? "edge[current_wave]" : "core[current_wave]", direction)
		for(var/mob/living/victim in tile)
			if(victim == owner || victim.stat == DEAD || (victim in struck))
				continue
			struck += victim
			if(!victim.check_block(saber, damage, "рой белых лепестков", MELEE_ATTACK))
				var/armor = victim.run_armor_check(BODY_ZONE_CHEST, MELEE, silent = TRUE)
				if(victim.apply_damage(damage, BRUTE, BODY_ZONE_CHEST, armor, wound_bonus = CANT_WOUND, sharpness = SHARP_EDGED, attacking_item = saber))
					log_combat(owner, victim, "struck with Silver Blizzard using", saber)
			if(QDELETED(src))
				return
	if(current_wave == length(wave_damage))
		qdel(src)
		return
	phase_timer = addtimer(CALLBACK(src, PROC_REF(strike_wave)), SISTER_PETAL_WAVE_INTERVAL, TIMER_STOPPABLE)

/obj/effect/temp_visual/sister_petals
	name = "белые лепестки"
	icon = 'modular_bandastation/weapon/icons/melee/sister_petals.dmi'
	icon_state = "core1"
	randomdir = FALSE
	duration = 3 SECONDS
	blocks_emissive = EMISSIVE_BLOCK_NONE

/obj/effect/temp_visual/sister_petals/Initialize(mapload, sprite, direction)
	. = ..()
	if(direction)
		setDir(direction)
	if(sprite)
		icon_state = sprite
	flick(icon_state, src)

/obj/effect/temp_visual/sister_petals/rise
	name = "призрачная копия Светлой Сестры"
	icon = 'modular_bandastation/weapon/icons/melee/sister_petals_blades.dmi'
	icon_state = "rise0"
	pixel_x = -16
	pixel_y = -16
	base_pixel_x = -16
	base_pixel_y = -16
	layer = BELOW_MOB_LAYER

/obj/effect/temp_visual/sister_petals/mark
	name = "отблески Серебряной метели"
	icon_state = "mark"
	layer = BELOW_MOB_LAYER

/obj/effect/temp_visual/sister_petals/swarm
	duration = SISTER_PETAL_WAVE_INTERVAL

#undef SISTER_PETAL_RANGE
#undef SISTER_PETAL_RISE_TIME
#undef SISTER_PETAL_FLIGHT_TIME
#undef SISTER_PETAL_WAVE_INTERVAL
