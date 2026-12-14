/// Crewable overmap scenario offered through character preferences.
/datum/roundstart_away_mission
	/// Name used in preferences and roundstart logs.
	var/name
	/// Ship template loaded for a roundstart volunteer or an approved latejoin request.
	var/map_path
	/// Unique mapped area for a resident site whose crew never needs a ship loaded.
	var/fixed_site_area
	/// Jobs offered at the destination. A full crew has a volunteer for each role.
	var/list/crew_jobs
	/// Role in command of the crew.
	var/commander_job
	/// Key memory issued to the crew and shown in chat when they take their posts.
	var/datum/memory/briefing_type
	/// Short registration names suitable for this class of ship.
	var/list/ship_names = list()
	/// Whether a lobby player can launch a new hull by requesting a vacancy.
	var/allow_latejoin_launch = TRUE
	/// Already provided by the starting fleet, independent of the random ship quota.
	var/resident_ship = FALSE

/// A diner with a permanent location and one vacancy for each job.
/datum/roundstart_away_mission/diner
	name = "Хряк Форсаж"
	fixed_site_area = /area/ruin/space/has_grav/allamericandiner/operational
	commander_job = /datum/job/away_mission/diner/manager
	crew_jobs = list(
		/datum/job/away_mission/diner/manager,
		/datum/job/away_mission/diner/chef,
		/datum/job/away_mission/diner/waiter,
		/datum/job/away_mission/diner/guard,
		/datum/job/away_mission/diner/janitor,
	)

/// The staffed diner is loaded as a public outpost.
/area/ruin/space/has_grav/allamericandiner/operational
	name = /datum/roundstart_away_mission/diner::name

/datum/roundstart_away_mission/nt_patrol
	name = "Патрульный эсминец НТ"
	map_path = "_maps/map_files/overmap_ships/nt_patrol_destroyer.dmm"
	commander_job = /datum/job/away_mission/nt_patrol_commander
	briefing_type = /datum/memory/key/nt_patrol_orders
	ship_names = list("Брут", "Степь", "Рубеж", "Форпост", "Гранит", "Сапсан", "Дозорный", "Меридиан")
	crew_jobs = list(
		/datum/job/away_mission/nt_patrol_commander,
		/datum/job/away_mission/nt_patrol_officer/deputy,
		/datum/job/away_mission/nt_patrol_pilot,
		/datum/job/away_mission/nt_patrol_engineer,
		/datum/job/away_mission/nt_patrol_medic,
		/datum/job/away_mission/nt_patrol_officer,
	)

/// Server-owned mission definitions shared by preferences and the roundstart draw.
/proc/roundstart_away_missions()
	var/static/list/missions = init_subtypes(/datum/roundstart_away_mission)
	return missions

/// Decide whether this mission enters the automatic roundstart crew draw.
/datum/roundstart_away_mission/proc/roll_roundstart()
	return TRUE

/// Whether lobby players may claim places on a published destination.
/datum/roundstart_away_mission/proc/can_board()
	return TRUE

/datum/controller/subsystem/job
	/// Explicit ship limits. Null means automatic selection.
	var/list/away_mission_limits
	/// Mission guaranteed one hull at roundstart, including when no volunteer can crew it.
	var/datum/roundstart_away_mission/forced_roundstart_mission

/// Set the available crew positions across all permitted copies of each mission.
/datum/controller/subsystem/job/proc/update_away_job_capacity()
	for(var/datum/job/away_mission/job in all_occupations)
		var/datum/roundstart_away_mission/mission = job.get_away_mission()
		job.total_positions = initial(job.total_positions) * (mission?.get_instance_limit() || 0)

/// Return how many independent copies of this mission the round can host.
/datum/roundstart_away_mission/proc/get_instance_limit()
	if(fixed_site_area)
		return !QDELETED(GLOB.areas_by_type[fixed_site_area])
	if(resident_ship)
		return (isnull(SSjob.away_mission_limits) || SSjob.away_mission_limits[type]) && length(get_loaded_ships()) > 0
	if(isnull(SSjob.away_mission_limits))
		return 1
	return SSjob.away_mission_limits[type] || (SSjob.forced_roundstart_mission == src)

/// Return the registered copies still available to their crews.
/datum/roundstart_away_mission/proc/get_loaded_ships()
	var/list/vessels = list()
	for(var/obj/docking_port/mobile/overmap_ship/vessel in SSshuttle.mobile_docking_ports)
		if(vessel.overmap_ship?.source_template != map_path)
			continue
		var/datum/overmap/sector/space/sector = vessel.get_navigation()?.sector
		if(sector?.ready && vessel.overmap_ship?.is_registered())
			vessels += vessel
	return vessels

/// The pending hull has reserved a slot but does not count as a published ship until admission succeeds.
/datum/roundstart_away_mission/proc/can_register_ship(obj/docking_port/mobile/overmap_ship/vessel)
	var/limit = get_instance_limit()
	return !QDELETED(vessel) && vessel.overmap_ship?.away_instance_slot && vessel.overmap_ship.away_instance_slot <= limit && length(get_loaded_ships()) < limit

/// Resolve a registered mission's trusted map file.
/proc/away_mission_for_template(map_path)
	for(var/datum/roundstart_away_mission/mission as anything in roundstart_away_missions())
		if(!mission.fixed_site_area && mission.map_path == map_path)
			return mission
	return null

