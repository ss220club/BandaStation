/**
 * Adapted from voidcrew/Voidcrew 0c87384b55294dc7348f83bbd3fddd9427d136de,
 * voidcrew/modules/overmap/code/modules/overmap/ship_autopilot.dm (AGPL-3.0).
 * Keep bounded eight-way A*, bucket frontier, retained paths and final clearance checks;
 * use metre coordinates and hull clearance instead of the wrapping space grid and legal zones.
 */
/// Autopilot search grid cell, in sector units.
#define OVERMAP_NAV_GRID 160
/// Clearance added to the hull radius when checking path legs against terrain.
#define OVERMAP_NAV_PATH_MARGIN 25
/// Upper bound on A* node expansions per course search.
#define OVERMAP_NAV_MAX_EXPANSIONS 2000

/** The same terrain geometry gates both planning and actual movement. */
/datum/overmap/navigation/proc/path_clear(ax, ay, bx, by)
	return !overmap_terrain_contact(contacts, ax, ay, bx - ax, by - ay, radius + OVERMAP_NAV_PATH_MARGIN)

/// Retained course of a single helm, in flight order.
/datum/overmap/autopilot
	VAR_PRIVATE/list/waypoints
	/// The current search can yield while checking terrain.
	var/planning = FALSE

/datum/overmap/autopilot/proc/is_active()
	return length(waypoints) > 0

/datum/overmap/autopilot/proc/cancel()
	waypoints = null

/// Fresh sensor fixes move the destination without discarding the corners of the route.
/datum/overmap/autopilot/proc/update_destination(x, y)
	if(is_active())
		waypoints[length(waypoints)] = list(x, y)

/// The chart receives its own coordinate pairs and may retain them across steering ticks.
/datum/overmap/autopilot/proc/chart_path()
	if(!is_active())
		return null
	var/list/result = list()
	for(var/list/point as anything in waypoints)
		result += list(point.Copy())
	return result

/** A retained path is computed once per request, not by UI refreshes or every steering tick. */
/datum/overmap/autopilot/proc/plan_course(datum/overmap/navigation/navigation, dest_x, dest_y, revision)
	PRIVATE_PROC(TRUE)
	var/start_x = round(navigation.motion.sector_x / OVERMAP_NAV_GRID)
	var/start_y = round(navigation.motion.sector_y / OVERMAP_NAV_GRID)
	var/goal_x = round(dest_x / OVERMAP_NAV_GRID)
	var/goal_y = round(dest_y / OVERMAP_NAV_GRID)
	var/start_key = "[start_x],[start_y]"
	var/dest_key = "[goal_x],[goal_y]"
	var/list/came_from = list()
	var/list/cost_so_far = list()
	var/list/buckets = list()
	var/frontier = max(abs(goal_x - start_x), abs(goal_y - start_y))
	buckets["[frontier]"] = list(start_key)
	cost_so_far[start_key] = 0
	var/queued = 1
	var/expansions = 0
	var/found = FALSE
	var/min_x = min(start_x, goal_x) - 6
	var/max_x = max(start_x, goal_x) + 6
	var/min_y = min(start_y, goal_y) - 6
	var/max_y = max(start_y, goal_y) + 6
	while(queued > 0 && expansions < OVERMAP_NAV_MAX_EXPANSIONS)
		var/list/bucket = buckets["[frontier]"]
		if(!length(bucket))
			frontier++
			if(frontier > OVERMAP_NAV_MAX_EXPANSIONS)
				break
			continue
		var/current = bucket[length(bucket)]
		bucket.len--
		queued--
		if(current == dest_key)
			found = TRUE
			break
		var/list/parts = splittext(current, ",")
		var/current_x = text2num(parts[1])
		var/current_y = text2num(parts[2])
		var/current_cost = cost_so_far[current]
		if(current_cost + max(abs(goal_x - current_x), abs(goal_y - current_y)) < frontier)
			continue
		expansions++
		if(expansions % 16 == 0)
			CHECK_TICK
			if(QDELETED(navigation) || navigation.control_revision != revision)
				return null
		var/bearing_x = sign(goal_x - current_x)
		var/bearing_y = sign(goal_y - current_y)
		var/list/steps_x = bearing_x ? list(-bearing_x, 0, bearing_x) : list(-1, 1, 0)
		var/list/steps_y = bearing_y ? list(-bearing_y, 0, bearing_y) : list(-1, 1, 0)
		for(var/step_x in steps_x)
			for(var/step_y in steps_y)
				if(!step_x && !step_y)
					continue
				var/nx = current_x + step_x
				var/ny = current_y + step_y
				if(nx < min_x || nx > max_x || ny < min_y || ny > max_y)
					continue
				var/next_key = "[nx],[ny]"
				var/new_cost = current_cost + 1
				if(!isnull(cost_so_far[next_key]) && cost_so_far[next_key] <= new_cost)
					continue
				if(!navigation.path_clear(current_x * OVERMAP_NAV_GRID, current_y * OVERMAP_NAV_GRID, nx * OVERMAP_NAV_GRID, ny * OVERMAP_NAV_GRID))
					continue
				cost_so_far[next_key] = new_cost
				came_from[next_key] = current
				var/priority = new_cost + max(abs(goal_x - nx), abs(goal_y - ny))
				var/list/target_bucket = buckets["[priority]"]
				if(!target_bucket)
					target_bucket = list()
					buckets["[priority]"] = target_bucket
				target_bucket += next_key
				queued++
	if(!found)
		return null
	var/list/reversed = list()
	var/cursor = dest_key
	var/remaining = OVERMAP_NAV_MAX_EXPANSIONS
	while(cursor != start_key && remaining-- > 0)
		var/list/parts = splittext(cursor, ",")
		reversed += list(list(text2num(parts[1]) * OVERMAP_NAV_GRID, text2num(parts[2]) * OVERMAP_NAV_GRID))
		cursor = came_from[cursor]
		if(!cursor)
			return null
	if(cursor != start_key)
		return null
	var/list/path = list()
	for(var/index in length(reversed) to 1 step -1)
		path += list(reversed[index])
	path += list(list(dest_x, dest_y))
	// Keep only visible corners; straight legs need no stop at every grid centre.
	var/list/simplified = list()
	var/anchor_x = navigation.motion.sector_x
	var/anchor_y = navigation.motion.sector_y
	var/list/previous = list(navigation.motion.sector_x, navigation.motion.sector_y)
	for(var/list/node as anything in path)
		if(!navigation.path_clear(anchor_x, anchor_y, node[1], node[2]))
			if(!navigation.path_clear(previous[1], previous[2], node[1], node[2]))
				return null
			simplified += list(previous)
			anchor_x = previous[1]
			anchor_y = previous[2]
		previous = node
	simplified += list(previous)
	return simplified

