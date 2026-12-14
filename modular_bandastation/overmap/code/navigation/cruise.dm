/// Time to synchronize healthy drives before committing to cruise.
#define OVERMAP_CRUISE_PREP_TIME (7.5 SECONDS)
/// Limit one sustained cruise burn before the drive must recover.
#define OVERMAP_CRUISE_RUN_TIME (22 SECONDS)
/// Give the ship's power network time to recover before releasing stalled automatic braking.
#define OVERMAP_CRUISE_BRAKE_GRACE (4 SECONDS)
/// Interval between restoring successive tactical systems.
#define OVERMAP_CRUISE_BOOT_TIME (2 SECONDS)
/// A confirmed crossing gives the crew time to react before the impact.
#define OVERMAP_CRUISE_IMPACT_TIME (4 SECONDS)
/// Extra clearance around the charted extent of a large body.
#define OVERMAP_CRUISE_CLEARANCE 70
/// Leave a thermal margin before the reactor's own protective shutdown.
#define OVERMAP_CRUISE_TRIP_MARGIN 10

/datum/overmap/navigation/space
	/// Cancellable shipwide start sequence owned by the preparation phase.
	var/datum/sound_token/overmap_ship_interior/cruise_start_sound
	/// Cruise state and simulation deadline of the current transition.
	var/cruise_phase = 0
	var/cruise_deadline = 0
	/// Recovery channels released so far.
	var/cruise_reboot_stage = 0
	/// Last exit or failed synchronization, for the crew.
	var/cruise_reason
	/// Known static chart entries captured at synchronization.
	var/list/cruise_bodies
	/// Last chart of sampled dynamic contacts, retained while radar has no power.
	var/list/cruise_echoes
	/// Encounter regions occupied in the preceding fast step.
	var/list/cruise_regions
	/// Confirmed impacts, in chronological order.
	var/list/cruise_impacts
	/// Previous cruise must cool to its normal operating range even with the cruise safeties off.
	var/cruise_needs_cooling = FALSE

/obj/docking_port/mobile/overmap_ship
	/// Mount physically connected to this hull.
	var/datum/weakref/cruise_controller_ref

/// Installed rating defines a speed envelope independently of transient loss of drive.
/datum/overmap/navigation/space/proc/flight_speed_limit(boosted = FALSE, cruising = FALSE)
	var/normal = OVERMAP_SPACE_REFERENCE_SPEED * sqrt(vessel.initial_engine_power / max(1, vessel.hull_mass) / OVERMAP_SPACE_REFERENCE_THRUST)
	if(cruising)
		return normal * 8
	return normal * (boosted ? 5 : 3)

/// Taper acceleration that would add speed, retaining full opposing thrust.
/proc/overmap_speed_thrust(vx, vy, axis_x, axis_y, speed_limit, impulse = 0)
	if(speed_limit <= 0)
		return 1
	var/projection = vx * axis_x + vy * axis_y
	var/speed_squared = vx * vx + vy * vy
	var/cap_squared = speed_limit * speed_limit
	if(projection > 0 && speed_squared >= cap_squared)
		return 0
	if(speed_squared <= cap_squared * 0.5625 && speed_squared + 2 * projection * impulse + impulse * impulse <= cap_squared)
		return 1
	var/fraction = projection > 0 ? clamp((speed_limit - sqrt(speed_squared)) / (speed_limit * 0.25), 0, 1) : 1
	if(impulse > 0)
		var/allowed = sqrt(max(0, max(cap_squared, speed_squared) - speed_squared + projection * projection)) - projection
		fraction = min(fraction, allowed / impulse)
	return fraction

/// A circuit is usable once its own reboot stage has completed.
/datum/overmap/navigation/space/proc/cruise_system_available(system)
	if(cruise_phase == OVERMAP_CRUISE_REBOOT)
		return cruise_reboot_stage >= system
	return cruise_phase < OVERMAP_CRUISE_ACTIVE

