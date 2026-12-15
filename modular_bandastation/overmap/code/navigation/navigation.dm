/// Time for a held manual axis to reach its requested thrust.
#define OVERMAP_MANUAL_THRUST_RAMP (1 SECONDS)
/// Ignore residual lateral drift below this speed to avoid idle correction burns.
#define OVERMAP_ASSIST_DRIFT_EPSILON 0.01

/** Vacuum propulsion and physical vessel navigation. */
/datum/overmap/navigation/space
	throttle = 0
	/// Physical hull controlled by this navigation instance or console.
	var/obj/docking_port/mobile/overmap_ship/vessel
	/// Flight-level space area with a stationary parallax background.
	/// Last star scroll sent to the viewing areas.
	var/published_parallax_direction = NONE
	/// Shared parallax pose while the hull sees free space.
	var/datum/overmap/flight_parallax/flight_parallax
	var/area/space/overmap_flight/exterior
	/// Physical seam used for traversal between hull and destination; its gates show the far side.
	var/datum/overmap/map_connection/connection
	/// Currently connected destination; null in free flight.
	var/datum/overmap/site/space/docked
	/// Manual lateral thrust order, retained until release or an explicit propulsion command.
	var/maneuver_direction = NONE
	/// Manual yaw order: 1 clockwise (E), -1 counter-clockwise (Q), 0 none.
	var/yaw_order = 0
	/// The UI and mob that own the current held controls.
	var/datum/weakref/manual_ui
	var/datum/weakref/manual_pilot
	/// Last simulation time at which the held controls can apply thrust.
	var/manual_until = 0
	/// Start times for the pilot's current longitudinal, lateral and yaw orders.
	var/manual_forward_at = 0
	var/manual_side_at = 0
	var/manual_yaw_at = 0
	/// Last signed thrust limits and their numeric inputs. Never retain APCs or nozzles.
	VAR_PRIVATE/list/cached_authority
	/// Last applied acceleration on each hull axis, as a signed percentage of its rating.
	var/forward_thrust = 0
	var/lateral_thrust = 0
	/// Emergency braking excludes the main engine, even when it is on.
	var/emergency_braking = FALSE
	/// Hold opposing RCS torque until the existing spin is cancelled.
	var/stabilizing = FALSE
	/// Assist the manual helm with yaw damping and powered course correction.
	var/flight_assist = FALSE
	/// Latest powered main-engine order from the brake or autopilot.
	var/automatic_throttle = 0
	/// Actual fraction of rated drive applied by the last physics step.
	var/applied_main_throttle = 0
	/// Converter-only hulls use the same pilot switch without needing a reactor.
	var/local_boost = FALSE
	/// Status of the last controlled braking interval.
	var/brake_decelerating = FALSE
	var/brake_partial = FALSE

/datum/overmap/navigation/space/New(obj/docking_port/mobile/overmap_ship/owner)
	vessel = owner
	observer = new /datum/overmap/observer/ship(src)
	var/datum/overmap/ship/ship = owner.get_overmap_ship()
	motion = ship.motion
	quiet_running = ship.quiet_running
	signature = ship.signature
	radius = max(12, sqrt(owner.width ** 2 + owner.height ** 2) / 2)
	preparing = TRUE
	connection = new(owner, 1, WEST)
	prepare_flight_berth()
	signature.sample(src)
	return ..()

/datum/overmap/navigation/space/Destroy()
	QDEL_NULL(flight_parallax)
	QDEL_NULL(cruise_start_sound)
	quiet_running = null
	signature = null
	clear_biosignature_course()
	chosen_pads = null
	berth_operation?.finish()
	QDEL_NULL(planet_ascent)
	QDEL_NULL(planet_hover)
	release_carrier_docks()
	if(docked?.berth_reservation?.ship == src)
		var/obj/docking_port/stationary/overmap_berth/standard/slot = docked.berth
		if(istype(slot) && !QDELETED(slot))
			slot.clear_berth()
		docked.berth_reservation?.release(src)
		if(docked.failed && sites[docked.id] != docked)
			qdel(docked)
	docking_request = null
	QDEL_NULL(boarding_attempt)
	QDEL_NULL(ship_docking)
	QDEL_NULL(interior_audio)
	QDEL_NULL(engine_sound)
	cancel_station_docking()
	clear_construction_site()
	cancel_jump()
	clear_encounters()
	cruise_regions = cruise_bodies = cruise_impacts = cruise_echoes = null
	zones = null
	for(var/id in sites)
		var/datum/overmap/site/space/site = sites[id]
		if(site.berth_reservation?.ship == src)
			if(istype(site.berth, /obj/docking_port/stationary/overmap_berth/standard))
				var/obj/docking_port/stationary/overmap_berth/standard/slot = site.berth
				slot.clear_berth()
			site.berth_reservation?.release(src)
	QDEL_NULL(connection)
	if(flight_berth)
		qdel(flight_berth, force = TRUE)
		flight_berth = null
	var/datum/overmap/ship/ship = vessel?.overmap_ship
	if(vessel)
		motion = null
	if(ship?.navigation == src)
		ship.navigation = null
		qdel(ship)
	vessel = null
	exterior = null
	docked = null
	console_snapshot = null
	return ..()

/datum/overmap/navigation/space/step_in_sector(datum/overmap/sector/chart, timestamp, list/effects)
	if(carrier_host())
		release_manual_helm()
		return
	var/datum/overmap/ship_docking/boarding/pair = ship_docking
	if(istype(pair))
		release_manual_helm()
		if(pair.first == src)
			chart.drift_pair(pair, timestamp, effects)
		return
	if(ship_docking && !helm_engaged)
		release_manual_helm()
		chart.start_motion_interval(src, timestamp)
		return
	var/datum/overmap/site/space/target = sites[selected_site_id]
	if(selected_site_id && (QDELETED(target) || (target.host && !knows_site(target))))
		clear_biosignature_course()
		selected_site_id = null
		prepared_site = null
		cancel_station_docking()
		if(autopilot.is_active() || !QDELETED(target))
			clear_flight_order(QDELETED(target) ? "Точка назначения недоступна" : "Контакт с носителем потерян")
	if(motion_is_held())
		release_manual_helm()
		chart.start_motion_interval(src, timestamp)
		return
	if(cruise_phase)
		update_cruise(timestamp)
	var/step_end = timestamp
	if(manual_ui)
		var/datum/tgui/owner = manual_ui.resolve()
		if(!manual_helm_available() || !manual_pilot_can_fly(owner) || owner.user != manual_pilot?.resolve())
			release_manual_helm()
		else if(motion.last_update >= manual_until)
			release_manual_helm()
		else
			step_end = min(timestamp, manual_until)
	// Expiry can split the path into a powered segment and a drift. Sweep both in order.
	while(TRUE)
		if(cruise_phase >= OVERMAP_CRUISE_ACTIVE)
			var/previous_x = motion.sector_x
			var/previous_y = motion.sector_y
			var/previous_speed = motion.speed
			. = ..(chart, step_end, effects)
			sweep_cruise_regions(previous_x, previous_y, max(previous_speed, motion.speed), step_end)
		else
			. = ..(chart, step_end, effects)
		if(manual_ui && step_end >= manual_until)
			release_manual_helm()
		if(step_end >= timestamp)
			break
		step_end = timestamp
	if(manual_ui && yaw_order)
		helm_engaged = TRUE

/// Native berths and the hyperspace tunnel own their hulls' position until released.
/datum/overmap/navigation/space/proc/motion_is_held()
	return docked || relocating || (berth_operation && !berth_operation.departing) || jump?.phase >= HYPERSPACE_LAUNCH

/datum/overmap/navigation/space/sync_passengers()
	if(length(carrier_docks) && !carrier_host())
		sync_carrier(update_displays = FALSE)

/datum/overmap/navigation/space/motion_published()
	var/pose_changed = flight_parallax && (flight_parallax.rotation != dir2angle(vessel.preferred_direction) - motion.heading \
		|| flight_parallax.x != motion.sector_x - flight_parallax.origin_x || flight_parallax.y != motion.sector_y - flight_parallax.origin_y)
	if(carrier_host() || pose_changed)
		update_parallax()
	else
		..()
	boarding_attempt?.check_approach()

/datum/overmap/navigation/space/update_instruments(seconds_per_tick)
	if(QDELETED(vessel))
		return
	// Input can advance the sector between processing ticks. Keep those partial steps out of the client animation.
	flight_parallax?.publish(motion, dir2angle(vessel.preferred_direction), cruise_phase == OVERMAP_CRUISE_ACTIVE || cruise_phase == OVERMAP_CRUISE_BRAKING, applied_main_throttle > 0 && boost_thrust_available())
	if(quiet_running.phase)
		quiet_running.process_quiet_running()
	if(!carrier_host())
		process_encounters()
	if(length(cruise_impacts))
		resolve_cruise_impacts()
	refresh_engine_audio(seconds_per_tick)
	observer.update_active_radar_sound()
	if(!preparing && !relocating && world.time >= observer.next_listen)
		listen()

