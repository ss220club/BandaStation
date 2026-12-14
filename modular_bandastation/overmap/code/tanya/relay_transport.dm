/// A powered deployment device installed on the relay's physical hull.
/obj/machinery/tanya_transport
	icon = 'modular_bandastation/overmap/icons/droid_relay.dmi'
	density = TRUE
	anchored = TRUE
	idle_power_usage = 100

/obj/machinery/tanya_transport/bluespace
	name = "блюспейс-установка дроидов"
	desc = "Перемещает корпус дроида на заданную точку."
	icon_state = "transport_bluespace"

/obj/machinery/tanya_transport/pod
	name = "капсульная установка дроидов"
	desc = "Отправляет корпус дроида в грузовой капсуле."
	icon_state = "transport_pod"

/obj/machinery/tanya_transport/wrench_act(mob/living/user, obj/item/tool)
	return default_unfasten_wrench(user, tool) == SUCCESSFUL_UNFASTEN ? ITEM_INTERACT_SUCCESS : ITEM_INTERACT_BLOCKING

/obj/machinery/tanya_transport/multitool_act(mob/living/user, obj/item/multitool/tool)
	if(!check_rights_for(user.client, R_ADMIN))
		return ITEM_INTERACT_BLOCKING
	var/obj/machinery/tanya_relay/relay = tool.buffer
	if(istype(relay) && relay.link_device(src))
		balloon_alert(user, "установка подключена")
	else
		tool.set_buffer(src)
		balloon_alert(user, "установка сохранена в буфер")
	return ITEM_INTERACT_SUCCESS

/// Whether this device can serve its linked relay aboard the same hull.
/obj/machinery/tanya_transport/proc/is_link_ready(obj/machinery/tanya_relay/relay)
	return !QDELETED(src) && !QDELETED(relay) && !(machine_stat & (NOPOWER | BROKEN | MAINT)) \
		&& relay.linked_ship() && relay.valid_link(src) && (WEAKREF(src) in relay.transport_refs)

/// Find a known fixed destination in the current sector's normal arrival range without loading its map.
/obj/machinery/tanya_transport/proc/target_site(obj/machinery/tanya_relay/relay, site_id)
	if(!istext(site_id) || !is_link_ready(relay))
		return null
	var/obj/docking_port/mobile/overmap_ship/ship = relay.linked_ship()
	var/datum/overmap/navigation/space/navigation = ship.get_navigation()
	if(QDELETED(navigation) || !navigation.is_operational())
		return null
	for(var/datum/overmap/navigation/space/hull = navigation; hull; hull = hull.carrier_host())
		if(hull.relocating || hull.berth_operation || hull.jump || hull.ship_docking)
			return null
	var/datum/overmap/site/space/site = navigation.sector?.sites[site_id]
	if(QDELETED(site) || site.failed || site.host || istype(site, /datum/overmap/site/space/docking_target) || istype(site, /datum/overmap/site/space/distress) \
		|| !navigation.knows_site(site) || !navigation.in_arrival_range(site))
		return null
	if(site.awaits_map() || site.get_territory())
		return site
	return null

/// Choose a destination after the native loader finishes, then recheck the chosen tile and device.
/obj/machinery/tanya_transport/proc/resolve_target(obj/machinery/tanya_relay/relay, site_id, mode, turf/aimed_tile, obj/item/tanya_beacon/beacon)
	if(!(mode in list("random", "aimed", "beacon")))
		return null
	var/datum/overmap/site/space/site = target_site(relay, site_id)
	if(!site)
		return null
	site.request_map()
	while(site.loading_map)
		sleep(1 SECONDS)
		if(target_site(relay, site_id) != site)
			return null
	if(target_site(relay, site_id) != site || QDELETED(site.berth))
		return null

	var/turf/destination
	switch(mode)
		if("aimed")
			destination = aimed_tile
		if("beacon")
			destination = beacon?.active_turf(relay)
		if("random")
			destination = site.get_territory()?.random_drop_turf()
	return target_site(relay, site_id) == site && !site.loading_map && site.get_territory()?.contains(destination) && overmap_drop_turf(destination) ? destination : null

/// Synchronous admission for a physically suitable tile of the selected destination.
/obj/machinery/tanya_transport/proc/target_valid(obj/machinery/tanya_relay/relay, site_id, turf/destination)
	if(!overmap_drop_turf(destination))
		return FALSE
	var/datum/overmap/site/space/site = target_site(relay, site_id)
	return site && !site.loading_map && site.get_territory()?.contains(destination)

/// Dispatch one body pre-admitted by the relay to its destination.
/obj/machinery/tanya_transport/proc/deploy(mob/living/basic/tanya_droid/unit, turf/destination)
	return teleport_unit(unit, destination)

/// Keep the destination exact even though carried bluespace items can scatter normal teleports.
/obj/machinery/tanya_transport/proc/teleport_unit(mob/living/basic/tanya_droid/unit, turf/destination)
	if(QDELETED(src) || QDELETED(unit) || QDELETED(destination) || unit.stat == DEAD || unit.in_transit)
		return FALSE
	for(var/obj/item/carried as anything in unit.get_all_contents_type(/obj/item))
		if(HAS_TRAIT(carried, TRAIT_BLUESPACE_INTERFERENCE))
			to_chat(unit, span_warning("Перемещение заблокировано блюспейс-помехами."))
			return FALSE
	return do_teleport(unit, destination)