/// Draw from the crewable mission pool after reserving priority station positions.
/datum/controller/subsystem/job/proc/assign_roundstart_away_missions(allow_all, list/pending_templates)
	if(!SSmapping.current_map?.overmap || !SSovermap.initialized)
		return
	update_away_job_capacity()
	var/list/mission_pool = list()
	var/automatic = isnull(away_mission_limits)
	for(var/datum/roundstart_away_mission/mission as anything in roundstart_away_missions())
		if(automatic && mission != forced_roundstart_mission && !mission.roll_roundstart())
			continue
		for(var/copy in 1 to mission.get_instance_limit())
			mission_pool += mission
	if(!length(mission_pool))
		return
	if(automatic)
		shuffle_inplace(mission_pool)
	var/missions_remaining = automatic ? 2 : length(mission_pool)
	var/list/antagonist_minds = list()
	for(var/datum/dynamic_ruleset/roundstart/ruleset as anything in SSdynamic.queued_rulesets | SSdynamic.antag_token_rulesets)
		antagonist_minds |= ruleset.selected_minds
	var/list/optional_assignments = list()
	for(var/datum/roundstart_away_mission/mission as anything in mission_pool)
		if(!allow_all && popcap_reached())
			break
		if(!mission.fixed_site_area && !mission.resident_ship && !missions_remaining)
			continue
		var/list/candidates = mission.find_crew(antagonist_minds)
		if(!candidates)
			continue
		if(mission.fixed_site_area)
			if(mission.seat_crew(candidates, allow_all, optional_assignments))
				log_game("Roundstart away site staffed: [mission.name]")
			continue
		var/datum/callback/seat_crew = CALLBACK(mission, TYPE_PROC_REF(/datum/roundstart_away_mission, seat_crew), candidates, allow_all, optional_assignments)
		var/obj/docking_port/mobile/overmap_ship/vessel
		for(var/obj/docking_port/mobile/overmap_ship/existing as anything in mission.get_loaded_ships())
			if(!optional_assignments[existing] && seat_crew.Invoke(existing))
				vessel = existing
				break
		if(!vessel && !mission.resident_ship)
			try
				vessel = SSovermap.load_ship_template(mission.map_path, seat_crew, pending_templates, new_instance = TRUE)
			catch(var/exception/load_error)
				log_mapping("Roundstart away mission [mission.name] failed to load: [load_error]")
		if(!vessel)
			continue
		log_game("Roundstart away mission staffed: [mission.name] ([vessel.shuttle_id])")
		if(!mission.resident_ship)
			missions_remaining--
	// Offer other destinations a crew before assigning the remaining volunteers to extra seats.
	for(var/datum/destination as anything in optional_assignments)
		var/datum/callback/fill_seats = optional_assignments[destination]
		fill_seats.Invoke()

	// Give volunteers the normal roundstart draw before publishing an empty hull.
	if(forced_roundstart_mission && !length(forced_roundstart_mission.get_loaded_ships()))
		var/datum/roundstart_away_mission/mission = forced_roundstart_mission
		var/datum/callback/validate_arrival = CALLBACK(mission, TYPE_PROC_REF(/datum/roundstart_away_mission, find_latejoin_spawn))
		try
			var/obj/docking_port/mobile/overmap_ship/vessel = SSovermap.load_ship_template(mission.map_path, validate_arrival, pending_templates, new_instance = TRUE)
			if(vessel)
				log_game("Roundstart away mission launched without crew: [mission.name] ([vessel.shuttle_id])")
				return
		catch(var/exception/load_error)
			log_mapping("Forced roundstart away mission [mission.name] failed to load: [load_error]")
		message_admins("Не удалось загрузить «[mission.name]» к началу раунда.")

/// Find eligible volunteers before allocating a level. The assignment is checked again after loading.
/datum/roundstart_away_mission/proc/find_crew(list/antagonist_minds)
	var/list/candidates = list()
	for(var/job_type in crew_jobs)
		var/datum/job/away_mission/job = SSjob.get_job_type(job_type)
		if(!job || job.spawn_positions < 1 || job.current_positions >= job.total_positions)
			continue
		var/list/volunteers = list()
		for(var/mob/dead/new_player/player as anything in SSjob.unassigned)
			if(QDELETED(player) || !player.is_ready_to_play() || !player.mind || (player.mind in antagonist_minds))
				continue
			var/client/player_client = GET_CLIENT(player)
			if(!player_client?.prefs.get_away_job_priority(job))
				continue
			if(SSjob.check_job_eligibility(player, job, "AWAY") == JOB_AVAILABLE)
				volunteers += player
		if(length(volunteers))
			candidates[job] = volunteers
	return length(candidates) ? candidates : null

/// Recheck the live lobby and order ties randomly before matching or assigning any seats.
/datum/roundstart_away_mission/proc/rank_crew_candidates(list/candidates)
	var/list/ranked = list()
	for(var/datum/job/away_mission/job as anything in candidates)
		var/list/levels = list(list(), list(), list())
		for(var/mob/dead/new_player/player as anything in candidates[job])
			if(QDELETED(player) || player.ready != PLAYER_READY_TO_PLAY || !is_unassigned_job(player.mind?.assigned_role) || !(player in SSjob.unassigned))
				continue
			var/client/player_client = GET_CLIENT(player)
			var/datum/preferences/preferences = player_client?.prefs
			var/priority = preferences?.get_away_job_priority(job)
			if(!priority)
				continue
			var/datum/job_character_selection/selection = preferences.select_job_character(job)
			var/eligibility = selection.get_eligibility(job)
			qdel(selection)
			if(eligibility == JOB_AVAILABLE)
				levels[priority] += player
		for(var/priority in JP_LOW to JP_HIGH)
			levels[priority] = shuffle(levels[priority])
		ranked[job] = levels
	return ranked