/// The thermal safety on the controller gates cruise, independent of the reactor's own protection.
/datum/overmap/navigation/space/proc/cruise_block_reason()
	var/obj/machinery/overmap_cruise_controller/controller = vessel.cruise_controller_ref?.resolve()
	if(!controller?.ready(src))
		return "Нет исправного крейсерского контроллера"
	if(!manual_helm_available() || autopilot.is_active() || autopilot.planning || boarding_attempt)
		return "Нужен свободный ручной полёт"
	if(quiet_running.phase)
		return "Выведите корабль из тихого хода"
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/core = cruise_core()
	if(!core)
		return "Ядро недоступно"
	if(cruise_needs_cooling && core.heat >= (core.warning_heat + core.working_heat) / 2)
		return "Дождитесь охлаждения ядра"
	var/heat_limit = cruise_phase == OVERMAP_CRUISE_ACTIVE ? core.trip_heat - OVERMAP_CRUISE_TRIP_MARGIN : core.warning_heat
	if(controller.safeties && core.heat >= heat_limit)
		return "Перегрев ядра"
	var/obj/machinery/overmap_combat_power/distributor = vessel.combat_power_ref?.resolve()
	if(!distributor?.can_route(vessel))
		return "Нет питания от распределителя"
	if(distributor.system_share != 100 || distributor.shield_share || distributor.weapon_share)
		return "Переведите всю мощность в «Системы»"
	if(vessel.combat_shield_active())
		return "Опустите щит"
	if(!vessel.engines_running)
		return "Маршевые двигатели выключены"
	return null

/// Build the navigation envelope at entry rather than rediscovering chart data during flight.
/datum/overmap/navigation/space/proc/cruise_chart()
	var/list/bodies = list()
	var/datum/overmap/sector/space/chart = sector
	for(var/list/body as anything in chart.celestial_bodies)
		bodies += list(list(body["x"], body["y"], body["radius"], body["name"]))
	bodies += list(list(0, 0, OVERMAP_STAR_CORONA_RADIUS, chart.star_name))
	for(var/id in sites)
		var/datum/overmap/site/space/site = sites[id]
		if(QDELETED(site) || site.host)
			continue
		if(istype(site, /datum/overmap/site/space/planet) || istype(site, /datum/overmap/site/space/docking_target))
			bodies += list(list(site.sector_x, site.sector_y, site.radius, knows_site(site) ? site.name : null))
	return bodies

/// A buffered swept test uses fixed chart coordinates from this voyage.
/datum/overmap/navigation/space/proc/cruise_body_ahead(dx = 0, dy = 0, include_unknown = FALSE, x = motion.sector_x, y = motion.sector_y)
	for(var/list/body as anything in cruise_bodies)
		if(!body[4] && !include_unknown)
			continue
		var/clearance = body[3] + radius + OVERMAP_CRUISE_CLEARANCE
		if((x - body[1]) ** 2 + (y - body[2]) ** 2 <= clearance ** 2 \
			|| !isnull(overmap_circle_hit(x, y, dx, dy, body[1], body[2], clearance)))
			return body[4] || "крупный объект"
	return null

/// Validate direction, real thrust and the chart both at request and synchronization.
/datum/overmap/navigation/space/proc/cruise_start_problem()
	if(braking)
		return "Дождитесь завершения торможения"
	var/problem = cruise_block_reason()
	if(problem)
		return problem
	if(!get_drive_acceleration())
		return "Нет маршевой тяги"
	var/list/authority = thruster_authority(OVERMAP_MOTION_STEP / (1 SECONDS), 1)
	if(!can_steer_route(authority))
		return "Нет питания или тяги маневровых сопел"
	if(motion.speed > OVERMAP_NAV_STOPPED_SPEED \
		&& motion.velocity_x * sin(motion.heading) + motion.velocity_y * cos(motion.heading) < motion.speed * cos(20))
		return "Совместите нос с вектором скорости"
	var/body = cruise_body_ahead(include_unknown = TRUE)
	return body ? "Запретная зона: [body]" : null