/** Passive ship observations within sensor range, refreshed every two seconds. */
/datum/overmap/navigation/space/proc/listen()
	observer.next_listen = world.time + OVERMAP_RADAR_REFRESH
	update_stealth_field()
	signature.sample(src)
	if(radar_online())
		var/reach = passive_radar_range()
		var/found = observer.observe_ships(reach, passive = TRUE)
		found += observer.observe_radar_sites(reach)
		found += observe_biosignatures(reach / 2, "passive")
		observer.announce_new_radar_contacts(found)
		if(observer.active_radar_enabled)
			scan_sector()
	observer.prune_radar_contacts()
	update_radar_lock()
	observer.prune_radar_emissions()
	invalidate_console_snapshot()

/datum/overmap/navigation/space/is_operational()
	return !QDELETED(vessel)

/** Available fraction of the native engine registry's nominal power. */
/datum/overmap/navigation/space/proc/engine_fraction(regulated = TRUE)
	return clamp(vessel.delivered_engine_power(regulated) / max(1, vessel.initial_engine_power), 0, 1)

/** Engine power actually delivered per hull tile: the heavier the hull, the weaker the same engines. */
/datum/overmap/navigation/space/proc/thrust_ratio()
	return vessel.delivered_engine_power(boost = boost_thrust_available()) / max(1, vessel.hull_mass)

/** Legacy autopilot speed order grows with the square root of the delivered thrust ratio. */
/datum/overmap/navigation/space/proc/max_speed()
	return OVERMAP_SPACE_REFERENCE_SPEED * sqrt(thrust_ratio() / OVERMAP_SPACE_REFERENCE_THRUST)

/datum/overmap/navigation/space/turn_rate()
	var/normal = OVERMAP_NAV_TURN_RATE * clamp(sqrt(OVERMAP_SPACE_REFERENCE_MASS / max(1, vessel.hull_mass)), 0.5, 2)
	return cruise_phase == OVERMAP_CRUISE_ACTIVE ? normal * 0.25 : normal

/datum/overmap/navigation/space/propulsion_available()
	return !preparing && !ship_docking && vessel.engines_running && engine_fraction() > 0

/datum/overmap/navigation/space/autopilot_is_steering()
	return !berth_operation?.departing && ..()

/datum/overmap/navigation/space/get_target_speed()
	var/demand = berth_operation?.departing ? commanded_thrust() : (autopilot.is_active() ? 1 : throttle / 100)
	if(quiet_running.phase)
		var/limit = quiet_running.quiet_throttle_limit() / 100
		demand = clamp(demand, -limit, limit)
	return vessel.engines_running ? max_speed() * demand : 0

/// Available full-thrust acceleration follows the measured hull mass and delivered engine power.
/datum/overmap/navigation/space/proc/drive_acceleration(engine_power)
	var/acceleration_scale = OVERMAP_SPACE_REFERENCE_SPEED / (15 * OVERMAP_SPACE_REFERENCE_THRUST)
	var/mass = max(1, vessel.hull_mass)
	var/nominal_acceleration = acceleration_scale * vessel.initial_engine_power / mass
	// Calibrate the installed drive at its nominal rating so boost and brownout still change acceleration.
	return acceleration_scale * engine_power / mass / max(1, nominal_acceleration)

/// Acceleration available from the main drive at this moment.
/datum/overmap/navigation/space/proc/get_drive_acceleration()
	return vessel.engines_running ? drive_acceleration(vessel.delivered_engine_power(boost = boost_thrust_available())) : 0

/datum/overmap/navigation/space/get_braking_acceleration()
	if(!motion.speed)
		return 0
	var/limit = quiet_running.quiet_throttle_limit() / 100
	var/seconds = OVERMAP_MOTION_STEP / (1 SECONDS)
	var/list/authority = thruster_authority(seconds, limit)
	return braking_acceleration_from(authority, get_drive_acceleration() * limit)

/// Project the available, funded control authority against the actual velocity.
/datum/overmap/navigation/space/proc/braking_acceleration_from(list/authority, drive)
	var/heading = motion.heading
	var/forward = -(motion.velocity_x * sin(heading) + motion.velocity_y * cos(heading)) / motion.speed
	var/right = -(motion.velocity_x * cos(heading) - motion.velocity_y * sin(heading)) / motion.speed
	var/main = emergency_braking ? 0 : drive
	var/along = forward < 0 ? authority["reverse"] : main + authority["forward"]
	var/across = right < 0 ? authority["left"] : authority["right"]
	var/acceleration = INFINITY
	if(abs(forward) > 0.00001)
		acceleration = min(acceleration, along / abs(forward))
	if(abs(right) > 0.00001)
		acceleration = min(acceleration, across / abs(right))
	return acceleration

/** Use measured counterthrust for straight flight and simulate a rotating stop in sector intervals. */
/datum/overmap/navigation/space/get_braking_distance()
	if(!motion.speed)
		return null
	if(cruise_phase == OVERMAP_CRUISE_ACTIVE || cruise_phase == OVERMAP_CRUISE_BRAKING)
		var/acceleration = get_braking_acceleration()
		var/normal = flight_speed_limit()
		return acceleration ? max(0, motion.speed ** 2 - normal ** 2) / (2 * acceleration) : null
	if(!motion.angular_velocity && !yaw_order)
		var/acceleration = get_braking_acceleration()
		return acceleration ? motion.speed ** 2 / (2 * acceleration) : null
	var/vx = motion.velocity_x
	var/vy = motion.velocity_y
	var/heading = motion.heading
	var/omega = motion.angular_velocity
	var/seconds = OVERMAP_MOTION_STEP / (1 SECONDS)
	var/drive = get_drive_acceleration()
	var/limit = quiet_running.quiet_throttle_limit() / 100
	var/list/authority = thruster_authority(seconds, limit)
	if(!drive && !authority["forward"] && !authority["reverse"] && !authority["left"] && !authority["right"])
		return null
	var/list/inputs = forecast_inputs(authority, drive)
	if(brake_inputs ~= inputs)
		return brake_distance
	brake_inputs = inputs
	brake_distance = null
	var/distance = 0
	for(var/interval in 1 to 60 SECONDS / OVERMAP_MOTION_STEP)
		var/list/step = controlled_step(seconds, vx, vy, heading, omega, 0, drive, limit, authority, apply_thrust = FALSE, follow_route = FALSE)
		distance += sqrt(step[1] ** 2 + step[2] ** 2)
		if(!step[3] && !step[4])
			brake_distance = distance
			return distance
		if(step[3] ** 2 + step[4] ** 2 >= vx ** 2 + vy ** 2 && (!step[6] || vx != step[3] || vy != step[4]))
			return null
		vx = step[3]
		vy = step[4]
		heading = step[5]
		omega = step[6]
	return null

/datum/overmap/navigation/space/propulsion_step(seconds, datum/overmap/site/route_site)
	var/available = 0
	forward_thrust = 0
	lateral_thrust = 0
	automatic_throttle = 0
	applied_main_throttle = 0
	var/limit = quiet_running.quiet_throttle_limit() / 100
	var/list/authority
	var/list/rcs
	var/assist = FALSE
	var/drive = helm_engaged ? get_drive_acceleration() : 0
	var/boosted = helm_engaged && boost_thrust_available()
	if(cruise_phase == OVERMAP_CRUISE_ACTIVE)
		authority = thruster_authority(seconds, limit)
		check_cruise_approach(seconds, drive, authority)
	if(cruise_phase == OVERMAP_CRUISE_ACTIVE)
		assist = TRUE
	else if(autopilot_is_steering() || (braking && !berth_operation?.departing))
		authority ||= thruster_authority(seconds, limit)
		if(autopilot.is_active() && !can_steer_route(authority))
			request_brake()
			status = "Автопилот: потеря маневровой тяги"
		else if(route_site)
			// Guidance assumes a full braking interval even on a fractional final step.
			available = flight_speed_order(route_site, seconds == OVERMAP_MOTION_STEP / (1 SECONDS) ? authority["reverse"] : null)
	else if(flight_assist_needs_thrust())
		assist = TRUE
		authority = thruster_authority(seconds, limit)
	var/speed_limit = helm_engaged ? flight_speed_limit(boosted, cruise_phase == OVERMAP_CRUISE_ACTIVE) : 0
	if(!authority && !flight_assist_active())
		rcs = ordered_rcs(seconds, apply_thrust = TRUE, speed_limit = speed_limit)
	. = flight_step(seconds, motion.velocity_x, motion.velocity_y, motion.heading, motion.angular_velocity, available, drive, rcs, authority, apply_thrust = TRUE, assist = assist, speed_limit = speed_limit, boosted = boosted)
	if(stabilizing && !assist)
		var/spin = motion.angular_velocity
		var/next_spin = .[6]
		// Remove rounding residue only after a funded impulse reduces spin.
		if(abs(next_spin) < 0.00001 && abs(next_spin) < abs(spin))
			next_spin = .[6] = 0
		if(!next_spin || abs(next_spin) >= abs(spin))
			stabilizing = FALSE
			helm_engaged = braking || throttle || maneuver_direction || yaw_order
			if(!braking)
				status = next_spin ? "Дрейф: не хватает встречного момента" : "Вращение остановлено"
	return .

