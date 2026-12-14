/mob/eye/camera/remote/tanya
	name = "тактическая камера реле"
	use_visibility = FALSE
	/// The client holding the private fog images and drag signal registrations.
	var/client/observer_client
	/// Opaque camera images indexed by the turf they cover.
	var/list/image/fog = list()
	/// Visible turfs in the viewport, updated on both movement and the camera tick.
	var/list/turf/visible_tiles = list()
	/// World tile under the pressed button before any dragging.
	var/turf/drag_start_turf
	/// Which button initiated the current gesture.
	var/drag_button
	/// True once the client actually drags, independent of targets moving under the cursor.
	var/selection_dragged = FALSE
	COOLDOWN_DECLARE(pan_cooldown)

/mob/eye/camera/remote/tanya/assign_user(mob/living/new_user)
	var/obj/machinery/tanya_relay/relay = origin_ref?.resolve()
	if(new_user && (new_user != relay?.operator || !relay.can_operate(new_user)))
		return FALSE
	var/mob/living/previous_user = user_ref?.resolve()
	var/turf/camera_turf = get_turf(src)
	var/turf/previous_body = get_turf(previous_user)
	if(previous_user && camera_turf?.z != previous_body?.z)
		previous_user.on_looking_z_level_change(camera_turf, previous_body)
	if(observer_client)
		UnregisterSignal(observer_client, list(COMSIG_CLIENT_MOUSEDOWN, COMSIG_CLIENT_MOUSEDRAG, COMSIG_CLIENT_MOUSEUP))
		observer_client.images -= assoc_to_values(fog)
		observer_client = null
	QDEL_LIST_ASSOC_VAL(fog)
	visible_tiles.Cut()
	drag_start_turf = null
	drag_button = null
	selection_dragged = FALSE
	. = ..()
	var/turf/new_body = get_turf(new_user)
	if(new_user && new_body?.z != camera_turf?.z)
		new_user.on_looking_z_level_change(new_body, camera_turf)
	if(new_user?.client)
		observer_client = new_user.client
		RegisterSignal(observer_client, COMSIG_CLIENT_MOUSEDOWN, PROC_REF(selection_started))
		RegisterSignal(observer_client, COMSIG_CLIENT_MOUSEDRAG, PROC_REF(selection_moved))
		RegisterSignal(observer_client, COMSIG_CLIENT_MOUSEUP, PROC_REF(selection_finished))
		START_PROCESSING(SSfastprocess, src)
	else
		STOP_PROCESSING(SSfastprocess, src)

/mob/eye/camera/remote/tanya/setLoc(turf/destination, force_update = FALSE)
	var/turf/old_turf = get_turf(src)
	. = ..()
	var/turf/new_turf = get_turf(src)
	if(old_turf?.z != new_turf?.z)
		var/mob/living/viewer = user_ref?.resolve()
		viewer?.on_looking_z_level_change(old_turf, new_turf)

/mob/eye/camera/remote/tanya/Destroy()
	STOP_PROCESSING(SSfastprocess, src)
	return ..()

/mob/eye/camera/remote/tanya/update_remote_sight(mob/living/user)
	. = ..()
	// The private fog masks geometry outside the relay's camera network.
	user.set_sight(SEE_TURFS | SEE_OBJS | SEE_MOBS)

/// Relay only speech audible in the active, authorized camera view, using its distance for whispers.
/mob/eye/camera/remote/tanya/Hear(atom/movable/speaker, datum/language/message_language, raw_message, radio_freq, radio_freq_name, radio_freq_color, list/spans, list/message_mods = list(), message_range = 0)
	. = ..()
	var/obj/machinery/tanya_relay/relay = origin_ref?.resolve()
	var/mob/living/user = user_ref?.resolve()
	if(!speaker || radio_freq || !relay?.can_operate(user) || relay.camera_eye != src || user.remote_control != src \
		|| (user.client && user.client.eye != src) || !relay.deployment_camera_sees(get_turf(speaker)))
		return FALSE
	// The operator's body already receives speech around the relay through the normal pipeline.
	var/hearing_range = message_range + (message_mods[WHISPER_MODE] ? MESSAGE_RANGE - WHISPER_RANGE : 0)
	if(user in get_hearers_in_view(hearing_range, speaker))
		return FALSE
	if(message_range != INFINITY)
		var/outside_dist = get_dist(speaker, src) - message_range
		if(outside_dist > user.eavesdrop_range)
			return FALSE
		if(outside_dist > 0)
			raw_message = stars(raw_message)
	// The physical operator can be on another deck; camera audio is private, unpositioned playback.
	return user.Hear(speaker, message_language, raw_message, null, null, null, spans, message_mods, message_range = INFINITY)

