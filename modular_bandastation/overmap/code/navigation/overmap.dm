// Navigation distances are independent of turf coordinates.
/// Hull turn rate, degrees per second.
#define OVERMAP_NAV_TURN_RATE 15
/// Extra clearance in sector units for approaching a destination or another hull.
#define OVERMAP_NAV_APPROACH 40
/// How long a ship observation stays on the chart.
#define OVERMAP_NAV_SHIP_MEMORY (1 MINUTES)
#define OVERMAP_RADAR_ACTIVE_FIX (8 SECONDS)
#define OVERMAP_RADAR_REFRESH (2 SECONDS)

/** First swept point-circle contact, or null for a clear path. */
/proc/overmap_circle_hit(px, py, dx, dy, cx, cy, radius)
	var/length_squared = dx * dx + dy * dy
	if(!length_squared)
		return null
	var/offset_x = px - cx
	var/offset_y = py - cy
	var/projection = offset_x * dx + offset_y * dy
	var/separation = offset_x * offset_x + offset_y * offset_y - radius * radius
	if(separation <= 0)
		return projection < 0 ? 0 : null
	var/discriminant = projection * projection - length_squared * separation
	if(discriminant < 0)
		return null
	var/contact = (-projection - sqrt(discriminant)) / length_squared
	return contact >= 0 && contact <= 1 ? contact : null

/** Swept circle-segment contact, including rounded ends. */
/proc/overmap_terrain_hit(px, py, dx, dy, ax, ay, bx, by, radius)
	var/length = sqrt((bx - ax) ** 2 + (by - ay) ** 2)
	if(!length)
		return overmap_circle_hit(px, py, dx, dy, ax, ay, radius)
	var/tangent_x = (bx - ax) / length
	var/tangent_y = (by - ay) / length
	var/normal_offset = (py - ay) * tangent_x - (px - ax) * tangent_y
	var/normal_motion = dy * tangent_x - dx * tangent_y
	var/along = (px - ax) * tangent_x + (py - ay) * tangent_y
	var/nearest = clamp(along, 0, length)
	var/offset_x = px - ax - nearest * tangent_x
	var/offset_y = py - ay - nearest * tangent_y
	if(offset_x ** 2 + offset_y ** 2 <= radius ** 2)
		return offset_x * dx + offset_y * dy < 0 ? 0 : null
	var/contact = overmap_circle_hit(px, py, dx, dy, ax, ay, radius)
	var/end_contact = overmap_circle_hit(px, py, dx, dy, bx, by, radius)
	if(!isnull(end_contact) && (isnull(contact) || end_contact < contact))
		contact = end_contact
	if(!normal_motion)
		return contact
	for(var/side in list(-1, 1))
		var/fraction = (side * radius - normal_offset) / normal_motion
		if(fraction < 0 || fraction > 1 || (!isnull(contact) && fraction >= contact))
			continue
		var/projected = along + fraction * (dx * tangent_x + dy * tangent_y)
		if(projected >= 0 && projected <= length)
			contact = fraction
	return contact