/// Route pilots, docking operations and jumps own their own flight orders.
/datum/overmap/navigation/space/proc/flight_assist_active()
	return cruise_phase == OVERMAP_CRUISE_ACTIVE || cruise_phase == OVERMAP_CRUISE_BRAKING || (flight_assist && !autopilot.is_active() && manual_helm_available())

/// The overdriven core supplies extra force during manual forward input.
/datum/overmap/navigation/space/proc/boost_thrust_available()
	if(!manual_forward_order())
		return FALSE
	return length(vessel.fusion_cores) ? vessel.fusion_overdrive(loaded_only = TRUE) : local_boost

/// Powered firing order eligible for boost, independent of reactor output.
/datum/overmap/navigation/space/proc/manual_forward_order()
	return throttle > 0 && helm_engaged && !cruise_phase && !braking && !autopilot.is_active() && !berth_operation

/// Switch the installed drive, using a reactor's protections when one is installed.
/datum/overmap/navigation/space/proc/toggle_boost()
	if(length(vessel.fusion_cores))
		var/enabled = !vessel.fusion_overdrive()
		var/changed = FALSE
		for(var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/core as anything in vessel.fusion_cores)
			if(core.overdrive != enabled)
				changed = core.toggle_overdrive() || changed
		return changed
	if(!local_boost && (!vessel.engines_running || !vessel.initial_engine_power || quiet_running.phase || cruise_phase))
		return FALSE
	advance()
	local_boost = !local_boost
	if(local_boost)
		var/obj/machinery/computer/overmap_stealth/cloak = stealth_equipment(requested_only = TRUE)
		cloak?.disable_cloak()
	return TRUE

/// A settled drift requires no RCS sample or power.
/datum/overmap/navigation/space/proc/flight_assist_needs_thrust()
	if(!flight_assist_active())
		return FALSE
	if(yaw_order || maneuver_direction || motion.angular_velocity || (manual_ui && throttle < 0 && motion.speed))
		return TRUE
	var/nose_x = sin(motion.heading)
	var/nose_y = cos(motion.heading)
	return abs(motion.velocity_x * nose_y - motion.velocity_y * nose_x) > OVERMAP_ASSIST_DRIFT_EPSILON || motion.velocity_x * nose_x + motion.velocity_y * nose_y < -OVERMAP_ASSIST_DRIFT_EPSILON

/// Calculate RCS output in hull coordinates, which remain fixed as the virtual heading changes.
/datum/overmap/navigation/space/proc/ordered_rcs(seconds, apply_thrust = FALSE, speed_limit = 0)
	if(!helm_engaged)
		return null
	var/translation = !braking && !autopilot.is_active()
	var/limit = quiet_running.quiet_throttle_limit() / 100
	var/side = translation ? (!!(maneuver_direction & EAST) - !!(maneuver_direction & WEST)) * limit : 0
	var/retro = translation ? clamp(throttle / 100, -limit, 0) : 0
	var/spin = stabilizing ? motion.angular_velocity : 0
	var/step_seconds = apply_thrust ? seconds : 0
	side *= held_thrust_fraction(manual_side_at, step_seconds)
	retro *= held_thrust_fraction(manual_forward_at, step_seconds)
	var/yaw = autopilot.is_active() ? 0 : (stabilizing ? -sign(spin) : yaw_order * held_thrust_fraction(manual_yaw_at, step_seconds)) * limit
	if(speed_limit && (side || retro))
		var/nose_x = sin(motion.heading)
		var/nose_y = cos(motion.heading)
		side *= overmap_speed_thrust(motion.velocity_x, motion.velocity_y, sign(side) * nose_y, -sign(side) * nose_x, speed_limit)
		retro *= overmap_speed_thrust(motion.velocity_x, motion.velocity_y, -nose_x, -nose_y, speed_limit)
	return (side || retro || yaw) ? rcs_motion(side, yaw, 0, retro, seconds, apply_thrust, apply_thrust ? spin : 0) : null

/// Translate the current helm order into acceleration for both the sector and chart.
/datum/overmap/navigation/space/proc/flight_step(seconds, vx, vy, heading, omega, available, drive_acceleration, list/rcs, list/authority, apply_thrust = FALSE, assist = FALSE, speed_limit = 0, boosted = FALSE)
	var/limit = quiet_running.quiet_throttle_limit() / 100
	if(assist)
		return controlled_step(seconds, vx, vy, heading, omega, 0, drive_acceleration, limit, authority, apply_thrust, assist = TRUE, speed_limit = speed_limit, boosted = boosted)
	if(!helm_engaged)
		return overmap_motion_step(seconds, vx, vy, heading, omega)

	var/forward = berth_operation?.departing ? commanded_thrust() : clamp(throttle / 100, -limit, limit)
	if(authority)
		return controlled_step(seconds, vx, vy, heading, omega, available, drive_acceleration, limit, authority, apply_thrust, speed_limit = speed_limit)
	var/fraction = !apply_thrust && stabilizing ? counterspin_fraction(omega, (rcs?[3] || 0) * seconds) : 1
	var/alpha = limited_yaw_acceleration(omega, (rcs?[3] || 0) * fraction, seconds)
	var/heading_mid = WRAP(heading + omega * seconds / 2 + alpha * seconds ** 2 / 8, 0, 360)
	var/forward_x = sin(heading_mid)
	var/forward_y = cos(heading_mid)
	var/local_forward = rcs ? rcs[2] * fraction : 0
	var/local_right = rcs ? rcs[1] * fraction : 0
	var/ax = local_forward * forward_x + local_right * forward_y
	var/ay = local_forward * forward_y - local_right * forward_x
	var/main = max(0, forward) * held_thrust_fraction(manual_forward_at, apply_thrust ? seconds : 0) * drive_acceleration
	if(main && !berth_operation)
		main *= overmap_speed_thrust(vx, vy, forward_x, forward_y, speed_limit, main * seconds)
	ax += main * forward_x
	ay += main * forward_y
	local_forward += main
	if(apply_thrust)
		applied_main_throttle = main ? main / drive_acceleration : 0
		if(local_forward || local_right)
			publish_thrust(local_forward, local_right)
		engine_sound?.set_manual_burn(manual_ui && main > 0)
	return overmap_motion_step(seconds, vx, vy, heading, omega, ax, ay, alpha)

/// Fraction of the available impulse that cancels spin without reversing it.
/datum/overmap/navigation/space/proc/counterspin_fraction(omega, impulse)
	if(!omega)
		return 0
	return omega * impulse < 0 ? min(1, abs(omega / impulse)) : 1

/// Limit further spin from powered yaw while preserving angular momentum in a drift.
/datum/overmap/navigation/space/proc/limited_yaw_acceleration(omega, acceleration, seconds)
	if(!acceleration)
		return 0
	var/limit = turn_rate()
	var/next_omega = clamp(omega + acceleration * seconds, min(-limit, omega), max(limit, omega))
	return (next_omega - omega) / seconds

/// Sample the signed translation and yaw limits for a powered interval, without spending energy.
/datum/overmap/navigation/space/proc/thruster_authority(seconds, limit)
	var/list/sample = sample_thrusters(seconds)
	var/list/key = thruster_sample_key(sample)
	key += seconds
	key += limit
	if(cached_authority && (cached_authority["sample_key"] ~= key))
		var/list/reused = cached_authority.Copy()
		reused["sample"] = sample
		return reused
	var/list/forward = rcs_motion(0, 0, 0, limit, seconds, sample = sample)
	var/list/reverse = rcs_motion(0, 0, 0, -limit, seconds, sample = sample)
	var/list/right = rcs_motion(limit, 0, 0, 0, seconds, sample = sample)
	var/list/left = rcs_motion(-limit, 0, 0, 0, seconds, sample = sample)
	var/list/clockwise = rcs_motion(0, limit, 0, 0, seconds, sample = sample)
	var/list/counterclockwise = rcs_motion(0, -limit, 0, 0, seconds, sample = sample)
	cached_authority = list(
		"sample_key" = key,
		"forward" = max(0, forward[2]), "reverse" = max(0, -reverse[2]),
		"right" = max(0, right[1]), "left" = max(0, -left[1]),
		"clockwise" = max(0, clockwise[3]), "counterclockwise" = max(0, -counterclockwise[3]),
		"forward_nominal" = forward[4] ? max(0, forward[2]) / forward[4] : 0,
		"reverse_nominal" = reverse[4] ? max(0, -reverse[2]) / reverse[4] : 0,
		"right_nominal" = right[4] ? max(0, right[1]) / right[4] : 0,
		"left_nominal" = left[4] ? max(0, -left[1]) / left[4] : 0,
		"clockwise_nominal" = clockwise[4] ? max(0, clockwise[3]) / clockwise[4] : 0,
		"counterclockwise_nominal" = counterclockwise[4] ? max(0, -counterclockwise[3]) / counterclockwise[4] : 0,
	)
	var/list/result = cached_authority.Copy()
	result["sample"] = sample
	return result