/obj/machinery/tanya_transport/pod/deploy(mob/living/basic/tanya_droid/unit, turf/destination)
	var/obj/machinery/tanya_relay/relay = unit?.tanya_ref?.resolve()
	return relay?.launch_drop_pod(unit, destination)

/// Only Tanya's Central Command relay can land physical capsules in the protected CentCom areas.
/obj/machinery/tanya_relay/proc/pod_landing_turf(turf/tile, atom/movable/ignore_pod, exclude_mobs = FALSE)
	var/centcom_drop = istype(src, /obj/machinery/tanya_relay/centcom) && istype(get_area(tile), /area/centcom/central_command_areas)
	return overmap_drop_turf(tile, ignore_pod, exclude_mobs, ignore_area_teleport = centcom_drop)

/// Put one prepared droid into a native capsule and reserve its landing tile.
/obj/machinery/tanya_relay/proc/launch_drop_pod(mob/living/basic/tanya_droid/unit, turf/destination, direct_drop = FALSE)
	if(QDELETED(unit) || unit.stat == DEAD || unit.in_transit || !(direct_drop ? pod_landing_turf(destination) : overmap_drop_turf(destination)))
		return FALSE
	var/atom/source_location = unit.loc
	var/turf/origin = get_turf(unit)
	if(!origin)
		return FALSE
	var/obj/structure/closet/supplypod/podspawn/tanya_payload/pod = new
	pod.origin = origin
	pod.destination = destination
	var/obj/docking_port/mobile/overmap_ship/ship = linked_ship()
	pod.ship_ref = ship ? WEAKREF(ship) : null
	pod.direct_drop = direct_drop
	unit.in_transit = TRUE
	if(!unit.forceMove(pod) || unit.loc != pod)
		unit.in_transit = FALSE
		qdel(pod)
		return FALSE
	var/obj/effect/pod_landingzone/tanya_payload/landing_zone = new(destination, pod)
	if(QDELETED(landing_zone) || QDELETED(pod))
		if(!QDELETED(pod))
			qdel(pod)
		if(!QDELETED(unit) && !QDELETED(source_location))
			unit.forceMove(source_location)
		return FALSE
	pod.dispatched = TRUE
	return TRUE

/// Disposable cargo pod with the native descent, opening and departure animations.
/obj/structure/closet/supplypod/podspawn/tanya_payload
	specialised = TRUE
	name = "транспортная капсула дроидов"
	desc = "Грузовая капсула с корпусом дроида."
	style = /datum/pod_style/centcom
	/// Safe original turf used if the landing zone is lost before the capsule arrives.
	var/turf/origin
	/// Precise delivery tile authorized by the transport at launch.
	var/turf/destination
	/// Central Command dispatches directly to the authorized tile without an overmap site.
	var/direct_drop = FALSE
	/// Ship that dispatched the capsule, used to recover its payload even after the ship moves.
	var/datum/weakref/ship_ref
	/// The transport committed the launch and released the source chassis.
	var/dispatched = FALSE
	/// The native opening is releasing the droid on the authorized destination.
	var/delivering = FALSE

/obj/structure/closet/supplypod/podspawn/tanya_payload/Initialize(mapload)
	. = ..()
	rubble_type = RUBBLE_NONE

/obj/structure/closet/supplypod/podspawn/tanya_payload/open_pod(atom/movable/holder, broken = FALSE, forced = FALSE)
	if(!broken && !opened)
		var/mob/living/basic/tanya_droid/unit = locate() in contents
		var/datum/overmap/site/space/site = unit?.site_ref?.resolve()
		var/obj/machinery/tanya_relay/relay = unit?.tanya_ref?.resolve()
		var/valid_destination = direct_drop || site?.get_territory()?.contains(destination)
		var/clear_destination = direct_drop ? relay?.pod_landing_turf(destination, src, exclude_mobs = TRUE) : overmap_drop_turf(destination, src, exclude_mobs = TRUE)
		if(!destination || get_turf(src) != destination || !valid_destination || !clear_destination)
			qdel(src)
			return
		delivering = TRUE
	return ..()

/obj/structure/closet/supplypod/podspawn/tanya_payload/Exited(atom/movable/gone, direction)
	. = ..()
	var/mob/living/basic/tanya_droid/unit = gone
	if(!istype(unit))
		return
	unit.in_transit = FALSE
	if(!delivering)
		unit.site_ref = null

