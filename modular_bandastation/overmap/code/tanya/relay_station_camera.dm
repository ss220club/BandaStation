/obj/machinery/tanya_relay
	/// Station camera last selected as a starting point for the relay eye.
	var/datum/weakref/station_camera_ref

/// Admit only an enabled station camera from the ordinary AI network.
/obj/machinery/tanya_relay/proc/valid_station_camera(obj/machinery/camera/camera)
	return !QDELETED(camera) && (camera in SScameras.cameras) && is_station_level(camera.z) \
		&& (CAMERANET_NETWORK_SS13 in camera.network) && camera.can_use()

/obj/machinery/tanya_relay/proc/set_station_camera(obj/machinery/camera/camera)
	if(!can_operate(operator) || !valid_station_camera(camera))
		return FALSE
	clear_camera()
	station_camera_ref = WEAKREF(camera)
	camera_eye = new(get_turf(camera), src)
	camera_eye.assign_user(operator)
	camera_eye.refresh_fog()
	return TRUE

/// Find an authorized camera with live line of sight to this station tile.
/obj/machinery/tanya_relay/proc/station_camera_covering(turf/tile)
	if(!tile || !is_station_level(tile.z))
		return null
	var/obj/machinery/camera/current = station_camera_ref?.resolve()
	if(valid_station_camera(current) && current.z == tile.z && length(current.can_see() & list(tile)))
		return current
	var/datum/camerachunk/chunk = SScameras.generate_chunk(tile.x, tile.y, tile.z)
	for(var/obj/machinery/camera/candidate as anything in chunk?.cameras["[tile.z]"])
		if(candidate != current && valid_station_camera(candidate) && length(candidate.can_see() & list(tile)))
			return candidate
	return null

/// Combine only ordinary station cameras in the eye's viewport, excluding private networks.
/obj/machinery/tanya_relay/proc/station_camera_coverage(list/bounds, z_level)
	var/list/turf/covered = list()
	if(!is_station_level(z_level))
		return covered
	var/list/obj/machinery/camera/candidates = list()
	for(var/chunk_x = FLOOR(bounds[1], CHUNK_SIZE); chunk_x <= bounds[3]; chunk_x += CHUNK_SIZE)
		for(var/chunk_y = FLOOR(bounds[2], CHUNK_SIZE); chunk_y <= bounds[4]; chunk_y += CHUNK_SIZE)
			var/datum/camerachunk/chunk = SScameras.generate_chunk(max(1, chunk_x), max(1, chunk_y), z_level)
			var/list/chunk_cameras = chunk?.cameras["[z_level]"]
			if(length(chunk_cameras))
				candidates |= chunk_cameras
	for(var/obj/machinery/camera/candidate as anything in candidates)
		if(!valid_station_camera(candidate))
			continue
		for(var/turf/tile as anything in candidate.can_see())
			if(tile.z == z_level && ISINRANGE(tile.x, bounds[1], bounds[3]) && ISINRANGE(tile.y, bounds[2], bounds[4]))
				covered[tile] = TRUE
	return covered

/// The portable feed can authorize deployment without granting remote machinery access.
/obj/machinery/tanya_relay/proc/deployment_camera_sees(turf/tile)
	if(!turf_in_camera_viewport(tile))
		return FALSE
	if(camera_sees(tile))
		return TRUE
	for(var/obj/item/tanya_normandy_camera/source as anything in normandy_cameras)
		var/turf/origin = source.transmission_turf(src)
		if(origin && origin.z == tile.z && get_dist(origin, tile) <= MAX_CAMERA_RANGE && (tile in view(MAX_CAMERA_RANGE, origin)))
			return TRUE
	return FALSE

/// Central Command can deploy onto safe terrain covered by its tactical camera network.
/obj/machinery/tanya_relay/proc/camera_deployment_turf(turf/tile, station_pod = FALSE)
	return istype(src, /obj/machinery/tanya_relay/centcom) && deployment_camera_sees(tile) \
		&& !(locate(/obj/effect/pod_landingzone/tanya_payload) in tile) \
		&& (station_pod ? pod_landing_turf(tile) : is_safe_turf(tile, no_teleport = TRUE))

/mob/living/basic/tanya_operator/can_interact_with(atom/target, treat_mob_as_adjacent)
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	return relay?.camera_sees(target)

/mob/living/basic/tanya_operator/default_can_use_topic(src_object)
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	if(!isatom(src_object) || !relay?.camera_sees(src_object))
		return UI_CLOSE
	return shared_ui_interaction(src_object)

/// Dispatch existing AI handlers after checking the relay role, active camera, and machine access.
/obj/machinery/tanya_relay/proc/handle_camera_machine_click(obj/machinery/machine, list/modifiers)
	if(!camera_sees(machine) || !machine.can_interact(operator))
		return
	if(LAZYACCESS(modifiers, SHIFT_CLICK) && !LAZYACCESS(modifiers, CTRL_CLICK))
		if(!machine.AIShiftClick(operator))
			operator.examinate(machine)
		return
	if(LAZYACCESS(modifiers, CTRL_CLICK))
		if(LAZYACCESS(modifiers, SHIFT_CLICK))
			machine.AICtrlShiftClick(operator)
		else
			machine.AICtrlClick(operator)
		return
	if(LAZYACCESS(modifiers, ALT_CLICK))
		machine.ai_click_alt(operator)
		return
	if(LAZYACCESS(modifiers, RIGHT_CLICK))
		if(machine.attack_ai_secondary(operator, modifiers) != SECONDARY_ATTACK_CALL_NORMAL)
			return
	if(SEND_SIGNAL(machine, COMSIG_ATOM_ATTACK_AI, operator) & COMPONENT_CANCEL_ATTACK_CHAIN)
		return
	machine.attack_ai(operator)

/datum/action/innate/tanya_cameras
	name = "Камеры"
	desc = "Открыть камеры отряда, станции и подключённых передатчиков."
	button_icon = 'modular_bandastation/overmap/icons/droid_relay_actions.dmi'
	button_icon_state = "panel"

/datum/action/innate/tanya_cameras/Activate()
	var/mob/living/basic/tanya_operator/operator = owner
	var/obj/machinery/tanya_relay/relay = operator.tanya_ref?.resolve()
	if(!relay?.can_operate(operator))
		return
	var/list/choices = list()
	for(var/mob/living/basic/tanya_droid/unit as anything in relay.droids)
		if(relay.reaches(unit) && !unit.is_blind())
			choices["Дроиды · [unit.network_name()]"] = unit
	for(var/obj/item/tanya_normandy_camera/source as anything in relay.normandy_cameras)
		if(source.transmission_turf(relay))
			var/label = choices[source.feed_name] ? "[source.feed_name] · [length(choices) + 1]" : source.feed_name
			choices[label] = source
	for(var/obj/machinery/camera/camera as anything in SScameras.cameras)
		if(relay.valid_station_camera(camera))
			choices["Камеры станции · [camera.c_tag || camera.name] · [length(choices) + 1]"] = camera
	choices["Вернуться в реле"] = relay
	var/choice = tgui_input_list(operator, "Выберите источник обзора", "Камеры", choices)
	if(QDELETED(relay) || owner != operator || !relay.can_operate(operator))
		return
	var/atom/source = choices[choice]
	if(source == relay)
		relay.clear_camera()
	else if(istype(source, /mob/living/basic/tanya_droid))
		relay.set_camera(source)
	else if(istype(source, /obj/machinery/camera))
		relay.set_station_camera(source)
	else if(istype(source, /obj/item/tanya_normandy_camera))
		relay.set_normandy_camera(source)