/** A yielded plan cannot revive a manually stopped or retargeted vessel. */
/datum/overmap/autopilot/proc/engage(datum/overmap/navigation/navigation)
	var/datum/overmap/site/site = navigation.flight_destination()
	if(!site || !navigation.knows_site(site) || site.failed || planning || navigation.arrival_pending || !navigation.can_follow_route())
		return FALSE
	planning = TRUE
	var/revision = navigation.control_revision
	var/list/position = navigation.site_position(site)
	var/list/path = position ? plan_course(navigation, position[1], position[2], revision) : null
	planning = FALSE
	if(QDELETED(navigation))
		return FALSE
	navigation.advance()
	if(QDELETED(navigation) || !navigation.is_operational() || revision != navigation.control_revision || site != navigation.flight_destination() || !navigation.knows_site(site) || !navigation.can_follow_route())
		return FALSE
	// A moving contact may have been measured again while the search yielded.
	if(length(path))
		position = navigation.site_position(site)
		if(!position)
			return FALSE
		path[length(path)] = position
	if(!length(path) || !navigation.path_clear(navigation.motion.sector_x, navigation.motion.sector_y, path[1][1], path[1][2]))
		navigation.clear_flight_order("Автопилот: безопасный маршрут не найден")
		return FALSE
	waypoints = path
	var/was_braking = navigation.braking
	navigation.braking = navigation.motion.speed > OVERMAP_NAV_STOPPED_SPEED
	if(navigation.sail())
		return TRUE
	cancel()
	navigation.braking = was_braking
	return FALSE

/// Limit thrust by the stopping distance before the next turn or the final approach.
/datum/overmap/autopilot/proc/waypoint_speed_limit(datum/overmap/navigation/navigation, datum/overmap/site/site, turn, reverse_acceleration = null)
	var/list/node = waypoints[1]
	var/distance = sqrt((node[1] - navigation.motion.sector_x) ** 2 + (node[2] - navigation.motion.sector_y) ** 2)
	var/margin = 10
	if(length(waypoints) == 1)
		margin = max(0, navigation.radius + site.radius - 2)
		if(navigation.prepared_site != site || navigation.preparing)
			margin += OVERMAP_NAV_APPROACH + 4
	var/remaining = max(0, distance - margin)
	if(abs(turn) > 5 || !remaining)
		return 0
	if(isnull(reverse_acceleration))
		reverse_acceleration = navigation.get_route_braking_acceleration()
	return min(0.7 * sqrt(2 * reverse_acceleration * remaining), remaining)

/** Follow saved waypoints with ordinary helm and propulsion; a newly blocked leg stops the vessel. */
/datum/overmap/autopilot/proc/steer(datum/overmap/navigation/navigation)
	if(!is_active())
		return
	var/list/node = waypoints[1]
	if((node[1] - navigation.motion.sector_x) ** 2 + (node[2] - navigation.motion.sector_y) ** 2 <= 20 ** 2 && length(waypoints) > 1 && navigation.motion.speed <= OVERMAP_NAV_STOPPED_SPEED)
		waypoints.Cut(1, 2)
		node = waypoints[1]
	if(!navigation.path_clear(navigation.motion.sector_x, navigation.motion.sector_y, node[1], node[2]))
		navigation.request_brake()
		navigation.status = "Автопилот: путь перекрыт, торможение"
		return
	navigation.requested_heading = delta_to_angle(node[1] - navigation.motion.sector_x, node[2] - navigation.motion.sector_y)
	var/turn = WRAP(navigation.requested_heading - navigation.motion.heading + 180, 0, 360) - 180
	navigation.braking = navigation.motion.speed > OVERMAP_NAV_STOPPED_SPEED && (navigation.braking || abs(turn) > 5)
