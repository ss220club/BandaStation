/** Buildable station dispatch console board. */
/obj/item/circuitboard/computer/overmap_dispatch
	name = "терминал вызова кораблей"
	build_path = /obj/machinery/computer/overmap_dispatch

/datum/design/board/shuttle/stationtrauma_dispatch
	name = "Плата терминала вызова кораблей"
	desc = "Плата для заказа кораблей к станционным причалам."
	build_path = /obj/item/circuitboard/computer/overmap_dispatch

/** Station terminal for ordering a hull to a compatible berth. */
/obj/machinery/computer/overmap_dispatch
	name = "терминал вызова кораблей"
	desc = "Принимает заказы на корабли и показывает состояние станционных причалов."
	icon_state = MAP_SWITCH("computer", "/obj/machinery/computer/overmap_dispatch")
	icon_screen = "shuttle"
	circuit = /obj/item/circuitboard/computer/overmap_dispatch
	req_one_access = list(ACCESS_COMMAND, ACCESS_EXPLORER)
	/// Optional mapped berth shown first in the list.
	var/site_id

/obj/machinery/computer/overmap_dispatch/proc/can_operate(mob/user, allow_observer = FALSE)
	if(QDELETED(src) || QDELETED(user) || !anchored || !is_operational || panel_open)
		return FALSE
	return isobserver(user) ? allow_observer : (can_interact(user) && allowed(user))

/obj/machinery/computer/overmap_dispatch/proc/supply_for(mob/user, allow_observer = FALSE)
	RETURN_TYPE(/datum/overmap/shuttle_supply)
	return can_operate(user, allow_observer) ? SSovermap.station_at(src)?.shuttle_supply : null

/obj/machinery/computer/overmap_dispatch/ui_interact(mob/user, datum/tgui/ui)
	. = ..()
	open_overmap_console(user, ui, "StationShuttleDispatch")

/obj/machinery/computer/overmap_dispatch/ui_status(mob/user, datum/ui_state/state)
	if(!can_operate(user, allow_observer = TRUE))
		return UI_CLOSE
	// A terminal on an ordinary station map still opens its unavailable screen.
	if(!SSovermap.station_at(src)?.shuttle_supply && (!is_station_level(z) || istype(get_area(src), /area/shuttle)))
		return UI_CLOSE
	return overmap_console_status(user, ..())

/obj/machinery/computer/overmap_dispatch/ui_data(mob/user)
	var/datum/overmap/shuttle_supply/supply = supply_for(user, allow_observer = TRUE)
	if(!supply)
		return list("available" = FALSE)
	var/datum/command_tablet_service/tablets = GLOB.command_tablets
	var/role = user.uses_patrol_budget() ? null : tablets.authenticated_role(user)
	var/list/budgets = list()
	if(role)
		for(var/datum/bank_account/department/account as anything in SSeconomy.departmental_accounts)
			if(!tablets.can_spend(role, account.department_id))
				continue
			budgets += list(list(
				"id" = account.department_id,
				"name" = account.account_holder,
				"available" = max(0, account.account_balance),
			))
	var/list/catalog = supply.shuttle_offers()
	var/list/offers = list()
	for(var/offer_id in catalog)
		var/list/offer = catalog[offer_id]
		offers += list(list("id" = offer_id, "name" = offer["name"], "ship_class" = offer["class"] == OVERMAP_SHIP_SMALL ? "S" : "M", "price" = supply.shuttle_price(offer_id, offer)))
	var/list/docks = list()
	for(var/datum/overmap/site/space/site as anything in supply.station.site.docking_service.berths)
		if(!supply.is_shuttle_order_dock(site))
			continue
		var/list/compatible_offers = list()
		for(var/offer_id in catalog)
			if(site.fits_shuttle_offer(catalog[offer_id]))
				compatible_offers += offer_id
		var/obj/docking_port/stationary/overmap_berth/standard/slot = site.berth
		var/is_standard = istype(slot)
		var/obj/docking_port/mobile/moored = is_standard ? slot.active_berth?.get_docked() : site.berth.get_docked()
		var/datum/overmap/shuttle_order/order = site.berth_order()
		var/list/dock = list(
			"id" = site.id,
			"name" = site.name,
			"dock_class" = is_standard ? (slot.hangar ? "M" : slot.dock_class) : null,
			"status" = site.shuttle_order_dock_status(),
			"ship" = moored?.name || order?.offer["name"] || site.berth_reservation?.ship?.vessel?.name,
			"seconds_left" = order ? ceil(max(0, order.delivery_at - world.time) / (1 SECONDS)) : null,
			"compatible_offers" = compatible_offers,
		)
		if(site.id == site_id)
			docks.Insert(1, list(dock))
		else
			docks += list(dock)
	return list("available" = TRUE, "budgets" = budgets, "delivery_seconds" = OVERMAP_SHUTTLE_DELIVERY_TIME / (1 SECONDS), "offers" = offers, "docks" = docks)