/// Find a distinct volunteer for every role when the lobby can staff a full crew.
/datum/roundstart_away_mission/proc/match_full_crew(list/candidates)
	if(length(candidates) != length(crew_jobs))
		return null
	var/list/players_by_seat = new(length(candidates))
	var/list/seats_by_player = list()
	var/list/volunteers_by_job = list()
	// Give higher priorities first claim across all jobs, then add lower-ranked options.
	for(var/priority in JP_HIGH to JP_LOW step -1)
		for(var/datum/job/away_mission/job as anything in candidates)
			var/list/levels = candidates[job]
			var/list/volunteers = volunteers_by_job[job]
			if(!volunteers)
				volunteers = list()
				volunteers_by_job[job] = volunteers
			volunteers += levels[priority]
		for(var/seat in 1 to length(candidates))
			if(!players_by_seat[seat])
				match_crew_seat(seat, candidates, volunteers_by_job, players_by_seat, seats_by_player, list())
		if(length(seats_by_player) == length(candidates))
			break
	if(length(seats_by_player) != length(candidates))
		return null
	var/list/full_crew = list()
	for(var/seat in 1 to length(candidates))
		full_crew[players_by_seat[seat]] = candidates[seat]
	return full_crew

/// Try a free volunteer first. If none is free, move an already matched volunteer only when their seat can be backfilled.
/datum/roundstart_away_mission/proc/match_crew_seat(seat, list/jobs_by_seat, list/candidates, list/players_by_seat, list/seats_by_player, list/visited)
	var/list/volunteers = candidates[jobs_by_seat[seat]]
	for(var/mob/dead/new_player/player as anything in volunteers)
		if(visited[player] || seats_by_player[player])
			continue
		players_by_seat[seat] = player
		seats_by_player[player] = seat
		return TRUE
	for(var/mob/dead/new_player/player as anything in volunteers)
		if(visited[player])
			continue
		visited[player] = TRUE
		if(match_crew_seat(seats_by_player[player], jobs_by_seat, candidates, players_by_seat, seats_by_player, visited))
			players_by_seat[seat] = player
			seats_by_player[player] = seat
			return TRUE
	return FALSE

/// Check a crew position against the resident site's area or the moving hull's bounds and areas.
/datum/roundstart_away_mission/proc/is_crew_destination(atom/position, obj/docking_port/mobile/overmap_ship/vessel)
	var/area/compartment = get_area(position)
	if(fixed_site_area)
		return compartment && compartment == GLOB.areas_by_type[fixed_site_area]
	return !QDELETED(vessel) && vessel.is_in_shuttle_bounds(position) && vessel.shuttle_areas[compartment]

/// Read distinct walkable crew landmarks from the destination.
/datum/roundstart_away_mission/proc/find_crew_spawns(obj/docking_port/mobile/overmap_ship/vessel)
	var/list/spawns = list()
	var/list/occupied = list()
	for(var/obj/effect/landmark/away_mission/marker in GLOB.landmarks_list)
		if(!(marker.job_type in crew_jobs) || !is_crew_destination(marker, vessel))
			continue
		var/turf/tile = get_turf(marker)
		if(!isfloorturf(tile) || occupied[tile] || tile.is_blocked_turf(exclude_mobs = TRUE))
			continue
		occupied[tile] = TRUE
		if(!spawns[marker.job_type])
			spawns[marker.job_type] = list()
		spawns[marker.job_type] |= tile
	return spawns

/// Seat a full crew when possible, or launch with the highest-ranked available volunteer.
/datum/roundstart_away_mission/proc/seat_crew(list/candidates, allow_all, list/optional_assignments, obj/docking_port/mobile/overmap_ship/vessel)
	var/list/spawns = find_crew_spawns(vessel)
	for(var/datum/job/away_mission/job as anything in candidates)
		var/list/job_spawns = spawns[job.type]
		if(length(job_spawns) < job.spawn_positions)
			log_mapping("Roundstart away mission [name] lacks crew spawn points for [job.title]")
			return FALSE
		job_spawns.Cut(job.spawn_positions + 1)
		shuffle_inplace(job_spawns)

	var/has_crew = FALSE
	if(allow_all || !SSjob.popcap_reached(length(crew_jobs) - 1))
		var/list/full_crew = match_full_crew(rank_crew_candidates(candidates))
		for(var/mob/dead/new_player/player as anything in full_crew)
			var/datum/job/away_mission/job = full_crew[player]
			if(assign_seat(job, player, spawns[job.type], allow_all, vessel))
				has_crew = TRUE
	if(!has_crew && !fill_optional_seats(candidates, spawns, allow_all, vessel, first_only = TRUE))
		return FALSE

	if(isnull(optional_assignments))
		fill_optional_seats(candidates, spawns, allow_all, vessel)
	else
		optional_assignments[vessel || src] = CALLBACK(src, PROC_REF(fill_optional_seats), candidates, spawns, allow_all, vessel)
	return TRUE

/// Fill vacancies in preference order, optionally stopping once the hull has its first volunteer.
/datum/roundstart_away_mission/proc/fill_optional_seats(list/candidates, list/spawns, allow_all, obj/docking_port/mobile/overmap_ship/vessel, first_only = FALSE)
	if(!fixed_site_area && QDELETED(vessel))
		return
	var/list/ranked = rank_crew_candidates(candidates)
	for(var/priority in JP_HIGH to JP_LOW step -1)
		for(var/datum/job/away_mission/job as anything in ranked)
			var/list/levels = ranked[job]
			for(var/mob/dead/new_player/player as anything in levels[priority])
				if(assign_seat(job, player, spawns[job.type], allow_all, vessel) && first_only)
					return TRUE