/** Virtual vessel motion and observations. */
/datum/overmap/navigation
	/// Registered sector; geography remains owned by the sector.
	var/datum/overmap/sector/sector
	/// Crew-local destination IDs revealed by detection.
	var/list/discovered_sites = list()
	/// Crew-local destination IDs successfully reached.
	var/list/visited_sites = list()
	/// Stable selected location ID, independent of its physical map.
	var/selected_site_id
	/// Navigation status shared by attached displays.
	var/status = "На стоянке"
	/// Initial distance to the current destination, in metres.
	var/trip_distance = 0
	/// Distance travelled since selecting the destination, in metres.
	var/travelled = 0
	/// Stable berth ID -> mapped site; unloaded sites have metadata but no physical levels.
	var/list/sites = list()
	/// Small authored contact registry, independent of the contents of any z-level.
	var/list/contacts = list()
	/// The physical ship lends this record to its navigator. Standalone observers keep their own position.
	var/datum/overmap/motion/motion
	/// Requested compass heading in degrees clockwise from north.
	var/requested_heading = 90
	/// Persistent manual thrust order; zero thrust does not erase velocity.
	var/throttle = 100
	/// Active braking may also be requested by the autopilot before a turn.
	var/braking = FALSE
	/// Propulsion order survives a loading hold, but never an explicit stop.
	var/helm_engaged = FALSE
	/// Conservative physical footprint used by both collision detection and the display.
	var/radius = 12
	/// Loading and seam construction have a single worker, separate from movement.
	var/preparing = FALSE
	/// Destination whose inactive physical connection has been prepared.
	var/datum/overmap/site/prepared_site
	/// Arrival awaiting publication of a fully prepared connection.
	var/arrival_pending = FALSE
	/// Manual helm, stop and site changes invalidate any yielded pathfinding request.
	var/control_revision = 0
	/// The helm's retained route and pending course search.
	var/datum/overmap/autopilot/autopilot = new
	/// Translation in the physical hull grid, reduced to the cardinal direction EVA drift supports.
	var/exterior_motion_direction = NONE
	/// Crew-local observations and pulse schedule shared by every instrument.
	var/datum/overmap/observer/observer

/datum/overmap/navigation/proc/passive_radar_range()
	return 0

/datum/overmap/navigation/New()
	motion ||= new
	observer ||= new(src)

/datum/overmap/navigation/Destroy()
	sector?.unregister(src)
	QDEL_NULL(autopilot)
	QDEL_NULL(motion)
	QDEL_LIST_ASSOC_VAL(sites)
	QDEL_LIST(contacts)
	discovered_sites.Cut()
	visited_sites.Cut()
	QDEL_NULL(observer)
	prepared_site = null
	return ..()

/** Whether this registered destination is public or discovered by this crew. */
/datum/overmap/navigation/proc/knows_site(datum/overmap/site/site)
	return !QDELETED(site) && sites[site.id] == site && (site.discovered || discovered_sites[site.id])

/** Record a destination in the current crew chart without revealing it to peers. */
/datum/overmap/navigation/proc/discover_site(datum/overmap/site/site)
	discovered_sites[site.id] = TRUE

/** Current helm destination, including a crew-private waypoint supplied by an environment. */
/datum/overmap/navigation/proc/flight_destination()
	RETURN_TYPE(/datum/overmap/site)
	return sites[selected_site_id]

/// Whether route guidance owns the current flight interval.
/datum/overmap/navigation/proc/autopilot_is_steering()
	return autopilot.is_active()

/// Bring every object on this chart to the same time before a synchronous helm or hardware action.
/datum/overmap/navigation/proc/advance(budgeted = FALSE)
	return !sector || sector.advance_to(world.time, budgeted)

/datum/overmap/navigation/proc/step_in_sector(datum/overmap/sector/chart, timestamp, list/effects)
	chart.fly_ship(src, timestamp, effects)

/datum/overmap/navigation/proc/sync_passengers()
	return

/datum/overmap/navigation/proc/motion_published()
	if(helm_engaged || motion.speed || motion.angular_velocity || exterior_motion_direction)
		update_parallax()

/datum/overmap/navigation/proc/update_instruments(seconds_per_tick)
	return

/datum/overmap/navigation/proc/finish_collision(datum/overmap/terrain/obstacle, impact_speed)
	if(QDELETED(src))
		return
	clear_flight_order("Столкновение: [obstacle.name]")
	on_collision(obstacle, impact_speed)

/// The helm supplies the throttle order, bounded by the next waypoint during automatic flight.
/datum/overmap/navigation/proc/flight_speed_order(datum/overmap/site/site, reverse_acceleration = null)
	if(braking)
		return 0
	var/turn = WRAP(requested_heading - motion.heading + 180, 0, 360) - 180
	return min(get_target_speed(), autopilot.waypoint_speed_limit(src, site, turn, reverse_acceleration))

/** Degrees per second the heading can change; environment adapters may scale it by hull mass. */
/datum/overmap/navigation/proc/turn_rate()
	return OVERMAP_NAV_TURN_RATE

