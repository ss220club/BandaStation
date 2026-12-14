/datum/ipc_os_program/cyberlink
	var/datum/ipc_cyberlink_camera/camera_session
	/// Only the Camera Network tab needs the full directory.
	var/show_camera_directory = FALSE

/// A camera's tag alone may identify an antagonist before the first routing attempt.
/datum/ipc_os_program/cyberlink/proc/camera_accessible(obj/machinery/camera/camera)
	if(QDELETED(camera) || !length(camera.network))
		return FALSE
	if((OPERATIVE_CAMERA_NET in camera.network) || (CAMERANET_NETWORK_ABDUCTOR in camera.network) || (CAMERANET_NETWORK_THUNDERDOME in camera.network))
		return FALSE
	return overmap_comms_in_range(os.host, camera)

/datum/ipc_os_program/cyberlink/proc/camera_targets()
	var/list/targets = list()
	if(!running || !available() || !os.can_use(os.host) || camera_session || pilot)
		return targets
	for(var/obj/machinery/camera/camera as anything in SScameras.cameras)
		if(camera.can_use() && camera_accessible(camera))
			targets += camera
	return targets

/datum/ipc_os_program/cyberlink/proc/can_connect_camera(obj/machinery/camera/camera)
	if(camera_session)
		return camera_session.can_transition(camera)
	return running && available() && os.can_use(os.host) && !pilot && !QDELETED(camera) && (camera in SScameras.cameras) && camera.can_use() && camera_accessible(camera)

/datum/ipc_os_program/cyberlink/proc/start_camera(obj/machinery/camera/entry)
	if(camera_session || !can_connect_camera(entry))
		return FALSE
	camera_session = new(src, entry)
	if(os.host.client)
		camera_session.ui_interact(os.host)
		if(!camera_session)
			return FALSE
	ensure_link_processing()
	return TRUE

/// A private native camera map prevents a neural viewer from changing another console's display.
/datum/ipc_cyberlink_camera
	var/datum/ipc_os_program/cyberlink/program
	var/datum/weakref/entry
	var/datum/weakref/body
	var/list/network
	var/obj/machinery/camera/active_camera
	var/atom/movable/screen/map_view/camera/screen
	var/elapsed = 0
	var/turf/last_camera_turf
	var/last_view_range
	var/last_xray

/datum/ipc_cyberlink_camera/New(datum/ipc_os_program/cyberlink/program, obj/machinery/camera/entry)
	. = ..()
	src.program = program
	src.entry = WEAKREF(entry)
	body = WEAKREF(program.os.host)
	network = list(entry.network[1])
	screen = new
	screen.generate_view("ipc_camera_[REF(src)]_map")
	watch_camera(entry)

/datum/ipc_cyberlink_camera/proc/watch_camera(obj/machinery/camera/camera)
	if(active_camera == camera)
		return
	if(!QDELETED(active_camera))
		UnregisterSignal(active_camera, COMSIG_QDELETING)
		active_camera.on_stop_watching(src)
	active_camera = camera
	last_camera_turf = null
	if(camera)
		RegisterSignal(camera, COMSIG_QDELETING, PROC_REF(camera_deleted))
		camera.on_start_watching(src)

/datum/ipc_cyberlink_camera/proc/camera_deleted(obj/machinery/camera/source)
	SIGNAL_HANDLER
	// The camera owns the watcher list and clears it during destruction.
	active_camera = null
	last_camera_turf = null
	screen.show_camera_static()

/datum/ipc_cyberlink_camera/proc/valid(mob/user)
	var/obj/machinery/camera/source = entry?.resolve()
	var/turf/location = get_turf(user)
	var/turf/source_location = get_turf(source)
	if(!program?.running || !program.available() || !program.os.can_use(user) || user != body?.resolve() || !source?.can_use() || !location || !source_location)
		return FALSE
	return program.camera_accessible(source) && (active_camera == source || (active_camera?.can_use() && program.camera_accessible(active_camera)))

/datum/ipc_cyberlink_camera/proc/tick(seconds_per_tick)
	if(!valid(program.os.host))
		qdel(src)
		return
	elapsed += seconds_per_tick
	if(elapsed >= 10)
		elapsed -= 10
		if(!program.spend_charge(1 + 0.5 * network_hops))
			qdel(src)
			return
	// Stationary cameras recheck occlusion with the normal UI update below.
	if(last_camera_turf != get_turf(active_camera) || last_view_range != active_camera.view_range || last_xray != active_camera.isXRay(ignore_malf_upgrades = TRUE))
		render_camera()

/datum/ipc_cyberlink_camera/proc/render_camera(list/turfs)
	if(isnull(turfs))
		// Mobile cameras can request a redraw directly from their movement signal.
		turfs = valid(program.os.host) ? visible_turfs() : list()
	if(!length(turfs))
		last_camera_turf = null
		screen.show_camera_static()
		return
	last_camera_turf = get_turf(active_camera)
	last_view_range = active_camera.view_range
	last_xray = active_camera.isXRay(ignore_malf_upgrades = TRUE)
	if(compare_list(turfs, screen.vis_contents))
		return
	var/list/bounds = get_bbox_of_atoms(turfs)
	screen.show_camera(turfs, bounds[3]-bounds[1]+1, bounds[4]-bounds[2]+1)