/// The ban check already ran in find_crew. Recheck readiness and the live profile without yielding here.
/datum/roundstart_away_mission/proc/assign_seat(datum/job/away_mission/job, mob/dead/new_player/player, list/spawns, allow_all, obj/docking_port/mobile/overmap_ship/vessel)
	if(!length(spawns) || job.current_positions >= job.total_positions || (!allow_all && SSjob.popcap_reached()))
		return FALSE
	if(!fixed_site_area && (QDELETED(vessel) || !vessel.has_away_vacancy(job)))
		return FALSE
	if(QDELETED(player) || !player.is_ready_to_play() || !is_unassigned_job(player.mind?.assigned_role) || !(player in SSjob.unassigned))
		return FALSE
	var/client/player_client = GET_CLIENT(player)
	if(!player_client?.prefs.get_away_job_priority(job) || !SSjob.assign_role(player, job, do_eligibility_checks = FALSE))
		return FALSE
	LAZYSET(job.roundstart_spawns, player, spawns[length(spawns)])
	spawns.len--
	if(vessel)
		vessel.record_away_crew(player.mind)
	return TRUE

/obj/docking_port/mobile/overmap_ship
	/// Weak mind references to reservations aboard this hull, indexed by mind.
	var/list/away_crew

/datum/mind
	/// Hull that owns this player's mission vacancy, independent of their physical location.
	var/datum/weakref/away_mission_ship

/// Count occupied and reserved seats for this role on this particular hull.
/obj/docking_port/mobile/overmap_ship/proc/count_away_crew(datum/job/away_mission/job)
	var/occupied = 0
	for(var/datum/weakref/mind_ref as anything in away_crew)
		var/datum/mind/occupant = mind_ref.resolve()
		if(occupant?.assigned_role == job)
			occupied++
	return occupied

/// Return whether this hull has a vacancy for the requested crew role.
/obj/docking_port/mobile/overmap_ship/proc/has_away_vacancy(datum/job/away_mission/job)
	return count_away_crew(job) < initial(job.total_positions)

/// Record the same reservation on the hull and the mind so rollback or cryo can release it.
/obj/docking_port/mobile/overmap_ship/proc/record_away_crew(datum/mind/crew_mind)
	crew_mind.release_away_mission_seat()
	LAZYOR(away_crew, WEAKREF(crew_mind))
	crew_mind.away_mission_ship = WEAKREF(src)

/// Release this mind's own hull position even if they entered a cryopod elsewhere.
/datum/mind/proc/release_away_mission_seat()
	var/obj/docking_port/mobile/overmap_ship/vessel = away_mission_ship?.resolve()
	if(vessel)
		LAZYREMOVE(vessel.away_crew, WEAKREF(src))
	away_mission_ship = null

/// An uncommitted roundstart seat goes back to its volunteer. Latejoin handles its own job counter on failure.
/obj/docking_port/mobile/overmap_ship/proc/release_rejected_away_crew()
	for(var/datum/weakref/mind_ref as anything in away_crew?.Copy())
		var/datum/mind/person = mind_ref.resolve()
		if(person?.away_mission_ship?.resolve() != src)
			continue
		person.release_away_mission_seat()
		var/datum/job/away_mission/job = person.assigned_role
		if(!istype(job))
			continue
		for(var/mob/dead/new_player/player as anything in job.roundstart_spawns)
			if(player.mind != person)
				continue
			LAZYREMOVE(job.roundstart_spawns, player)
			job.current_positions = max(0, job.current_positions - 1)
			person.set_assigned_role(SSjob.get_job_type(/datum/job/unassigned))
			QDEL_NULL(player.assigned_job_character)
			if(player.is_ready_to_play())
				SSjob.unassigned |= player
			break

/// Find a walkable arrival tile next to the destination's mapped cryopod.
/datum/roundstart_away_mission/proc/find_latejoin_spawn(obj/docking_port/mobile/overmap_ship/vessel)
	var/list/arrival_areas
	if(fixed_site_area)
		var/area/site = GLOB.areas_by_type[fixed_site_area]
		if(QDELETED(site))
			return null
		arrival_areas = list(site)
	else
		// The loader validates the actual cryopod of a new hull before publishing it in the fleet.
		var/datum/overmap/navigation/space/navigation = vessel?.overmap_ship?.navigation
		if(QDELETED(vessel) || QDELETED(navigation) || !navigation.is_operational() || navigation.relocating)
			return null
		arrival_areas = vessel.shuttle_areas
	for(var/area/compartment as anything in arrival_areas)
		for(var/obj/machinery/cryopod/away_mission/pod in compartment)
			if(QDELETED(pod) || !is_crew_destination(pod, vessel))
				continue
			var/turf/destination = get_step(pod, pod.dir)
			if(isfloorturf(destination) && is_crew_destination(destination, vessel) && !destination.is_blocked_turf(exclude_mobs = TRUE))
				return destination
	return null

/// Resolve the exact offered hull, or the first boardable hull for an automatic request.
/datum/roundstart_away_mission/proc/find_boardable_ship(datum/job/away_mission/job, list/vessels, away_target)
	for(var/obj/docking_port/mobile/overmap_ship/vessel as anything in vessels)
		if(!isnull(away_target) && REF(vessel) != away_target)
			continue
		if(vessel.has_away_vacancy(job) && find_latejoin_spawn(vessel))
			return vessel
	return null