/mob/eye/camera/remote/tanya/relaymove(mob/living/user, direction)
	var/obj/machinery/tanya_relay/relay = origin_ref?.resolve()
	if(!relay?.can_operate(user) || relay.camera_eye != src || user.client?.eye != src || !COOLDOWN_FINISHED(src, pan_cooldown))
		return FALSE
	var/turf/destination = get_turf(get_step_multiz(src, direction))
	if(!destination)
		return FALSE
	if(destination.z != z)
		if(!relay.has_camera_source(destination.z))
			return FALSE
		relay.cancel_click_order()
	COOLDOWN_START(src, pan_cooldown, 0.1 SECONDS)
	relay.normandy_camera_ref = null
	setLoc(destination)
	refresh_fog()
	return TRUE

/mob/eye/camera/remote/tanya/process(seconds_per_tick)
	var/obj/machinery/tanya_relay/relay = origin_ref?.resolve()
	var/mob/living/user = user_ref?.resolve()
	if(relay?.camera_eye != src)
		return PROCESS_KILL
	if(!relay.can_operate(user) || user.client?.eye != src)
		relay.clear_camera()
		return PROCESS_KILL
	relay.update_normandy_camera()
	refresh_fog()

/// Camera bounds on one deck, including any tiles obscured by the fog.
/mob/eye/camera/remote/tanya/proc/viewport_bounds()
	var/turf/centre = get_turf(src)
	if(!centre || !observer_client)
		return null
	var/list/size = getviewsize(observer_client.view)
	var/left = FLOOR((size[1] - 1) / 2, 1)
	var/below = FLOOR((size[2] - 1) / 2, 1)
	return list(max(1, centre.x - left), max(1, centre.y - below), min(world.maxx, centre.x - left + size[1] - 1), min(world.maxy, centre.y - below + size[2] - 1))

/// Recompute the bounded viewport and reuse fog images for tiles that remain covered.
/mob/eye/camera/remote/tanya/proc/refresh_fog()
	var/obj/machinery/tanya_relay/relay = origin_ref?.resolve()
	var/turf/centre = get_turf(src)
	var/list/bounds = viewport_bounds()
	if(!relay || !bounds || observer_client.eye != src)
		return
	var/list/turf/revealed = relay.network_camera_coverage(bounds, centre.z)
	var/coverage_changed = length(revealed - visible_tiles) || length(visible_tiles - revealed)
	visible_tiles = revealed

	var/list/image/next_fog = list()
	var/list/levels = SSmapping.get_connected_levels(centre) || list(centre.z)
	for(var/deck in levels)
		for(var/turf/tile as anything in block(bounds[1], bounds[2], deck, bounds[3], bounds[4], deck))
			if(revealed[tile])
				continue
			var/image/cover = fog[tile]
			if(!cover)
				var/image/template = SScameras.obscured_images[GET_TURF_PLANE_OFFSET(tile) + 1]
				cover = new /image(template)
				cover.loc = tile
				cover.mouse_opacity = MOUSE_OPACITY_TRANSPARENT
				observer_client.images += cover
			else
				fog -= tile
			next_fog[tile] = cover
	for(var/turf/revealed_tile as anything in fog)
		var/image/obsolete = fog[revealed_tile]
		observer_client.images -= obsolete
		qdel(obsolete)
	fog = next_fog
	if(coverage_changed)
		relay.update_order_displays()

/// Resolve even a ground click caught by the viewport overlay, using the actual eye and view dimensions.
/mob/eye/camera/remote/tanya/proc/click_turf(atom/target, list/modifiers)
	if(istype(target, /atom/movable/screen/click_catcher) || !target)
		var/turf/centre = get_turf(src)
		if(centre && LAZYACCESS(modifiers, SCREEN_LOC))
			return parse_caught_click_modifiers(modifiers, centre, observer_client)
		return null
	return get_turf(target)