/// Routes require the ability to yaw in both directions and brake straight ahead.
/datum/overmap/navigation/space/proc/can_steer_route(list/authority)
	return authority["reverse"] > 0 && authority["left"] > 0 && authority["right"] > 0 && authority["clockwise"] > 0 && authority["counterclockwise"] > 0

/datum/overmap/navigation/space/can_follow_route()
	return ..() && !cruise_phase && !relocating && !berth_operation && !current_jump() && can_steer_route(thruster_authority(OVERMAP_MOTION_STEP / (1 SECONDS), quiet_running.quiet_throttle_limit() / 100))

/// Slow the spin early enough to meet the ordered heading using the weaker yaw direction.
/datum/overmap/navigation/space/proc/autopilot_yaw(seconds, heading, omega, list/authority, limit, target_heading = requested_heading)
	var/error = WRAP(target_heading - heading + 180, 0, 360) - 180
	var/turn_acceleration = min(authority["clockwise"], authority["counterclockwise"])
	var/half_step = turn_acceleration * seconds / 2
	var/target_omega = sign(error) * min(turn_rate(), sqrt(2 * turn_acceleration * abs(error) + half_step ** 2) - half_step)
	var/change = target_omega - omega
	var/available = change > 0 ? authority["clockwise"] : authority["counterclockwise"]
	var/nominal = change > 0 ? authority["clockwise_nominal"] : authority["counterclockwise_nominal"]
	return nominal ? limit * clamp(change / seconds, -available, available) / nominal : 0

/// Resolve the requested velocity change into the available forces, leaving unavailable components as drift.
/datum/overmap/navigation/space/proc/controlled_step(seconds, vx, vy, heading, omega, target_speed, drive_acceleration, limit, list/authority, apply_thrust, follow_route = TRUE, assist = FALSE, speed_limit = 0, boosted = FALSE)
	var/cruising = assist && cruise_phase == OVERMAP_CRUISE_ACTIVE
	var/cruise_brake = !assist && cruise_phase == OVERMAP_CRUISE_BRAKING
	var/automatic = !assist && follow_route && autopilot.is_active()
	var/damping = stabilizing && !automatic
	var/yaw = automatic ? autopilot_yaw(seconds, heading, omega, authority, limit) : (damping ? -sign(omega) : yaw_order * held_thrust_fraction(manual_yaw_at, apply_thrust ? seconds : 0)) * limit
	var/assist_brake = assist && !cruising && manual_ui && throttle < 0
	if(assist)
		var/side = !!(maneuver_direction & EAST) - !!(maneuver_direction & WEST)
		var/turn = clamp(yaw_order + side, -1, 1)
		var/step_seconds = apply_thrust ? seconds : 0
		damping = !turn
		if(turn)
			var/held_yaw = yaw_order * held_thrust_fraction(manual_yaw_at, step_seconds)
			var/held_side = side * held_thrust_fraction(manual_side_at, step_seconds)
			yaw = clamp(held_yaw + held_side, -1, 1) * limit
		else if(vx * sin(heading) + vy * cos(heading) < -OVERMAP_ASSIST_DRIFT_EPSILON)
			// A backwards drift cannot be turned into forward motion by lateral thrust alone.
			damping = FALSE
			yaw = autopilot_yaw(seconds, heading, omega, authority, limit, ATAN2(vy, vx))
		else
			yaw = -sign(omega) * limit
	// Reserve part of the lateral firing capacity for steering while damping translation.
	if(vx || vy)
		yaw = clamp(yaw, -limit / 2, limit / 2)
	var/yaw_cap = yaw < 0 ? authority["counterclockwise"] : authority["clockwise"]
	var/yaw_nominal = yaw < 0 ? authority["counterclockwise_nominal"] : authority["clockwise_nominal"]
	var/predicted_alpha = limit ? clamp(yaw * yaw_nominal / limit, -yaw_cap, yaw_cap) : 0
	if(damping)
		predicted_alpha *= counterspin_fraction(omega, predicted_alpha * seconds)
	predicted_alpha = limited_yaw_acceleration(omega, predicted_alpha, seconds)
	var/mid = heading + omega * seconds / 2 + predicted_alpha * seconds ** 2 / 8
	var/nose_x = sin(mid)
	var/nose_y = cos(mid)
	var/target_x = sin(requested_heading) * target_speed
	var/target_y = cos(requested_heading) * target_speed
	if(cruise_brake && (vx || vy))
		var/retain = min(1, (speed_limit || flight_speed_limit()) / sqrt(vx * vx + vy * vy))
		target_x = vx * retain
		target_y = vy * retain
	var/change_x = target_x - vx
	var/change_y = target_y - vy
	var/wanted_forward = (change_x * nose_x + change_y * nose_y) / seconds
	var/wanted_right = (change_x * nose_y - change_y * nose_x) / seconds
	if(assist && !assist_brake)
		wanted_forward = 0
		if(abs(wanted_right * seconds) <= OVERMAP_ASSIST_DRIFT_EPSILON)
			wanted_right = 0
	if(abs(wanted_forward) < 0.00001)
		wanted_forward = 0
	if(abs(wanted_right) < 0.00001)
		wanted_right = 0
	var/main_cap = assist || emergency_braking || wanted_forward <= 0 ? 0 : drive_acceleration * limit
	var/rcs_forward_cap = wanted_forward < 0 ? authority["reverse"] : authority["forward"]
	var/forward_cap = main_cap + rcs_forward_cap
	var/side_gain = assist && boosted ? 1.25 : 1
	var/rcs_right_cap = (wanted_right < 0 ? authority["left"] : authority["right"]) * side_gain
	var/side_limit = max(0, limit - abs(yaw))
	var/right_cap = limit ? rcs_right_cap * side_limit / limit : 0
	var/partial = (wanted_forward && !forward_cap) || (wanted_right && !right_cap)
	var/scale = 0
	if(forward_cap)
		scale = max(scale, abs(wanted_forward) / forward_cap)
	if(right_cap)
		scale = max(scale, abs(wanted_right) / right_cap)
	// With no yaw to sustain, stop firing as soon as the counter-impulse is complete.
	var/burn = seconds
	if(!automatic && !cruising && !omega && !yaw && scale > 0 && scale < 1 && (!assist || throttle <= 0))
		burn *= scale
	else
		scale = max(1, scale)
	var/forward = forward_cap ? wanted_forward / scale : 0
	var/right = right_cap ? wanted_right / scale : 0
	var/main = clamp(forward, 0, main_cap)
	var/drive_gain = cruising ? OVERMAP_CRUISE_THRUST_GAIN : 1
	var/forward_nominal = wanted_forward < 0 ? authority["reverse_nominal"] : authority["forward_nominal"]
	var/right_nominal = (wanted_right < 0 ? authority["left_nominal"] : authority["right_nominal"]) * side_gain
	var/rcs_forward = forward_nominal ? limit * (forward - main) / forward_nominal : 0
	var/rcs_right = right_nominal ? limit * right / right_nominal : 0
	// The limits were sampled synchronously for this order. Only the actual burn spends charge.
	var/list/sample = authority["sample"]
	var/list/actual = rcs_motion(rcs_right, yaw, 0, rcs_forward, burn, apply_thrust, damping ? omega : 0, sample, side_gain)
	var/local_right = actual[1]
	var/alpha = limited_yaw_acceleration(omega, actual[3], burn)
	var/actual_mid = heading + omega * burn / 2 + alpha * burn ** 2 / 8
	if(assist)
		var/demand = cruising ? limit : max(0, clamp(throttle / 100, -limit, limit)) * held_thrust_fraction(manual_forward_at, apply_thrust ? seconds : 0)
		main = demand * drive_acceleration * drive_gain
		if(main)
			main *= overmap_speed_thrust(vx, vy, sin(actual_mid), cos(actual_mid), speed_limit, main * seconds)
		if(apply_thrust)
			engine_sound?.set_manual_burn(manual_ui && !cruising && main > 0)
	else if(rcs_forward || rcs_right)
		main *= actual[4]
	var/local_forward = main + actual[2]
	var/ax = local_forward * sin(actual_mid) + local_right * cos(actual_mid)
	var/ay = local_forward * cos(actual_mid) - local_right * sin(actual_mid)
	var/list/step = overmap_motion_step(burn, vx, vy, heading, omega, ax, ay, alpha)
	if((!assist || assist_brake) && !partial && (ax || ay) && abs(step[3] - target_x) < 0.00001 && abs(step[4] - target_y) < 0.00001)
		step[3] = target_x
		step[4] = target_y
	if(burn < seconds)
		var/remainder = seconds - burn
		step[1] += step[3] * remainder
		step[2] += step[4] * remainder
		step[5] = WRAP(step[5] + step[6] * remainder, 0, 360)
	if(apply_thrust)
		var/burn_fraction = burn / seconds
		applied_main_throttle = main ? main * burn_fraction / (drive_acceleration * drive_gain) : 0
		automatic_throttle = !assist ? applied_main_throttle : 0
		brake_decelerating = step[3] ** 2 + step[4] ** 2 < vx ** 2 + vy ** 2
		// Inertial rotation may bring a working thruster into opposition on a later step.
		if(!brake_decelerating && step[6] && !ax && !ay)
			brake_decelerating = drive_acceleration || authority["forward"] || authority["reverse"] || authority["left"] || authority["right"]
		brake_partial = partial
		if(local_forward || local_right)
			publish_thrust(local_forward * burn_fraction, local_right * burn_fraction)
	return step