/// Reserve a vacancy on the requested hull, or load a new one when no existing hull can board the role.
/mob/dead/new_player/proc/prepare_away_latejoin_spawn(datum/job/away_mission/job, client/requester, datum/mind/request_mind, editing_slot, away_target)
	var/datum/roundstart_away_mission/mission = job.get_away_mission()
	if(!mission?.get_instance_limit())
		return null
	if(mission.fixed_site_area)
		if((!isnull(away_target) && away_target != REF(mission)) || !is_away_latejoin_claim_current(job, requester, request_mind, editing_slot))
			return null
		return mission.find_latejoin_spawn()
	// Another accepted claim may still be preparing or rejecting a copy.
	UNTIL(!SSovermap.is_loading_ship() || !is_latejoin_request_current(requester, request_mind, editing_slot) || !SSticker.IsRoundInProgress())
	if(!is_away_latejoin_claim_current(job, requester, request_mind, editing_slot))
		return null
	var/list/destination = list()
	var/list/vessels = mission.get_loaded_ships()
	if(away_target == REF(mission))
		if(mission.find_boardable_ship(job, vessels))
			return null
	else
		var/obj/docking_port/mobile/overmap_ship/vessel = mission.find_boardable_ship(job, vessels, away_target)
		if(vessel && validate_away_latejoin(job, mission, requester, request_mind, editing_slot, destination, vessel))
			return destination[1]
		if(!isnull(away_target))
			return null
	if(!mission.allow_latejoin_launch || length(vessels) >= mission.get_instance_limit())
		return null
	var/datum/callback/validate_claim = CALLBACK(src, PROC_REF(validate_away_latejoin), job, mission, requester, request_mind, editing_slot, destination)
	try
		if(SSovermap.load_ship_template(mission.map_path, validate_claim, new_instance = TRUE))
			return destination[1]
	catch(var/exception/load_error)
		log_mapping("Latejoin away mission [mission.name] failed to load: [load_error]")
	return null

/// The reservation must still belong to this lobby request when the loader opens a deck.
/mob/dead/new_player/proc/is_away_latejoin_claim_current(datum/job/away_mission/job, client/requester, datum/mind/request_mind, editing_slot)
	return is_latejoin_request_current(requester, request_mind, editing_slot) && spawning && request_mind.assigned_role == job && !get_latejoin_block_message(skip_arrivals_checks = TRUE)

/// Validate the original claim after mapping yields. A failed claim discards a freshly loaded hull.
/mob/dead/new_player/proc/validate_away_latejoin(datum/job/away_mission/job, datum/roundstart_away_mission/mission, client/requester, datum/mind/request_mind, editing_slot, list/destination, obj/docking_port/mobile/overmap_ship/vessel)
	if(!is_away_latejoin_claim_current(job, requester, request_mind, editing_slot) || !mission.can_board() || !mission.get_instance_limit() || !vessel.has_away_vacancy(job))
		return FALSE
	var/turf/arrival = mission.find_latejoin_spawn(vessel)
	if(!arrival)
		return FALSE
	vessel.record_away_crew(request_mind)
	destination += arrival
	return TRUE

/// Group for latejoin and job bans. Its roles stay outside the station job lists.
/datum/job_department/away_missions
	department_name = "Вне станции"
	ui_color = "#6681a5"

/// Build the off-station group from the same server-owned mission pool used for staging.
/datum/controller/subsystem/job/proc/get_away_mission_department(available_only = FALSE)
	var/datum/job_department/away_missions/department = new
	for(var/datum/roundstart_away_mission/mission as anything in roundstart_away_missions())
		if(available_only && !mission.get_instance_limit())
			continue
		for(var/job_type in mission.crew_jobs)
			var/datum/job/away_mission/job = get_job_type(job_type)
			if(job)
				department.department_jobs |= job
	return department

/// Independent job priorities for the current character, stored under the original opt-in key.
/datum/preference/away_mission_job_priorities
	savefile_key = "away_mission_role"
	savefile_identifier = PREFERENCE_CHARACTER
	can_randomize = FALSE
	should_update_preview = FALSE

/datum/preference/away_mission_job_priorities/create_default_value()
	return list()

/datum/preference/away_mission_job_priorities/deserialize(input, datum/preferences/preferences)
	// A single role from an older profile becomes its highest preference.
	if(istext(input))
		var/old_title = input
		input = list()
		input[old_title] = JP_HIGH
	var/list/priorities = list()
	if(!islist(input))
		return priorities
	var/has_high = FALSE
	for(var/title in input)
		if(!istext(title))
			continue
		var/datum/job/away_mission/job = SSjob.get_job(title)
		var/level = input[title]
		if(!istype(job) || !job.get_away_mission() || !(level in list(JP_LOW, JP_MEDIUM, JP_HIGH)))
			continue
		if(level == JP_HIGH)
			level = has_high ? JP_MEDIUM : JP_HIGH
			has_high = TRUE
		priorities[title] = level
	return priorities

/datum/preference/away_mission_job_priorities/is_valid(value, datum/preferences/preferences)
	return islist(value)

/datum/preference/away_mission_job_priorities/is_accessible(datum/preferences/preferences)
	return ..() && !!SSmapping.current_map?.overmap

/datum/preference/away_mission_job_priorities/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	return

/// Whether the current profile volunteers for any off-station job on this map.
/datum/preferences/proc/has_away_job_preferences()
	if(!SSmapping.current_map?.overmap)
		return FALSE
	var/list/priorities = read_preference(/datum/preference/away_mission_job_priorities)
	for(var/title in priorities)
		var/datum/job/away_mission/job = SSjob.get_job(title)
		if(!istype(job))
			continue
		var/datum/roundstart_away_mission/mission = job.get_away_mission()
		if(mission?.get_instance_limit())
			return TRUE
	return FALSE

/// Off-station priority of the current profile for a particular crew job.
/datum/preferences/proc/get_away_job_priority(datum/job/away_mission/job)
	var/list/priorities = read_preference(/datum/preference/away_mission_job_priorities)
	return priorities[job.title]