/obj/machinery/computer/overmap_dispatch/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(action != "order")
		return FALSE
	var/datum/overmap/shuttle_supply/supply = supply_for(ui.user)
	if(!supply)
		return FALSE
	var/datum/bank_account/department/payer
	var/budget_id = params["budget_id"]
	var/datum/command_tablet_service/tablets = GLOB.command_tablets
	if(istext(budget_id) && tablets.can_spend(tablets.authenticated_role(ui.user), budget_id))
		payer = SSeconomy.get_dep_account(budget_id)
	var/error = supply.order_shuttle(ui.user, params["offer_id"], params["dock_id"], params["expected_price"], payer)
	var/message = error || "Заказ принят. Причал зарезервирован до прибытия корабля."
	to_chat(ui.user, error ? span_warning(message) : span_notice(message))
	var/request_id = params["request_id"]
	if(IS_FINITE(request_id))
		ui.send_update(list("order_result" = list("id" = request_id, "message" = message, "failed" = !!error)))
	return TRUE


/** Buildable inter-sector jump terminal board. */
/obj/item/circuitboard/computer/overmap_bluespace
	name = "терминал блюспейс-переходов"
	build_path = /obj/machinery/computer/overmap_bluespace

/** Hull-local terminal selecting charted bluespace jump routes. */
/obj/machinery/computer/overmap_bluespace
	name = "терминал блюспейс-переходов"
	desc = "Расчёт межзвёздного маршрута и управление блюспейс-приводом."
	icon_state = MAP_SWITCH("computer", "/obj/machinery/computer/overmap_dispatch")
	icon_screen = "shuttle"
	circuit = /obj/item/circuitboard/computer/overmap_bluespace
	use_power = NO_POWER_USE

/** Resolve the overmap of the physical hull containing this terminal. */
/obj/machinery/computer/overmap_bluespace/proc/navigation()
	RETURN_TYPE(/datum/overmap/navigation/space)
	var/obj/docking_port/mobile/overmap_ship/ship = SSshuttle.get_containing_shuttle(src)
	return istype(ship) && ship.is_in_shuttle_bounds(src) ? ship.get_navigation() : null

/obj/machinery/computer/overmap_bluespace/ui_interact(mob/user, datum/tgui/ui)
	. = ..()
	open_overmap_console(user, ui, "BluespaceTerminal")

/obj/machinery/computer/overmap_bluespace/ui_status(mob/user, datum/ui_state/state)
	if(QDELETED(navigation()) || (!isobserver(user) && !can_interact(user)))
		return UI_CLOSE
	return overmap_console_status(user, ..())

/// The galaxy map's fixed geography, read once from its CSV files: see load_overmap_galaxy()
GLOBAL_LIST_INIT(overmap_galaxy, load_overmap_galaxy())

/**
 * Reads the galaxy map from modular_bandastation/overmap/data: the charted stars as list(name, x, y), the outline of
 * the populated systems as list(x, y) and the rings about Sol as list(radius, name), in map units with Sol at 512, 512.
 */