/** Immediate stop; pilot controls use request_brake() for gradual braking. */
/datum/overmap/navigation/proc/stop(reason = "Стоп-машина")
	sector?.set_ship_velocity(src, 0, 0, 0)
	clear_flight_order(reason)

/// Release the helm at the current simulation boundary, preserving linear and angular momentum.
/datum/overmap/navigation/proc/clear_flight_order(reason)
	cancel_autopilot()
	braking = FALSE
	helm_engaged = FALSE
	requested_heading = motion?.heading
	if(!is_operational())
		return
	status = reason
	update_parallax()

/** Engage the helm; environment adapters own departure and physical map preparation. */
/datum/overmap/navigation/proc/sail()
	advance()
	if(arrival_pending || !is_operational() || !propulsion_available())
		return FALSE
	var/datum/overmap/site/site = flight_destination()
	if(site && (!knows_site(site) || site.failed))
		return FALSE
	if(!sector?.start_motion_interval(src))
		return FALSE
	helm_engaged = TRUE
	return TRUE

/** Select registered IDs only; never retarget an in-flight preparation or arrival. */
/datum/overmap/navigation/proc/select_site(id)
	advance()
	var/datum/overmap/site/site = sites[id]
	if(!site || !knows_site(site) || preparing || arrival_pending || site.failed)
		return FALSE
	cancel_autopilot()
	selected_site_id = id
	trip_distance = distance_to(site)
	travelled = 0
	// picking a destination never turns the hull: the autopilot or the pilot does
	return TRUE

/** Recheck after any yielded preparation; a stop invalidates pending arrival. */
/datum/overmap/navigation/proc/can_arrive(datum/overmap/site/site)
	return knows_site(site) && is_operational() && helm_engaged && arrival_pending && (!braking || autopilot.is_active()) && motion.speed <= OVERMAP_NAV_STOPPED_SPEED && motion.can_latch() && !preparing && prepared_site == site && flight_destination() == site && in_arrival_range(site)

/** Environment adapters must validate and activate their physical connection before calling the parent. */
/datum/overmap/navigation/proc/arrive(datum/overmap/site/site)
	advance()
	if(can_arrive(site) && sector?.place_ship_at_boundary(src, site.sector_x, site.sector_y, motion.heading))
		visited_sites[site.id] = TRUE
		selected_site_id = null
		stop("Стоянка: [site.name]")
	arrival_pending = FALSE

/** Distance to a virtual destination. */
/datum/overmap/navigation/proc/distance_to(datum/overmap/site/site)
	var/list/position = site_position(site)
	return position ? sqrt((position[1] - motion.sector_x) ** 2 + (position[2] - motion.sector_y) ** 2) : INFINITY

/** Position available to this navigator; mobile destinations may supply a sensor measurement. */
/datum/overmap/navigation/proc/site_position(datum/overmap/site/site)
	return QDELETED(site) ? null : list(site.sector_x, site.sector_y)

/** Whether the hull is close enough to enter a prepared destination. */
/datum/overmap/navigation/proc/in_arrival_range(datum/overmap/site/site)
	return distance_to(site) <= radius + site.radius + 2

/** Whether the owning vessel can still be processed. */
/datum/overmap/navigation/proc/is_operational()
	return TRUE

/** Whether propulsion can engage. */
/datum/overmap/navigation/proc/propulsion_available()
	return TRUE

/** Unpowered by default; a vessel adapter supplies its currently available target speed. */
/datum/overmap/navigation/proc/get_target_speed()
	return 0

/// Return displacement, velocity, heading and spin after a step without changing the live motion.
/datum/overmap/navigation/proc/propulsion_step(seconds, datum/overmap/site/route_site)
	return overmap_motion_step(seconds, motion.velocity_x, motion.velocity_y, motion.heading, motion.angular_velocity)

/** Update visual motion for the environment. */
/datum/overmap/navigation/proc/update_parallax()
	return

/** Physical damage is applied by the vessel adapter after the virtual collision stops motion. */
/datum/overmap/navigation/proc/on_collision(datum/overmap/terrain/obstacle, impact_speed)
	return