/// Counterthrust available when flying a leg nose first.
/datum/overmap/navigation/space/get_route_braking_acceleration()
	var/limit = quiet_running.quiet_throttle_limit() / 100
	var/list/reverse = rcs_motion(0, 0, 0, -limit, OVERMAP_MOTION_STEP / (1 SECONDS))
	return max(0, -reverse[2])

/// Use the same installed rating for both signs of each gauge, even after a power loss.
/datum/overmap/navigation/space/proc/publish_thrust(forward, right)
	var/list/nose = dir2offset(vessel.preferred_direction)
	var/rated_forward = drive_acceleration(vessel.initial_engine_power)
	if(cruise_phase == OVERMAP_CRUISE_ACTIVE)
		rated_forward *= OVERMAP_CRUISE_THRUST_GAIN
	var/rated_reverse = 0
	var/rated_left = 0
	var/rated_right = 0
	for(var/obj/machinery/ship_engine/thruster/thruster as anything in vessel.thruster_list)
		var/list/exhaust = dir2offset(thruster.exhaust_dir)
		var/exhaust_forward = exhaust[1] * nose[1] + exhaust[2] * nose[2]
		var/exhaust_right = exhaust[1] * nose[2] - exhaust[2] * nose[1]
		rated_forward += max(0, -exhaust_forward) * OVERMAP_THRUSTER_ACCEL
		rated_reverse += max(0, exhaust_forward) * OVERMAP_THRUSTER_ACCEL
		rated_left += max(0, exhaust_right) * OVERMAP_THRUSTER_ACCEL
		rated_right += max(0, -exhaust_right) * OVERMAP_THRUSTER_ACCEL
	var/longitudinal_rating = max(rated_forward, rated_reverse)
	var/lateral_rating = max(rated_left, rated_right)
	if(longitudinal_rating)
		forward_thrust = round(100 * forward / longitudinal_rating, 0.1)
	if(lateral_rating)
		lateral_thrust = round(100 * right / lateral_rating, 0.1)

/// Sample hull geometry and each supplying APC once for synchronously evaluated RCS orders.
/datum/overmap/navigation/space/proc/sample_thrusters(seconds)
	PRIVATE_PROC(TRUE)
	var/list/state = list()
	var/list/energy_by_apc = list()
	if(!length(vessel.thruster_list))
		return list("nozzles" = state, "energy" = energy_by_apc)
	var/list/bounds = vessel.return_coords()
	var/center_x = (bounds[1] + bounds[3]) / 2
	var/center_y = (bounds[2] + bounds[4]) / 2

	var/list/nose = dir2offset(vessel.preferred_direction)
	// Hull coordinates: forward force, right force, torque, health, requested fraction, supplying APC.
	for(var/obj/machinery/ship_engine/thruster/thruster as anything in vessel.thruster_list)
		var/fraction = thruster.thrust_fraction()
		if(!fraction)
			continue
		var/obj/machinery/power/apc/supply
		if(seconds)
			var/area/compartment = thruster.compartment()
			if(compartment.requires_power)
				supply = compartment.apc
				if(!supply?.operating)
					continue
				if(isnull(energy_by_apc[supply]))
					energy_by_apc[supply] = supply.available_energy()
				if(energy_by_apc[supply] <= 0)
					continue
		var/arm_x = thruster.x + thruster.nozzle_dx - center_x
		var/arm_y = thruster.y + thruster.nozzle_dy - center_y
		var/list/exhaust = dir2offset(thruster.exhaust_dir)
		var/force_forward = -exhaust[1] * nose[1] - exhaust[2] * nose[2]
		var/force_right = -exhaust[1] * nose[2] + exhaust[2] * nose[1]
		var/arm_forward = arm_x * nose[1] + arm_y * nose[2]
		var/arm_right = arm_x * nose[2] - arm_y * nose[1]
		state[thruster] = list(
			force_forward, force_right, arm_forward * force_right - arm_right * force_forward, fraction, 0, supply,
		)
	return list("nozzles" = state, "energy" = energy_by_apc)

/**
 * Lateral and angular acceleration from the hull's maneuvering thrusters.
 *
 * A lateral order scales the torque-positive and torque-negative halves of the
 * pushing nozzles so the strafe carries no net spin; a yaw order scales the
 * left-pushing and right-pushing halves so the spin carries no net drift. A
 * lone nozzle of a broken pair still contributes both force and torque, but
 * intact pairs cancel the unwanted channel. Returns (ax, ay, alpha, funding ratio).
 * A hardware sample may serve several read-only orders followed by one real burn.
 */
/datum/overmap/navigation/space/proc/rcs_motion(side, yaw, heading = motion.heading, longitudinal = 0, seconds = 0, apply_thrust = FALSE, spin_to_cancel = 0, list/sample, side_gain = 1)
	if((!side && !yaw && !longitudinal) || !length(vessel.thruster_list))
		return list(0, 0, 0, 1)
	if(!sample)
		sample = sample_thrusters(seconds)
	var/list/state = sample["nozzles"]
	var/forward_x = sin(heading)
	var/forward_y = cos(heading)
	var/right_x = forward_y
	var/right_y = -forward_x

	for(var/axis in 1 to 2)
		var/order = axis == 1 ? longitudinal : side
		if(!order)
			continue
		var/want = sign(order)
		var/pos = 0
		var/neg = 0
		for(var/obj/machinery/ship_engine/thruster/thruster as anything in state)
			var/list/c = state[thruster]
			if(sign(c[axis]) != want)
				continue
			var/torque = c[3] * c[4]
			if(torque >= 0)
				pos += torque
			else
				neg += -torque
		var/pos_scale = 1
		var/neg_scale = 1
		if(pos > 0 && neg > 0)
			if(pos > neg)
				pos_scale = neg / pos
			else
				neg_scale = pos / neg
		for(var/obj/machinery/ship_engine/thruster/thruster as anything in state)
			var/list/c = state[thruster]
			if(sign(c[axis]) != want)
				continue
			c[5] = abs(order) * (c[3] >= 0 ? pos_scale : neg_scale)

	if(yaw)
		var/want = sign(yaw)
		var/right = 0
		var/left = 0
		for(var/obj/machinery/ship_engine/thruster/thruster as anything in state)
			var/list/c = state[thruster]
			if(!c[2] || sign(c[3]) != want)
				continue
			if(c[2] >= 0)
				right += c[2] * c[4]
			else
				left += -c[2] * c[4]
		var/right_scale = 1
		var/left_scale = 1
		if(right > 0 && left > 0)
			if(right > left)
				right_scale = left / right
			else
				left_scale = right / left
		for(var/obj/machinery/ship_engine/thruster/thruster as anything in state)
			var/list/c = state[thruster]
			if(!c[2] || sign(c[3]) != want)
				continue
			c[5] = min(1, c[5] + abs(yaw) * (c[2] >= 0 ? right_scale : left_scale))

	var/inertia = (vessel.width ** 2 + vessel.height ** 2) / 12
	var/pulse_fraction = 1
	if(spin_to_cancel && seconds)
		var/requested_torque = 0
		for(var/obj/machinery/ship_engine/thruster/thruster as anything in state)
			var/list/nozzle = state[thruster]
			requested_torque += nozzle[3] * nozzle[4] * nozzle[5] * OVERMAP_THRUSTER_ACCEL
		pulse_fraction = counterspin_fraction(spin_to_cancel, requested_torque / inertia * (180 / PI) * seconds)

	// Budget the limited impulse before spending charge on the individual nozzles.
	var/funding_ratio = 1
	if(seconds)
		var/list/draw_by_apc = list()
		var/list/energy_by_apc = sample["energy"]
		for(var/obj/machinery/ship_engine/thruster/thruster as anything in state)
			var/list/c = state[thruster]
			var/obj/machinery/power/apc/supply = c[6]
			if(c[5] && supply)
				draw_by_apc[supply] += OVERMAP_THRUSTER_POWER * seconds * c[4] * c[5] * pulse_fraction * (side && c[2] ? side_gain : 1)
		for(var/obj/machinery/power/apc/apc as anything in draw_by_apc)
			funding_ratio = min(funding_ratio, energy_by_apc[apc] / draw_by_apc[apc])

	var/ax = 0
	var/ay = 0
	var/tau = 0
	for(var/obj/machinery/ship_engine/thruster/thruster as anything in state)
		var/list/c = state[thruster]
		var/scale = c[5] * c[4] * funding_ratio * pulse_fraction
		// The next simulated order starts with the same hardware and no pending burn.
		c[5] = 0
		if(scale <= 0)
			continue
		if(seconds && apply_thrust)
			var/energy = OVERMAP_THRUSTER_POWER * seconds * scale * (side && c[2] ? side_gain : 1)
			var/funded = thruster.use_energy(energy, channel = AREA_USAGE_EQUIP)
			scale *= clamp(funded / energy, 0, 1)
			if(!scale)
				continue
		var/force = OVERMAP_THRUSTER_ACCEL * scale
		var/f_forward = force * c[1]
		var/f_right = force * c[2] * (side ? side_gain : 1)
		ax += f_forward * forward_x + f_right * right_x
		ay += f_forward * forward_y + f_right * right_y
		tau += c[3] * force
	if(!tau)
		return list(ax, ay, 0, funding_ratio)
	return list(ax, ay, tau / inertia * (180 / PI), funding_ratio)