/datum/ipc_cyberlink_camera/proc/on_camera_disabled(obj/machinery/camera/camera)
	if(active_camera != camera)
		return
	watch_camera(null)
	render_camera()
	SStgui.update_uis(src)

/datum/ipc_cyberlink_camera/ui_host(mob/user)
	return body?.resolve()

/datum/ipc_cyberlink_camera/ui_state(mob/user)
	return GLOB.conscious_state

/datum/ipc_cyberlink_camera/ui_status(mob/user, datum/ui_state/state)
	return valid(user) ? UI_INTERACTIVE : UI_CLOSE

/datum/ipc_cyberlink_camera/ui_assets(mob/user)
	return list(get_asset_datum(/datum/asset/simple/nanomaps))

/datum/ipc_cyberlink_camera/ui_interact(mob/user, datum/tgui/ui)
	ui ||= SStgui.get_open_ui(user, src)
	if(ui)
		SStgui.try_update_ui(user, src, ui)
		return
	if(!valid(user) || !user.client)
		return
	ui = new(user, src, "CameraConsole220", "Камеры · ChromieКnight 4.4")
	if(!ui.open())
		qdel(ui)
		qdel(src)
		return
	screen.display_to(user, ui.window)

/datum/ipc_cyberlink_camera/ui_static_data(mob/user)
	return list("mapRef" = screen.assigned_map, "mapData" = SSmapping.get_map_ui_data())

/datum/ipc_cyberlink_camera/ui_data(mob/user)
	var/list/visible = visible_turfs()
	render_camera(visible)
	var/list/destinations = list()
	var/mob/living/basic/bot/bot = program.bot_order_target?.resolve()
	if(bot && program.can_remote_ui(user, bot))
		for(var/turf/tile as anything in visible)
			destinations += list(list("id" = REF(tile), "x" = tile.x, "y" = tile.y))
	var/list/cameras = list()
	var/list/routes = list()
	if(length(visible))
		var/list/visible_set = list()
		for(var/turf/tile as anything in visible)
			visible_set[tile] = TRUE
		for(var/obj/machinery/camera/camera as anything in SScameras.cameras)
			if(camera != active_camera && !visible_set[get_turf(camera)])
				continue
			if(!program.camera_accessible(camera))
				continue
			if(camera.c_tag && length(camera.network & network))
				cameras += list(list("name" = camera.c_tag, "ref" = REF(camera), "x" = camera.x, "y" = camera.y, "z" = camera.z, "status" = camera.camera_enabled))
			if(camera != active_camera && camera.can_use() && length(camera.network - network))
				routes += list(list("name" = camera.c_tag, "ref" = REF(camera)))
	return list(
		"order_bot" = bot?.name,
		"destinations" = destinations,
		"network" = network,
		"cameras" = cameras,
		"activeCamera" = active_camera ? list("name" = active_camera.c_tag, "ref" = REF(active_camera), "status" = active_camera.camera_enabled) : null,
		"can_spy" = FALSE,
		"neural_hops" = network_hops,
		"neural_cost" = round(program.charge_cost(1 + 0.5 * network_hops) / program.os.host.ipc_charge_capacity() * 100, 0.01),
		"neural_routes" = routes,
	)

/datum/ipc_cyberlink_camera/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(valid(ui.user) && action == "bot_order")
		for(var/turf/tile as anything in visible_turfs())
			if(REF(tile) == params["destination"])
				return program.order_bot(ui.user, tile)
		return FALSE
	if(valid(ui.user) && action == "neural_route")
		var/obj/machinery/camera/candidate = locate(params["camera"]) in SScameras.cameras
		if(!can_transition(candidate))
			return FALSE
		INVOKE_ASYNC(program, TYPE_PROC_REF(/datum/ipc_os_program/cyberlink, route_hotkey), ui.user, candidate, FALSE)
		return TRUE
	if(!valid(ui.user) || action != "switch_camera")
		return FALSE
	var/obj/machinery/camera/selected = locate(params["camera"]) in SScameras.cameras
	if(!istype(selected) || !(selected in SScameras.cameras) || !selected.can_use() || !length(selected.network & network) || !program.camera_accessible(selected) || (selected != active_camera && !(get_turf(selected) in visible_turfs())))
		return FALSE
	watch_camera(selected)
	render_camera()
	return TRUE

/datum/ipc_cyberlink_camera/ui_close(mob/user)
	. = ..()
	if(!QDELING(src))
		qdel(src)

/datum/ipc_cyberlink_camera/Destroy()
	if(program?.routing_network)
		program.cancel_routing()
	watch_camera(null)
	var/mob/user = body?.resolve()
	if(user)
		screen?.hide_from(user)
	SStgui.close_uis(src)
	QDEL_NULL(screen)
	if(program?.camera_session == src)
		program.camera_session = null
	program = null
	entry = null
	body = null
	active_camera = null
	network = null
	return ..()
