/datum/overmap/navigation/space
	/// Recent sensor and effect lists shared by consoles reading this hull.
	var/list/console_snapshot
	/// Earliest time the next reader must refresh moving contacts and effects.
	var/console_snapshot_expires = 0
	/// Controlled flight inputs shared by viewers of this hull.
	VAR_PRIVATE/list/trajectory_inputs
	/// Private copy so chart consumers can modify their own points.
	VAR_PRIVATE/list/trajectory_points
	/// Inputs to the rotating brake prediction.
	VAR_PRIVATE/list/brake_inputs
	/// Null also represents a simulated failure to stop.
	VAR_PRIVATE/brake_distance

/** A nozzle's geometry, health and shared power budget without retaining any machinery. */
/datum/overmap/navigation/space/proc/thruster_sample_key(list/sample)
	PRIVATE_PROC(TRUE)
	var/list/inputs = list(vessel.width, vessel.height)
	var/list/nozzles = sample["nozzles"]
	var/list/energy = sample["energy"]
	for(var/obj/machinery/ship_engine/thruster/thruster as anything in nozzles)
		var/list/nozzle = nozzles[thruster]
		var/obj/machinery/power/apc/supply = nozzle[6]
		// Shared supplies limit simultaneous orders even when each axis alone is fully funded.
		inputs += list(nozzle[1], nozzle[2], nozzle[3], nozzle[4], supply ? energy.Find(supply) : 0, supply ? energy[supply] : 0)
	return inputs

/** Exact inputs shared by a rotating stop and a controlled flight prediction. */
/datum/overmap/navigation/space/proc/forecast_inputs(list/authority, drive)
	PRIVATE_PROC(TRUE)
	var/list/inputs = list(
		motion.velocity_x, motion.velocity_y, motion.heading, motion.angular_velocity,
		drive, turn_rate(), stabilizing, emergency_braking, yaw_order * held_thrust_fraction(manual_yaw_at),
	)
	inputs += authority["sample_key"]
	return inputs

/** Build each requested layer once, even when several consoles open just after an invalidation. */
/datum/overmap/navigation/space/proc/console_chart_snapshot(include_navigation, include_weapon_effects)
	if(!cruise_system_available(OVERMAP_CRUISE_RADAR))
		return list("ship_contacts" = cruise_echoes)
	if(!console_snapshot || world.time >= console_snapshot_expires)
		console_snapshot = list("ship_contacts" = observer.ship_echo_data())
		console_snapshot_expires = world.time + OVERMAP_GUNNERY_REFRESH
	if(include_navigation)
		console_snapshot["drop_pods"] ||= drop_pod_echo_data()
		console_snapshot["emissions"] ||= observer.radar_emission_data()
	if(include_weapon_effects)
		console_snapshot["kinetic_shots"] ||= kinetic_echo_data()
		console_snapshot["impact_waves"] ||= kinetic_impact_data()
	return console_snapshot

/** Force the next console read to use the current sensor observations and effects. */
/datum/overmap/navigation/space/proc/invalidate_console_snapshot()
	console_snapshot = null