/datum/preference_middleware/away_missions
	action_delegations = list("set_away_job_preference" = PROC_REF(set_away_job_preference))

/datum/preference_middleware/away_missions/proc/set_away_job_preference(list/params, mob/user)
	var/title = params["job"]
	var/level = params["level"]
	if(!istext(title) || (!isnull(level) && !(level in list(JP_LOW, JP_MEDIUM, JP_HIGH))))
		return FALSE
	var/datum/job/away_mission/job = SSjob.get_job(title)
	var/datum/preference/preference = GLOB.preference_entries[/datum/preference/away_mission_job_priorities]
	if(!istype(job) || !job.get_away_mission() || !preference.is_accessible(preferences))
		return FALSE
	var/list/priorities = preferences.read_preference(preference.type)
	priorities = priorities.Copy()
	if(level == JP_HIGH)
		for(var/other_job in priorities)
			if(priorities[other_job] == JP_HIGH)
				priorities[other_job] = JP_MEDIUM
	if(isnull(level))
		priorities -= title
	else
		priorities[title] = level
	return preferences.update_preference(preference, priorities)

/// Present the same mission and slot declarations the roundstart draw uses.
/datum/preference_middleware/away_missions/get_ui_static_data(mob/user)
	if(!SSmapping.current_map?.overmap)
		return null
	var/list/missions = list()
	for(var/datum/roundstart_away_mission/mission as anything in roundstart_away_missions())
		var/list/roles = list()
		for(var/job_type in mission.crew_jobs)
			var/datum/job/away_mission/job = SSjob.get_job_type(job_type)
			if(job && job.spawn_positions > 0)
				roles += list(list(
					"title" = job.title,
					"display_title" = job.away_display_title,
					"description" = job.description,
					"slots" = job.spawn_positions,
				))
		if(length(roles))
			missions += list(list("name" = mission.name, "color" = /datum/job_department/away_missions::ui_color, "roles" = roles))
	return list("away_missions" = missions)

/** Ship crew job, excluded from station staffing, arrivals and manifest. */
/datum/job/away_mission
	abstract_type = /datum/job/away_mission
	job_flags = JOB_EQUIP_RANK | JOB_ASSIGN_QUIRKS | JOB_ANTAG_BLACKLISTED | JOB_CANNOT_OPEN_SLOTS
	required_donator_level = 0
	random_spawns_possible = FALSE
	allow_bureaucratic_error = FALSE
	spawn_positions = 1
	total_positions = 1
	/// Exact board positions indexed by the lobby player assigned to them.
	var/list/roundstart_spawns
	/// Optional label shown to the player independently of the saved job title.
	var/away_display_title

/datum/job/away_mission/config_check()
	return type != abstract_type && ..()

/// Find the mission that owns this crew job.
/datum/job/away_mission/proc/get_away_mission()
	for(var/datum/roundstart_away_mission/mission as anything in roundstart_away_missions())
		if(type in mission.crew_jobs)
			return mission
	return null

/// Both the patrol crew and anyone presenting their credentials are limited to ship funds.
/mob/proc/uses_patrol_budget()
	var/datum/job/away_mission/job = mind?.assigned_role
	if(istype(job) && istype(job.get_away_mission(), /datum/roundstart_away_mission/nt_patrol))
		return TRUE
	return ACCESS_NT_PATROL in get_access()

/datum/job/away_mission/special_check_latejoin(client/latejoin)
	var/datum/roundstart_away_mission/mission = get_away_mission()
	return ..() && SSmapping.current_map?.overmap && SSovermap.initialized && mission?.can_board() && mission.get_instance_limit()

/datum/job/away_mission/get_roundstart_spawn_point(mob/dead/new_player/player)
	var/turf/destination = LAZYACCESS(roundstart_spawns, player)
	LAZYREMOVE(roundstart_spawns, player)
	return destination

/datum/job/away_mission/get_spawn_message_information()
	. = ..()
	.[1] = "<b>Ваша роль на борту: [away_display_title || title].</b>\n"

/datum/job/away_mission/after_spawn(mob/living/spawned, client/player_client)
	. = ..()
	var/datum/roundstart_away_mission/mission = get_away_mission()
	if(mission?.briefing_type)
		var/datum/memory/briefing = spawned.add_mob_memory(mission.briefing_type)
		if(briefing)
			to_chat(player_client || spawned, boxed_message(span_notice(briefing.name)))

/datum/memory/key/nt_patrol_orders
	memory_flags = MEMORY_FLAG_NOMOOD | MEMORY_FLAG_NOLOCATION | MEMORY_FLAG_NOPERSISTENCE | MEMORY_SKIP_UNCONSCIOUS | MEMORY_NO_STORY

/datum/memory/key/nt_patrol_orders/get_names()
	var/orders = "Патрулируйте сектор. Выполняйте приказы Центрального командования и согласовывайте с ним действия эсминца. \
		Припасы оплачивает эсминец. На торговом узле выберите личные наличные и возьмите в активную руку голочип или купюры."
	var/datum/job/job = memorizer_mind.assigned_role
	if(istype(job, /datum/job/away_mission/nt_patrol_commander))
		orders += " Вы распоряжаетесь бюджетом на содержание эсминца. Нанотрейзен перечисляет на счёт вашей ID-карты \
			[STARTING_PAYCHECKS * job.paycheck] кредитов при вступлении в должность и по [job.paycheck] каждые [SSeconomy.wait / (1 MINUTES)] минут. \
			Закупайте на эти средства боеприпасы, материалы для ремонта и другие корабельные припасы."
	return list(orders)

