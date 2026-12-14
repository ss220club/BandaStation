/datum/ipc_os_program/cyberlink
	var/datum/weakref/bot_order_target

/datum/ipc_os_program/cyberlink/proc/order_bot(mob/user, turf/destination)
	var/mob/living/basic/bot/bot = bot_order_target?.resolve()
	var/turf/origin = get_turf(bot)
	if(!destination || !origin || destination.z != origin.z || !can_remote_ui(user, bot) || !bot.ai_controller || !(bot.bot_mode_flags & BOT_MODE_ON))
		return FALSE
	if(camera_session)
		if(!camera_session.valid(user) || !(destination in camera_session.visible_turfs()) || !spend_charge(0.5))
			return FALSE
	else if(!(destination in view(user)))
		return FALSE
	if(!bot.summon_bot(user, destination))
		return FALSE
	os.host.adjust_coretemperature(25)
	to_chat(user, span_notice("[bot.name]: маршрут принят."))
	return TRUE

/datum/ipc_os_program/cyberlink/proc/active_relay_anchor(list/machines) as /atom/movable
	var/atom/movable/anchor = relay_anchor?.resolve()
	if(anchor && connection_body?.resolve() == os.host && os.can_use(os.host) && (machines ? (anchor in machines) : direct_machine_reach(anchor)) && machine_operational(anchor))
		return anchor

/// The linked node extends command range by four tiles. Nearby endpoints cannot extend it again.
/datum/ipc_os_program/cyberlink/proc/relay_targets(list/machines)
	var/list/targets = list()
	var/atom/movable/anchor = active_relay_anchor(machines)
	if(!anchor)
		return targets
	for(var/atom/movable/target in range(4, anchor))
		if(target != anchor && machine_kind(target) && machine_operational(target))
			targets += target
	return targets

/datum/ipc_os_program/cyberlink/proc/command_targets()
	var/list/machines = machine_targets()
	return machines | relay_targets(machines)

/datum/ipc_os_program/cyberlink/proc/relay_reaches(atom/movable/target)
	var/atom/movable/anchor = active_relay_anchor()
	return anchor && anchor != target && machine_kind(target) && machine_operational(target) && (target in range(4, anchor))

/datum/ipc_os_program/cyberlink/proc/can_reach_machine(atom/movable/target, list/targets)
	if(targets)
		return target in targets
	return direct_machine_reach(target) || relay_reaches(target)

/datum/ipc_os_program/cyberlink/proc/is_relayed(atom/movable/target)
	return relay_anchor && !direct_machine_reach(target) && relay_reaches(target)

/datum/ipc_cyberlink_camera
	var/network_hops = 0

/// Match the human security console: hardware X-ray is allowed, malf-only sight is not.
/datum/ipc_cyberlink_camera/proc/visible_turfs()
	var/list/turfs = list()
	if(QDELETED(active_camera) || !active_camera.can_use())
		return turfs
	var/turf/position = get_turf(active_camera)
	if(!position)
		return turfs
	var/list/visible = active_camera.isXRay(ignore_malf_upgrades = TRUE) ? range(active_camera.view_range, position) : view(active_camera.view_range, position)
	for(var/turf/tile in visible)
		turfs += tile
	return turfs

/datum/ipc_cyberlink_camera/proc/switch_network(obj/machinery/camera/camera)
	if(!can_transition(camera))
		return FALSE
	watch_camera(camera)
	var/list/reachable_networks = camera.network - network
	network = list(reachable_networks[1])
	network_hops++
	render_camera()
	update_static_data_for_all_viewers()
	return TRUE

/datum/ipc_cyberlink_camera/proc/can_transition(obj/machinery/camera/candidate, list/visible)
	if(!istype(candidate) || candidate == active_camera || QDELETED(candidate) || !(candidate in SScameras.cameras) || !candidate.can_use() || !valid(program.os.host))
		return FALSE
	return program.camera_accessible(candidate) && length(candidate.network - network) && (get_turf(candidate) in (visible || visible_turfs()))

/datum/ipc_os_program/cyberlink/proc/relay_data(list/relayed)
	var/list/data = list()
	for(var/atom/movable/target as anything in relayed)
		data += list(list("id" = REF(target), "name" = target.name, "authorized" = !!machine_authorized(target)))
	return data
