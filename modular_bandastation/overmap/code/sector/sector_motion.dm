/// Limit a sector's periodic catch-up to two simulated seconds per world tick.
#define OVERMAP_CATCHUP_STEPS 10
/// Also yield after using ten percent of a tick on a crowded chart.
#define OVERMAP_CATCHUP_BUDGET 10

/// Ship kinematics in sector units and seconds. The bound sector writes this record.
/datum/overmap/motion
	var/sector_x = 0
	var/sector_y = 0
	var/heading = 90
	var/velocity_x = 0
	var/velocity_y = 0
	/// Degrees per second, positive clockwise.
	var/angular_velocity = 0
	var/speed = 0
	/// Start of the next movement interval, in world.time units.
	var/last_update

/datum/overmap/motion/New()
	last_update = world.time

/// Place a hull without treating its previous sector coordinates as a flight path.
/datum/overmap/sector/proc/place_ship(datum/overmap/navigation/ship, x, y, heading, vx = 0, vy = 0)
	if(!owns_motion(ship))
		return FALSE
	advance_to(world.time)
	if(!owns_motion(ship) || ship.carrier_host() || !place_ship_at_boundary(ship, x, y, heading, vx, vy))
		return FALSE
	ship.sync_passengers()
	return TRUE

/// Apply a linear impulse and optionally a spin after integrating the previous motion.
/datum/overmap/sector/proc/set_ship_velocity(datum/overmap/navigation/ship, vx, vy, angular_velocity)
	if(!owns_motion(ship))
		return FALSE
	advance_to(world.time)
	if(!owns_motion(ship) || ship.carrier_host())
		return FALSE
	var/datum/overmap/motion/state = ship.motion
	if(!isnull(angular_velocity))
		state.angular_velocity = angular_velocity
	write_velocity(state, vx, vy, max(state.last_update, world.time))
	ship.sync_passengers()
	return TRUE

/// Publish a position within an already synchronized sector tick or an atomic fleet transfer.
/datum/overmap/sector/proc/place_ship_at_boundary(datum/overmap/navigation/ship, x, y, heading, vx = 0, vy = 0, timestamp = world.time, angular_velocity = 0)
	SHOULD_NOT_SLEEP(TRUE)
	if(!owns_motion(ship))
		return FALSE
	var/datum/overmap/motion/state = ship.motion
	state.sector_x = x
	state.sector_y = y
	state.heading = WRAP(heading, 0, 360)
	state.angular_velocity = angular_velocity
	write_velocity(state, vx, vy, timestamp)
	return TRUE

/// A hull must not accrue travel time while waiting for a physical manoeuvre or registration.
/datum/overmap/sector/proc/start_motion_interval(datum/overmap/navigation/ship, timestamp = world.time)
	SHOULD_NOT_SLEEP(TRUE)
	if(!owns_motion(ship))
		return FALSE
	ship.motion.last_update = timestamp
	return TRUE

/// A loader binds geography before it publishes a ship in the resident registry.
/datum/overmap/sector/proc/owns_motion(datum/overmap/navigation/ship)
	PRIVATE_PROC(TRUE)
	return !QDELETED(src) && !QDELETED(ship) && ship.sector == src && !QDELETED(ship.motion)

/datum/overmap/sector/proc/write_velocity(datum/overmap/motion/state, vx, vy, timestamp)
	PRIVATE_PROC(TRUE)
	state.velocity_x = vx
	state.velocity_y = vy
	state.speed = sqrt(vx ** 2 + vy ** 2)
	state.last_update = timestamp

/datum/overmap/sector
	/// End of the last common interval, shared by hulls and projectiles.
	var/simulated_until
	/// A callback inside an interval can issue another order, including an emergency stop.
	VAR_PRIVATE/advancing = FALSE
	/// Atmos, machines and fast processing share the same slice.
	VAR_PRIVATE/deferred_at = -1

/datum/overmap/sector/proc/wake_simulation()
	if(!(datum_flags & DF_ISPROCESSING))
		simulated_until = world.time
		START_PROCESSING(SSfastprocess, src)

