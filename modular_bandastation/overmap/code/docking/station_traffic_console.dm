/** Buildable board for the station flight-control console. */
/obj/item/circuitboard/computer/overmap_station_traffic
	name = "центр управления полётами"
	build_path = /obj/machinery/computer/overmap_station_traffic

/datum/design/board/shuttle/stationtrauma_station_traffic
	name = "Плата центра управления полётами"
	desc = "Управляет разрешениями на стыковку к причалам станции или носителя."
	build_path = /obj/item/circuitboard/computer/overmap_station_traffic

/** Station-wide dispatch display and docking-clearance operator console. */
/obj/machinery/computer/overmap_station_traffic
	name = "центр управления полётами"
	desc = "Показывает состояние причалов станции или носителя и заявки на стыковку."
	icon_state = MAP_SWITCH("computer", "/obj/machinery/computer/communications")
	icon_screen = "comm"
	icon_keyboard = "tech_key"
	req_access = list(ACCESS_COMMAND)
	circuit = /obj/item/circuitboard/computer/overmap_station_traffic

/obj/machinery/computer/overmap_station_traffic/Initialize(mapload)
	. = ..()
	RegisterSignal(SSsecurity_level, COMSIG_SECURITY_LEVEL_CHANGED, PROC_REF(on_security_level_changed))

/obj/machinery/computer/overmap_station_traffic/proc/on_security_level_changed(datum/source, new_level)
	SIGNAL_HANDLER
	SStgui.update_uis(src)

/obj/machinery/computer/overmap_station_traffic/proc/epsilon_locked()
	return !overmap_carrier_at(src) && SSsecurity_level?.get_current_level_as_number() == SEC_LEVEL_EPSILON

/obj/machinery/computer/overmap_station_traffic/check_access_list(list/access_list)
	if(epsilon_locked())
		return islist(access_list) && (ACCESS_CENT_SPECOPS in access_list)
	return ..()

/obj/machinery/computer/overmap_station_traffic/proc/console_ready()
	if(QDELETED(src) || !anchored || !is_operational || panel_open)
		return FALSE
	return overmap_carrier_at(src) || (!istype(get_area(src), /area/shuttle) && is_station_level(z))

/obj/machinery/computer/overmap_station_traffic/proc/can_operate(mob/user, allow_observer = FALSE)
	if(QDELETED(user) || !console_ready())
		return FALSE
	return (allow_observer && isobserver(user)) || (can_interact(user) && allowed(user))

/obj/machinery/computer/overmap_station_traffic/proc/can_view_epsilon_lock(mob/user)
	return epsilon_locked() && console_ready() && !QDELETED(user) && can_interact(user)

/obj/machinery/computer/overmap_station_traffic/proc/traffic_sector(datum/overmap/navigation/space/host = overmap_carrier_at(src))
	var/datum/overmap/sector/space/sector = host ? host.sector : SSovermap.get_sector("epsilon_eridani")
	return sector?.ready ? sector : null

/** Only control berths owned by the console's carrier or by the station itself. */
/obj/machinery/computer/overmap_station_traffic/proc/controls_berth(datum/overmap/sector/space/sector, datum/overmap/site/space/site, datum/overmap/navigation/space/host)
	if(!sector.is_station_berth(site) || site.host != host)
		return FALSE
	if(host)
		return TRUE
	var/obj/docking_port/stationary/overmap_berth/berth = site.berth
	return !berth.host_ship_id && is_station_level(berth.z)

/// Resolve the installation served by this console independently of any user-supplied IDs.
/obj/machinery/computer/overmap_station_traffic/proc/traffic_service(datum/overmap/navigation/space/host = overmap_carrier_at(src))
	RETURN_TYPE(/datum/overmap/docking_service)
	if(!host && (istype(get_area(src), /area/shuttle) || !is_station_level(z)))
		return null
	var/datum/overmap/sector/space/sector = traffic_sector(host)
	if(QDELETED(sector))
		return null
	var/datum/overmap/site/space/docking_target/target = sector.sites[host ? "traffic:carrier:[host.vessel.shuttle_id]" : "traffic:station"]
	return istype(target) && target.host == host && target.docking_service?.sector == sector ? target.docking_service : null

/obj/machinery/computer/overmap_station_traffic/ui_interact(mob/user, datum/tgui/ui)
	. = ..()
	if(!ui && !can_operate(user, allow_observer = TRUE) && !can_view_epsilon_lock(user))
		to_chat(user, span_warning("Для работы с ЦУП нужна закреплённая консоль на станции или носителе и доступ командования."))
		return
	open_overmap_console(user, ui, "StationTrafficControl")

/obj/machinery/computer/overmap_station_traffic/ui_status(mob/user, datum/ui_state/state)
	if(!can_operate(user, allow_observer = TRUE) && !can_view_epsilon_lock(user))
		return UI_CLOSE
	return overmap_console_status(user, ..())