/proc/load_overmap_galaxy()
	. = list("stars" = list(), "populated" = list(), "rings" = list())
	for(var/list/row as anything in read_overmap_csv("modular_bandastation/overmap/data/galaxy_stars.csv", 3))
		.["stars"] += list(list(row[1], text2num(row[2]), text2num(row[3])))
	for(var/list/row as anything in read_overmap_csv("modular_bandastation/overmap/data/galaxy_populated.csv", 2))
		.["populated"] += list(list(text2num(row[1]), text2num(row[2])))
	for(var/list/row as anything in read_overmap_csv("modular_bandastation/overmap/data/galaxy_rings.csv", 2))
		.["rings"] += list(list(text2num(row[1]), row[2]))

/// The rows of a CSV file below its header, each a list of its [fields] fields; a row with too few fields is reported and left out
/proc/read_overmap_csv(path, fields)
	. = list()
	if(!fexists(path))
		stack_trace("Missing data file [path]")
		return
	var/list/lines = splittext(file2text(path), "\n")
	for(var/index in 2 to length(lines))
		var/line = trim(lines[index])
		if(!line)
			continue
		var/list/row = splittext(line, ",")
		if(length(row) < fields)
			stack_trace("[path], line [index]: expected [fields] fields, got [length(row)]")
			continue
		. += list(row)

/obj/machinery/computer/overmap_bluespace/ui_static_data(mob/user)
	return list("galaxy" = GLOB.overmap_galaxy)

/obj/machinery/computer/overmap_bluespace/ui_data(mob/user)
	var/datum/overmap/navigation/space/map = navigation()
	if(!map)
		return list()
	var/datum/overmap/sector/space/here = map.sector
	var/datum/overmap/operation/jump/jump = map.current_jump()
	var/datum/overmap/sector/space/target = jump?.target
	// every charted system on the galaxy map; those a jump from here can be flown to
	var/list/systems = list()
	for(var/datum/overmap/sector/space/system as anything in SSovermap.get_sectors())
		if(!system.ready)
			continue
		systems += list(list(
			"id" = system.id,
			"name" = system.name,
			"x" = system.galaxy_x,
			"y" = system.galaxy_y,
			"size" = istype(system, /datum/overmap/sector/space/home) ? null : system.size_name,
			"planets" = istype(system, /datum/overmap/sector/space/home) ? null : system.planet_count,
			"route" = (system.id in here?.jump_routes),
			"available" = !jump && map.jump_ready(system.id),
		))
	return list(
		"vessel_name" = map.vessel.name,
		"sector" = here?.id,
		"sector_name" = here?.name,
		"systems" = systems,
		"target" = target?.id,
		"target_name" = target?.name,
		"progress" = jump?.progress(),
		"jump_status" = jump?.leader?.status,
		"jump_eta" = jump?.seconds_left(),
		"can_cancel" = !!map.jump,
		"drive" = !!map.jump_drive(),
		"at_jump_point" = map.at_jump_point(),
	)

/** The terminal's keys press as the navigation console's do. */
/obj/machinery/computer/overmap_bluespace/play_ui_sound(action, list/params)
	playsound(src, 'modular_bandastation/overmap/sound/navigation_button.wav', OVERMAP_CONSOLE_BUTTON_VOLUME, FALSE, FALSE)

/obj/machinery/computer/overmap_bluespace/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || panel_open || (machine_stat & (NOPOWER|BROKEN)))
		return
	var/datum/overmap/navigation/space/map = navigation()
	if(QDELETED(map))
		return
	switch(action)
		if("cancel")
			if(!map.jump)
				return
			map.request_brake()
			return TRUE
		if("jump")
			var/id = params["id"]
			if(!istext(id) || map.jump)
				return
			if(!map.request_jump(id))
				to_chat(ui.user, span_warning(map.jump_drive() ? "Переход недоступен. Освободите причал и дождитесь завершения текущего манёвра." : "Переход недоступен: блюспейс-привод не заряжен или обесточен."))
				return
			return TRUE