/// Pilot activation and manual cancellation share a single transition path.
/datum/overmap/navigation/space/proc/toggle_cruise()
	advance()
	if(cruise_phase == OVERMAP_CRUISE_PREPARING || cruise_phase == OVERMAP_CRUISE_ACTIVE)
		end_cruise("Команда пилота", pilot_brake = TRUE)
		return TRUE
	if(cruise_phase || !istype(sector, /datum/overmap/sector/space))
		return FALSE
	cruise_bodies = cruise_chart()
	cruise_reason = cruise_start_problem()
	if(cruise_reason)
		cruise_bodies = null
		return FALSE
	for(var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/core as anything in vessel.fusion_cores)
		if(core.overdrive)
			core.toggle_overdrive()
	local_boost = FALSE
	release_manual_helm()
	throttle = maneuver_direction = yaw_order = 0
	helm_engaged = stabilizing
	cruise_needs_cooling = FALSE
	cruise_phase = OVERMAP_CRUISE_PREPARING
	cruise_deadline = world.time + OVERMAP_CRUISE_PREP_TIME
	cruise_start_sound = new(vessel, 'modular_bandastation/overmap/sound/engine/cruise_start.ogg', radius * 2 + 2, 72, _sound_duration_override = 7.4 SECONDS, _delete_on_end = TRUE)
	return TRUE

/// A pilot can order a powered exit. A system cutoff leaves the hull coasting.
/datum/overmap/navigation/space/proc/end_cruise(reason, pilot_brake = FALSE, timestamp = null)
	if(cruise_phase != OVERMAP_CRUISE_PREPARING && cruise_phase != OVERMAP_CRUISE_ACTIVE)
		return
	cruise_reason = reason
	cruise_bodies = null
	cruise_deadline = 0
	if(cruise_phase == OVERMAP_CRUISE_PREPARING)
		QDEL_NULL(cruise_start_sound)
		cruise_phase = 0
		return
	release_manual_helm()
	cruise_needs_cooling = TRUE
	throttle = maneuver_direction = yaw_order = automatic_throttle = 0
	applied_main_throttle = forward_thrust = lateral_thrust = 0
	braking = helm_engaged = stabilizing = pilot_brake && motion.speed > flight_speed_limit()
	emergency_braking = FALSE
	if(isnull(timestamp))
		timestamp = max(world.time, motion.last_update)
	if(braking)
		cruise_phase = OVERMAP_CRUISE_BRAKING
		cruise_deadline = timestamp + OVERMAP_CRUISE_BRAKE_GRACE
	else
		begin_cruise_reboot(timestamp)
		if(!pilot_brake)
			status = "Круиз прерван: [reason]. Дрейф"
	playsound(vessel, 'modular_bandastation/overmap/sound/engine/cruise_stop.ogg', 55, FALSE, extrarange = radius, pressure_affected = FALSE)

/// Power, radar, shields and weapons restart on the same schedule for every exit.
/datum/overmap/navigation/space/proc/begin_cruise_reboot(timestamp)
	cruise_phase = OVERMAP_CRUISE_REBOOT
	cruise_reboot_stage = 0
	cruise_deadline = timestamp + OVERMAP_CRUISE_BOOT_TIME