/datum/overmap/sector/proc/has_spatial_activity()
	return ship_count()

/datum/overmap/sector/process(seconds_per_tick)
	if(!has_spatial_activity())
		return PROCESS_KILL
	if(!advance_to(world.time, budgeted = TRUE))
		return
	for(var/id in navigation_by_id)
		var/datum/overmap/navigation/ship = get_ship_navigation(id)
		if(!QDELETED(ship) && ship.is_operational())
			ship.update_instruments(seconds_per_tick)

/// Periodic callers can yield. A new command or transfer must first close the old interval.
/datum/overmap/sector/proc/advance_to(timestamp, budgeted = FALSE)
	if(QDELETED(src) || isnull(simulated_until) || timestamp <= simulated_until || advancing)
		return TRUE
	if(budgeted && deferred_at == world.time)
		return FALSE
	if(!has_spatial_activity())
		simulated_until = timestamp
		return TRUE
	advancing = TRUE
	. = advance_intervals(timestamp, budgeted)
	advancing = FALSE

/// Only publish completed boundaries. A deferred sector resumes with the exact next step.
/datum/overmap/sector/proc/advance_intervals(timestamp, budgeted)
	PRIVATE_PROC(TRUE)
	var/list/members = get_ship_navigations()
	if(timestamp - simulated_until > OVERMAP_MOTION_STEP && can_skip_motion_steps(members))
		simulate_interval(simulated_until, timestamp, members)
		simulated_until = timestamp
		return TRUE
	var/steps = 0
	var/slice_start = TICK_USAGE
	while(simulated_until < timestamp)
		var/end = min(simulated_until + OVERMAP_MOTION_STEP, timestamp)
		simulate_interval(simulated_until, end, members)
		simulated_until = end
		steps++
		if(budgeted && end < timestamp && (steps >= OVERMAP_CATCHUP_STEPS || TICK_CHECK || TICK_USAGE - slice_start >= OVERMAP_CATCHUP_BUDGET))
			deferred_at = world.time
			return FALSE
	return TRUE

/// Idle hulls need one clock update. Powered hulls may attract fauna even at rest.
/datum/overmap/sector/proc/can_skip_motion_steps(list/members)
	PRIVATE_PROC(TRUE)
	if(needs_motion_segments())
		return FALSE
	for(var/datum/overmap/navigation/ship as anything in members)
		if(QDELETED(ship) || ship.helm_engaged || ship.motion.speed || ship.motion.angular_velocity || ship.arrival_pending || ship.autopilot.is_active())
			return FALSE
		var/datum/overmap/navigation/space/nav = ship
		if(istype(nav) && (nav.vessel?.engines_running || nav.cruise_phase || nav.manual_ui || nav.boarding_attempt || nav.ship_docking || nav.berth_operation))
			return FALSE
	return TRUE

#undef OVERMAP_CATCHUP_STEPS
#undef OVERMAP_CATCHUP_BUDGET

/// Publish all hull endpoints before advancing kinetic contacts over this interval.
/datum/overmap/sector/proc/simulate_interval(start, timestamp, list/members)
	PRIVATE_PROC(TRUE)
	var/list/ship_starts
	if(needs_motion_segments())
		ship_starts = list()
		for(var/datum/overmap/navigation/ship as anything in members)
			if(!QDELETED(ship) && ship.sector == src)
				ship_starts[ship] = list(ship.motion.sector_x, ship.motion.sector_y)
	var/list/effects = list()
	for(var/datum/overmap/navigation/ship as anything in members)
		if(!QDELETED(ship) && ship.sector == src && ship.is_operational())
			ship.step_in_sector(src, timestamp, effects)
	for(var/datum/overmap/navigation/ship as anything in members)
		if(!QDELETED(ship) && ship.sector == src)
			ship.sync_passengers()
	step_kinetics(start, timestamp, ship_starts, members)
	for(var/datum/callback/effect as anything in effects)
		effect.InvokeAsync()
	for(var/datum/overmap/navigation/ship as anything in members)
		if(!QDELETED(ship) && ship.sector == src)
			ship.motion_published()

/datum/overmap/sector/proc/needs_motion_segments()
	return FALSE