/obj/machinery/computer/overmap_station_traffic/ui_data(mob/user)
	// TGUI merges updates. Clear the previous manifest on lock or signal loss, and the lock on recovery.
	var/list/docks = list()
	var/list/requests = list()
	var/list/data = list(
		"epsilon_locked" = FALSE,
		"sector" = null,
		"target" = null,
		"docks" = docks,
		"requests" = requests,
		"lockdown" = null,
	)
	if(!can_operate(user, allow_observer = TRUE))
		data["epsilon_locked"] = can_view_epsilon_lock(user)
		return data
	var/datum/overmap/navigation/space/host = overmap_carrier_at(src)
	var/datum/overmap/sector/space/sector = traffic_sector(host)
	if(QDELETED(sector))
		return data
	var/datum/overmap/docking_service/service = traffic_service(host)
	data["sector"] = sector.name
	data["target"] = service?.target?.name || host?.vessel?.name
	var/list/approvals = list()
	for(var/datum/overmap/docking_request/request as anything in service?.get_requests())
		if(QDELETED(request) || !request.is_current())
			continue
		var/datum/overmap/site/space/assigned_berth = request.assigned_berth()
		var/list/compatible_docks = list()
		if(assigned_berth)
			approvals[assigned_berth] = request
		else
			for(var/datum/overmap/site/space/site as anything in service.berths)
				if(controls_berth(sector, site, host) && request.can_assign(site))
					compatible_docks += site.id
		requests += list(list(
			"ship_id" = request.ship_id,
			"token" = request.token,
			"ship" = request.requester.vessel.name,
			"ship_class" = request.requester.vessel.ship_class,
			"dock_id" = assigned_berth?.id,
			"dock" = assigned_berth?.name,
			"approved" = !!assigned_berth,
			"seconds_left" = ceil((request.expires_at - world.time) / (1 SECONDS)),
			"compatible_docks" = compatible_docks,
		))
	for(var/datum/overmap/site/space/site as anything in service?.berths)
		if(controls_berth(sector, site, host))
			docks += list(dock_data(site, approvals[site]))
	if(!host)
		var/list/lockdown_status = station_docking_lockdown_status()
		lockdown_status["can_lift"] = can_operate(user)
		data["lockdown"] = lockdown_status
	return data

/obj/machinery/computer/overmap_station_traffic/proc/dock_data(datum/overmap/site/space/site, datum/overmap/docking_request/approval)
	var/obj/docking_port/stationary/overmap_berth/standard/slot = site.berth
	var/is_standard = istype(slot)
	var/obj/docking_port/mobile/moored = is_standard ? slot.active_berth?.get_docked() : site.berth.get_docked()
	var/closed = site.failed || overmap_berth_unavailable(site.berth)
	var/status = "free"
	var/ship_name
	if(moored)
		status = "occupied"
		ship_name = moored.name
	else if(approval && site.berth_reservation?.holder == approval && !(is_standard && slot.active_berth) && approval.requester.berth_operation?.site != site)
		status = "approved"
		ship_name = approval.requester.vessel.name
	else if(site.berth_reservation || (is_standard && slot.active_berth))
		status = "reserved"
		ship_name = site.berth_order()?.offer["name"] || site.berth_reservation?.ship?.vessel?.name
		if(!ship_name && is_standard)
			ship_name = slot.active_berth?.ship?.name
	else if(closed)
		status = "unavailable"
	return list("id" = site.id, "name" = site.name, "dock_class" = is_standard ? slot.dock_class : null, "status" = status, "ship" = ship_name)

/** Read current admission without attempting a ship-specific approach or scanning the landing footprint. */
/proc/overmap_berth_unavailable(obj/docking_port/stationary/berth)
	var/obj/docking_port/stationary/overmap_berth/standard/slot = berth
	if(istype(slot) && slot.hangar && !overmap_hangar_top_level(get_turf(slot), slot.host))
		return TRUE
	var/obj/docking_port/stationary/overmap_berth/standard/runtime/runtime_slot = berth
	if(istype(runtime_slot))
		return runtime_slot.retiring || !runtime_slot.controller_valid()
	if(SSshuttle.emergency?.mode != SHUTTLE_CALL)
		return FALSE
	for(var/obj/docking_port/stationary/native_berth in berth.loc)
		if(native_berth.shuttle_id == "emergency_home")
			return TRUE
	return FALSE

/obj/machinery/computer/overmap_station_traffic/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	switch(action)
		if("approve", "deny")
			return respond_to_request(ui.user, params["ship_id"], params["token"], action == "approve", params["dock_id"])
		if("lift_lockdown")
			return lift_docking_lockdown(ui.user)
	return FALSE

/** Open all station docking lockdown blast doors from the station Traffic Control console. */
/obj/machinery/computer/overmap_station_traffic/proc/lift_docking_lockdown(mob/user)
	if(!can_operate(user) || overmap_carrier_at(src))
		return FALSE
	if(!set_station_docking_lockdown(FALSE))
		return FALSE
	playsound(src, 'sound/machines/ping.ogg', 40, FALSE)
	say("Блокировка зоны стыковки снята.")
	return TRUE

/** Authorize and submit an operator's response to the exact request shown at this console. */
/obj/machinery/computer/overmap_station_traffic/proc/respond_to_request(mob/user, ship_id, token, approve, dock_id)
	if(!can_operate(user) || !istext(ship_id) || !istext(token) || (approve && !istext(dock_id)))
		return FALSE
	var/datum/overmap/navigation/space/host = overmap_carrier_at(src)
	var/datum/overmap/docking_service/service = traffic_service(host)
	if(QDELETED(service) || service.automatic)
		return FALSE
	if(approve && !controls_berth(service.sector, service.sector.sites[dock_id], host))
		return FALSE
	if(!service.respond(ship_id, token, approve, dock_id))
		to_chat(user, span_warning("Заявка или причал изменились. Проверьте актуальный статус."))
		return FALSE
	return TRUE