/// Advance deadlines on the existing sector clock.
/datum/overmap/navigation/space/proc/update_cruise(timestamp)
	switch(cruise_phase)
		if(OVERMAP_CRUISE_PREPARING)
			var/problem = cruise_block_reason()
			if(problem)
				end_cruise(problem, timestamp = timestamp)
			else if(timestamp >= cruise_deadline)
				problem = cruise_start_problem()
				if(problem)
					end_cruise(problem, timestamp = timestamp)
					return
				cruise_echoes = observer.ship_echo_data()
				for(var/list/contact as anything in cruise_echoes)
					contact["trackable"] = FALSE
					contact["stale"] = TRUE
					contact -= list("vx", "vy")
				observer.active_radar_enabled = FALSE
				observer.update_active_radar_sound()
				clear_radar_lock()
				invalidate_console_snapshot()
				var/obj/machinery/overmap_ship_shield/shield = vessel.combat_shield_ref?.resolve()
				if(shield)
					shield.enabled = FALSE
					shield.set_raised(FALSE)
				var/obj/machinery/computer/overmap_stealth/cloak = stealth_equipment(requested_only = TRUE)
				cloak?.disable_cloak()
				cruise_phase = OVERMAP_CRUISE_ACTIVE
				if(manual_ui)
					throttle = 0
					if(!maneuver_direction && !yaw_order)
						release_manual_helm()
				cruise_deadline = timestamp + OVERMAP_CRUISE_RUN_TIME
				QDEL_NULL(cruise_start_sound)
				helm_engaged = TRUE
				sector.purge_sensor_traces(vessel.shuttle_id, src)
				update_stealth_field()
				new /datum/sound_token/overmap_ship_interior(vessel, 'sound/runtime/hyperspace/hyperspace_progress.ogg', radius * 2 + 2, 88, _sound_duration_override = 5.8 SECONDS, _delete_on_end = TRUE)
		if(OVERMAP_CRUISE_ACTIVE)
			var/problem = cruise_block_reason()
			if(problem)
				end_cruise(problem, timestamp = timestamp)
			else if(timestamp >= cruise_deadline)
				end_cruise("Крейсерский цикл завершён", timestamp = timestamp)
		if(OVERMAP_CRUISE_BRAKING)
			var/above_speed_limit = motion.speed > flight_speed_limit()
			if(brake_decelerating)
				cruise_deadline = timestamp + OVERMAP_CRUISE_BRAKE_GRACE
			if(above_speed_limit && timestamp < cruise_deadline)
				return
			if(above_speed_limit)
				cruise_reason = "Нет встречной тяги"
				status = "Крейсерское торможение прервано: нет встречной тяги. Дрейф"
			braking = stabilizing = helm_engaged = FALSE
			begin_cruise_reboot(timestamp)
		if(OVERMAP_CRUISE_REBOOT)
			while(timestamp >= cruise_deadline && cruise_reboot_stage < OVERMAP_CRUISE_WEAPONS)
				cruise_reboot_stage++
				cruise_deadline += OVERMAP_CRUISE_BOOT_TIME
				if(cruise_reboot_stage == OVERMAP_CRUISE_RADAR)
					cruise_echoes = null
					invalidate_console_snapshot()
			if(cruise_reboot_stage >= OVERMAP_CRUISE_WEAPONS)
				cruise_phase = 0
				cruise_deadline = 0
				cruise_regions = null
				cruise_reason = null

/// Estimate distance to the normal speed envelope with the same authority used by this flight step.
/datum/overmap/navigation/space/proc/check_cruise_approach(seconds, acceleration, list/authority)
	if(!acceleration)
		end_cruise("Потеря маршевой тяги", timestamp = motion.last_update)
		return
	if(!can_steer_route(authority))
		end_cruise("Потеря маневровой тяги", timestamp = motion.last_update)
		return
	var/speed = motion.speed
	var/body
	if(speed > 0)
		var/counter = braking_acceleration_from(authority, acceleration)
		var/normal = flight_speed_limit()
		var/distance = speed * (seconds + 1) + 15
		if(counter && speed > normal)
			distance += (speed * speed - normal * normal) / (2 * counter)
		body = cruise_body_ahead(motion.velocity_x * distance / speed, motion.velocity_y * distance / speed)
	else
		body = cruise_body_ahead()
	if(body)
		end_cruise("Опасный курс: [body]", timestamp = motion.last_update)