/datum/job/away_mission/nt_patrol_commander
	title = "Командир патруля НТ"
	description = "Координирует экипаж и закупает припасы на довольствие от Нанотрейзен."
	paycheck = 1000
	externally_funded_paycheck = TRUE
	outfit = /datum/outfit/job/nt_patrol/commander

/// Patrol crew member responsible for navigation and docking.
/datum/job/away_mission/nt_patrol_pilot
	title = "Пилот патруля НТ"
	description = "Управляет эсминцем, прокладывает курс и выполняет стыковку."
	supervisors = "командиром патруля НТ"
	outfit = /datum/outfit/job/nt_patrol/pilot

/datum/job/away_mission/nt_patrol_engineer
	title = "Бортинженер патруля НТ"
	description = "Поддерживает работу двигателей, энергосети и систем жизнеобеспечения."
	supervisors = "командиром патруля НТ"
	outfit = /datum/outfit/job/nt_patrol/engineer

/datum/job/away_mission/nt_patrol_medic
	title = "Фельдшер патруля НТ"
	description = "Оказывает первую помощь и ведёт бортовой медотсек."
	supervisors = "командиром патруля НТ"
	outfit = /datum/outfit/job/nt_patrol/medic

/datum/job/away_mission/nt_patrol_officer
	title = "Патрульный НТ"
	description = "Охраняет экипаж и сопровождает досмотровую группу."
	supervisors = "командиром патруля НТ"
	spawn_positions = 5
	total_positions = 5
	outfit = /datum/outfit/job/nt_patrol
	auto_deadmin_role_flags = DEADMIN_POSITION_SECURITY

/datum/job/away_mission/nt_patrol_officer/is_role_banned(player_key)
	return is_banned_from(player_key, list(title, JOB_SECURITY_OFFICER))

/datum/job/away_mission/nt_patrol_officer/deputy
	title = "Заместитель командира патруля НТ"
	description = "Координирует патрульных и принимает командование эсминцем в отсутствие командира."
	spawn_positions = 1
	total_positions = 1
	outfit = /datum/outfit/job/nt_patrol/deputy

/// Map marker for a walkable, job-specific starting position aboard an away mission.
/obj/effect/landmark/away_mission
	/// Crew job type placed here when the mission starts.
	var/datum/job/away_mission/job_type

/obj/effect/landmark/away_mission/nt_patrol_commander
	job_type = /datum/job/away_mission/nt_patrol_commander

/obj/effect/landmark/away_mission/nt_patrol_deputy
	job_type = /datum/job/away_mission/nt_patrol_officer/deputy

/// Pilot's starting position next to the helm.
/obj/effect/landmark/away_mission/nt_patrol_pilot
	job_type = /datum/job/away_mission/nt_patrol_pilot

/obj/effect/landmark/away_mission/nt_patrol_engineer
	job_type = /datum/job/away_mission/nt_patrol_engineer

/obj/effect/landmark/away_mission/nt_patrol_medic
	job_type = /datum/job/away_mission/nt_patrol_medic

/obj/effect/landmark/away_mission/nt_patrol_officer
	job_type = /datum/job/away_mission/nt_patrol_officer

/// Patrol cards use the CentCom casing and take their credentials from the crew job.
/obj/item/card/id/advanced/nt_patrol
	desc = "Служебная ID-карта экипажа патрульного эсминца Нанотрейзен."
	icon_state = "card_centcom"
	assigned_icon_state = "assigned_centcom"

/// Patrol credentials have the station and CentCom access shared by ERT field teams.
/datum/id_trim/nt_patrol
	assignment = "Патрульный эсминец НТ"
	trim_state = "trim_centcom"
	department_color = COLOR_CENTCOM_BLUE
	subdepartment_color = COLOR_CENTCOM_BLUE

/datum/id_trim/nt_patrol/New()
	. = ..()
	var/list/station_access = SSid_access.get_region_access_list(list(REGION_ALL_STATION))
	station_access.RemoveAll(ACCESS_CHANGE_IDS, ACCESS_BUDGET)
	access |= list(ACCESS_NT_PATROL, ACCESS_CENT_GENERAL, ACCESS_CENT_SPECOPS, ACCESS_CENT_LIVING) | station_access

/// Shipboard security and command share access to the special equipment locker.
/datum/id_trim/nt_patrol/armory
	assignment = /datum/job/away_mission/nt_patrol_officer::title
	trim_state = "trim_securityofficer"
	subdepartment_color = COLOR_SECURITY_RED
	sechud_icon_state = SECHUD_SECURITY_RESPONSE_OFFICER
	access = list("nt_patrol_armory")

/datum/id_trim/nt_patrol/armory/commander
	assignment = /datum/job/away_mission/nt_patrol_commander::title
	trim_state = "trim_ert_commander"
	subdepartment_color = COLOR_CENTCOM_BLUE
	sechud_icon_state = SECHUD_EMERGENCY_RESPONSE_TEAM_COMMANDER

/datum/id_trim/nt_patrol/armory/deputy
	assignment = /datum/job/away_mission/nt_patrol_officer/deputy::title
	sechud_icon_state = SECHUD_NT_PATROL_DEPUTY

/// Patrol credentials identifying the ship's pilot.
/datum/id_trim/nt_patrol/pilot
	assignment = /datum/job/away_mission/nt_patrol_pilot::title
	sechud_icon_state = SECHUD_CENTCOM

/datum/id_trim/nt_patrol/engineer
	assignment = /datum/job/away_mission/nt_patrol_engineer::title
	trim_state = "trim_stationengineer"
	subdepartment_color = COLOR_ENGINEERING_ORANGE
	sechud_icon_state = SECHUD_ENGINEERING_RESPONSE_OFFICER
	access = list(ACCESS_CENT_STORAGE)