/mob/eye/camera/remote/tanya/proc/selection_started(client/source, atom/target, location, control, params)
	SIGNAL_HANDLER
	drag_start_turf = null
	drag_button = null
	selection_dragged = FALSE
	if(control != "mapwindow.map" || source.eye != src)
		return
	var/list/modifiers = params2list(params)
	var/button = LAZYACCESS(modifiers, BUTTON)
	if(!button)
		if(LAZYACCESS(modifiers, LEFT_CLICK))
			button = LEFT_CLICK
		else if(LAZYACCESS(modifiers, MIDDLE_CLICK))
			button = MIDDLE_CLICK
	if(button in list(LEFT_CLICK, MIDDLE_CLICK))
		drag_button = button
		drag_start_turf = isturf(location) ? location : click_turf(target, modifiers)

/mob/eye/camera/remote/tanya/proc/selection_moved(client/source, atom/dragged, atom/hovered, src_location, over_location, src_control, over_control, params)
	SIGNAL_HANDLER
	if(drag_start_turf && src_control == "mapwindow.map" && over_control == "mapwindow.map" && source.eye == src)
		selection_dragged = TRUE

/mob/eye/camera/remote/tanya/proc/selection_finished(client/source, atom/target, location, control, params)
	SIGNAL_HANDLER
	var/turf/start = drag_start_turf
	var/started_button = drag_button
	var/did_drag = selection_dragged
	drag_start_turf = null
	drag_button = null
	selection_dragged = FALSE
	if(control != "mapwindow.map" || source.eye != src)
		return
	var/list/modifiers = params2list(params)
	var/button = LAZYACCESS(modifiers, BUTTON)
	var/obj/machinery/tanya_relay/relay = origin_ref?.resolve()
	if(!start || button != started_button || !relay?.can_operate(source.mob))
		return
	var/turf/end = isturf(location) ? location : click_turf(target, modifiers)
	if(button == MIDDLE_CLICK)
		if(!did_drag && end == start)
			if(!istype(target) || istype(target, /atom/movable/screen/click_catcher))
				target = end
			relay.handle_tactical_click(target, modifiers)
		return COMPONENT_CLIENT_MOUSEUP_INTERCEPT
	if(button != LEFT_CLICK || !did_drag || !end || end == start || relay.click_order || start.z != z || end.z != z)
		return
	relay.select_rectangle(start, end, LAZYACCESS(modifiers, SHIFT_CLICK))
	return COMPONENT_CLIENT_MOUSEUP_INTERCEPT

/obj/machinery/tanya_relay/remove_eye_control(mob/living/user, mob/eye/camera/remote/removed_eye)
	if(removed_eye == camera_eye)
		clear_camera()

/// Focus the tactical eye on a connected droid.
/obj/machinery/tanya_relay/proc/set_camera(mob/living/basic/tanya_droid/unit)
	if(!can_operate(operator) || !reaches(unit) || unit.is_blind())
		return
	focus_camera_at(get_turf(unit))
	viewing = unit
	if(!length(selected_units))
		select_unit(unit)
	update_order_displays()

/// Keep the tactical view at a fixed point even when its source is lost.
/obj/machinery/tanya_relay/proc/focus_camera_at(turf/destination)
	if(!destination || !can_operate(operator))
		return
	station_camera_ref = null
	normandy_camera_ref = null
	viewing = null
	if(!camera_eye)
		camera_eye = new(destination, src)
		camera_eye.assign_user(operator)
	else
		camera_eye.setLoc(destination)
	cancel_click_order()
	camera_eye.refresh_fog()

/// Return the operator to their stationary body and clear any in-world click mode.
/obj/machinery/tanya_relay/proc/clear_camera()
	station_camera_ref = null
	normandy_camera_ref = null
	viewing = null
	cancel_click_order()
	if(camera_eye)
		var/mob/eye/camera/remote/tanya/old_eye = camera_eye
		camera_eye = null
		old_eye.assign_user(null)
		qdel(old_eye)
	update_order_displays()