/// Held controls operate only in free flight. RCS can work independently of the main drive.
/datum/overmap/navigation/space/proc/manual_helm_available()
	return sector && !preparing && !relocating && !docked && !ship_docking && !berth_operation && !arrival_pending && !current_jump()

/// Recheck the live console, pilot and ship even when no new input arrives.
/datum/overmap/navigation/space/proc/manual_pilot_can_fly(datum/tgui/ui)
	if(QDELETED(ui) || ui.closing || !ui.user?.client)
		return FALSE
	var/obj/machinery/computer/overmap_navigation/console = ui.src_object
	return istype(console) && !QDELETED(console) && console.vessel == vessel && !console.panel_open && !(console.machine_stat & (NOPOWER | BROKEN)) && console.ui_status(ui.user, ui.state) == UI_INTERACTIVE

/// Sample a held axis at the current pose, or at the midpoint of the physics step assigning that pose.
/datum/overmap/navigation/space/proc/held_thrust_fraction(started_at, step_seconds = 0)
	if(!manual_ui)
		return 1
	var/sample_time = motion.last_update - step_seconds * (1 SECONDS) / 2
	return clamp((sample_time - started_at) / OVERMAP_MANUAL_THRUST_RAMP, 0, 1)

/// Apply a complete set of held axes from one console. A renewal can only extend a live order.
/datum/overmap/navigation/space/proc/command_manual_helm(datum/tgui/ui, list/params)
	var/renew = params["renew"] == TRUE
	var/forward = params["forward"]
	var/side = params["side"]
	var/yaw = params["yaw"]
	if(renew && !manual_ui)
		return FALSE
	if(!renew && (!isnum(forward) || !isnum(side) || !isnum(yaw) || !(forward in list(-1, 0, 1)) || !(side in list(-1, 0, 1)) || !(yaw in list(-1, 0, 1))))
		return FALSE
	// A live renewal leaves the current impulse intact. Changes of thrust, expiry and cruise transitions need the exact pose.
	if(!renew || world.time >= manual_until || cruise_phase)
		advance()
	var/datum/tgui/owner = manual_ui?.resolve()
	if(manual_ui && (world.time >= manual_until || !manual_pilot_can_fly(owner) || owner.user != manual_pilot?.resolve()))
		release_manual_helm()
		owner = null
	if(owner && owner != ui)
		return FALSE
	if(cruise_phase == OVERMAP_CRUISE_ACTIVE)
		forward = 0
	if(!renew && !forward && !side && !yaw)
		release_manual_helm()
		return TRUE
	if(!manual_helm_available() || !manual_pilot_can_fly(ui))
		return FALSE
	if(cruise_phase == OVERMAP_CRUISE_BRAKING)
		return FALSE
	if(renew)
		if(!owner)
			return FALSE
		manual_until = world.time + 1 SECONDS
		return TRUE
	cancel_autopilot()
	if(forward || side)
		braking = FALSE
		emergency_braking = FALSE
	if(yaw || (flight_assist && side))
		stabilizing = FALSE
	var/next_maneuver = side < 0 ? WEST : (side > 0 ? EAST : NONE)
	if(!owner || throttle != forward * 100)
		manual_forward_at = world.time
	if(!owner || maneuver_direction != next_maneuver)
		manual_side_at = world.time
	if(!owner || yaw_order != yaw)
		manual_yaw_at = world.time
	throttle = forward * 100
	maneuver_direction = next_maneuver
	yaw_order = yaw
	manual_ui = WEAKREF(ui)
	manual_pilot = WEAKREF(ui.user)
	manual_until = world.time + 1 SECONDS
	helm_engaged = TRUE
	update_stealth_field()
	return TRUE

/// Stop the held thrust while keeping the hull's existing linear and angular momentum.
/datum/overmap/navigation/space/proc/release_manual_helm()
	if(!manual_ui)
		return
	manual_ui = null
	manual_pilot = null
	manual_until = 0
	throttle = 0
	applied_main_throttle = 0
	maneuver_direction = NONE
	yaw_order = 0
	forward_thrust = lateral_thrust = 0
	engine_sound?.set_manual_burn(FALSE)
	if(!braking && !stabilizing && cruise_phase != OVERMAP_CRUISE_ACTIVE)
		helm_engaged = FALSE
		status = motion.speed || motion.angular_velocity ? "Дрейф" : "Движение остановлено"

/** Automation takes over after the manual thrust interval has closed. */
/datum/overmap/navigation/space/engage_autopilot()
	advance()
	if(cruise_phase)
		return FALSE
	var/list/authority = thruster_authority(OVERMAP_MOTION_STEP / (1 SECONDS), quiet_running.quiet_throttle_limit() / 100)
	if(!can_steer_route(authority))
		status = "Автопилот: нужна обратная тяга и рыскание в обе стороны"
		return FALSE
	release_manual_helm()
	emergency_braking = FALSE
	stabilizing = FALSE
	return ..()

/** Thrust resumes manual flight without requiring another undocking order. */
/datum/overmap/navigation/space/command_throttle(value)
	if(!IS_FINITE(value) || !vessel.engines_running || ship_docking || cruise_phase == OVERMAP_CRUISE_ACTIVE || cruise_phase == OVERMAP_CRUISE_BRAKING)
		return FALSE
	if(quiet_running.phase && abs(value) > quiet_running.quiet_throttle_limit())
		return FALSE
	. = ..(abs(value))
	if(!.)
		return FALSE
	throttle = value
	emergency_braking = FALSE
	if(value == 0 && !maneuver_direction && !stabilizing)
		helm_engaged = FALSE
		status = motion.speed || motion.angular_velocity ? "Дрейф" : "Движение остановлено"
	if(value != 0 && !helm_engaged && !docked && !preparing && !relocating)
		. = sail()
	update_stealth_field()

/datum/overmap/navigation/space/clear_flight_order(reason)
	if(cruise_phase)
		end_cruise(reason)
	release_manual_helm()
	forward_thrust = lateral_thrust = 0
	automatic_throttle = 0
	applied_main_throttle = 0
	emergency_braking = FALSE
	stabilizing = FALSE
	if(biosignature_waypoint)
		clear_biosignature_course()
	cancel_jump()
	throttle = 0
	maneuver_direction = NONE
	yaw_order = 0
	. = ..()
	if(cruise_phase == OVERMAP_CRUISE_BRAKING)
		braking = helm_engaged = stabilizing = TRUE
	update_stealth_field()
	sync_carrier()
	refresh_engine_audio()

/datum/overmap/navigation/space/request_brake(emergency = FALSE)
	advance()
	if(cruise_phase == OVERMAP_CRUISE_ACTIVE || cruise_phase == OVERMAP_CRUISE_PREPARING)
		end_cruise(emergency ? "Аварийная команда пилота" : "Команда пилота", pilot_brake = TRUE)
		return TRUE
	if(cruise_phase == OVERMAP_CRUISE_BRAKING)
		return FALSE
	if(jump && !emergency)
		clear_flight_order("Блюспейс-прыжок отменён")
		return TRUE
	if(!manual_helm_available())
		return FALSE
	if(manual_ui && (throttle || maneuver_direction))
		release_manual_helm()
	cancel_autopilot()
	throttle = 0
	maneuver_direction = NONE
	braking = motion.speed > 0
	emergency_braking = braking && emergency
	automatic_throttle = 0
	helm_engaged = braking || stabilizing || !!yaw_order
	status = !braking ? "Движение остановлено" : (emergency_braking ? "Аварийное торможение" : "Торможение")
	update_stealth_field()
	return TRUE