/obj/structure/closet/supplypod/podspawn/tanya_payload/Destroy(force)
	for(var/mob/living/basic/tanya_droid/unit in src)
		if(QDELETED(unit))
			continue
		var/obj/machinery/tanya_relay/relay = unit.tanya_ref?.resolve()
		var/obj/docking_port/mobile/overmap_ship/ship = ship_ref?.resolve()
		var/onboard_relay = dispatched && ship && relay?.linked_ship() == ship
		var/turf/return_turf = QDELETED(origin) ? null : origin
		if(onboard_relay)
			return_turf = get_turf(relay)
			for(var/direction in GLOB.alldirs)
				var/turf/adjacent = get_step(relay, direction)
				if(isfloorturf(adjacent) && ship.shuttle_areas[get_area(adjacent)] && !adjacent.is_blocked_turf())
					return_turf = adjacent
					break
		else if(ship && (!isfloorturf(return_turf) || !ship.is_in_shuttle_bounds(return_turf)))
			return_turf = get_turf(ship)
		if(return_turf)
			unit.forceMove(return_turf)
		if((onboard_relay || (dispatched && direct_drop && relay)) && return_turf && unit.loc == return_turf)
			relay.stow_unit(unit)
	origin = null
	destination = null
	ship_ref = null
	return ..()

/// Non-interactive animation on the droid's arrival or departure tile.
/obj/effect/temp_visual/tanya_portal
	icon = 'icons/obj/anomaly.dmi'
	icon_state = "portal"
	color = list(
		0.35, 0, 0,
		0, 0.65, 1,
		0, 0.2, 0.4,
	)
	duration = 4 SECONDS
	randomdir = FALSE

/obj/effect/temp_visual/tanya_portal/Initialize(mapload)
	. = ..()
	playsound(src, SFX_PORTAL_CREATED, 50, TRUE, SHORT_RANGE_SOUND_EXTRARANGE)

/// The marker owns the cargo pod until the native landing hands it off to its opening timer.
/obj/effect/pod_landingzone/tanya_payload
	/// True once the marker's animation has finished normally.
	var/landed = FALSE

/obj/effect/pod_landingzone/tanya_payload/Initialize(mapload, obj/structure/closet/supplypod/podspawn/tanya_payload/cargo_pod)
	. = ..()
	if(!QDELETED(cargo_pod))
		RegisterSignal(cargo_pod, COMSIG_QDELETING, PROC_REF(pod_lost))

/obj/effect/pod_landingzone/tanya_payload/end_launch()
	landed = TRUE
	return ..()

/obj/effect/pod_landingzone/tanya_payload/Destroy()
	if(!QDELETED(pod))
		UnregisterSignal(pod, COMSIG_QDELETING)
		if(!landed)
			qdel(pod)
	pod = null
	QDEL_NULL(helper)
	smoke_effects = null
	return ..()

/obj/effect/pod_landingzone/tanya_payload/proc/pod_lost()
	SIGNAL_HANDLER
	qdel(src)

/// Portable marker; only its bound relay can use a transmission from the ground.
/obj/item/tanya_beacon
	name = "маяк высадки дроидов"
	desc = "Укажите этому маяку реле, включите его в руке и положите на место высадки."
	icon = 'modular_bandastation/overmap/icons/droid_relay.dmi'
	icon_state = "beacon"
	inhand_icon_state = "beacon"
	lefthand_file = 'icons/mob/inhands/items/devices_lefthand.dmi'
	righthand_file = 'icons/mob/inhands/items/devices_righthand.dmi'
	w_class = WEIGHT_CLASS_SMALL
	light_system = OVERLAY_LIGHT
	light_range = 1
	light_power = 0.3
	light_on = FALSE
	/// Owning relay network, if paired.
	var/datum/weakref/tanya_ref
	/// Preserve the display order even when an older beacon is paired to this relay later.
	var/registration_order
	/// Whether the transmitter is switched on.
	var/active = FALSE

/obj/item/tanya_beacon/Initialize(mapload)
	. = ..()
	var/static/next_order = 0
	registration_order = ++next_order

/obj/item/tanya_beacon/Destroy()
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	relay?.deployment_beacons.Remove(src)
	tanya_ref = null
	return ..()

/// A new pairing resets the transmitter so an old placement cannot carry over to another relay.
/obj/item/tanya_beacon/proc/bind(obj/machinery/tanya_relay/relay)
	var/obj/machinery/tanya_relay/previous = tanya_ref?.resolve()
	if(previous == relay || (relay && QDELETED(relay)))
		return
	previous?.deployment_beacons.Remove(src)
	tanya_ref = relay ? WEAKREF(relay) : null
	if(relay)
		BINARY_INSERT(src, relay.deployment_beacons, /obj/item/tanya_beacon, src, registration_order, COMPARE_KEY)
	active = FALSE
	set_light_on(FALSE)

/// An active beacon directly on the ground is eligible only for the relay that paired it.
/obj/item/tanya_beacon/proc/active_turf(obj/machinery/tanya_relay/relay)
	if(!QDELETED(src) && !QDELETED(relay) && active && isturf(loc) && tanya_ref?.resolve() == relay)
		return loc
	return null

/obj/item/tanya_beacon/attack_self(mob/user)
	. = ..()
	if(.)
		return
	if(!tanya_ref?.resolve())
		balloon_alert(user, "маяк не привязан")
		return TRUE
	active = !active
	set_light_on(active)
	balloon_alert(user, active ? "маяк включён" : "маяк выключен")
	return TRUE