/// A cached, read-only view of the turf coverage, for private order rendering.
/obj/machinery/tanya_relay/proc/camera_view()
	if(camera_eye && can_operate(operator) && operator.client?.eye == camera_eye)
		return camera_eye.visible_tiles
	return list()

/// Check map coordinates independently of whether a camera can reveal the tile.
/obj/machinery/tanya_relay/proc/turf_in_camera_viewport(turf/tile)
	if(!tile || !camera_eye || tile.z != camera_eye.z || !can_operate(operator) || operator.client.eye != camera_eye)
		return FALSE
	var/list/bounds = camera_eye.viewport_bounds()
	return bounds && ISINRANGE(tile.x, bounds[1], bounds[3]) && ISINRANGE(tile.y, bounds[2], bounds[4])

/// Validate a target against live line of sight from the unified camera network.
/obj/machinery/tanya_relay/proc/camera_sees(atom/target)
	var/turf/tile = get_turf(target)
	if(!turf_in_camera_viewport(tile) || target.invisibility > operator.see_invisible)
		return FALSE
	if(station_camera_covering(tile))
		return TRUE
	for(var/mob/living/basic/tanya_droid/unit as anything in droids)
		if(droid_sees(unit, target, tile))
			return TRUE
	return FALSE

/// Only a live, connected unit can supply line of sight to a target.
/obj/machinery/tanya_relay/proc/droid_sees(mob/living/basic/tanya_droid/unit, atom/target, turf/tile)
	return unit.z == tile.z && get_dist(unit, tile) <= MAX_CAMERA_RANGE && reaches(unit) && !unit.is_blind() \
		&& target.invisibility <= unit.see_invisible && (target in view(MAX_CAMERA_RANGE, unit))

/// Keep station cameras and connected droids in the same private network.
/obj/machinery/tanya_relay/proc/network_camera_coverage(list/bounds, z_level)
	var/list/turf/covered = station_camera_coverage(bounds, z_level)
	for(var/obj/item/tanya_normandy_camera/source as anything in normandy_cameras)
		var/turf/origin = source.transmission_turf(src)
		if(origin?.z != z_level \
			|| !ISINRANGE(origin.x, bounds[1] - MAX_CAMERA_RANGE, bounds[3] + MAX_CAMERA_RANGE) \
			|| !ISINRANGE(origin.y, bounds[2] - MAX_CAMERA_RANGE, bounds[4] + MAX_CAMERA_RANGE))
			continue
		for(var/turf/tile in view(MAX_CAMERA_RANGE, origin))
			if(tile.z == z_level && ISINRANGE(tile.x, bounds[1], bounds[3]) && ISINRANGE(tile.y, bounds[2], bounds[4]))
				covered[tile] = TRUE
	for(var/mob/living/basic/tanya_droid/unit as anything in droids)
		if(unit.z != z_level || !reaches(unit) || unit.is_blind() \
			|| !ISINRANGE(unit.x, bounds[1] - MAX_CAMERA_RANGE, bounds[3] + MAX_CAMERA_RANGE) \
			|| !ISINRANGE(unit.y, bounds[2] - MAX_CAMERA_RANGE, bounds[4] + MAX_CAMERA_RANGE))
			continue
		for(var/turf/tile in view(MAX_CAMERA_RANGE, unit))
			if(tile.z == z_level && ISINRANGE(tile.x, bounds[1], bounds[3]) && ISINRANGE(tile.y, bounds[2], bounds[4]))
				covered[tile] = TRUE
	return covered

/obj/machinery/tanya_relay/proc/has_camera_source(z_level)
	for(var/obj/item/tanya_normandy_camera/source as anything in normandy_cameras)
		var/turf/origin = source.transmission_turf(src)
		if(origin?.z == z_level)
			return TRUE
	for(var/mob/living/basic/tanya_droid/unit as anything in droids)
		if(unit.z == z_level && reaches(unit) && !unit.is_blind())
			return TRUE
	if(is_station_level(z_level))
		var/obj/machinery/camera/source = station_camera_ref?.resolve()
		if(source?.z == z_level && valid_station_camera(source))
			return TRUE
		for(var/obj/machinery/camera/camera as anything in SScameras.cameras)
			if(camera.z == z_level && valid_station_camera(camera))
				return TRUE
	return FALSE