/// Dampen yaw with powered RCS while preserving the pilot's translation orders.
/datum/overmap/navigation/space/proc/request_stabilization()
	advance()
	if(cruise_phase == OVERMAP_CRUISE_BRAKING || !manual_helm_available() || !motion.angular_velocity)
		return FALSE
	cancel_autopilot()
	yaw_order = 0
	stabilizing = TRUE
	helm_engaged = TRUE
	status = "Гашение вращения"
	update_stealth_field()
	return TRUE

/datum/overmap/navigation/space/finish_braking()
	if(cruise_phase == OVERMAP_CRUISE_BRAKING)
		return
	if(!motion.speed || !brake_decelerating)
		braking = emergency_braking = FALSE
		automatic_throttle = 0
		helm_engaged = stabilizing || !!yaw_order
		status = motion.speed ? "Дрейф: нет встречной тяги" : "Движение остановлено"
	else if(brake_partial)
		status = "Частичное торможение: не хватает встречной тяги"
	else
		status = emergency_braking ? "Аварийное торможение" : "Торможение"

/** Plot measured drift under held controls and project sustained flight orders separately. */
/datum/overmap/navigation/space/proc/predict_trajectory()
	var/list/points = list()
	if((!helm_engaged && !motion.speed && !motion.angular_velocity) || motion_is_held() || ship_docking || arrival_pending || jump)
		return points
	var/x = motion.sector_x
	var/y = motion.sector_y
	var/vx = motion.velocity_x
	var/vy = motion.velocity_y
	if((manual_ui || !helm_engaged) && !braking && cruise_phase != OVERMAP_CRUISE_ACTIVE)
		if(!vx && !vy)
			return points
		for(var/interval in 1 to 3)
			var/elapsed = interval * 20
			points += list(list("x" = x + vx * elapsed, "y" = y + vy * elapsed, "seconds" = elapsed))
		return points
	var/heading = motion.heading
	var/omega = motion.angular_velocity
	// Use a single funding snapshot for the forecast, without paying for the simulated impulses.
	var/substep = OVERMAP_MOTION_STEP / (1 SECONDS)
	var/limit = quiet_running.quiet_throttle_limit() / 100
	var/list/authority
	var/list/rcs
	var/assist = FALSE
	var/boosted = boost_thrust_available()
	var/speed_limit = flight_speed_limit(boosted, cruise_phase == OVERMAP_CRUISE_ACTIVE)
	if(cruise_phase == OVERMAP_CRUISE_ACTIVE)
		assist = TRUE
		authority = thruster_authority(substep, 1)
	else if(autopilot_is_steering() || (braking && !berth_operation?.departing))
		authority = thruster_authority(substep, limit)
	else if(flight_assist_needs_thrust())
		assist = TRUE
		authority = thruster_authority(substep, limit)
	else if(!flight_assist_active())
		rcs = ordered_rcs(substep, speed_limit = speed_limit)
	var/steps = (authority || (helm_engaged && (omega || rcs?[3]))) ? 20 SECONDS / OVERMAP_MOTION_STEP : 1
	var/seconds = 20 / steps
	var/cruise_steps = cruise_phase == OVERMAP_CRUISE_ACTIVE ? max(0, round((cruise_deadline - motion.last_update) / (seconds SECONDS))) : 3 * steps
	var/datum/overmap/site/site = flight_destination()
	var/available = autopilot_is_steering() && !QDELETED(site) ? flight_speed_order(site, authority?["reverse"]) : 0
	// Hardware and power do not change during a synchronous forecast.
	var/acceleration = get_drive_acceleration()
	var/list/inputs
	if(authority && !manual_ui)
		inputs = forecast_inputs(authority, acceleration)
		inputs += list(
			x, y, helm_engaged, autopilot.is_active(), requested_heading, available, limit,
			assist, boosted, throttle, maneuver_direction, speed_limit, cruise_phase, cruise_steps,
		)
		if(trajectory_inputs ~= inputs)
			return copy_trajectory(trajectory_points)
	// Forecast holds the current order; future autopilot decisions and collisions can change it.
	// Once velocity and heading settle, the same order gives the same displacement each step.
	var/list/steady_step
	for(var/interval in 1 to 3)
		var/powered_steps = clamp(cruise_steps - (interval - 1) * steps, 0, steps)
		for(var/index in 1 to powered_steps)
			var/list/step = steady_step
			if(!step)
				if(authority && (assist || helm_engaged))
					step = controlled_step(seconds, vx, vy, heading, omega, assist ? 0 : available, acceleration, limit, authority, apply_thrust = FALSE, assist = assist, speed_limit = speed_limit, boosted = boosted)
				else
					step = flight_step(seconds, vx, vy, heading, omega, available, acceleration, rcs, authority, assist = assist, speed_limit = speed_limit, boosted = boosted)
				if(step[3] == vx && step[4] == vy && step[5] == heading && step[6] == omega)
					steady_step = step
			x += step[1]
			y += step[2]
			vx = step[3]
			vy = step[4]
			heading = step[5]
			omega = step[6]
		if(powered_steps < steps)
			var/coast = (steps - powered_steps) * seconds
			x += vx * coast
			y += vy * coast
		points += list(list("x" = x, "y" = y, "seconds" = interval * 20))
	if(inputs)
		trajectory_inputs = inputs
		trajectory_points = copy_trajectory(points)
	return points

/** Copy each point independently. deep_copy_list() makes the outer list associative and breaks the chart's JSON array. */
/datum/overmap/navigation/space/proc/copy_trajectory(list/points)
	PRIVATE_PROC(TRUE)
	var/list/result = list()
	for(var/list/point as anything in points)
		result += list(point.Copy())
	return result

/// Time until the current relative velocity intersects the target's approach radius.
/datum/overmap/navigation/space/proc/coasting_eta(datum/overmap/site/space/site)
	if(QDELETED(site) || motion_is_held() || ship_docking || jump)
		return null
	var/list/position = site_position(site)
	if(!position)
		return null
	var/vx = motion.velocity_x
	var/vy = motion.velocity_y
	if(site.host)
		var/list/observation = observer.ship_observations[site.host.vessel.shuttle_id]
		if(!observation)
			return null
		vx -= observation["vx"]
		vy -= observation["vy"]
	var/reach = radius + site.radius
	var/dx = position[1] - motion.sector_x
	var/dy = position[2] - motion.sector_y
	var/separation = dx ** 2 + dy ** 2 - reach ** 2
	if(separation <= 0)
		return 0
	var/closing = vx * dx + vy * dy
	var/speed_squared = vx ** 2 + vy ** 2
	var/discriminant = closing ** 2 - speed_squared * separation
	if(closing <= 0 || discriminant < 0)
		return null
	return separation / (closing + sqrt(discriminant))

/datum/overmap/navigation/space/select_site(id)
	if(relocating)
		return FALSE
	var/previous_destination = selected_site_id
	. = ..()
	if(.)
		if(id != previous_destination)
			cancel_station_docking()
			rescue_bearing = null
		clear_biosignature_course()
		prepared_site = sites[id]

/** Leave virtual docks in place; planetary departures first return the real hull to its flight berth. */
/** Casting off takes time, so a moored hull departs asynchronously and engages the helm once clear. */
/datum/overmap/navigation/space/sail()
	var/datum/overmap/navigation/space/owner = carrier_host()
	if(QDELETED(sector) || (owner && (owner.preparing || owner.relocating || owner.jump || owner.berth_operation)) || carrier_busy())
		return FALSE
	if(docked || ship_docking)
		if(berth_operation || preparing || relocating || arrival_pending || !vessel.engines_running || engine_fraction() <= 0)
			return FALSE
		INVOKE_ASYNC(src, PROC_REF(depart))
		return TRUE
	if(!propulsion_available() || arrival_pending || relocating)
		return FALSE
	. = ..()
	if(.)
		rescue_bearing = null

/**
 * Cast off from the current berth or hull, then release the helm.
 *
 * The hull leaves after a brief preparation, then completes the ascent or departure in flight space.
 * Losing thrust before the native move keeps it moored; afterwards it drifts in space.
 *
 * Arguments:
 * * instant - Leave at once, for admin repositioning
 */
/datum/overmap/navigation/space/proc/depart(instant = FALSE)
	if(ship_docking)
		if(!ship_docking.release(src, instant))
			return FALSE
		clear_flight_order(motion.speed ? "Расстыковка завершена: дрейф" : "Расстыковка завершена")
		return TRUE
	var/datum/overmap/site/space/old_dock = docked
	var/datum/overmap/navigation/space/owner = carrier_host()
	if(!old_dock || berth_operation || !propulsion_available() || arrival_pending || relocating || (owner && (owner.preparing || owner.relocating || owner.berth_operation || owner.jump)))
		return FALSE
	var/datum/overmap/operation/berth/departure/operation = new(src, old_dock, old_dock.berth_reservation)
	return operation.execute(instant)

/// Called after a successful departure from a berth.
/obj/docking_port/mobile/overmap_ship/proc/on_departure()
	return