/datum/id_trim/nt_patrol/medic
	assignment = /datum/job/away_mission/nt_patrol_medic::title
	trim_state = "trim_medicaldoctor"
	subdepartment_color = COLOR_MEDICAL_BLUE
	sechud_icon_state = SECHUD_MEDICAL_RESPONSE_OFFICER
	access = list(ACCESS_CENT_MEDICAL)

/// Standard patrol uniform and protective gear.
/datum/outfit/job/nt_patrol
	name = "Патрульный НТ"
	jobtype = /datum/job/away_mission/nt_patrol_officer
	id = /obj/item/card/id/advanced/nt_patrol
	id_trim = /datum/id_trim/nt_patrol/armory
	ear_right = /obj/item/radio/headset/nt_patrol
	uniform = /obj/item/clothing/under/rank/centcom/military/ert
	shoes = /obj/item/clothing/shoes/combat/swat
	gloves = /obj/item/clothing/gloves/combat
	mask = /obj/item/clothing/mask/gas/sechailer/swat
	glasses = /obj/item/clothing/glasses/hud/security/sunglasses
	head = /obj/item/clothing/head/helmet/marine/security
	suit = /obj/item/clothing/suit/armor/vest/marine/security
	suit_store = /obj/item/gun/ballistic/automatic/laser
	belt = /obj/item/storage/belt/military/assault/ert/full_red_security
	l_pocket = /obj/item/modular_computer/pda/crew
	pda_slot = ITEM_SLOT_LPOCKET
	r_pocket = /obj/item/flashlight/seclite
	backpack = /obj/item/storage/backpack/ert/security
	box = /obj/item/storage/box/survival/centcom
	implants = list(/obj/item/implant/mindshield)
	backpack_contents = list(
		/obj/item/melee/baton/security/loaded/hos = 1,
		/obj/item/storage/box/handcuffs = 1,
	)

/datum/outfit/job/nt_patrol/commander
	name = "Командир патруля НТ"
	jobtype = /datum/job/away_mission/nt_patrol_commander
	id_trim = /datum/id_trim/nt_patrol/armory/commander
	head = /obj/item/clothing/head/helmet/marine
	suit = /obj/item/clothing/suit/armor/vest/marine
	suit_store = /obj/item/gun/energy/e_gun/nuclear
	belt = /obj/item/storage/belt/military/assault/ert/full_red_commander
	backpack = /obj/item/storage/backpack/ert
	backpack_contents = list(
		/obj/item/melee/baton/security/loaded/hos = 1,
		/obj/item/clothing/head/beret/ert/red = 1,
		/obj/item/stamp/nt_fleet = 1,
	)

/datum/outfit/job/nt_patrol/deputy
	name = "Заместитель командира патруля НТ"
	jobtype = /datum/job/away_mission/nt_patrol_officer/deputy
	id_trim = /datum/id_trim/nt_patrol/armory/deputy

/// Patrol pilot's flight gear.
/datum/outfit/job/nt_patrol/pilot
	name = "Пилот патруля НТ"
	jobtype = /datum/job/away_mission/nt_patrol_pilot
	id_trim = /datum/id_trim/nt_patrol/pilot
	suit_store = null
	belt = null
	backpack_contents = null

/datum/outfit/job/nt_patrol/engineer
	name = "Бортинженер патруля НТ"
	jobtype = /datum/job/away_mission/nt_patrol_engineer
	id_trim = /datum/id_trim/nt_patrol/engineer
	uniform = /obj/item/clothing/under/rank/centcom/military/eng/ert
	head = /obj/item/clothing/head/helmet/swat/nanotrasen
	suit = /obj/item/clothing/suit/armor/swat/ert
	suit_store = /obj/item/gun/energy/disabler/smg
	glasses = /obj/item/clothing/glasses/welding/up
	belt = /obj/item/storage/belt/utility/full/powertools
	r_pocket = /obj/item/rcd_ammo/large
	backpack = /obj/item/storage/backpack/ert/engineer
	backpack_contents = list(
		/obj/item/construction/rcd/loaded = 1,
		/obj/item/pipe_dispenser = 1,
	)
	skillchips = list(/obj/item/skillchip/job/engineer)

/datum/outfit/job/nt_patrol/medic
	name = "Фельдшер патруля НТ"
	jobtype = /datum/job/away_mission/nt_patrol_medic
	id_trim = /datum/id_trim/nt_patrol/medic
	uniform = /obj/item/clothing/under/rank/medical/doctor
	head = /obj/item/clothing/head/helmet/swat/nanotrasen
	suit = /obj/item/clothing/suit/armor/swat/ert
	suit_store = /obj/item/gun/energy/disabler
	glasses = /obj/item/clothing/glasses/hud/health/sunglasses
	belt = /obj/item/defibrillator/compact/loaded
	r_pocket = /obj/item/healthanalyzer/advanced
	backpack = /obj/item/storage/backpack/ert/medical
	backpack_contents = list(
		/obj/item/storage/medkit/regular = 1,
		/obj/item/storage/medkit/surgery = 1,
		/obj/item/sensor_device = 1,
		/obj/item/stack/medical/wrap/gauze/twelve = 1,
		/obj/item/tourniquet = 1,
		/obj/item/bonesetter = 1,
		/obj/item/reagent_containers/syringe = 1,
		/obj/item/reagent_containers/cup/bottle/ammoniated_mercury = 1,
		/obj/item/reagent_containers/cup/bottle/formaldehyde = 1,
	)
	skillchips = list(/obj/item/skillchip/entrails_reader)