/// Sweep the actual path at cruise speed and retain earned impacts outside the zone.
/datum/overmap/navigation/space/proc/sweep_cruise_regions(x, y, speed, timestamp)
	if(cruise_phase == OVERMAP_CRUISE_ACTIVE)
		var/body = cruise_body_ahead(motion.sector_x - x, motion.sector_y - y, TRUE, x, y)
		if(body)
			end_cruise("Пересечение запретной зоны: [body]", timestamp = timestamp)
	if(speed <= flight_speed_limit())
		cruise_regions = null
		return
	for(var/datum/overmap/zone/zone as anything in zones)
		if(zone.kind != "asteroids" && zone.kind != "meteors")
			continue
		var/was_inside = LAZYACCESS(cruise_regions, zone)
		var/inside = (motion.sector_x - zone.sector_x) ** 2 + (motion.sector_y - zone.sector_y) ** 2 <= zone.radius ** 2
		if(!was_inside && zone.crosses(x, y, motion.sector_x, motion.sector_y))
			var/leaving_cruise = cruise_phase == OVERMAP_CRUISE_ACTIVE
			end_cruise("Опасная область: [zone.name]", timestamp = timestamp)
			// A crossing discovered during catch-up must still leave the crew the full warning.
			LAZYADD(cruise_impacts, list(list(max(timestamp, world.time) + OVERMAP_CRUISE_IMPACT_TIME, zone.kind, speed, zone.kind == "meteors" ? zone.direction : motion.heading)))
			if(!leaving_cruise)
				playsound(vessel, 'sound/machines/warning-buzzer.ogg', 45, FALSE, extrarange = radius, pressure_affected = FALSE)
		if(inside)
			LAZYSET(cruise_regions, zone, TRUE)
		else if(was_inside)
			LAZYREMOVE(cruise_regions, zone)

/// Resolve earned impacts using the existing hull-damage mechanism.
/datum/overmap/navigation/space/proc/resolve_cruise_impacts()
	while(length(cruise_impacts))
		var/list/impact = cruise_impacts[1]
		if(impact[1] > world.time)
			return
		cruise_impacts.Cut(1, 2)
		INVOKE_ASYNC(src, PROC_REF(cruise_impact), impact[2], impact[3], impact[4])

/// Apply thermal limits to the hottest working installation, ignoring stopped or starved sources.
/datum/overmap/navigation/space/proc/cruise_core()
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/hottest
	var/has_multiple_cores = length(vessel.fusion_cores) > 1
	for(var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/core as anything in vessel.fusion_cores)
		if(!core.active || core.tripped || !core.is_operational || core.panel_open)
			continue
		if(has_multiple_cores && core.thrust_block_reason())
			continue
		if(!hottest || core.heat / core.warning_heat > hottest.heat / hottest.warning_heat)
			hottest = core
	return hottest

/// Both helm and reactor monitor see the same deadlines and hardware state.
/datum/overmap/navigation/space/proc/cruise_data()
	var/list/impact = length(cruise_impacts) ? cruise_impacts[1] : null
	var/obj/machinery/overmap_cruise_controller/controller = vessel.cruise_controller_ref?.resolve()
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/core = cruise_core()
	var/phase_time = cruise_phase == OVERMAP_CRUISE_PREPARING ? OVERMAP_CRUISE_PREP_TIME : OVERMAP_CRUISE_BOOT_TIME
	if(cruise_phase == OVERMAP_CRUISE_ACTIVE)
		phase_time = OVERMAP_CRUISE_RUN_TIME
	var/progress = cruise_deadline ? clamp(1 - (cruise_deadline - world.time) / phase_time, 0, 1) : 0
	if(cruise_phase == OVERMAP_CRUISE_REBOOT)
		progress = (cruise_reboot_stage + progress) / OVERMAP_CRUISE_WEAPONS
	return list(
		"phase" = cruise_phase,
		"reason" = cruise_reason,
		"blocked" = cruise_phase ? null : cruise_block_reason(),
		"phase_seconds" = max(0, (cruise_deadline - world.time) / (1 SECONDS)),
		"progress" = progress,
		"reboot" = cruise_reboot_stage,
		"no_brake" = cruise_phase == OVERMAP_CRUISE_BRAKING && !brake_decelerating,
		"controller_ready" = !!controller?.ready(src),
		"safeties" = !!controller?.safeties,
		"critical_heat" = !!core && core.heat >= core.warning_heat,
		"impact" = impact ? impact[2] : null,
		"impact_seconds" = impact ? max(0, ceil((impact[1] - world.time) / (1 SECONDS))) : null,
	)