/** Stop the autopilot at its destination; manual flight remains unrestricted. */
/datum/overmap/navigation/space/arrive(datum/overmap/site/site)
	if(autopilot.is_active() && can_arrive(site))
		clear_flight_order("Точка назначения достигнута: [site_label(site)]")
		report_rescue_bearing(site)
	arrival_pending = FALSE

/** Resolve the berth for the selected object, keeping that object selected throughout docking. */
/datum/overmap/navigation/space/proc/selected_docking_site()
	var/datum/overmap/site/space/site = sites[selected_site_id]
	if(istype(site, /datum/overmap/site/space/docking_target))
		var/datum/overmap/boarding_attempt/station/capture = boarding_attempt
		if(istype(capture) && capture.committing && capture.reserved_berth?.docking_target == site)
			return capture.reserved_berth
		return assigned_station_berth(site)
	if(site?.berth_reservation?.ship == src)
		return site
	// A surveyed planet takes the pad the pilot chose on its chart, and only that one.
	var/datum/overmap/site/space/planet/planet = site
	if(istype(planet))
		for(var/datum/overmap/site/space/pad as anything in planet.pads)
			if(pad.berth_reservation?.ship == src)
				return pad
		var/datum/overmap/site/space/chosen = planet.landing_pad(LAZYACCESS(chosen_pads, planet.id))
		return chosen?.pad_available_to(vessel) ? chosen : null
	var/datum/overmap/site/space/pad = free_pad(site)
	if(pad)
		return pad
	// When a ruin's moorings are full, standard hulls wait for a berth on the ruin's level.
	if(!site?.landing && length(site?.pads) && min(vessel.width, vessel.height) <= OVERMAP_STANDARD_M_WIDTH \
		&& max(vessel.width, vessel.height) <= OVERMAP_STANDARD_M_HEIGHT && vessel.permits_docking(site.pads[1]))
		return null
	if(site?.landing && (site.berth_reservation || site.berth?.get_docked()))
		return null
	return site

/** The pad this hull holds at a ruin or planet, else the first free pad it fits; null keeps the site's own berth or seam. */
/datum/overmap/navigation/space/proc/free_pad(datum/overmap/site/space/site)
	if(!length(site?.pads) || !vessel.permits_docking(site.pads[1]))
		return null
	for(var/datum/overmap/site/space/pad as anything in site.pads)
		if(pad.berth_reservation?.ship == src)
			return pad
	for(var/datum/overmap/site/space/pad as anything in site.pads)
		if(pad.berth_reservation || pad.failed)
			continue
		if(pad.awaits_map() || pad.pad_available_to(vessel))
			return pad
	return null

/** Revalidate the selected site, berth ownership, proximity and helm order revision. */
/datum/overmap/navigation/space/proc/can_dock(datum/overmap/site/space/site, revision, datum/overmap/berth_reservation/claim)
	if(QDELETED(sector) || !motion.can_latch() || (claim && site?.berth_reservation != claim))
		return FALSE
	var/datum/overmap/site/space/selected = sites[selected_site_id]
	if(!selected || (site != selected && site?.docking_target != selected && site?.pad_parent != selected) || !carrier_arrival_ready(site) || carrier_busy())
		return FALSE
	if(site?.landing && (!vessel.engines_running || engine_fraction() <= 0))
		return FALSE
	// A planet is landed on only once this ship has surveyed and mapped it.
	var/datum/overmap/site/space/planet/planet = site?.pad_parent || site
	if(istype(planet) && !surveyed(planet))
		return FALSE
	if(site?.host && sqrt((site.sector_x - motion.sector_x) ** 2 + (site.sector_y - motion.sector_y) ** 2) > OVERMAP_SPACE_DOCK_RANGE)
		return FALSE
	if(!is_operational() || ship_docking || !knows_site(site) || (QDELETED(site.berth) && !site.awaits_map()) || site.failed || !vessel.permits_docking(site) || (site.berth_reservation && site.berth_reservation.ship != src) || revision != control_revision || helm_engaged || distance_to(site) > OVERMAP_SPACE_DOCK_RANGE)
		return FALSE
	// Loaded berths are sized for the prototype hull; the approach revalidates them once they exist.
	if(site.awaits_map())
		return TRUE
	if(site.landing || site.physical_docking)
		if(istype(site.berth, /obj/docking_port/stationary/overmap_berth/standard))
			var/obj/docking_port/stationary/overmap_berth/standard/slot = site.berth
			return slot.accepts(vessel) && (!slot.active_berth || slot.active_berth.ship == vessel)
		var/compatibility = vessel.canDock(site.berth)
		return compatibility == SHUTTLE_CAN_DOCK || compatibility == SHUTTLE_ALREADY_DOCKED
	return TRUE

/**
 * Build inactive seams cooperatively and revalidate stop/selection before publishing them.
 *
 * Arguments:
 * * instant - Skip the approach at a physical berth.
 * * station_authorized - Trusted round-start placement or station-initiated delivery.
 */
/datum/overmap/navigation/space/proc/dock(instant = FALSE, station_authorized = FALSE)
	if(cruise_phase)
		return FALSE
	advance()
	if(!is_operational())
		return FALSE
	var/datum/overmap/site/space/site = selected_docking_site()
	var/datum/overmap/boarding_attempt/station/capture = boarding_attempt
	var/capturing = station_authorized && istype(capture) && capture.committing && capture.reserved_berth == site
	if(berth_operation || preparing || docked || helm_engaged || (!capturing && motion.speed > OVERMAP_NAV_STOPPED_SPEED) || !can_dock(site, control_revision))
		return FALSE
	var/datum/overmap/operation/berth/approach/operation = new(src, site)
	return operation.execute(instant, station_authorized)

/datum/overmap/navigation/space/update_parallax()
	var/background = parallax_background()
	update_planet_hover()
	var/planet = parallax_planet() == /atom/movable/screen/parallax_layer/expedition_planet/station ? /atom/movable/screen/parallax_layer/expedition_planet/station : null
	var/moored = docked || (ship_docking && !helm_engaged)
	if(!moored && (berth_operation?.site?.landing || berth_operation?.site?.physical_docking))
		var/obj/docking_port/stationary/physical_berth = vessel.get_docked()
		moored = physical_berth && physical_berth != flight_berth
	// Spooling up does not move the hull; departure flight starts only after the physical release.
	var/jump_phase = current_jump()?.phase || NONE
	var/approaching = !isnull(berth_operation?.started) && !berth_operation.departing
	var/moving = motion.speed > OVERMAP_NAV_STOPPED_SPEED || approaching || (helm_engaged && (berth_operation?.departing || throttle > 0)) || jump_phase >= HYPERSPACE_LAUNCH
	var/physical_heading = dir2angle(vessel.preferred_direction)
	exterior_motion_direction = NONE
	if(!moored && motion.speed && jump_phase < HYPERSPACE_LAUNCH)
		var/bearing = delta_to_angle(motion.velocity_x, motion.velocity_y)
		exterior_motion_direction = angle2dir_cardinal(bearing + physical_heading - motion.heading)
	var/background_override = jump_phase || planet_hover || berth_operation?.planet_flight || planet_ascent
	var/free_space = !moored && !approaching && !background_override && !planet && background == /atom/movable/screen/parallax_layer/layer_3
	var/datum/overmap/flight_parallax/old_pose = flight_parallax
	if(!free_space)
		QDEL_NULL(flight_parallax)
	else if(!flight_parallax || flight_parallax.sector_ref?.resolve() != sector)
		QDEL_NULL(flight_parallax)
		flight_parallax = new(motion, physical_heading, sector)
	var/visual_direction = (free_space || moored || background_override || !moving) ? NONE : vessel.preferred_direction
	var/bluespace_stage = min(jump_phase, HYPERSPACE_LAUNCH)
	var/bluespace_heading = bluespace_stage ? vessel.preferred_direction : NONE
	var/motion_changed = visual_direction != published_parallax_direction
	if(old_pose == flight_parallax && !motion_changed && background == space_background && planet == space_planet && bluespace_stage == published_bluespace_stage \
		&& bluespace_heading == published_bluespace_heading)
		return
	space_background = background
	space_planet = planet
	published_parallax_direction = visual_direction
	published_bluespace_stage = bluespace_stage
	published_bluespace_heading = bluespace_heading
	var/datum/weakref/pose_ref = flight_parallax ? WEAKREF(flight_parallax) : null
	for(var/area/ship_area as anything in vessel.shuttle_areas)
		ship_area.set_space_parallax_background(background, planet, bluespace_stage, bluespace_heading, pose_ref)
		if(motion_changed)
			ship_area.set_parallax_movedir(visual_direction)
	exterior?.set_space_parallax_background(background, planet, bluespace_stage, bluespace_heading, pose_ref)
	exterior?.set_parallax_movedir(NONE)

#undef OVERMAP_MANUAL_THRUST_RAMP
#undef OVERMAP_ASSIST_DRIFT_EPSILON