/datum/overmap/sector/proc/step_kinetics(from_time, to_time, list/ship_starts, list/members)
	return

/// Ships supply orders and available thrust. The sector applies their displacement against its terrain.
/datum/overmap/sector/proc/fly_ship(datum/overmap/navigation/ship, timestamp, list/effects)
	if(!owns_motion(ship))
		return
	var/datum/overmap/motion/state = ship.motion
	var/seconds = max(0, timestamp - state.last_update) / (1 SECONDS)
	if(!seconds)
		return
	state.last_update = timestamp
	if(ship.arrival_pending || (!ship.helm_engaged && !state.speed && !state.angular_velocity))
		return
	var/datum/overmap/site/site = ship.flight_destination()
	if(ship.autopilot_is_steering())
		if(QDELETED(site))
			ship.clear_flight_order("Точка назначения недоступна")
		else if(!ship.propulsion_available())
			ship.request_brake()
			ship.status = "Автопилот: потеря маршевой тяги"
		else
			ship.autopilot.steer(ship)
	var/list/step = ship.propulsion_step(seconds, ship.autopilot_is_steering() ? site : null)
	var/list/impact = trace_terrain(state.sector_x, state.sector_y, step[1], step[2], ship.radius)
	var/distance = sqrt(step[1] ** 2 + step[2] ** 2)
	var/fraction = impact && impact[2] < 1 ? max(0, impact[2] - 1 / max(1, distance)) : 1
	place_ship_at_boundary(ship, state.sector_x + step[1] * fraction, state.sector_y + step[2] * fraction, step[5], step[3], step[4], timestamp, step[6])
	ship.travelled += distance * fraction
	if(impact)
		effects += CALLBACK(ship, TYPE_PROC_REF(/datum/overmap/navigation, finish_collision), impact[1], state.speed)
		write_velocity(state, 0, 0, timestamp)
		state.angular_velocity = 0
	else if(ship.autopilot_is_steering() && site && state.speed <= OVERMAP_NAV_STOPPED_SPEED && state.can_latch() && ship.prepared_site == site && !ship.preparing && ship.in_arrival_range(site))
		ship.arrival_pending = TRUE
		effects += CALLBACK(ship, TYPE_PROC_REF(/datum/overmap/navigation, arrive), site)
	else if(ship.braking && !ship.autopilot.is_active())
		ship.finish_braking()
	else if(ship.helm_engaged)
		ship.status = ship.braking ? "Торможение" : "В пути"

/// First solid obstacle and contact fraction for a swept hull (also used by coupled ships).
/datum/overmap/sector/proc/trace_terrain(x, y, dx, dy, clearance)
	return overmap_terrain_contact(contacts, x, y, dx, dy, clearance)

/proc/overmap_terrain_contact(list/terrain_field, x, y, dx, dy, clearance)
	var/fraction = 1
	var/datum/overmap/terrain/obstacle
	for(var/datum/overmap/terrain/terrain as anything in terrain_field)
		if(!terrain.blocking)
			continue
		var/hit = overmap_terrain_hit(x, y, dx, dy, terrain.sector_x, terrain.sector_y, terrain.end_x, terrain.end_y, clearance)
		if(!isnull(hit) && hit <= fraction)
			fraction = hit
			obstacle = terrain
	return obstacle ? list(obstacle, fraction) : null

/// Docking collars cannot take a hull that is still turning appreciably.
/datum/overmap/motion/proc/can_latch()
	return abs(angular_velocity) <= OVERMAP_DOCK_ANGULAR_SPEED

/// Integrate constant world acceleration and angular acceleration without modifying live motion.
/proc/overmap_motion_step(seconds, vx, vy, heading, omega, ax = 0, ay = 0, alpha = 0)
	var/half_squared_time = seconds ** 2 / 2
	return list(
		vx * seconds + ax * half_squared_time,
		vy * seconds + ay * half_squared_time,
		vx + ax * seconds,
		vy + ay * seconds,
		WRAP(heading + omega * seconds + alpha * half_squared_time, 0, 360),
		omega + alpha * seconds,
	)