/obj/machinery/overmap_cruise_controller
	name = "контроллер крейсерской тяги"
	desc = "Настенная инженерная панель синхронизации маршевых двигателей. Предохранители ограничивают допуск по температуре ядра."
	icon = 'modular_bandastation/overmap/icons/cruise_controller.dmi'
	icon_state = "cruise_controller_off"
	layer = ABOVE_WINDOW_LAYER
	density = FALSE
	anchored = TRUE
	integrity_failure = 0.5
	circuit = /obj/item/circuitboard/machine/overmap_cruise_controller
	use_power = IDLE_POWER_USE
	power_channel = AREA_USAGE_ENVIRON
	idle_power_usage = BASE_MACHINE_IDLE_CONSUMPTION
	processing_flags = NONE
	/// The current hull, updated when this panel is moved or rebuilt.
	var/datum/weakref/vessel_ref
	/// Temperature limits on the cruise sequence, separate from reactor protection.
	var/safeties = TRUE

MAPPING_DIRECTIONAL_HELPERS(/obj/machinery/overmap_cruise_controller, APC_PIXEL_OFFSET)

/obj/machinery/overmap_cruise_controller/Initialize(mapload)
	. = ..()
	if(mapload)
		setDir(dir)
		find_and_mount_on_atom()

/obj/machinery/overmap_cruise_controller/post_machine_initialize()
	. = ..()
	connect_to_shuttle(FALSE, SSshuttle.get_containing_shuttle(src))

/obj/machinery/overmap_cruise_controller/on_construction(mob/user)
	. = ..()
	setDir(user.dir)
	find_and_mount_on_atom()

/obj/machinery/overmap_cruise_controller/setDir(newdir)
	. = ..()
	var/list/offset = dir2offset(dir)
	pixel_x = APC_PIXEL_OFFSET * offset[1]
	pixel_y = APC_PIXEL_OFFSET * offset[2]

/obj/machinery/overmap_cruise_controller/update_icon_state()
	. = ..()
	icon_state = is_operational && !panel_open ? "cruise_controller" : "cruise_controller_off"

/obj/machinery/overmap_cruise_controller/get_turfs_to_mount_on()
	return list(get_step(src, dir))

/obj/machinery/overmap_cruise_controller/connect_to_shuttle(mapload, obj/docking_port/mobile/port, obj/docking_port/stationary/dock)
	. = ..()
	var/obj/docking_port/mobile/overmap_ship/previous = vessel_ref?.resolve()
	if(previous && previous.cruise_controller_ref == weak_reference)
		if(previous == port && previous.shuttle_areas[get_area(src)])
			return
		previous.cruise_controller_ref = null
	vessel_ref = null
	var/obj/docking_port/mobile/overmap_ship/ship = port
	if(istype(ship) && ship.is_in_shuttle_bounds(src) && ship.shuttle_areas[get_area(src)] && !ship.cruise_controller_ref?.resolve())
		vessel_ref = WEAKREF(ship)
		ship.cruise_controller_ref = WEAKREF(src)

/obj/machinery/overmap_cruise_controller/Moved(atom/old_loc, movement_dir, forced, list/old_locs, momentum_change = TRUE)
	. = ..()
	if(momentum_change && old_loc != loc && !QDELETED(src))
		connect_to_shuttle(FALSE, isturf(loc) ? SSshuttle.get_containing_shuttle(src) : null)

/obj/machinery/overmap_cruise_controller/Destroy()
	connect_to_shuttle(FALSE, null)
	return ..()

/obj/machinery/overmap_cruise_controller/screwdriver_act(mob/living/user, obj/item/tool)
	return default_deconstruction_screwdriver(user, tool)

/obj/machinery/overmap_cruise_controller/crowbar_act(mob/living/user, obj/item/tool)
	return default_deconstruction_crowbar(user, tool)

/obj/machinery/overmap_cruise_controller/atom_fix()
	. = ..()
	if(machine_stat & BROKEN)
		set_machine_stat(machine_stat & ~BROKEN)
		power_change()

/obj/machinery/overmap_cruise_controller/welder_act(mob/living/user, obj/item/tool)
	if(get_integrity() >= max_integrity)
		return NONE
	if(tool.use_tool(src, user, 3 SECONDS, amount = 1, volume = 40) && !QDELETED(src) && IsReachableBy(user))
		repair_damage(max_integrity)
	return ITEM_INTERACT_SUCCESS

/obj/machinery/overmap_cruise_controller/interact(mob/user)
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	var/datum/overmap/navigation/space/navigation = ship?.get_navigation()
	if(!navigation || !ready(navigation) || !can_interact(user))
		return
	var/static/list/phase_labels = list("Синхронизация двигателей", "Крейсерский ход", "Принудительное торможение", "Перезагрузка систем")
	var/report = navigation.cruise_phase ? phase_labels[navigation.cruise_phase] : (navigation.cruise_block_reason() || "Готов к синхронизации")
	if(navigation.cruise_reason)
		report += "\n[navigation.cruise_reason]"
	var/answer = tgui_alert(user, report, name, list(safeties ? "Отключить предохранители" : "Включить предохранители", "Закрыть"))
	if(QDELETED(src) || QDELETED(user) || !IsReachableBy(user) || !can_interact(user) || !ready(navigation))
		return
	if(answer == (safeties ? "Отключить предохранители" : "Включить предохранители"))
		navigation.advance()
		safeties = !safeties
		log_game("[key_name(user)] set [name] safeties to [safeties] at [AREACOORD(src)].")

/// A detached machine or disconnected panel cannot maintain propulsion.
/obj/machinery/overmap_cruise_controller/proc/ready(datum/overmap/navigation/space/navigation)
	return !QDELETED(src) && !QDELETED(navigation) && is_operational && anchored && !panel_open \
		&& vessel_ref?.resolve() == navigation.vessel

/obj/item/circuitboard/machine/overmap_cruise_controller
	name = /obj/machinery/overmap_cruise_controller::name
	greyscale_colors = CIRCUIT_COLOR_ENGINEERING
	build_path = /obj/machinery/overmap_cruise_controller
	req_components = list(/datum/stock_part/capacitor = 2, /datum/stock_part/matter_bin = 1)

/obj/item/circuitboard/machine/overmap_cruise_controller/completion_requirements(obj/structure/frame/install_frame, mob/living/user)
	if(!iswallturf(get_step(install_frame, user.dir)))
		balloon_alert(user, "повернитесь к соседней стене")
		return FALSE
	return ..()

/datum/design/board/overmap_cruise_controller
	parent_type = /datum/design/board/stationtrauma_engine
	name = /obj/machinery/overmap_cruise_controller::name
	desc = /obj/machinery/overmap_cruise_controller::desc
	build_path = /obj/item/circuitboard/machine/overmap_cruise_controller

#undef OVERMAP_CRUISE_PREP_TIME
#undef OVERMAP_CRUISE_RUN_TIME
#undef OVERMAP_CRUISE_BRAKE_GRACE
#undef OVERMAP_CRUISE_BOOT_TIME
#undef OVERMAP_CRUISE_IMPACT_TIME
#undef OVERMAP_CRUISE_CLEARANCE
#undef OVERMAP_CRUISE_TRIP_MARGIN
