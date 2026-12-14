/// Purchase and fail deliveries at an isolated station berth using the real dispatch budget and timer checks.
/datum/unit_test/overmap_shuttle_order_reservation
	/// Test sites and their exact native ports, also cleaned up after an early assertion.
	var/list/test_ports = list()
	var/datum/bank_account/department/account
	var/test_advance = 0

/datum/unit_test/overmap_shuttle_order_reservation/proc/chart_berth(datum/overmap/sector/space/sector, turf/anchor, berth_id, station_id)
	RETURN_TYPE(/datum/overmap/site/space)
	var/obj/docking_port/stationary/overmap_berth/bay = allocate(__IMPLIED_TYPE__, anchor)
	bay.width = 35
	bay.height = 45
	bay.dwidth = 12
	bay.dheight = 15
	var/datum/overmap/site/space/site = allocate(__IMPLIED_TYPE__)
	test_ports[site] = bay
	site.id = berth_id
	site.physical_docking = TRUE
	site.berth = bay
	sector.sites[site.id] = site
	if(sector.register_docking_berth(site, station_id, station_id, /datum/overmap/station/home))
		return site
	return null

/datum/unit_test/overmap_shuttle_order_reservation/Run()
	var/list/levels = SSmapping.levels_by_trait(ZTRAIT_STATION)
	TEST_ASSERT(length(levels), "The dispatch fixture needs a real station level.")
	var/datum/overmap/sector/space/home/sector = allocate(__IMPLIED_TYPE__)
	sector.ready = TRUE
	var/station_id = "unit_test_dispatch_station"
	var/datum/overmap/site/space/site = chart_berth(sector, locate(16, 16, levels[1]), "unit_test_dispatch", station_id)
	TEST_ASSERT_NOTNULL(site, "The receiving station must publish its own berth.")
	var/datum/overmap/station/station = sector.stations[station_id]
	var/datum/overmap/shuttle_supply/supply = station.shuttle_supply
	var/datum/first_holder = allocate(/datum)
	var/datum/overmap/berth_reservation/obsolete = site.reserve_berth(first_holder)
	qdel(first_holder)
	TEST_ASSERT(!site.berth_reservation && QDELETED(obsolete), "Deleting an unfinished holder must immediately free only its own berth claim.")
	var/mob/living/carbon/human/consistent/operator = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	account = SSeconomy.get_dep_account(ACCOUNT_CAR)
	TEST_ASSERT_NOTNULL(account, "The station cargo budget must be available.")
	var/list/offers = supply.shuttle_offers()
	var/price = supply.shuttle_price("cargo", offers["cargo"])
	test_advance = max(0, price - account.account_balance)
	if(test_advance)
		account.adjust_money(test_advance, "Unit test shuttle dispatch")
	var/balance = account.account_balance
	TEST_ASSERT_NULL(supply.order_shuttle(operator, "cargo", site.id, price, account), "Purchasing a cargo shuttle must reserve the berth.")
	var/datum/overmap/shuttle_order/order = site.berth_order()
	TEST_ASSERT(order && order.reservation == site.berth_reservation && !order.reservation.ship, "The order must own the berth before a physical ship exists.")
	TEST_ASSERT_EQUAL(account.account_balance, balance - price, "The paid order must debit cargo exactly once.")
	TEST_ASSERT_NOTNULL(supply.order_shuttle(operator, "raven", site.id, 0), "A second delivery must not displace the first claim.")
	site.revoke_berth()
	TEST_ASSERT(QDELETED(order) && !site.berth_reservation && account.account_balance == balance, "Withdrawing the berth must release the order and refund the exact payment.")
	TEST_ASSERT_NULL(supply.order_shuttle(operator, "raven", site.id, 0), "The freed berth must accept a new free dispatch.")
	order = site.berth_order()
	TEST_ASSERT(order && !supply.free_raven_dispatch, "The order must hold the free Raven entitlement.")
	var/datum/overmap/site/space/second = chart_berth(sector, locate(48, 16, levels[1]), "unit_test_dispatch_second", station_id)
	TEST_ASSERT_NOTNULL(second, "The same station must own its second berth.")
	TEST_ASSERT(second.shuttle_order_dock_status() == "free" && second.fits_shuttle_offer(offers["raven"]), "The second operator must have an independently free compatible dock.")
	TEST_ASSERT_NOTNULL(supply.order_shuttle(operator, "raven", second.id, 0), "The second free quote cannot claim the same Raven at a different dock.")
	TEST_ASSERT(!second.berth_reservation && site.berth_order() == order && account.account_balance == balance, "The stale free quote must neither debit cargo nor start another delivery.")
	site.failed = TRUE
	TEST_ASSERT(!order.deliver(), "A failed destination must abort before loading the ship.")
	TEST_ASSERT(!site.berth_reservation && supply.free_raven_dispatch && account.account_balance == balance, "The failed free delivery must release the berth and restore the entitlement once.")

/datum/unit_test/overmap_shuttle_order_reservation/Destroy()
	for(var/datum/overmap/site/space/site as anything in test_ports)
		qdel(site?.berth_order())
		qdel(test_ports[site], force = TRUE)
	test_ports.Cut()
	if(test_advance)
		account.adjust_money(-test_advance, "Unit test shuttle dispatch")
	account = null
	return ..()

/// One physical terminal changes station with its floor. Orders close against the station that sold them.
/datum/unit_test/overmap_shuttle_order_station_ownership
	parent_type = /datum/unit_test/overmap_shuttle_order_reservation
	var/datum/overmap/sector/space/sector
	var/list/original_areas = list()
	var/list/original_overmap
	var/datum/command_tablet_service/original_service
	var/datum/record/crew/operator_record
	var/datum/record/locked/operator_identity
	var/held_credits = 0

/datum/unit_test/overmap_shuttle_order_station_ownership/Destroy()
	if(original_service)
		GLOB.command_tablets = original_service
		SSmapping.current_map.overmap = original_overmap
	QDEL_NULL(operator_record)
	QDEL_NULL(operator_identity)
	if(held_credits)
		account.release_credits(held_credits)
	SSovermap.unregister_sector(sector)
	for(var/turf/tile as anything in original_areas)
		tile.change_area(get_area(tile), original_areas[tile])
	return ..()

/datum/unit_test/overmap_shuttle_order_station_ownership/Run()
	sector = allocate(__IMPLIED_TYPE__)
	sector.id = "unit_test_supply_owners"
	sector.ready = TRUE
	TEST_ASSERT(SSovermap.register_sector(sector), "The two independent receivers must be reachable through the physical station index.")
	var/turf/first_floor = run_loc_floor_bottom_left
	var/turf/second_floor = run_loc_floor_top_right
	for(var/turf/tile as anything in list(first_floor, second_floor))
		original_areas[tile] = get_area(tile)
		var/area/overmap_site/unit_test_standard_dock/deck = new
		allocated += deck
		tile.change_area(get_area(tile), deck)
	var/datum/overmap/site/space/first = chart_berth(sector, first_floor, "first_berth", "first_station")
	var/datum/overmap/site/space/second = chart_berth(sector, second_floor, "second_berth", "second_station")
	TEST_ASSERT(first && second, "Each station needs a physical berth on its own deck.")
	var/datum/overmap/station/first_station = sector.stations["first_station"]
	var/datum/overmap/station/second_station = sector.stations["second_station"]
	var/datum/overmap/shuttle_supply/first_supply = first_station.shuttle_supply
	var/datum/overmap/shuttle_supply/second_supply = second_station.shuttle_supply
	TEST_ASSERT(first_supply != second_supply && first_supply.station == first_station && second_supply.station == second_station, "The two stations must own independent services.")
	var/mob/living/carbon/human/consistent/operator = allocate(__IMPLIED_TYPE__, first_floor)
	var/obj/item/clothing/under/color/grey/uniform = allocate(__IMPLIED_TYPE__)
	var/obj/item/card/id/advanced/card = allocate(__IMPLIED_TYPE__)
	card.set_access(list(ACCESS_COMMAND), FORCE_ADD_ALL)
	TEST_ASSERT(operator.equip_to_slot_if_possible(uniform, ITEM_SLOT_ICLOTHING) && operator.equip_to_slot_if_possible(card, ITEM_SLOT_ID), "A dispatch operator must wear real credentials.")
	var/obj/machinery/computer/overmap_dispatch/terminal = allocate(__IMPLIED_TYPE__, first_floor)
	terminal.set_machine_stat(terminal.machine_stat & ~NOPOWER)
	var/list/data = terminal.ui_data(operator)
	var/list/docks = data["docks"]
	TEST_ASSERT(data["available"] && length(docks) == 1 && docks[1]["id"] == first.id, "The dispatch terminal must show only its own station's berth.")
	var/datum/tgui/ui = allocate(__IMPLIED_TYPE__, operator, terminal, "StationShuttleDispatch")
	ui.status = UI_INTERACTIVE
	var/list/offers = first_supply.shuttle_offers()
	var/price = first_supply.shuttle_price("cargo", offers["cargo"])
	account = SSeconomy.get_dep_account(ACCOUNT_CIV)
	var/datum/bank_account/department/cargo_account = SSeconomy.get_dep_account(ACCOUNT_CAR)
	var/cargo_balance = cargo_account.account_balance
	test_advance = max(0, price - account.account_balance)
	if(test_advance)
		account.adjust_money(test_advance, "Unit test shuttle dispatch")
	var/balance = account.account_balance
	var/list/params = list("offer_id" = "cargo", "dock_id" = first.id, "expected_price" = price, "budget_id" = ACCOUNT_CIV)
	terminal.ui_act("order", params, ui, ui.state)
	TEST_ASSERT(!first.berth_reservation && account.account_balance == balance, "Terminal access alone must not authorize spending a department budget.")

	original_overmap = SSmapping.current_map.overmap
	SSmapping.current_map.overmap = list("station_id" = "unit-test-shuttle-dispatch")
	original_service = GLOB.command_tablets
	var/datum/command_tablet_service/tablets = allocate(/datum/command_tablet_service)
	GLOB.command_tablets = tablets
	var/datum/mind/mind = allocate(/datum/mind)
	mind.current = operator
	operator.mind = mind
	var/datum/job/assistant/job = SSjob.get_job_type(/datum/job/assistant)
	mind.assigned_role = job
	var/datum/bank_account/personal = allocate(/datum/bank_account, operator.real_name, job)
	operator.account_id = personal.account_id
	card.registered_name = operator.real_name
	card.set_account(personal)
	GLOB.manifest.inject(operator, initial_join = TRUE)
	operator_record = tablets.find_member(mind)
	TEST_ASSERT_NOTNULL(operator_record, "The operator must have a manifest record for the authorization checks.")
	operator_identity = locate(operator_record.lock_ref) in GLOB.manifest.locked
	tablets.assignments[REF(operator_record)] = ACCOUNT_SRV
	data = terminal.ui_data(operator)
	var/list/budgets = data["budgets"]
	TEST_ASSERT_EQUAL(length(budgets), 2, "Only service and civil budgets must be offered to the appointed head of personnel.")

	params["budget_id"] = ACCOUNT_CAR
	terminal.ui_act("order", params, ui, ui.state)
	TEST_ASSERT(!first.berth_reservation && cargo_account.account_balance == cargo_balance, "A valid manager cannot spend a different department's budget.")
	params["budget_id"] = ACCOUNT_CIV
	params["dock_id"] = second.id
	terminal.ui_act("order", params, ui, ui.state)
	TEST_ASSERT(!second.berth_reservation && account.account_balance == balance, "A foreign berth ID must not bill the department or reserve the other receiver's dock.")
	params["dock_id"] = first.id
	var/hold = balance - price + 1
	TEST_ASSERT(account.reserve_credits(hold), "The department must be able to reserve part of its balance for another order.")
	held_credits = hold
	terminal.ui_act("order", params, ui, ui.state)
	TEST_ASSERT(!first.berth_reservation && account.account_balance == balance - hold, "The ship cannot be paid for with reserved credits.")
	account.release_credits(held_credits)
	held_credits = 0
	TEST_ASSERT(terminal.ui_act("order", params, ui, ui.state), "The authorized terminal must accept an order for its published berth.")
	var/datum/overmap/shuttle_order/paid = first.berth_order()
	TEST_ASSERT(paid?.account == account && account.account_balance == balance - price && cargo_account.account_balance == cargo_balance, "The first station must debit only the selected account.")
	var/list/charge = account.command_tablet_history[length(account.command_tablet_history)]
	TEST_ASSERT_EQUAL(charge["actor"], operator.real_name, "The selected department's ledger must identify the operator.")
	var/timer = paid.delivery_timer
	TEST_ASSERT(timeleft(timer) > 0, "The pending delivery must have a live native timer.")
	terminal.forceMove(second_floor)
	operator.forceMove(second_floor)
	data = terminal.ui_data(operator)
	docks = data["docks"]
	TEST_ASSERT(data["available"] && length(docks) == 1 && docks[1]["id"] == second.id, "Moving the same terminal must replace its catalog of physical berths.")
	tablets.assignments -= REF(operator_record)
	params["dock_id"] = second.id
	terminal.ui_act("order", params, ui, ui.state)
	TEST_ASSERT(!second.berth_reservation && account.account_balance == balance - price, "Revocation must block submission from an already open terminal.")
	params = list("offer_id" = "raven", "dock_id" = second.id, "expected_price" = 0)
	TEST_ASSERT(terminal.ui_act("order", params, ui, ui.state), "The moved console must order from its current station.")
	var/datum/overmap/shuttle_order/free = second.berth_order()
	TEST_ASSERT(free && free.supply == second_supply && !second_supply.free_raven_dispatch && first_supply.free_raven_dispatch, "Only the station that sold the Raven may hold the allowance.")
	qdel(first_station)
	TEST_ASSERT(QDELETED(first_supply) && QDELETED(paid) && !first.berth_reservation && isnull(timeleft(timer)), "Deleting the station must cancel the pending timer and release its exact berth.")
	TEST_ASSERT_EQUAL(account.account_balance, balance, "Destruction must refund the paid order to the original account.")
	var/list/refund = account.command_tablet_history[length(account.command_tablet_history)]
	TEST_ASSERT_EQUAL(refund["type"], "refund", "The original account must record the refund even after the operator loses authorization.")
	first.revoke_berth()
	TEST_ASSERT(account.account_balance == balance && second.berth_order() == free && timeleft(free.delivery_timer) > 0 && !second_supply.free_raven_dispatch, "A second cleanup must preserve the other order, its allowance and the refunded balance.")
	terminal.forceMove(first_floor)
	operator.forceMove(first_floor)
	data = terminal.ui_data(operator)
	TEST_ASSERT(!data["available"] && !terminal.ui_act("order", params, ui, ui.state), "A stale interactive window on the retired station must lose both the read and write service.")
	second.revoke_berth()
	TEST_ASSERT(QDELETED(free) && second_supply.free_raven_dispatch && !second.berth_reservation, "Cancelling the surviving order must restore only its own station's allowance.")

/// Load an ordered cargo hull from its DMM, then reject physical arrival at an obstructed station berth.
/datum/unit_test/overmap_shuttle_order_paid_rollback
	var/datum/overmap/sector/space/home/home_sector
	var/datum/overmap/site/space/site
	var/obj/docking_port/stationary/overmap_berth/bay
	var/obj/docking_port/mobile/overmap_ship/rejected
	var/rejected_id
	var/datum/bank_account/department/account
	var/advance = 0

/datum/unit_test/overmap_shuttle_order_paid_rollback/Destroy()
	if(home_sector?.sites[site?.id] == site && site)
		home_sector.unregister_docking_berth(site)
		home_sector.sites -= site.id
	qdel(site?.berth_order())
	qdel(bay, force = TRUE)
	if(advance)
		account.adjust_money(-advance, "Unit test shuttle dispatch")
	return ..()

/datum/unit_test/overmap_shuttle_order_paid_rollback/proc/claim_released(datum/overmap/berth_reservation/claim)
	SIGNAL_HANDLER
	rejected = claim.ship?.vessel
	rejected_id = rejected?.shuttle_id

/datum/unit_test/overmap_shuttle_order_paid_rollback/Run()
	if(!SSmapping.current_map.overmap)
		return
	home_sector = SSovermap.get_sector("epsilon_eridani")
	TEST_ASSERT(home_sector?.ready, "The real catalog assigns cargo_s to the mapped home sector.")
	var/list/levels = SSmapping.levels_by_trait(ZTRAIT_STATION)
	bay = allocate(__IMPLIED_TYPE__, locate(48, 48, levels[1]))
	bay.width = 7
	bay.dwidth = 3
	bay.height = 15
	bay.dheight = 6
	site = allocate(__IMPLIED_TYPE__)
	site.id = "unit_test_paid_rollback"
	site.physical_docking = TRUE
	site.berth = bay
	home_sector.sites[site.id] = site
	var/datum/overmap/station/station = home_sector.stations["traffic:station"]
	TEST_ASSERT_NOTNULL(station?.shuttle_supply, "The mapped station must own the shuttle dispatch service.")
	TEST_ASSERT(home_sector.register_docking_berth(site, station.site.id, station.site.name, /datum/overmap/station/home), "The delivery needs a berth belonging to the mapped station.")
	account = SSeconomy.get_dep_account(ACCOUNT_CAR)
	var/list/offers = station.shuttle_supply.shuttle_offers()
	var/price = station.shuttle_supply.shuttle_price("cargo", offers["cargo"])
	advance = max(0, price - account.account_balance)
	if(advance)
		account.adjust_money(advance, "Unit test shuttle dispatch")
	var/balance = account.account_balance
	var/fleet = length(SSovermap.get_ships())
	var/mob/living/carbon/human/consistent/operator = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	TEST_ASSERT_NULL(station.shuttle_supply.order_shuttle(operator, "cargo", site.id, price, account), "The payable cargo dispatch must reserve the physical berth.")
	var/datum/overmap/shuttle_order/order = site.berth_order()
	var/datum/overmap/berth_reservation/claim = site.berth_reservation
	RegisterSignal(claim, COMSIG_QDELETING, PROC_REF(claim_released))
	TEST_ASSERT_EQUAL(account.account_balance, balance - price, "The order must have been paid before the blocker arrives.")
	var/obj/item/blocker = allocate(/obj/item, get_turf(bay))
	TEST_ASSERT(!order.deliver(), "The native hull must reject the obstruction which appeared after checkout.")
	TEST_ASSERT(rejected_id && QDELETED(rejected) && QDELETED(order) && QDELETED(claim), "The loaded physical hull and the exact transferred claim must be discarded.")
	TEST_ASSERT(!(rejected in SSshuttle.mobile_docking_ports) && !home_sector.get_ship(rejected_id) && length(SSovermap.get_ships()) == fleet, "Neither the native registry nor the public fleet may keep the rejected copy.")
	TEST_ASSERT(!site.berth_reservation && account.account_balance == balance && get_turf(blocker) == get_turf(bay), "Physical rollback must refund exactly once, release the site and preserve the obstacle.")

/// Station floor for the dock fixture without replacing a map's registered area.
/area/overmap_site/unit_test_standard_dock
	area_flags_mapping = NONE

/// Native hull and berth fixtures for standard docks, with a one-tile vacuum gap along the wall.
/datum/unit_test/overmap_standard_dock
	parent_type = /datum/unit_test/overmap_berth_fixture
	abstract_type = /datum/unit_test/overmap_standard_dock
	/// Physical width of the fixture hull.
	var/hull_width = 7
	/// Physical length of the fixture hull.
	var/hull_length = 15
	/// Native ship class declared on the fixture hull.
	var/fixture_ship_class = "small"
	/// The ship's single certified hatch faces this direction before arrival.
	var/hatch_direction = EAST
	/// Offset north from the hull's southwest corner to its hatch.
	var/hatch_y = 3
	/// Empty private levels shared across these cases. Each fixture restores its changed cells.
	var/static/list/datum/space_level/test_levels
	/// Real overmap navigation registered in the fixture sector.
	var/datum/overmap/navigation/space/navigation
	/// Real overmap mobile port on the southwest corner of the departure footprint.
	var/obj/docking_port/mobile/overmap_ship/unit_test_docking/ship
	/// The ship hatch that travels with the hull.
	var/obj/machinery/door/airlock/overmap_docking/ship/hatch
	/// Mapped dock marker that defines the destination envelope.
	var/obj/docking_port/stationary/overmap_berth/standard/bay
	/// Overmap destination represented by the dock marker.
	var/datum/overmap/site/space/site
	/// Owned wall segments and any obstruction, removed before releasing their turfs.
	var/list/station_objects = list()
	/// Native registration keeps its ID counters after port deletion.
	var/list/stationary_ids
	/// Native registration keeps its ID counters after hull deletion.
	var/list/mobile_ids
	/// Original space areas for the cells temporarily used by the hull and dock.
	var/list/original_areas = list()
	/// Local announcements heard from the traffic console monitored by this case.
	var/dispatch_announcements = 0

/datum/unit_test/overmap_standard_dock/proc/monitor_dispatch(obj/machinery/computer/overmap_station_traffic/console)
	console.become_hearing_sensitive(TRAIT_SOURCE_UNIT_TESTS)
	RegisterSignal(console, COMSIG_MOVABLE_HEAR, PROC_REF(on_dispatch_heard))

/datum/unit_test/overmap_standard_dock/proc/on_dispatch_heard(datum/source, list/hearing_args)
	SIGNAL_HANDLER
	if(hearing_args[HEARING_SPEAKER] == source)
		dispatch_announcements++

/datum/unit_test/overmap_standard_dock/New()
	..()
	stationary_ids = SSshuttle.assoc_stationary.Copy()
	mobile_ids = SSshuttle.assoc_mobile.Copy()
	if(!test_levels)
		test_levels = list(
			SSmapping.add_new_zlevel("Docking test flight", list(ZTRAIT_AWAY = TRUE)),
			SSmapping.add_new_zlevel("Docking test station", list(ZTRAIT_AWAY = TRUE)),
		)
	var/datum/space_level/flight_level = test_levels[1]
	var/datum/space_level/station_level = test_levels[2]
	TEST_ASSERT(world.maxx >= max(15, 4 + hull_width) && world.maxy >= 4 + hull_length, "The test map must fit the standard hull and wall")
	var/area/space/overmap_flight/exterior = new /area/space/overmap_flight/unit_test_docking
	var/area/shuttle/overmap_ship/hull_area = new /area/shuttle/overmap_ship/unit_test_docking
	var/area/overmap_site/station_area = new /area/overmap_site/unit_test_standard_dock
	allocated += list(exterior, hull_area, station_area)
	var/source_x = 4
	var/source_y = 4
	var/flight_z = flight_level.z_value
	var/station_z = station_level.z_value
	prepare_vacuum(locate(3, 3, flight_z), locate(source_x + hull_width, source_y + hull_length, flight_z), exterior)
	prepare_vacuum(locate(3, 3, station_z), locate(15, 19, station_z), exterior)
	var/last_x = source_x + hull_width - 1
	var/last_y = source_y + hull_length - 1
	for(var/turf/tile as anything in block(locate(source_x, source_y, flight_z), locate(last_x, last_y, flight_z)))
		// Each ship has a cutout while its four edges still span the full class envelope.
		if(tile.x == source_x + 2 && tile.y == (hatch_direction == EAST ? last_y : source_y))
			continue
		tile = tile.ChangeTurf(/turf/open/floor/plating)
		tile.change_area(get_area(tile), hull_area)
	var/turf/origin = locate(source_x, source_y, flight_z)
	ship = allocate(/obj/docking_port/mobile/overmap_ship/unit_test_docking, origin, list(hull_area))
	ship.ship_class = fixture_ship_class
	ship.calculate_docking_port_information()
	TEST_ASSERT_EQUAL(ship.width, hull_width, "The fixture hull must span the intended width")
	TEST_ASSERT_EQUAL(ship.height, hull_length, "The fixture hull must span the intended length")
	ship.register()
	for(var/turf/tile as anything in ship.return_turfs())
		if(get_area(tile) == hull_area)
			ship.underlying_areas_by_turf[tile] = exterior
	var/hatch_x = hatch_direction == EAST ? last_x : source_x
	hatch = allocate(/obj/machinery/door/airlock/overmap_docking/ship, locate(hatch_x, source_y + hatch_y, flight_z))
	hatch.setDir(hatch_direction)
	var/datum/overmap/ship/entity = allocate(/datum/overmap/ship, ship)
	entity.navigation = allocate(/datum/overmap/navigation/space, ship)
	navigation = entity.navigation
	navigation.exterior = exterior
	navigation.preparing = FALSE
	var/datum/overmap/sector/space/fixture_sector = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT(fixture_sector.register(ship.shuttle_id, navigation), "The fixture hull must join its private sector.")
	var/turf/pad_corner = locate(4, 4, station_z)
	bay = allocate(/obj/docking_port/stationary/overmap_berth/standard_s, pad_corner)
	for(var/turf/tile as anything in block(locate(bay.x + 8, bay.y, station_z), locate(bay.x + 9, bay.y + 14, station_z)))
		tile = tile.ChangeTurf(/turf/open/floor/plating)
		tile.change_area(get_area(tile), station_area)
		if(tile.x == bay.x + 8)
			var/obj/machinery/door/airlock/overmap_docking/wall/segment = allocate(/obj/machinery/door/airlock/overmap_docking/wall, tile)
			segment.setDir(WEST)
			station_objects += segment
	site = chart_berth(navigation, bay, "unit_test_standard_dock", "Unit test standard S dock")

/// Use initialized vacuum on the private levels so map edges cannot relocate a fixture.
/datum/unit_test/overmap_standard_dock/proc/prepare_vacuum(turf/bottom_left, turf/top_right, area/exterior)
	for(var/turf/tile as anything in block(bottom_left, top_right))
		original_areas[tile] = get_area(tile)
		var/turf/open/space/vacuum = tile.ChangeTurf(/turf/open/space, /turf/open/space)
		vacuum.change_area(get_area(vacuum), exterior)
		vacuum.destination_x = 0
		vacuum.destination_y = 0
		vacuum.destination_z = 0

/datum/unit_test/overmap_standard_dock/Destroy()
	QDEL_NULL(navigation)
	if(ship)
		qdel(ship, force = TRUE)
		ship = null
	if(bay)
		qdel(bay, force = TRUE)
		bay = null
	QDEL_NULL(hatch)
	QDEL_LIST(station_objects)
	SSshuttle.assoc_stationary = stationary_ids
	SSshuttle.assoc_mobile = mobile_ids
	stationary_ids = mobile_ids = null
	site = null
	for(var/turf/tile as anything in original_areas)
		tile = tile.ChangeTurf(/turf/open/space, /turf/open/space)
		tile.change_area(get_area(tile), original_areas[tile])
	original_areas.Cut()
	return ..()

/// Clicking the sky must start a real throw, even outside the initialized footprint.
/datum/unit_test/overmap_standard_dock/empty_space_throw/Run()
	var/turf/origin = locate(ship.x + hull_width - 1, ship.y + 1, ship.z)
	var/turf/space = get_step(origin, EAST)
	var/turf/untouched = get_step(space, EAST)
	TEST_ASSERT(isspaceturf(space) && (space.flags_1 & INITIALIZED_1), "The first target must be initialized space")
	TEST_ASSERT(istype(untouched, /turf/open/space/basic) && !(untouched.flags_1 & INITIALIZED_1), "The second target must be untouched vacuum outside the template")
	var/atom/movable/screen/click_catcher/catcher = allocate(/atom/movable/screen/click_catcher)
	var/list/view_size = getviewsize()
	for(var/turf/target as anything in list(space, untouched))
		var/mob/living/carbon/human/consistent/thrower = allocate(/mob/living/carbon/human/consistent, origin)
		var/obj/item/wrench/item = allocate(/obj/item/wrench)
		TEST_ASSERT(thrower.put_in_active_hand(item), "The thrower must start with the item in hand")
		thrower.throw_mode_on()
		var/click_x = target.x - origin.x + round(view_size[1] / 2) + 1
		var/click_y = target.y - origin.y + round(view_size[2] / 2) + 1
		var/list/modifiers = list(LEFT_CLICK = 1, BUTTON = LEFT_CLICK, SCREEN_LOC = "[click_x]:16,[click_y]:16")
		var/mob/old_usr = usr
		usr = thrower
		catcher.Click(null, null, list2params(modifiers))
		usr = old_usr
		TEST_ASSERT(item.loc != thrower, "Clicking empty space in throw mode must release the item")
		TEST_ASSERT_EQUAL(item.throwing?.target_turf, target, "The throw must aim at the clicked space tile")
		qdel(item)
		qdel(thrower)

/// A shot at untouched vacuum outside the template fires, though the tile never initialized.
/datum/unit_test/overmap_standard_dock/empty_space_shot

/datum/unit_test/overmap_standard_dock/empty_space_shot/Run()
	var/turf/origin = locate(ship.x + hull_width - 1, ship.y + 1, ship.z)
	var/turf/space = get_step(origin, EAST)
	// Beyond arm's reach, so the click is a shot rather than a swing.
	var/turf/untouched = get_step(space, EAST)
	TEST_ASSERT(istype(untouched, /turf/open/space/basic) && !(untouched.flags_1 & INITIALIZED_1), "The target must be untouched vacuum outside the template")
	var/atom/movable/screen/click_catcher/catcher = allocate(/atom/movable/screen/click_catcher)
	var/list/view_size = getviewsize()
	for(var/turf/target as anything in list(untouched))
		var/mob/living/carbon/human/consistent/shooter = allocate(/mob/living/carbon/human/consistent, origin)
		var/obj/item/gun/energy/laser/gun = allocate(/obj/item/gun/energy/laser)
		TEST_ASSERT(shooter.put_in_active_hand(gun), "The shooter must start with the gun in hand")
		var/charge = gun.cell.charge
		var/click_x = target.x - origin.x + round(view_size[1] / 2) + 1
		var/click_y = target.y - origin.y + round(view_size[2] / 2) + 1
		var/list/modifiers = list(LEFT_CLICK = 1, BUTTON = LEFT_CLICK, SCREEN_LOC = "[click_x]:16,[click_y]:16")
		var/mob/old_usr = usr
		usr = shooter
		catcher.Click(null, null, list2params(modifiers))
		usr = old_usr
		TEST_ASSERT(gun.cell.charge < charge, "Clicking [target.type] with a gun must fire it")
		qdel(gun)
		qdel(shooter)

/// A real enclosed cell behind the selected door keeps pressure stable across the opening animations.
/datum/unit_test/overmap_standard_dock/proc/pressurize_endpoint(obj/machinery/door/airlock/overmap_docking/endpoint)
	var/closed = endpoint.close()
	TEST_ASSERT(closed && endpoint.density && !endpoint.operating, "The pressure fixture must close its real endpoint before filling the isolated chamber")
	var/turf/open/floor/doorway = get_turf(endpoint)
	var/inward = REVERSE_DIR(endpoint.dir)
	var/turf/open/floor/inside = get_step(doorway, inward)
	TEST_ASSERT(istype(doorway) && istype(inside) && doorway.air && inside.air, "The pressure fixture needs a real floor on both sides of the chamber boundary")
	for(var/turf/tile as anything in list(get_step(inside, inward), get_step(inside, turn(inward, 90)), get_step(inside, turn(inward, -90))))
		tile.ChangeTurf(/turf/closed/wall)
	var/datum/gas_mixture/room_air = SSair.parse_gas_string(OPENTURF_DEFAULT_ATMOS, /datum/gas_mixture/turf)
	for(var/turf/open/floor/tile as anything in list(doorway, inside))
		tile.copy_air(room_air)
		tile.air_update_turf(TRUE, FALSE)
	qdel(room_air)
	return TRUE

/// A matching hatch preserves the hull's original orientation and joins the aligned wall section.
/datum/unit_test/overmap_standard_dock/preserve_orientation
	/// Item placed on the return berth during the native departure preflight.
	var/obj/item/late_flight_blocker
	/// Whether the bridge was vacuum when the return berth was blocked.
	var/bridge_vacuum_at_preflight
	/// Original bridge coordinates observed from the native first-turf movement signal.
	var/list/bridge_coordinates
	/// Tick when the bridge floor changed back to vacuum.
	var/bridge_retraction_time
	/// Tick when the first native hull turf moved.
	var/first_move_time
	/// Whether the bridge was already vacuum when the first native hull turf moved.
	var/bridge_retracted_at_takeoff

/datum/unit_test/overmap_standard_dock/preserve_orientation/Run()
	TEST_ASSERT_NOTNULL(site, "The real dock fixture must finish setup")
	var/turf/wall_tile = locate(bay.x + 8, bay.y + 3, bay.z)
	var/obj/machinery/door/airlock/overmap_docking/wall/wall = locate() in wall_tile
	TEST_ASSERT_NOTNULL(wall, "The pressure fixture requires the aligned wall section")
	if(!pressurize_endpoint(hatch) || !pressurize_endpoint(wall))
		return
	var/obj/machinery/power/shuttle_engine/engine = allocate(/obj/machinery/power/shuttle_engine, locate(ship.x + 3, ship.y + 8, ship.z))
	engine.anchored = TRUE
	engine.engine_state = initial(engine.engine_state)
	engine.connect_to_shuttle(TRUE, ship)
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The real propulsion fixture must be able to depart")
	TEST_ASSERT(navigation.select_site(site.id), "The registered standard dock must be selectable")
	TEST_ASSERT(navigation.dock(instant = TRUE), "The east-facing hatch should dock without turning. Status: [navigation.status]")
	TEST_ASSERT_EQUAL(ship.dir, NORTH, "The native move must preserve the compatible heading")
	TEST_ASSERT_EQUAL(get_turf(ship), get_turf(bay), "The full-width hull must use the southwest anchor")
	TEST_ASSERT_NOTEQUAL(ship.get_docked(), bay, "The native move must retain its separate arrival berth on the shared anchor tile")
	TEST_ASSERT_EQUAL(get_turf(hatch), locate(bay.x + 6, bay.y + 3, bay.z), "The hatch must reach the east edge aligned with its original row")
	TEST_ASSERT(!isspaceturf(locate(bay.x + 7, bay.y + 3, bay.z)), "Docking must fill the vacuum gap on the hatch's row")
	TEST_ASSERT(isspaceturf(locate(bay.x + 7, bay.y + 4, bay.z)), "The neighboring wall row must remain separate from the ship")
	TEST_ASSERT_EQUAL(navigation.docked, site, "Navigation must retain the selected dock while the ship is attached")
	// Both real doors animate in sequence. Wait for the actual result with a bounded deadline.
	var/deadline = world.time + 5 SECONDS
	UNTIL((!hatch.density && !hatch.operating && !wall.density && !wall.operating) || world.time >= deadline)
	TEST_ASSERT(!hatch.density && !wall.density, "The two endpoints must open after the sealed passage equalizes")
	var/turf/open/floor/bridge = locate(bay.x + 7, bay.y + 3, bay.z)
	TEST_ASSERT(istype(bridge) && bridge.air?.return_pressure() > HAZARD_LOW_PRESSURE, "The open bridge must have a pressurized floor")
	var/turf/middle = locate(ship.x + 2, ship.y + 2, ship.z)
	var/turf/open/floor/plating/unit_test_hull_copy_fault/fault = middle.ChangeTurf(/turf/open/floor/plating/unit_test_hull_copy_fault, middle.baseturfs)
	fault.first_destination = get_turf(navigation.flight_berth)
	fault.fail_after_write = TRUE
	TEST_ASSERT(!navigation.depart(instant = TRUE) && fault.saw_partial_copy, "The folded gangway must survive a mid-copy failure on departure")
	fault.first_destination = null
	deadline = world.time + 5 SECONDS
	UNTIL((!hatch.density && !hatch.operating && !wall.density && !wall.operating) || world.time >= deadline)
	TEST_ASSERT(isfloorturf(bridge) && !hatch.density && !wall.density, "A failed hull copy must restore a usable passage to the station")
	TEST_ASSERT(navigation.docked == site && site.berth_reservation?.ship == navigation, "Keep the original mooring and reservation")
	bridge_coordinates = list(bridge.x, bridge.y, bridge.z)
	RegisterSignal(bridge, COMSIG_TURF_CHANGE, PROC_REF(record_bridge_retraction))
	var/mob/living/carbon/human/consistent/traveller = allocate(/mob/living/carbon/human/consistent, bridge)
	var/obj/item/loose_item = allocate(/obj/item, bridge)
	station_objects += list(traveller, loose_item)
	var/obj/docking_port/stationary/moored_berth = ship.get_docked()
	var/turf/flight_anchor = get_turf(navigation.flight_berth)
	// Pocket Rocket has this non-dense air barrier on the same tile as its docking hatch.
	var/obj/structure/fans/tiny/fan = allocate(/obj/structure/fans/tiny, get_turf(hatch))
	ship.preflight_action = CALLBACK(src, PROC_REF(block_flight_during_preflight), flight_anchor)
	var/departed = navigation.depart(instant = TRUE)
	TEST_ASSERT_NOTNULL(late_flight_blocker, "The obstruction must be added during the real native departure preflight")
	TEST_ASSERT(!departed, "A late obstruction at the flight berth must stop departure")
	TEST_ASSERT_EQUAL(ship.get_docked(), moored_berth, "A failed departure must leave the hull physically docked")
	TEST_ASSERT_EQUAL(navigation.docked, site, "A failed departure must preserve the selected dock")
	TEST_ASSERT_EQUAL(site.berth_reservation?.ship, navigation, "A failed departure must preserve the dock reservation")
	TEST_ASSERT_EQUAL(get_turf(late_flight_blocker), flight_anchor, "The late obstruction must remain untouched")
	TEST_ASSERT(isfloorturf(bridge), "A failed departure must leave a floor under the traveller")
	TEST_ASSERT_NULL(bridge_retraction_time, "A failed departure must not replace the bridge with vacuum")
	TEST_ASSERT_EQUAL(get_turf(traveller), bridge, "A failed departure must leave the traveller on the bridge")
	TEST_ASSERT_EQUAL(get_turf(loose_item), bridge, "A failed departure must leave the item on the bridge")
	QDEL_NULL(late_flight_blocker)
	deadline = world.time + 5 SECONDS
	UNTIL((!hatch.density && !hatch.operating && !wall.density && !wall.operating) || world.time >= deadline)
	TEST_ASSERT(!hatch.density && !hatch.operating && !wall.density && !wall.operating, "A failed departure must reopen the bridge for the crew")
	ship.preflight_action = CALLBACK(src, PROC_REF(block_flight_during_preflight), flight_anchor)
	departed = navigation.depart()
	TEST_ASSERT_NOTNULL(late_flight_blocker, "The animated departure must reach native preflight")
	TEST_ASSERT(!departed, "A late obstruction must also stop the animated departure")
	TEST_ASSERT_NOTNULL(bridge_retraction_time, "The animated departure must fold the bridge before the rejection")
	TEST_ASSERT(bridge_vacuum_at_preflight, "The bridge must already be vacuum when animated departure reaches preflight")
	TEST_ASSERT_EQUAL(ship.get_docked(), moored_berth, "Rejected animated departure must leave the hull physically docked")
	TEST_ASSERT_EQUAL(site.berth_reservation?.ship, navigation, "Rejected animated departure must keep ownership of the dock")
	bridge = TURF_FROM_COORDS_LIST(bridge_coordinates)
	TEST_ASSERT(istype(bridge, /turf/open/floor/plating/overmap_dock_gangway), "Rejected animated departure must restore the bridge on its original tile")
	TEST_ASSERT_EQUAL(get_turf(traveller), bridge, "The restored bridge must still hold the traveller")
	TEST_ASSERT_EQUAL(get_turf(loose_item), bridge, "The restored bridge must still hold the loose item")
	QDEL_NULL(late_flight_blocker)
	deadline = world.time + 5 SECONDS
	UNTIL((!hatch.density && !hatch.operating && !wall.density && !wall.operating) || world.time >= deadline)
	TEST_ASSERT(!hatch.density && !hatch.operating && !wall.density && !wall.operating, "The restored bridge must reopen both doors")
	var/exception/injected = EXCEPTION("Unit test departure preflight")
	ship.preflight_action = CALLBACK(src, PROC_REF(interrupt_preflight), injected)
	var/exception/caught
	try
		navigation.depart(instant = TRUE)
	catch(var/exception/failure)
		caught = failure
	TEST_ASSERT_EQUAL(caught, injected, "The native departure must propagate the original preflight exception")
	TEST_ASSERT(!navigation.berth_operation && !navigation.relocating && !bay.active_berth.retraction_prepared, "An exception before takeoff must release the operation and its passage interlocks")
	TEST_ASSERT_EQUAL(ship.get_docked(), moored_berth, "A failed preflight must preserve the occupied physical berth")
	deadline = world.time + 5 SECONDS
	UNTIL((!hatch.density && !hatch.operating && !wall.density && !wall.operating) || world.time >= deadline)
	TEST_ASSERT(!hatch.density && !wall.density, "The passage must reopen before the next departure")
	bridge_retraction_time = null
	var/obj/item/wrench/hatch_item = allocate(/obj/item/wrench, get_turf(hatch))
	var/turf/first_hull_turf = get_turf(ship)
	RegisterSignal(first_hull_turf, COMSIG_TURF_ON_SHUTTLE_MOVE, PROC_REF(check_bridge_at_takeoff))
	INVOKE_ASYNC(navigation, TYPE_PROC_REF(/datum/overmap/navigation/space, depart))
	// Allow for the normal twenty-second mooring manoeuvre, then observe the actual construction effect.
	deadline = world.time + 30 SECONDS
	UNTIL((locate(/obj/effect/constructing_effect/overmap_gangway) in bridge) || world.time >= deadline)
	TEST_ASSERT((locate(/obj/effect/constructing_effect/overmap_gangway) in bridge), "Normal departure must show the bridge retraction effect")
	TEST_ASSERT(isfloorturf(bridge), "The bridge floor must remain while its retraction effect is playing")
	TEST_ASSERT(hatch.density && wall.density, "The endpoints must close before the bridge retraction effect")
	TEST_ASSERT_EQUAL(ship.get_docked(), moored_berth, "The hull must remain docked during the retraction effect")
	deadline = world.time + 8 SECONDS
	UNTIL(!navigation.docked || world.time >= deadline)
	UnregisterSignal(first_hull_turf, COMSIG_TURF_ON_SHUTTLE_MOVE)
	UnregisterSignal(bridge, COMSIG_TURF_CHANGE)
	TEST_ASSERT_NULL(navigation.docked, "An occupied hatch and bridge must not prevent the animated departure")
	TEST_ASSERT_NOTNULL(bridge_retraction_time, "The bridge floor must emit its change to vacuum")
	TEST_ASSERT_NOTNULL(first_move_time, "The first hull turf must emit its native movement signal")
	TEST_ASSERT(bridge_retracted_at_takeoff, "The bridge must already be vacuum when the first hull turf moves")
	TEST_ASSERT(first_move_time - bridge_retraction_time >= 1 SECONDS, "The hull must wait at least one second after the bridge becomes vacuum")
	TEST_ASSERT_EQUAL(ship.get_docked(), navigation.flight_berth, "Departure must physically return the hull to its flight berth")
	var/turf/restored_vacuum = locate(bay.x + 7, bay.y + 3, bay.z)
	TEST_ASSERT(isspaceturf(restored_vacuum), "Departure must retract the bridge and restore vacuum")
	TEST_ASSERT_EQUAL(get_turf(traveller), restored_vacuum, "The traveller must remain in place when the bridge becomes vacuum")
	TEST_ASSERT_EQUAL(get_turf(loose_item), restored_vacuum, "The loose item must remain in place when the bridge becomes vacuum")
	TEST_ASSERT(hatch.density && wall.density, "Both endpoints must be closed after departure")
	TEST_ASSERT_EQUAL(get_turf(hatch_item), get_turf(hatch), "The hatch item must relocate with the hull")
	TEST_ASSERT_EQUAL(get_turf(fan), get_turf(hatch), "The installed fan must remain on the hatch tile when the hull departs")

/datum/unit_test/overmap_standard_dock/preserve_orientation/proc/interrupt_preflight(exception/failure)
	throw failure

/** Obstruct the return berth after native docking has begun its departure preflight. */
/datum/unit_test/overmap_standard_dock/preserve_orientation/proc/block_flight_during_preflight(turf/flight_anchor)
	bridge_vacuum_at_preflight = isspaceturf(TURF_FROM_COORDS_LIST(bridge_coordinates))
	late_flight_blocker = allocate(/obj/item, flight_anchor)
	station_objects += late_flight_blocker

/datum/unit_test/overmap_standard_dock/preserve_orientation/proc/check_bridge_at_takeoff(turf/source)
	SIGNAL_HANDLER
	if(!isnull(first_move_time))
		return
	first_move_time = world.time
	bridge_retracted_at_takeoff = isspaceturf(TURF_FROM_COORDS_LIST(bridge_coordinates))

/datum/unit_test/overmap_standard_dock/preserve_orientation/proc/record_bridge_retraction(turf/source, new_turf_type)
	SIGNAL_HANDLER
	if(isnull(bridge_retraction_time) && ispath(new_turf_type, /turf/open/space))
		bridge_retraction_time = world.time

/// An opposite-side hatch requires a half-turn before moving the hull and building its passage.
/datum/unit_test/overmap_standard_dock/reverse_orientation
	hatch_direction = WEST
	hatch_y = 4

/datum/unit_test/overmap_standard_dock/reverse_orientation/Run()
	TEST_ASSERT_NOTNULL(site, "The real dock fixture must finish setup")
	TEST_ASSERT(navigation.select_site(site.id), "The registered standard dock must be selectable")
	TEST_ASSERT(navigation.dock(instant = TRUE), "A west-facing hatch should dock after a half-turn. Status: [navigation.status]")
	TEST_ASSERT_EQUAL(ship.dir, SOUTH, "The native move must turn the opposite-side hatch toward the wall")
	TEST_ASSERT_EQUAL(get_turf(ship), locate(bay.x + 6, bay.y + 14, bay.z), "After a half-turn the original southwest anchor must land at the northeast corner")
	TEST_ASSERT_EQUAL(get_turf(hatch), locate(bay.x + 6, bay.y + 10, bay.z), "The rotated hatch must line up with row ten of the dock")
	TEST_ASSERT(!isspaceturf(locate(bay.x + 7, bay.y + 10, bay.z)), "Docking must fill the gap at the rotated hatch")
	TEST_ASSERT(isspaceturf(locate(bay.x + 7, bay.y + 4, bay.z)), "The original row cannot receive the rotated passage")

/// Count real hull projections while keeping the planet's occupancy checks.
/obj/docking_port/stationary/overmap_berth/standard/planet_pad/unit_test
	/// Full footprint checks requested by the fitter.
	var/projections = 0

/obj/docking_port/stationary/overmap_berth/standard/planet_pad/unit_test/project_hull(obj/docking_port/mobile/overmap_ship/ship, turf/anchor, facing, list/source, list/clearance)
	projections++
	return ..()

/// A clear pad needs one projection. Obstructions must preserve the order of tied anchors and headings.
/datum/unit_test/overmap_standard_dock/planet_pad_selection/Run()
	TEST_ASSERT_NOTNULL(site, "The real dock fixture must finish setup")
	var/turf/first_anchor = get_turf(bay)
	qdel(bay, force = TRUE)
	var/obj/docking_port/stationary/overmap_berth/standard/planet_pad/unit_test/pad = allocate(__IMPLIED_TYPE__, get_step(first_anchor, SOUTH))
	bay = pad
	site.berth = pad
	pad.width = hull_width + 1
	pad.height = hull_length + 2
	var/obj/docking_port/stationary/overmap_site/standard/berth = pad.prepare_berth(ship)
	TEST_ASSERT_EQUAL(get_turf(berth), first_anchor, "The western anchor must win the tie between equally centered positions")
	TEST_ASSERT_EQUAL(pad.projections, 1, "An empty pad must only project the closest hull")
	pad.clear_berth()

	var/obj/structure/girder/blocker = allocate(/obj/structure/girder, first_anchor)
	station_objects += blocker
	berth = pad.prepare_berth(ship)
	TEST_ASSERT_EQUAL(get_turf(berth), get_step(first_anchor, EAST), "A new obstruction must force the other equally close anchor")
	TEST_ASSERT_EQUAL(berth.dir, ship.dir, "A clear position in the incoming heading must take priority")
	pad.clear_berth()

	// With no room to shift, only a half-turn puts the hull's cutout over the girder.
	pad.width = hull_width
	pad.height = hull_length
	blocker.forceMove(locate(pad.x + hull_width - 3, pad.y, pad.z))
	berth = pad.prepare_berth(ship)
	TEST_ASSERT_NOTNULL(berth, "A rotated cutout must be free to straddle the obstruction")
	TEST_ASSERT_EQUAL(berth.dir, SOUTH, "The incoming footprint is obstructed and its reverse is clear")
	pad.clear_berth()
	blocker.forceMove(first_anchor)
	TEST_ASSERT_NULL(pad.prepare_berth(ship), "A girder under every possible heading must prevent a landing")

/// A blocker outside the landing footprint must prevent arrival when it occupies the only possible passage.
/datum/unit_test/overmap_standard_dock/blocked_passage/Run()
	TEST_ASSERT_NOTNULL(site, "The real dock fixture must finish setup")
	var/turf/departure = get_turf(ship)
	var/turf/gap = locate(bay.x + 7, bay.y + 3, bay.z)
	var/obj/structure/girder/blocker = allocate(/obj/structure/girder, gap)
	station_objects += blocker
	TEST_ASSERT(navigation.select_site(site.id), "The dock remains selectable before the pilot attempts docking")
	TEST_ASSERT(!navigation.dock(instant = TRUE), "An obstructed gap must prevent docking even when the hull footprint is clear")
	TEST_ASSERT(findtext(navigation.status, "полоса трапа перекрыта"), "The helm must identify the blocked gangway: [navigation.status]")
	TEST_ASSERT_EQUAL(get_turf(ship), departure, "The ship must remain at its departure point when the bridge is blocked")
	TEST_ASSERT_EQUAL(get_turf(blocker), gap, "A failed approach must leave the obstruction intact")
	TEST_ASSERT(isspaceturf(gap), "The failed approach must leave the gap as vacuum")
	TEST_ASSERT_NULL(site.berth_reservation, "The aborted approach must release the site's reservation")

/// A ready ship must get a dock-side reason when its only aligned wall section is missing or reversed.
/datum/unit_test/overmap_standard_dock/damaged_wall/Run()
	TEST_ASSERT_NOTNULL(site, "The real dock fixture must finish setup")
	var/turf/wall_tile = locate(bay.x + 8, bay.y + 3, bay.z)
	var/obj/machinery/door/airlock/overmap_docking/wall/wall = locate() in wall_tile
	TEST_ASSERT_NOTNULL(wall, "The aligned wall should be present before damage")
	TEST_ASSERT(navigation.select_site(site.id), "The registered berth should remain selectable")

	wall.setDir(EAST)
	TEST_ASSERT(!navigation.dock(instant = TRUE), "A reversed wall cannot connect")
	TEST_ASSERT(findtext(navigation.status, "секция стыковочной стены развёрнута"), "The helm must identify the reversed wall section: [navigation.status]")

	wall.setDir(WEST)
	var/obj/structure/girder/corridor_blocker = allocate(/obj/structure/girder, get_step(wall, EAST))
	station_objects += corridor_blocker
	TEST_ASSERT(!navigation.dock(instant = TRUE), "A blocked dock corridor cannot connect")
	TEST_ASSERT(findtext(navigation.status, "коридор за секцией стыковочной стены перекрыт"), "The helm must identify the blocked dock corridor: [navigation.status]")
	qdel(corridor_blocker)

	qdel(wall)
	TEST_ASSERT(!navigation.dock(instant = TRUE), "A missing wall cannot connect")
	TEST_ASSERT(findtext(navigation.status, "нет секции стыковочной стены"), "The helm must identify the missing wall section: [navigation.status]")
	TEST_ASSERT_NULL(bay.active_berth, "A failed approach must release the physical berth")
	TEST_ASSERT_NULL(site.berth_reservation, "A failed approach must release the overmap site")

/// Record the balloon request without requiring a connected DreamSeeker client.
/obj/machinery/door/airlock/overmap_docking/ship/unit_test_feedback
	/// Most recent personal alert.
	var/personal_problem
	/// Recipient of the personal alert.
	var/datum/weakref/problem_viewer_ref
	/// Most recent alert for nearby viewers.
	var/local_problem

/obj/machinery/door/airlock/overmap_docking/ship/unit_test_feedback/balloon_alert(mob/viewer, text)
	problem_viewer_ref = WEAKREF(viewer)
	personal_problem = text

/obj/machinery/door/airlock/overmap_docking/ship/unit_test_feedback/balloon_alert_to_viewers(message, self_message, vision_distance, list/ignored_mobs)
	local_problem = message

/// Show the failure above the actual hatch for a manual attempt and for a failed arrival opening.
/datum/unit_test/overmap_standard_dock/hatch_feedback/Run()
	var/turf/hatch_tile = get_turf(hatch)
	qdel(hatch)
	var/obj/machinery/door/airlock/overmap_docking/ship/unit_test_feedback/test_hatch = allocate(/obj/machinery/door/airlock/overmap_docking/ship/unit_test_feedback, hatch_tile)
	hatch = test_hatch
	test_hatch.setDir(hatch_direction)
	var/mob/living/carbon/human/user = allocate(/mob/living/carbon/human/consistent, get_step(test_hatch, WEST))
	TEST_ASSERT(test_hatch.try_to_activate_door(user), "The manual interaction must attempt to open the hatch")
	TEST_ASSERT_EQUAL(test_hatch.problem_viewer_ref?.resolve(), user, "The manual failure alert must go to the player using the hatch")
	TEST_ASSERT(findtext(test_hatch.personal_problem, "трап не подключён"), "The manual alert must explain the missing connection")
	TEST_ASSERT_NULL(test_hatch.local_problem, "Manual feedback must not alert nearby viewers")

	var/turf/wall_tile = locate(bay.x + 8, bay.y + hatch_y, bay.z)
	var/obj/machinery/door/airlock/overmap_docking/wall/wall = locate() in wall_tile
	TEST_ASSERT_NOTNULL(wall, "The aligned wall should have a door")
	var/area/dock_area = get_area(wall)
	dock_area.requires_power = TRUE
	dock_area.power_environ = FALSE
	dock_area.power_change()
	TEST_ASSERT(!wall.hasPower(), "The wall must lose power before arrival")
	TEST_ASSERT(navigation.select_site(site.id) && navigation.dock(instant = TRUE), "The physical docking must succeed while the unpowered door remains shut")
	TEST_ASSERT(test_hatch.density && wall.density, "The unpowered passage must stay closed")
	TEST_ASSERT(findtext(test_hatch.local_problem, "секция стыковочной стены обесточена"), "People near the hatch must see the automatic opening failure")

/// A passage blocked during the yielding native preflight must still stop the hull before movement.
/datum/unit_test/overmap_standard_dock/late_blocked_passage
	/// The obstruction built during native preflight, if that step was reached.
	var/obj/structure/girder/late_blocker

/datum/unit_test/overmap_standard_dock/late_blocked_passage/Run()
	TEST_ASSERT_NOTNULL(site, "The real dock fixture must finish setup")
	var/turf/departure = get_turf(ship)
	var/turf/gap = locate(bay.x + 7, bay.y + 3, bay.z)
	TEST_ASSERT(navigation.select_site(site.id), "The registered standard dock must be selectable")
	ship.preflight_action = CALLBACK(src, PROC_REF(block_passage), gap)
	var/arrived = navigation.dock(instant = TRUE)
	TEST_ASSERT_NOTNULL(late_blocker, "The real native preflight must run before the passage is blocked")
	TEST_ASSERT(!arrived, "The final check must reject the newly obstructed passage")
	TEST_ASSERT(findtext(navigation.status, "полоса трапа перекрыта"), "Native preflight must report the changed passage: [navigation.status]")
	TEST_ASSERT_EQUAL(get_turf(ship), departure, "Rejection during preflight must leave the hull at departure")
	TEST_ASSERT_EQUAL(get_turf(late_blocker), gap, "The last-minute obstruction must remain in place")
	TEST_ASSERT(isspaceturf(gap), "The obstructed gap must remain vacuum")
	TEST_ASSERT_NULL(site.berth_reservation, "Rejection during preflight must release the site's reservation")

/datum/unit_test/overmap_standard_dock/late_blocked_passage/proc/block_passage(turf/gap)
	late_blocker = allocate(/obj/structure/girder, gap)
	station_objects += late_blocker

/// A real registered station berth requires a pilot clearance before accepting the hull.
/datum/unit_test/overmap_standard_dock/station_clearance
	standalone_fixture_berth = TRUE
	/// Original sector restored after exercising the station console.
	var/datum/overmap/sector/space/home/original_home
	/// The private fixture deck temporarily counts as part of the station.
	var/datum/space_level/traffic_level
	/// Previous value of the cached station trait.
	var/previous_station_cache
	/// Foreign berth owned by the fixture, even if an assertion fails.
	var/obj/docking_port/stationary/overmap_berth/standard_s/remote_berth
	/// Second local slot selectable by the dispatcher.
	var/obj/docking_port/stationary/overmap_berth/standard_m/alternate_berth

/datum/unit_test/overmap_standard_dock/station_clearance/Destroy()
	if(alternate_berth)
		qdel(alternate_berth, force = TRUE)
		alternate_berth = null
	if(remote_berth)
		qdel(remote_berth, force = TRUE)
		remote_berth = null
	if(traffic_level)
		SSovermap.replace_test_sector("epsilon_eridani", original_home)
		traffic_level.traits -= ZTRAIT_STATION
		GLOB.station_levels_cache[traffic_level.z_value] = previous_station_cache
		traffic_level = null
	return ..()

/datum/unit_test/overmap_standard_dock/station_clearance/Run()
	TEST_ASSERT_NOTNULL(site, "The clearance test needs a real berth")
	var/datum/overmap/sector/space/home/home = allocate(/datum/overmap/sector/space/home)
	home.ready = TRUE
	original_home = SSovermap.replace_test_sector(home.id, home)
	traffic_level = SSmapping.get_level(bay.z)
	GLOB.station_levels_cache.len = max(length(GLOB.station_levels_cache), bay.z)
	previous_station_cache = GLOB.station_levels_cache[bay.z]
	traffic_level.traits[ZTRAIT_STATION] = TRUE
	GLOB.station_levels_cache[bay.z] = null
	navigation.sites -= site.id
	navigation.sector.unregister(navigation)
	TEST_ASSERT(home.register(ship.shuttle_id, navigation), "The hull must be a member of the station sector")
	home.sites[site.id] = site
	home.register_docking_berth(site, "traffic:station", "Test station")
	var/target_id = site.docking_target.id
	alternate_berth = allocate(/obj/docking_port/stationary/overmap_berth/standard_m, locate(16, 4, bay.z))
	var/datum/overmap/site/space/alternate_site = allocate(/datum/overmap/site/space)
	alternate_site.id = "unit_test_alternate_berth"
	alternate_site.name = "Alternate M berth"
	alternate_site.physical_docking = TRUE
	alternate_site.berth = alternate_berth
	home.sites[alternate_site.id] = alternate_site
	home.register_docking_berth(alternate_site, target_id, "Test station")
	TEST_ASSERT(navigation.select_site(target_id), "The registered berth must be selectable")
	var/turf/flight_position = get_turf(ship)
	TEST_ASSERT(!navigation.dock(instant = TRUE), "Station docking must refuse an uncleared pilot even with the approach timer skipped")
	TEST_ASSERT_EQUAL(get_turf(ship), flight_position, "An uncleared request must leave the hull on its flight level")
	TEST_ASSERT_NULL(site.berth_reservation, "An uncleared pilot must not reserve the berth")
	var/obj/machinery/computer/overmap_navigation/helm = allocate(/obj/machinery/computer/overmap_navigation, flight_position)
	helm.vessel = ship
	var/turf/corridor = locate(bay.x + 9, bay.y + 3, bay.z)
	var/turf/traffic_floor = get_step(corridor, EAST)
	traffic_floor = traffic_floor.ChangeTurf(/turf/open/floor/plating)
	traffic_floor.change_area(get_area(traffic_floor), get_area(corridor))
	var/obj/machinery/computer/overmap_station_traffic/traffic = allocate(/obj/machinery/computer/overmap_station_traffic, traffic_floor)
	monitor_dispatch(traffic)
	var/mob/living/carbon/human/consistent/operator = allocate(/mob/living/carbon/human/consistent, corridor)
	TEST_ASSERT(!helm.navigation_command("request_station_dock", site.id), "A stale pilot command must reject a private berth ID")
	TEST_ASSERT(helm.navigation_command("request_station_dock", target_id), "The pilot must be able to request the selected station")
	TEST_ASSERT_EQUAL(dispatch_announcements, 1, "The crew station's dispatcher must announce its incoming request")
	TEST_ASSERT(!helm.navigation_command("request_station_dock", target_id), "A duplicate request must not replace a pending request")
	var/datum/overmap/docking_request/request = navigation.get_station_docking_request()
	TEST_ASSERT_NOTNULL(request, "The station must see the request from the pilot")
	TEST_ASSERT_NULL(site.berth_reservation, "A pending request must not reserve the berth")
	var/stale_token = request.token
	TEST_ASSERT(!traffic.respond_to_request(operator, ship.shuttle_id, stale_token, TRUE, site.id), "An operator without command access must not approve a request")
	var/obj/item/card/id/advanced/command_card = allocate(/obj/item/card/id/advanced)
	command_card.set_access(list(ACCESS_COMMAND), FORCE_ADD_ALL)
	TEST_ASSERT(operator.put_in_active_hand(command_card), "The operator must be able to present a command card")
	TEST_ASSERT(traffic.allowed(operator), "The presented ID must grant command access")
	TEST_ASSERT(traffic.can_interact(operator), "The adjacent operator must be able to use the computer")
	TEST_ASSERT(traffic.can_operate(operator), "The powered station computer must accept the operator")
	TEST_ASSERT_EQUAL(traffic.traffic_sector(), home, "The command computer must resolve the live station sector")
	TEST_ASSERT(request.is_current(), "The request must belong to the active ship and selected station")
	var/list/traffic_data = traffic.ui_data(operator)
	var/list/requests = traffic_data["requests"]
	TEST_ASSERT_EQUAL(length(requests), 1, "The command console must display the pending request")
	var/list/pending = requests[1]
	var/list/compatible = pending["compatible_docks"]
	TEST_ASSERT(length(compatible) == 2 && (site.id in compatible) && (alternate_site.id in compatible), "A small ship must be offered both local compatible berths")
	TEST_ASSERT_NULL(pending["dock_id"], "The pilot request must arrive without a selected dock")
	TEST_ASSERT(traffic.respond_to_request(operator, ship.shuttle_id, stale_token, FALSE), "The dispatcher must be able to deny a pending request")

	// A different fixed installation can register a berth in the same sector.
	remote_berth = allocate(/obj/docking_port/stationary/overmap_berth/standard_s, locate(15, 19, flight_position.z))
	var/datum/overmap/site/space/remote_site = allocate(/datum/overmap/site/space)
	remote_site.id = "unit_test_remote_berth"
	remote_site.name = "Remote installation"
	remote_site.physical_docking = TRUE
	remote_site.berth = remote_berth
	home.sites[remote_site.id] = remote_site
	home.register_docking_berth(remote_site, "traffic:remote", "Remote installation")
	var/remote_target_id = remote_site.docking_target.id
	TEST_ASSERT(!is_station_level(remote_berth.z), "The foreign berth must be outside the station levels")
	TEST_ASSERT(navigation.select_site(remote_target_id), "The pilot must be able to select a berth at the other installation")
	var/announcements_before_remote = dispatch_announcements
	TEST_ASSERT(helm.navigation_command("request_station_dock", remote_target_id), "The pilot must be able to request the foreign berth")
	TEST_ASSERT_EQUAL(dispatch_announcements, announcements_before_remote, "The crew station must stay silent for a request addressed to a different receiver")
	var/datum/overmap/docking_request/remote_request = navigation.get_station_docking_request()
	TEST_ASSERT(remote_request?.is_current(), "The foreign request must be valid even though this console cannot manage it")
	var/list/local_data = traffic.ui_data(operator)
	var/foreign_denied = traffic.respond_to_request(operator, ship.shuttle_id, remote_request.token, FALSE)
	TEST_ASSERT(!foreign_denied, "The station console must not be able to deny the other installation's request")
	TEST_ASSERT_EQUAL(length(local_data["docks"]), 2, "The station console must only list its own berths")
	TEST_ASSERT_EQUAL(length(local_data["requests"]), 0, "The station console must hide the other installation's request")
	TEST_ASSERT(helm.navigation_command("cancel_station_dock", remote_target_id), "The pilot must still be able to cancel the foreign request")
	TEST_ASSERT(navigation.select_site(target_id), "The pilot must be able to target the station again")
	TEST_ASSERT(helm.navigation_command("request_station_dock", target_id), "The pilot can send a new request after denial")
	request = navigation.get_station_docking_request()
	TEST_ASSERT(!traffic.respond_to_request(operator, ship.shuttle_id, stale_token, TRUE, site.id), "A stale dispatcher action must not approve a replacement")
	TEST_ASSERT(!traffic.respond_to_request(operator, ship.shuttle_id, request.token, TRUE, remote_site.id), "The station console must reject a berth from another installation")
	TEST_ASSERT(traffic.respond_to_request(operator, ship.shuttle_id, request.token, TRUE, alternate_site.id), "The dispatcher must be able to assign either compatible berth")
	TEST_ASSERT_EQUAL(navigation.selected_docking_site(), alternate_site, "The assigned M berth must resolve as the pilot's docking site")
	TEST_ASSERT_NULL(site.berth_reservation, "The other berth must stay free")
	TEST_ASSERT(helm.navigation_command("cancel_station_dock", target_id), "The pilot must be able to release the alternate assignment")
	TEST_ASSERT_NULL(alternate_site.berth_reservation, "Cancellation must release the exact assigned berth")
	TEST_ASSERT(helm.navigation_command("request_station_dock", target_id), "The pilot must be able to request again after releasing the assignment")
	request = navigation.get_station_docking_request()
	TEST_ASSERT(traffic.respond_to_request(operator, ship.shuttle_id, request.token, TRUE, site.id), "The dispatcher must be able to assign the S berth to the new request")
	TEST_ASSERT_EQUAL(site.berth_reservation?.ship, navigation, "Approval must reserve the selected berth for that ship")
	ship.preflight_action = CALLBACK(site.docking_target.docking_service, TYPE_PROC_REF(/datum/overmap/docking_service, respond), ship.shuttle_id, request.token, FALSE)
	TEST_ASSERT(!navigation.dock(instant = TRUE), "Revocation during native preflight must cancel the physical approach")
	TEST_ASSERT_EQUAL(get_turf(ship), flight_position, "A revoked ship must remain on its flight level")
	TEST_ASSERT_NULL(site.berth_reservation, "Revocation must release the reservation")
	TEST_ASSERT(helm.navigation_command("request_station_dock", target_id), "The pilot can request again after revocation")
	request = navigation.get_station_docking_request()
	TEST_ASSERT(traffic.respond_to_request(operator, ship.shuttle_id, request.token, TRUE, site.id), "The dispatcher must be able to issue a fresh grant")
	TEST_ASSERT(helm.navigation_command("dock", target_id), "The pilot must be able to begin the timed approach")
	var/cancel_deadline = world.time + 5 SECONDS
	UNTIL(!isnull(navigation.berth_operation?.started) || world.time >= cancel_deadline)
	TEST_ASSERT(!isnull(navigation.berth_operation?.started), "The pilot must be in the timed approach before cancelling")
	TEST_ASSERT(helm.navigation_command("cancel_station_dock", target_id), "The pilot must be able to relinquish clearance during the approach")
	UNTIL(!navigation.preparing || world.time >= cancel_deadline)
	TEST_ASSERT(!navigation.preparing && !navigation.docked, "The cancelled approach must stop without waiting out the approach timer")
	TEST_ASSERT_NULL(site.berth_reservation, "Pilot cancellation must release the reservation")
	TEST_ASSERT(helm.navigation_command("request_station_dock", target_id), "The pilot can request again after cancelling")
	request = navigation.get_station_docking_request()
	TEST_ASSERT(traffic.respond_to_request(operator, ship.shuttle_id, request.token, TRUE, site.id), "The dispatcher must be able to grant clearance after the pilot cancels")
	var/datum/overmap/berth_reservation/approval = site.berth_reservation
	TEST_ASSERT(approval && approval.holder == request, "The dispatcher must initially own the exact physical berth claim.")
	TEST_ASSERT(helm.navigation_command("dock", target_id), "The pilot must be able to start the approved maneuver")
	var/deadline = world.time + 30 SECONDS
	UNTIL(navigation.docked == site || world.time >= deadline)
	TEST_ASSERT_EQUAL(navigation.docked, site, "The approved pilot command must complete the native docking maneuver")
	TEST_ASSERT_EQUAL(get_turf(ship), get_turf(bay), "The ship must physically arrive at the requested berth")
	TEST_ASSERT_NULL(navigation.get_station_docking_request(), "Successful docking must consume the clearance")
	TEST_ASSERT_EQUAL(site.berth_reservation?.ship, navigation, "Physical occupancy must keep the berth reserved")
	TEST_ASSERT(site.berth_reservation == approval && approval.holder == navigation && approval.phase == "occupied", "Physical commit must transfer the original claim to the moored ship.")
	TEST_ASSERT(!approval.release(request) && site.berth_reservation == approval, "A late cleanup by the former dispatcher must leave the mooring intact.")

/// Losing an assigned helm mid-approach must also retire the temporary port fitted to that hull.
/datum/unit_test/overmap_standard_dock/deleted_approach_fit
	standalone_fixture_berth = TRUE
	var/finished = FALSE
	var/arrived = FALSE

/datum/unit_test/overmap_standard_dock/deleted_approach_fit/proc/approach()
	arrived = navigation.dock()
	finished = TRUE

/datum/unit_test/overmap_standard_dock/deleted_approach_fit/Run()
	var/datum/overmap/sector/space/chart = navigation.sector
	var/area/space/overmap_flight/exterior = navigation.exterior
	var/target_id = "traffic:lost_approach"
	TEST_ASSERT(chart.register_docking_berth(site, target_id, "Test station"), "The fixture must publish a standard berth")
	TEST_ASSERT(navigation.select_site(target_id) && navigation.request_station_docking(target_id), "The pilot must request a real assigned berth")
	var/datum/overmap/docking_request/request = navigation.get_station_docking_request()
	var/datum/overmap/docking_service/service = site.docking_target.docking_service
	TEST_ASSERT(service.respond(ship.shuttle_id, request.token, TRUE, site.id), "The dispatcher must reserve the exact slot for this pilot")
	var/datum/overmap/berth_reservation/claim = site.berth_reservation
	INVOKE_ASYNC(src, PROC_REF(approach))
	var/deadline = world.time + 5 SECONDS
	UNTIL(bay.active_berth || finished || world.time >= deadline)
	var/obj/docking_port/stationary/overmap_site/standard/fit = bay.active_berth
	TEST_ASSERT(fit && fit.ship == ship && claim.holder == request, "The assigned port must have been fitted before physical takeoff")
	QDEL_NULL(navigation)
	TEST_ASSERT(QDELETED(fit) && !bay.active_berth && QDELETED(request) && QDELETED(claim) && !site.berth_reservation, "Removing the assigned navigator must free both the temporary port and the reservation")
	var/datum/overmap/ship/entity = ship.get_overmap_ship()
	entity.navigation = allocate(/datum/overmap/navigation/space, ship)
	navigation = entity.navigation
	navigation.exterior = exterior
	navigation.preparing = FALSE
	TEST_ASSERT(chart.register(ship.shuttle_id, navigation) && navigation.select_site(target_id), "The replacement helm must join the same chart")
	TEST_ASSERT(navigation.request_station_docking(target_id), "A new request must reach the same dispatcher")
	request = navigation.get_station_docking_request()
	TEST_ASSERT(service.respond(ship.shuttle_id, request.token, TRUE, site.id), "The slot must accept a new clearance")
	TEST_ASSERT(navigation.dock(instant = TRUE), "The replacement must physically dock at the same slot")
	UNTIL(finished || world.time >= deadline)
	TEST_ASSERT(finished && !arrived && bay.active_berth && ship.get_docked() == bay.active_berth && site.berth_reservation?.phase == "occupied", "The old approach must leave the new port and its occupant intact")

/// A hostile approach to a fixed chart contact must claim exactly one real berth and use its native gangway.
/datum/unit_test/overmap_standard_dock/fixed_site_boarding
	standalone_fixture_berth = TRUE

/datum/unit_test/overmap_standard_dock/fixed_site_boarding/Run()
	var/datum/overmap/sector/space/home = navigation.sector
	home.register_docking_berth(site, "traffic:unit_test", "Test installation")
	var/target_id = site.docking_target.id
	TEST_ASSERT(navigation.select_site(target_id), "Select the public installation on the helm chart")
	var/obj/machinery/computer/overmap_navigation/helm = allocate(/obj/machinery/computer/overmap_navigation, get_turf(ship))
	helm.vessel = ship
	var/turf/origin = get_turf(ship)
	var/obj/machinery/power/shuttle_engine/engine = allocate(/obj/machinery/power/shuttle_engine, locate(ship.x + 3, ship.y + 8, ship.z))
	engine.anchored = TRUE
	engine.engine_state = initial(engine.engine_state)
	engine.connect_to_shuttle(TRUE, ship)
	TEST_ASSERT(navigation.set_engines_running(TRUE), "Start the boarding ship's engine before it takes the berth")
	TEST_ASSERT(!helm.navigation_command("board_site", site.id), "A private berth ID must never authorize boarding")
	navigation.sector.place_ship(navigation, site.sector_x + 2000, navigation.motion.sector_y, navigation.motion.heading)
	TEST_ASSERT(!helm.navigation_command("board_site", target_id), "Boarding cannot bring a distant ship to the installation")
	navigation.sector.place_ship(navigation, site.sector_x, navigation.motion.sector_y, navigation.motion.heading)
	TEST_ASSERT(helm.navigation_command("board_site", target_id), "Start a boarding countdown on the selected installation")
	TEST_ASSERT_EQUAL(site.berth_reservation?.ship, navigation, "Traffic must see the claimed berth during the countdown")
	TEST_ASSERT(!helm.navigation_command("request_station_dock", target_id), "An active capture cannot acquire a second clearance")
	TEST_ASSERT(!helm.navigation_command("dock", target_id), "Ordinary docking cannot skip the hostile countdown")
	TEST_ASSERT(helm.navigation_command("cancel_boarding"), "The pilot can cancel before the native approach")
	TEST_ASSERT_NULL(site.berth_reservation, "Cancellation must release the traffic reservation")
	TEST_ASSERT_EQUAL(get_turf(ship), origin, "Cancellation must leave the hull at its original berth")

	TEST_ASSERT(helm.navigation_command("board_site", target_id), "Retry after releasing the reservation")
	var/deadline = navigation.boarding_attempt.end_time + 15 SECONDS
	UNTIL(!navigation.boarding_attempt || world.time >= deadline)
	TEST_ASSERT_EQUAL(navigation.docked, site, "The capture must moor at the physical berth without dispatch clearance: [navigation.status]")
	TEST_ASSERT_EQUAL(ship.get_docked(), bay.active_berth, "The native hull must arrive at the technical berth")
	TEST_ASSERT_EQUAL(length(bay.active_berth?.gangways), 1, "A real gangway must connect the two maps")
	TEST_ASSERT_EQUAL(site.berth_reservation?.ship, navigation, "The occupied berth remains reserved until the hull leaves")
	// Docking starts the gangway's airlock cycle asynchronously; retraction needs that same interlock.
	var/datum/overmap/dock_gangway/gangway = bay.active_berth.gangways[1]
	UNTIL(!gangway.busy || world.time >= deadline)
	TEST_ASSERT(!gangway.busy, "The arrival airlock cycle must finish before the bridge can retract")
	TEST_ASSERT(navigation.depart(), "Release the captured berth via the pilot's timed departure: [navigation.status]")
	TEST_ASSERT_EQUAL(get_turf(ship), origin, "Undocking must restore the original physical hull position")
	TEST_ASSERT_NULL(site.berth_reservation, "Regular traffic can use the berth after departure")

/// A public dock answers after a delay and preserves one reservation at a time.
/datum/unit_test/overmap_standard_dock/automatic_clearance
	standalone_fixture_berth = TRUE
	/// Second pilot's mobile port, kept apart from the main fixture's hull.
	var/obj/docking_port/mobile/overmap_ship/unit_test_docking/second_ship
	/// The second pilot's real sector navigation.
	var/datum/overmap/navigation/space/second_navigation
	/// Larger free slot in the same endpoint, used only for the assignment tests.
	var/obj/docking_port/stationary/overmap_berth/standard_m/medium_bay

/datum/unit_test/overmap_standard_dock/automatic_clearance/Destroy()
	if(medium_bay)
		qdel(medium_bay, force = TRUE)
		medium_bay = null
	QDEL_NULL(second_navigation)
	if(second_ship)
		qdel(second_ship, force = TRUE)
		second_ship = null
	return ..()

/datum/unit_test/overmap_standard_dock/automatic_clearance/Run()
	var/datum/overmap/sector/space/home/home = allocate(/datum/overmap/sector/space/home)
	navigation.sites -= site.id
	navigation.sector.unregister(navigation)
	TEST_ASSERT(home.register(ship.shuttle_id, navigation), "The first pilot must join the station sector")
	home.sites[site.id] = site
	bay.auto_approve_docking = TRUE
	medium_bay = allocate(/obj/docking_port/stationary/overmap_berth/standard_m, locate(16, 4, bay.z))
	medium_bay.auto_approve_docking = TRUE
	var/datum/overmap/site/space/medium_site = allocate(/datum/overmap/site/space)
	medium_site.id = "unit_test_public_medium_berth"
	medium_site.name = "Public M berth"
	medium_site.physical_docking = TRUE
	medium_site.berth = medium_bay
	home.sites[medium_site.id] = medium_site
	var/target_id = "traffic:public_fixture"
	// Register M first to test that an available S is preferred regardless of registration order.
	home.register_docking_berth(medium_site, target_id, "Test trading post")
	home.register_docking_berth(site, target_id, "Test trading post")

	var/turf/second_origin = locate(12, 4, ship.z)
	var/turf/second_corner = locate(13, 6, ship.z)
	var/area/shuttle/overmap_ship/second_area = new /area/shuttle/overmap_ship/unit_test_docking
	allocated += second_area
	prepare_vacuum(second_origin, second_corner, navigation.exterior)
	for(var/turf/tile as anything in block(second_origin, second_corner))
		tile = tile.ChangeTurf(/turf/open/floor/plating)
		tile.change_area(get_area(tile), second_area)
	second_ship = allocate(/obj/docking_port/mobile/overmap_ship/unit_test_docking, second_origin, list(second_area))
	second_ship.ship_class = fixture_ship_class
	second_ship.register()
	var/datum/overmap/ship/entity = allocate(/datum/overmap/ship, second_ship)
	entity.navigation = allocate(/datum/overmap/navigation/space, second_ship)
	second_navigation = entity.navigation
	second_navigation.preparing = FALSE
	TEST_ASSERT(home.register(second_ship.shuttle_id, second_navigation), "The second pilot must join the same sector")

	var/obj/machinery/computer/overmap_navigation/helm = allocate(/obj/machinery/computer/overmap_navigation, get_turf(ship))
	helm.vessel = ship
	var/obj/machinery/computer/overmap_navigation/second_helm = allocate(/obj/machinery/computer/overmap_navigation, second_origin)
	second_helm.vessel = second_ship
	TEST_ASSERT(navigation.select_site(target_id) && second_navigation.select_site(target_id), "Both pilots must be able to select the same dock")

	TEST_ASSERT(helm.navigation_command("request_station_dock", target_id), "A free public dock must accept the first request")
	TEST_ASSERT(!navigation.has_station_clearance(site), "A public dock must wait before granting clearance")
	TEST_ASSERT(helm.navigation_command("cancel_station_dock", target_id), "The first pilot must be able to cancel during the delay")
	TEST_ASSERT(second_helm.navigation_command("request_station_dock", target_id), "The second pilot must be able to request a free dock")
	var/datum/overmap/docking_request/small_request = second_navigation.get_station_docking_request()
	var/pending_revision = small_request.timer_revision
	var/deadline = world.time + 8 SECONDS
	UNTIL(second_navigation.has_station_clearance(site) || world.time >= deadline)
	TEST_ASSERT(second_navigation.has_station_clearance(site), "The automatic response must prefer the free S berth to the earlier registered M berth")
	small_request.respond_automatically(pending_revision)
	small_request.expire(pending_revision)
	TEST_ASSERT(second_navigation.has_station_clearance(site), "Callbacks from the pending phase must leave the renewed S clearance intact")
	TEST_ASSERT_NULL(navigation.get_station_docking_request(), "A cancelled request must not be restored by its timer")

	TEST_ASSERT(helm.navigation_command("request_station_dock", target_id), "A request can be submitted while another pilot holds clearance")
	deadline = world.time + 8 SECONDS
	UNTIL(navigation.has_station_clearance(medium_site) || world.time >= deadline)
	TEST_ASSERT_EQUAL(medium_site.berth_reservation?.ship, navigation, "Automatic assignment must fall back to M when S is reserved")
	TEST_ASSERT_EQUAL(site.berth_reservation?.ship, second_navigation, "The competing request must leave the existing S reservation intact")
	var/datum/overmap/berth_reservation/small_assignment = site.berth_reservation
	var/datum/overmap/docking_service/service = site.docking_target.docking_service
	home.unregister_docking_berth(medium_site)
	TEST_ASSERT(!navigation.get_station_docking_request() && !medium_site.berth_reservation, "Removing the M slot must withdraw its exact assignment")
	TEST_ASSERT(site.berth_reservation == small_assignment && second_navigation.has_station_clearance(site), "The independent S clearance must survive removal of its sibling")
	TEST_ASSERT(home.register_docking_berth(medium_site, target_id, "Test trading post"), "The outpost must be able to publish the M slot again")
	TEST_ASSERT_EQUAL(medium_site.docking_target.docking_service, service, "Recommissioning one slot must retain the outpost's existing service")
	TEST_ASSERT(helm.navigation_command("request_station_dock", target_id), "The first pilot must be able to request the reopened slot")
	deadline = world.time + 8 SECONDS
	UNTIL(navigation.has_station_clearance(medium_site) || world.time >= deadline)
	TEST_ASSERT(navigation.has_station_clearance(medium_site), "The newly published M slot must accept a fresh assignment")
	TEST_ASSERT(helm.navigation_command("cancel_station_dock", target_id), "The first pilot must be able to release the M assignment")
	TEST_ASSERT(second_helm.navigation_command("cancel_station_dock", target_id), "The second pilot must be able to release the S assignment")

	TEST_ASSERT(helm.navigation_command("request_station_dock", target_id), "The first pilot must be able to request again")
	var/requested_at = world.time
	deadline = requested_at + 8 SECONDS
	UNTIL(navigation.has_station_clearance(site) || world.time >= deadline)
	TEST_ASSERT(navigation.has_station_clearance(site), "The retry must grant clearance without a dispatcher")
	TEST_ASSERT(world.time >= requested_at + 3 SECONDS, "The automatic response must wait at least three seconds")
	TEST_ASSERT(navigation.dock(instant = TRUE), "Automatic clearance must permit the real docking maneuver")
	// Reserve the other berth for an approach to exercise the no-capacity response.
	var/datum/overmap/berth_reservation/medium_claim = medium_site.reserve_berth(src, navigation)
	TEST_ASSERT(second_helm.navigation_command("request_station_dock", target_id), "A request can be submitted while both berths are taken")
	deadline = world.time + 8 SECONDS
	UNTIL(!second_navigation.get_station_docking_request() || world.time >= deadline)
	TEST_ASSERT_NULL(second_navigation.get_station_docking_request(), "Automatic clearance must refuse when neither berth is free")
	medium_claim.release(src)
	TEST_ASSERT_EQUAL(site.berth_reservation?.ship, navigation, "A refused request must leave the moored hull in control")

/// A newly built controller must publish a real slot without claiming another controller's envelope.
/datum/unit_test/overmap_standard_dock/runtime_controller
	/// The two independently placed controllers claim adjacent, overlapping positions.
	var/obj/machinery/computer/overmap_dock_controller/first_controller
	var/obj/machinery/computer/overmap_dock_controller/second_controller
	/// Private test level temporarily marked as a station for controller publication.
	var/datum/space_level/controller_level
	/// Cached station classification to restore on teardown.
	var/previous_station_cache
	/// Temporary home sector when the running test map has no overmap of its own.
	var/datum/overmap/sector/space/home/temporary_home
	/// Initial native berth of the independent station used for the rebuild.
	var/obj/docking_port/stationary/overmap_berth/seed_berth

/datum/unit_test/overmap_standard_dock/runtime_controller/Destroy()
	QDEL_NULL(first_controller)
	QDEL_NULL(second_controller)
	qdel(seed_berth, force = TRUE)
	if(temporary_home)
		SSovermap.unregister_sector(temporary_home)
		QDEL_NULL(temporary_home)
	if(controller_level)
		controller_level.traits -= ZTRAIT_STATION
		GLOB.station_levels_cache[controller_level.z_value] = previous_station_cache
		controller_level = null
	return ..()

/datum/unit_test/overmap_standard_dock/runtime_controller/Run()
	TEST_ASSERT_NOTNULL(bay, "The controller fixture needs the original dock geometry")
	var/level = bay.z
	var/anchor_x = max(bay.x + 12, TRANSITIONEDGE + 1)
	var/anchor_y = TRANSITIONEDGE + 1
	TEST_ASSERT(anchor_x + 12 < world.maxx - TRANSITIONEDGE && anchor_y + 15 < world.maxy - TRANSITIONEDGE, "The test map must fit both runtime envelopes and controllers inside its transition border")
	var/turf/first_anchor = locate(anchor_x, anchor_y, level)
	var/area/station_area = get_area(locate(bay.x + 9, bay.y, level))
	prepare_vacuum(first_anchor, locate(anchor_x + 12, anchor_y + 15, level), get_area(bay))
	var/datum/overmap/sector/space/home/home_sector = prepare_controller_sector(level)
	// Sixteen rows cover the fifteen-row envelopes at both offsets.
	for(var/row in anchor_y to anchor_y + 15)
		var/turf/wall_floor = lay_controller_floor(locate(anchor_x + 8, row, level), station_area)
		var/obj/machinery/door/airlock/overmap_docking/wall/segment = allocate(/obj/machinery/door/airlock/overmap_docking/wall, wall_floor)
		segment.setDir(WEST)
		station_objects += segment
		lay_controller_floor(locate(anchor_x + 9, row, level), station_area)
	var/turf/first_floor = lay_controller_floor(locate(anchor_x + 10, anchor_y, level), station_area)
	var/turf/second_floor = lay_controller_floor(locate(anchor_x + 12, anchor_y + 1, level), station_area)
	first_controller = allocate(/obj/machinery/computer/overmap_dock_controller, first_floor)
	first_controller.setDir(NORTH)
	second_controller = allocate(/obj/machinery/computer/overmap_dock_controller, second_floor)
	second_controller.setDir(NORTH)
	var/initial_layout = second_controller.layout_key()
	TEST_ASSERT(!second_controller.configure_offset(-1), "An offset cannot precede the first row")
	TEST_ASSERT(!second_controller.configure_offset(second_controller.slot_height), "An offset cannot pass the last row")
	TEST_ASSERT(!second_controller.configure_offset(1.5), "Offsets must use whole tiles")
	TEST_ASSERT(!second_controller.configure_offset("1"), "An offset must arrive as a number")
	second_controller.site_id = "mapped_test_dock"
	TEST_ASSERT(!second_controller.configure_offset(1), "A mapped dock must retain its configured offset")
	second_controller.site_id = null
	TEST_ASSERT(second_controller.configure_offset(1), "A built controller must support shifting along the wall")
	TEST_ASSERT(second_controller.layout_key() != initial_layout, "The previous layout key must stop accepting UI actions after the offset changes")
	var/layout_before_depth = second_controller.layout_key()
	TEST_ASSERT(!second_controller.configure_offset(world.maxx, TRUE), "A depth offset cannot move the anchor off the map")
	TEST_ASSERT(second_controller.configure_offset(2, TRUE), "A built controller must support shifting away from the wall")
	TEST_ASSERT_EQUAL(second_controller.proposed_anchor(), first_anchor, "The controller placed two tiles farther from the wall must preserve the footprint")
	TEST_ASSERT(second_controller.layout_key() != layout_before_depth, "A depth change must invalidate the previous layout key")
	var/turf/corridor_tile = locate(anchor_x + 9, anchor_y + 1, level)
	var/obj/item/crowbar/loose_item = allocate(/obj/item/crowbar, first_anchor)
	var/obj/structure/girder/corridor_blocker = allocate(/obj/structure/girder, corridor_tile)
	var/list/turf/problem_tiles = list()
	var/layout_problem = overmap_standard_dock_problem(first_anchor, NORTH, first_controller.slot_width, first_controller.slot_height, problem_tiles = problem_tiles)
	TEST_ASSERT_NOTNULL(layout_problem, "A site with blocked cells must fail the layout check")
	TEST_ASSERT(length(problem_tiles) == 2 && (first_anchor in problem_tiles) && (corridor_tile in problem_tiles), "The preview must identify both obstructions without marking any clear tiles")
	qdel(loose_item)
	qdel(corridor_blocker)
	first_controller.dock_name = "Причал Сигнал"
	var/activation_error = first_controller.publish_slot()
	TEST_ASSERT_NULL(activation_error, "A built controller must publish a complete free envelope")
	var/obj/docking_port/stationary/overmap_berth/standard/runtime/first_slot = first_controller.owned_slot
	TEST_ASSERT_NOTNULL(first_slot, "The controller must own a real native slot")
	TEST_ASSERT_EQUAL(get_turf(first_slot), first_anchor, "The slot must use the anchor projected from the controller")
	var/datum/overmap/site/space/first_site = first_slot.published_site
	TEST_ASSERT_NOTNULL(first_site, "Activation must publish an overmap destination")
	TEST_ASSERT_EQUAL(first_site.name, "Причал Сигнал", "Publication must use the custom controller name")
	var/first_id = first_site.id
	TEST_ASSERT_EQUAL(home_sector.sites[first_id], first_site, "The registered overmap sector must list the new port")
	TEST_ASSERT(second_controller.publish_slot(), "A second valid envelope must be rejected while it overlaps the first")
	TEST_ASSERT_NULL(second_controller.owned_slot, "An overlap must not leave a second native slot")
	var/turf/shifted_anchor = get_step(first_anchor, NORTH)
	var/turf/clear_row = locate(anchor_x, anchor_y + 15, level)
	problem_tiles.Cut()
	layout_problem = overmap_standard_dock_problem(shifted_anchor, NORTH, second_controller.slot_width, second_controller.slot_height, problem_tiles = problem_tiles)
	TEST_ASSERT_NOTNULL(layout_problem, "The shifted site must still overlap the registered dock")
	TEST_ASSERT((shifted_anchor in problem_tiles) && !(clear_row in problem_tiles), "The preview must mark the shared rows and leave the clear row unmarked")
	TEST_ASSERT_EQUAL(home_sector.sites[first_id], first_site, "An overlap rejection must retain the original destination")
	QDEL_NULL(first_controller)
	TEST_ASSERT(QDELETED(first_slot), "Removing an empty controller must remove its native slot")
	TEST_ASSERT_NULL(home_sector.sites[first_id], "Removing an empty controller must unpublish its destination")
	activation_error = second_controller.publish_slot()
	TEST_ASSERT_NULL(activation_error, "The previously overlapping controller must succeed after the first is removed")
	TEST_ASSERT_EQUAL(get_turf(second_controller.owned_slot), first_anchor, "Publication must use the player's offset")
	TEST_ASSERT(!second_controller.configure_offset(0), "A registered controller must keep its offset until it retires")
	TEST_ASSERT(!second_controller.configure_offset(0, TRUE), "A registered controller must keep its depth until it retires")
	var/datum/overmap/site/space/second_site = second_controller.owned_slot?.published_site
	TEST_ASSERT_NOTNULL(second_site, "The newly freed envelope must publish an actual destination")
	var/second_id = second_site.id
	TEST_ASSERT_EQUAL(home_sector.sites[second_id], second_site, "The sector must list the second destination")
	QDEL_NULL(second_controller)
	TEST_ASSERT_NULL(home_sector.sites[second_id], "Removing the second controller must also unpublish its destination")

	// Reuse the certified envelope on the same permitted deck, now within another installation.
	var/datum/overmap/sector/space/independent = allocate(__IMPLIED_TYPE__)
	independent.id = "unit_test_independent_dock"
	independent.ready = TRUE
	TEST_ASSERT(SSovermap.register_sector(independent), "The independent receiver must occupy a different registered sector.")
	var/datum/overmap/site_territory/deck = new(level, list(anchor_x, anchor_y, level, first_floor.x, anchor_y + 15, level), list((station_area) = TRUE))
	independent.outpost_territories = list("[level]" = deck)
	seed_berth = allocate(__IMPLIED_TYPE__, first_floor)
	seed_berth.width = 1
	seed_berth.height = 1
	var/datum/overmap/site/space/seed = allocate(__IMPLIED_TYPE__)
	seed.id = "unit_test_independent_seed"
	seed.physical_docking = TRUE
	seed.berth = seed_berth
	independent.sites[seed.id] = seed
	var/receiver_id = "traffic:independent"
	TEST_ASSERT(independent.register_docking_berth(seed, receiver_id, "Independent receiver", /datum/overmap/station), "The existing installation needs a mapped berth and its own territory.")
	var/datum/overmap/station/receiver = independent.stations[receiver_id]
	first_controller = allocate(__IMPLIED_TYPE__, first_floor)
	first_controller.setDir(NORTH)
	TEST_ASSERT(SSovermap.station_at(first_controller) == receiver && receiver.territory == deck, "The construction floor must belong only to the independent installation.")
	activation_error = first_controller.publish_slot()
	TEST_ASSERT_NULL(activation_error, "Construction on the approved floor must still pass the physical layout checks.")
	var/datum/overmap/site/space/built = first_controller.owned_slot?.published_site
	TEST_ASSERT(built && built.docking_target == receiver.site && independent.sites[first_id] == built && !home_sector.sites[first_id], "The new berth must be published only under its physical station's traffic service and sector.")
	qdel(seed_berth, force = TRUE)
	seed_berth = null
	QDEL_NULL(first_controller)
	TEST_ASSERT(!receiver.site && !independent.sites[first_id] && SSovermap.station_at(first_floor, require_chart = FALSE) == receiver, "After the last port disappears, its floor must retain the exact station that can rebuild it.")
	second_controller = allocate(__IMPLIED_TYPE__, first_floor)
	second_controller.setDir(NORTH)
	activation_error = second_controller.publish_slot()
	TEST_ASSERT_NULL(activation_error, "A new controller must be able to rebuild the last berth.")
	var/datum/overmap/site/space/rebuilt = second_controller.owned_slot?.published_site
	TEST_ASSERT(rebuilt && rebuilt.docking_target == receiver.site && receiver.site?.id == receiver_id && independent.sites[first_id] == rebuilt && !home_sector.sites[first_id], "Recommissioning must restore the original station in its own sector without publishing the berth at the home station.")

/** Permit real runtime publication on the private test deck. */
/datum/unit_test/overmap_standard_dock/runtime_controller/proc/prepare_controller_sector(level)
	controller_level = SSmapping.get_level(level)
	GLOB.station_levels_cache.len = max(GLOB.station_levels_cache.len, level)
	previous_station_cache = GLOB.station_levels_cache[level]
	controller_level.traits[ZTRAIT_STATION] = TRUE
	GLOB.station_levels_cache[level] = null
	var/datum/overmap/sector/space/home/home_sector = SSovermap.get_sector("epsilon_eridani")
	if(!home_sector)
		temporary_home = new
		temporary_home.ready = TRUE
		SSovermap.register_sector(temporary_home)
		home_sector = temporary_home
	return home_sector

/** Extend the same powered station area for both construction footprints. */
/datum/unit_test/overmap_standard_dock/runtime_controller/proc/lay_controller_floor(turf/tile, area/station_area)
	tile = tile.ChangeTurf(/turf/open/floor/plating)
	tile.change_area(get_area(tile), station_area)
	return tile

/// A complete player-built M dock must take a full-size M hull and deploy all aligned hatches.
/datum/unit_test/overmap_standard_dock/runtime_controller/medium
	hull_width = 19
	hull_length = 25
	fixture_ship_class = "medium"

/datum/unit_test/overmap_standard_dock/runtime_controller/medium/Run()
	TEST_ASSERT_NOTNULL(bay, "The M fixture needs the existing S berth for class rejection")
	var/turf/flight_anchor = get_turf(ship)
	TEST_ASSERT(navigation.select_site(site.id), "The S berth must be selectable")
	TEST_ASSERT(!navigation.dock(instant = TRUE), "An M hull must not enter an S berth")
	TEST_ASSERT_EQUAL(get_turf(ship), flight_anchor, "S berth rejection must leave the M hull in flight")

	var/level = bay.z
	var/anchor_x = max(bay.x + 12, TRANSITIONEDGE + 1)
	var/anchor_y = TRANSITIONEDGE + 1
	TEST_ASSERT(anchor_x + 21 < world.maxx - TRANSITIONEDGE && anchor_y + 24 < world.maxy - TRANSITIONEDGE, "The test map must fit an M installation inside its transition border")
	var/turf/anchor = locate(anchor_x, anchor_y, level)
	var/area/station_area = get_area(locate(bay.x + 9, bay.y, level))
	prepare_vacuum(anchor, locate(anchor_x + 22, anchor_y + 24, level), get_area(bay))
	var/datum/overmap/sector/space/home/home_sector = prepare_controller_sector(level)
	var/obj/machinery/door/airlock/overmap_docking/wall/last_segment
	for(var/row in anchor_y to anchor_y + 24)
		var/turf/wall_floor = lay_controller_floor(locate(anchor_x + 20, row, level), station_area)
		var/obj/machinery/door/airlock/overmap_docking/wall/segment = allocate(/obj/machinery/door/airlock/overmap_docking/wall, wall_floor)
		segment.setDir(WEST)
		station_objects += segment
		lay_controller_floor(locate(anchor_x + 21, row, level), station_area)
		last_segment = segment
	var/turf/controller_floor = lay_controller_floor(locate(anchor_x + 22, anchor_y, level), station_area)
	first_controller = allocate(/obj/machinery/computer/overmap_dock_controller/medium, controller_floor)
	first_controller.setDir(NORTH)
	// The twenty-fifth section belongs to the M profile and must be mandatory.
	last_segment.setDir(EAST)
	TEST_ASSERT(first_controller.publish_slot(), "A wrong-facing final M wall section must prevent registration")
	TEST_ASSERT_NULL(first_controller.owned_slot, "An incomplete M dock must not leave a native marker")
	last_segment.setDir(WEST)
	var/activation_error = first_controller.publish_slot()
	TEST_ASSERT_NULL(activation_error, "A complete M dock must register")
	var/obj/docking_port/stationary/overmap_berth/standard/runtime/slot = first_controller.owned_slot
	TEST_ASSERT_NOTNULL(slot, "Registration must create a native M slot")
	TEST_ASSERT_EQUAL(get_turf(slot), anchor, "The controller must use the M setback to locate the slot")
	TEST_ASSERT_EQUAL(slot.width, 19, "A runtime M slot must reserve 19 tiles of width")
	TEST_ASSERT_EQUAL(slot.height, 25, "A runtime M slot must reserve 25 tiles of length")
	TEST_ASSERT_EQUAL(slot.dock_class, "M", "The runtime slot must advertise M")
	TEST_ASSERT_EQUAL(slot.accepted_ship_class, "medium", "The runtime slot must accept the medium ship class")

	var/turf/repair_tile = get_turf(last_segment)
	qdel(last_segment)
	var/mob/living/carbon/human/builder = allocate(/mob/living/carbon/human/consistent, get_step(repair_tile, WEST))
	var/obj/item/overmap_docking_kit/wall/repair_kit = allocate(/obj/item/overmap_docking_kit/wall)
	TEST_ASSERT(builder.put_in_active_hand(repair_kit), "The builder must hold the wall kit")
	TEST_ASSERT_EQUAL(repair_kit.interact_with_atom(repair_tile, builder, list()), ITEM_INTERACT_SUCCESS, "The wall kit must mount from the dock side")
	qdel(builder)
	var/obj/machinery/door/airlock/overmap_docking/wall/replacement = locate() in repair_tile
	TEST_ASSERT_NOTNULL(replacement, "Installation must replace the missing wall section")
	station_objects += replacement
	TEST_ASSERT_EQUAL(replacement.dir, WEST, "The repaired M wall must face the slot regardless of where the builder stood")
	var/datum/overmap/site/space/medium_site = slot.published_site
	TEST_ASSERT_NOTNULL(medium_site, "The M dock must publish a navigation destination")
	var/medium_id = medium_site.id
	TEST_ASSERT_EQUAL(home_sector.sites[medium_id], medium_site, "The M destination must be visible in the home sector")
	navigation.sites -= site.id
	navigation.sector.unregister(navigation)
	TEST_ASSERT(home_sector.register(ship.shuttle_id, navigation), "The real ship must join the published destination's sector")
	navigation.sector.place_ship(navigation, medium_site.sector_x, medium_site.sector_y, navigation.motion.heading)
	TEST_ASSERT(navigation.select_site(medium_id), "The runtime M berth must be selectable")
	var/area/hull_area = get_area(flight_anchor)
	var/turf/extension = locate(ship.x + 19, ship.y + 1, ship.z)
	extension = extension.ChangeTurf(/turf/open/floor/plating)
	extension.change_area(get_area(extension), hull_area)
	ship.calculate_docking_port_information()
	TEST_ASSERT_EQUAL(ship.width, 20, "The extended hull must actually be one tile too wide")
	TEST_ASSERT(!slot.accepts(ship), "A medium hull one tile too wide must be rejected")
	extension = extension.ChangeTurf(/turf/open/space, /turf/open/space)
	extension.change_area(get_area(extension), navigation.exterior)
	ship.calculate_docking_port_information()
	TEST_ASSERT_EQUAL(ship.width, 19, "Removing the extension must restore the valid M hull")
	var/obj/machinery/door/airlock/overmap_docking/ship/second_hatch = allocate(/obj/machinery/door/airlock/overmap_docking/ship, locate(ship.x + 18, ship.y + 8, ship.z))
	second_hatch.setDir(EAST)
	var/obj/machinery/door/airlock/overmap_docking/ship/opposite_hatch = allocate(/obj/machinery/door/airlock/overmap_docking/ship, locate(ship.x, ship.y + 5, ship.z))
	opposite_hatch.setDir(WEST)
	station_objects += list(second_hatch, opposite_hatch)
	var/obj/machinery/power/shuttle_engine/engine = allocate(/obj/machinery/power/shuttle_engine, locate(ship.x + 3, ship.y + 8, ship.z))
	engine.anchored = TRUE
	engine.engine_state = initial(engine.engine_state)
	engine.connect_to_shuttle(TRUE, ship)
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The M hull must have real propulsion for the departure check")
	TEST_ASSERT(navigation.dock(instant = TRUE, station_authorized = TRUE), "A full M hull must dock at the registered runtime M berth")
	TEST_ASSERT_EQUAL(ship.dir, NORTH, "The original orientation must preserve both east-facing hatches")
	TEST_ASSERT_EQUAL(get_turf(ship), anchor, "The full M hull must move into the real destination")
	var/obj/docking_port/stationary/overmap_site/standard/berth = ship.get_docked()
	TEST_ASSERT(istype(berth) && length(berth.gangways) == 2, "Both compatible hatches must have independent gangways")
	var/turf/first_bridge = locate(anchor_x + 19, anchor_y + 3, level)
	var/turf/second_bridge = locate(anchor_x + 19, anchor_y + 8, level)
	TEST_ASSERT(istype(first_bridge, /turf/open/floor/plating/overmap_dock_gangway), "The first hatch must deploy its real floor")
	TEST_ASSERT(istype(second_bridge, /turf/open/floor/plating/overmap_dock_gangway), "The second hatch must deploy its real floor")
	TEST_ASSERT_NOTNULL(hatch.gangway, "The first hatch must own a gangway")
	TEST_ASSERT_NOTNULL(second_hatch.gangway, "The second hatch must own a gangway")
	TEST_ASSERT_NULL(opposite_hatch.gangway, "The opposite-facing hatch must remain separate")
	var/deadline = world.time + 5 SECONDS
	UNTIL((!hatch.gangway.busy && !second_hatch.gangway.busy) || world.time >= deadline)
	TEST_ASSERT(!hatch.gangway.busy && !second_hatch.gangway.busy, "Both gangways must finish their arrival operations")
	var/obj/machinery/door/airlock/overmap_docking/wall/first_wall = hatch.gangway.wall
	var/obj/machinery/door/airlock/overmap_docking/wall/second_wall = second_hatch.gangway.wall
	if(!pressurize_endpoint(hatch) || !pressurize_endpoint(first_wall) || !pressurize_endpoint(second_hatch) || !pressurize_endpoint(second_wall))
		return
	TEST_ASSERT(hatch.gangway.open_passage() && second_hatch.gangway.open_passage(), "Both pressurized M passages must open")
	TEST_ASSERT(!hatch.density && !first_wall.density && !second_hatch.density && !second_wall.density, "Both M airlock pairs must open physically")
	var/turf/second_doorway = get_turf(second_wall)
	var/obj/item/door_blocker = allocate(/obj/item, second_doorway)
	var/obj/item/bridge_item = allocate(/obj/item, second_bridge)
	station_objects += list(door_blocker, bridge_item)
	TEST_ASSERT(navigation.depart(instant = TRUE), "The M hull must depart with items in a doorway and on the gangway: [navigation.status]")
	TEST_ASSERT_EQUAL(get_turf(ship), flight_anchor, "Departure must physically return the M hull to flight")
	TEST_ASSERT(second_wall.density && !second_wall.operating, "The occupied station doorway must seal before departure")
	TEST_ASSERT_EQUAL(get_turf(door_blocker), second_doorway, "Departure must leave the doorway item untouched")
	TEST_ASSERT(isspaceturf(first_bridge) && isspaceturf(second_bridge), "Departure must retract both gangways to vacuum")
	TEST_ASSERT_EQUAL(get_turf(bridge_item), second_bridge, "Departure must leave the gangway item at its original coordinates")
	QDEL_NULL(first_controller)
	TEST_ASSERT_NULL(home_sector.sites[medium_id], "Removing the empty M controller must unpublish its destination")

/// A small hull must move into a larger standard slot and join its wall without resizing.
/datum/unit_test/overmap_standard_dock/small_in_medium/Run()
	TEST_ASSERT_NOTNULL(site, "The real dock fixture must finish setup")
	var/level = bay.z
	var/anchor_x = max(bay.x + 12, TRANSITIONEDGE + 1)
	var/anchor_y = TRANSITIONEDGE + 1
	TEST_ASSERT(anchor_x + 21 < world.maxx - TRANSITIONEDGE && anchor_y + 24 < world.maxy - TRANSITIONEDGE, "The test map must fit the M berth inside its transition border")
	var/turf/anchor = locate(anchor_x, anchor_y, level)
	var/area/station_area = get_area(locate(bay.x + 9, bay.y, level))
	prepare_vacuum(anchor, locate(anchor_x + 21, anchor_y + 24, level), get_area(bay))
	qdel(bay, force = TRUE)
	bay = allocate(/obj/docking_port/stationary/overmap_berth/standard_m, anchor)
	site.berth = bay
	var/turf/wall_tile = locate(anchor_x + bay.width + 1, anchor_y + hatch_y, level)
	for(var/turf/tile as anything in list(wall_tile, get_step(wall_tile, EAST)))
		tile = tile.ChangeTurf(/turf/open/floor/plating)
		tile.change_area(get_area(tile), station_area)
	var/obj/machinery/door/airlock/overmap_docking/wall/wall = allocate(/obj/machinery/door/airlock/overmap_docking/wall, wall_tile)
	wall.setDir(WEST)
	station_objects += wall
	TEST_ASSERT(navigation.select_site(site.id), "The mapped M berth must be selectable")
	TEST_ASSERT(navigation.dock(instant = TRUE), "A small hull must physically dock at the M berth. Status: [navigation.status]")
	TEST_ASSERT_EQUAL(ship.get_docked(), bay.active_berth, "Native movement must finish at the technical M berth")
	TEST_ASSERT_EQUAL(ship.width, hull_width, "The native berth must keep the small hull's width")
	TEST_ASSERT_EQUAL(hatch.gangway?.wall, wall, "The small hull must deploy a gangway to the M wall")
/// Confirm Cyberiad starts with a standard station berth and its cargo ship docked.
/datum/unit_test/overmap_controller_roundstart
	test_flags = UNIT_TEST_MAP_TEST

/datum/unit_test/overmap_controller_roundstart/Run()
	if(SSmapping.current_map.overmap?["station_id"] != "cyberiad")
		return
	var/datum/overmap/sector/space/home = SSovermap.get_sector("epsilon_eridani")
	TEST_ASSERT(home?.ready && SSovermap.initialized, "Cyberiad Overmap must finish initializing its fleet")
	var/datum/overmap/site/space/station_site = home.sites["cyberiad"]
	var/obj/docking_port/stationary/overmap_berth/standard/runtime/berth = station_site?.berth
	TEST_ASSERT(istype(berth), "Cyberiad's station ID must resolve to a standard controller-owned berth")
	var/obj/machinery/computer/overmap_dock_controller/medium/controller = berth.controller_ref?.resolve()
	TEST_ASSERT(istype(controller) && controller.owned_slot == berth, "The mapped controller must own the station berth")
	TEST_ASSERT_EQUAL(berth.x, 53, "The M1 berth must start east of the arrivals pier")
	TEST_ASSERT_EQUAL(berth.y, 118, "The M1 berth must line up with the north end of the pier")
	TEST_ASSERT_NOTNULL(SSshuttle.getDock("emergency_home"), "The native evacuation port must remain present")
	var/datum/overmap/site/space/cargo_site = home.sites["cyberiad_cargo_s_dock_2"]
	var/obj/docking_port/stationary/overmap_berth/standard/runtime/cargo_slot = cargo_site?.berth
	TEST_ASSERT(istype(cargo_slot) && cargo_slot.active_berth, "Cargo S #2 must have a native berth for the starting ship")
	var/datum/overmap/navigation/space/cargo = home.get_ship_navigation("overmap_cargo_s")
	TEST_ASSERT_EQUAL(cargo?.docked, cargo_site, "The cargo ship must start docked at Cargo S #2")
	TEST_ASSERT_EQUAL(cargo.vessel.get_docked(), cargo_slot.active_berth, "The cargo ship must be physically at Cargo S #2")
	TEST_ASSERT_EQUAL(length(cargo_slot.active_berth.gangways), 1, "The cargo ship must have a gangway to the station")
	var/datum/overmap/site/space/industrial = home.sites["trade_industrial_m"]
	TEST_ASSERT_NOTNULL(industrial, "The converted trade controller must publish the previous berth ID")
	TEST_ASSERT(industrial.docking_target?.docking_service?.automatic, "The trade outpost must still handle docking requests automatically")
	TEST_ASSERT_EQUAL(industrial.sector_x, -1300, "The trade outpost must retain its chart position")
	TEST_ASSERT(berth.controller_valid(), "The mapped station controller must be ready for arrivals")
	var/obj/docking_port/stationary/overmap_berth/standard/runtime/trade_berth = industrial.berth
	TEST_ASSERT(istype(trade_berth) && trade_berth.controller_valid(), "The converted trade controller must accept arrivals with real power")
	if(SSmapping.current_map.map_name == "Cyberiad Overmap + Trurl")
		var/datum/overmap/site/space/carrier_site = home.sites["trurl_m1"]
		var/obj/docking_port/stationary/overmap_berth/standard/runtime/carrier_berth = carrier_site?.berth
		TEST_ASSERT(istype(carrier_berth) && carrier_berth.controller_valid(), "Trurl's converted controller must operate on its own deck")
		TEST_ASSERT_EQUAL(carrier_site.host?.vessel.shuttle_id, "overmap_trurl", "The mapped controller must belong to its carrier")

/// Uses the shipped station, base and assault shuttle, including both native dock footprints.
/datum/unit_test/overmap_nukeops
	test_flags = UNIT_TEST_MAP_TEST
	priority = TEST_LONGER
	var/obj/docking_port/mobile/overmap_ship/nukeops/shershen
	var/datum/team/nuclear/nuke_team
	var/obj/docking_port/mobile/overmap_ship/unit_test_docking/berth_occupant
	var/obj/docking_port/stationary/overmap_site/standard/occupied_berth
	var/datum/overmap/site/space/reserved_arrivals_berth

/datum/unit_test/overmap_nukeops/Run()
	if(SSmapping.current_map.overmap?["station_id"] != "cyberiad")
		return
	try
		exercise_nukeops()
	catch(var/exception/failure)
		discard_shershen()
		throw failure
	discard_shershen()

/datum/unit_test/overmap_nukeops/proc/exercise_nukeops()
	TEST_ASSERT(SSmapping.current_map.overmap?["nukeops"], "Cyberiad Overmap must opt into the nuclear operative shuttle")
	TEST_ASSERT_NULL(SSshuttle.getShuttle("syndi"), "The Shershen must stay out of the starting fleet")
	nuke_team = allocate(/datum/team/nuclear)
	shershen = nuke_team.load_overmap_ship()
	TEST_ASSERT_NOTNULL(shershen, "The nuke team must load the Shershen at its real base")
	TEST_ASSERT_EQUAL(nuke_team.get_overmap_ship(), shershen, "The mode must track the launched hull")
	TEST_ASSERT_EQUAL(nuke_team.load_overmap_ship(), shershen, "Repeated activation must keep the same hull")
	TEST_ASSERT_NULL(SSshuttle.getShuttle("syndicate"), "Loading the Shershen must not launch the legacy infiltrator")
	var/assignment_deadline = world.time + 10 SECONDS
	UNTIL(nuke_team.tracked_nuke || world.time >= assignment_deadline)
	TEST_ASSERT_NOTNULL(nuke_team.tracked_nuke, "The team must receive its shipboard bomb after the hull loads")

	var/datum/overmap/navigation/space/navigation = shershen.get_navigation()
	var/datum/overmap/site/space/nukeops_base/base_dock = navigation.docked
	TEST_ASSERT(istype(base_dock) && base_dock.physical_docking, "The starting dock must be the physical Syndicate base berth")
	var/obj/docking_port/stationary/overmap_site/standard/start_berth = shershen.get_docked()
	TEST_ASSERT(istype(start_berth) && length(start_berth.gangways), "Operatives need a real passage from the base to the ship")
	TEST_ASSERT(is_infiltrator_docked_at_syndiebase(nuke_team), "The result check must recognize the ship physically at the base")
	var/datum/overmap/navigation/space/cargo = navigation.sector.get_ship_navigation("overmap_cargo_s")
	TEST_ASSERT(cargo && !cargo.knows_site(base_dock) && !cargo.select_site(base_dock.id), "The private route must not appear in an ordinary ship's helm")

	var/obj/machinery/portable_atmospherics/canister/tritium/fuel
	for(var/turf/tile as anything in shershen.return_turfs())
		var/obj/machinery/atmospherics/components/unary/portables_connector/connector = locate() in tile
		var/obj/machinery/portable_atmospherics/canister/tritium/canister = locate() in tile
		if(connector && canister)
			TEST_ASSERT(canister.connected_port == connector || canister.connect(connector), "The crew must be able to connect the mapped tritium supply")
			fuel = canister
			break
	TEST_ASSERT_NOTNULL(fuel, "The ship must carry a tritium canister at its fuel inlet")
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/reactor = shershen.propulsion_core()
	TEST_ASSERT(reactor && (reactor.active || reactor.control("power", null, null)), "The crew must be able to start the reactor")
	var/ignition_deadline = world.time + 60 SECONDS
	UNTIL(navigation.engine_fraction() > 0 || world.time >= ignition_deadline)
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The warmed ship must accept the engine command. [engine_status()]")
	ignition_deadline = world.time + 10 SECONDS
	UNTIL(navigation.engine_fraction() > 0 || world.time >= ignition_deadline)
	TEST_ASSERT(navigation.engine_fraction() > 0, "The enabled engines must deliver actual thrust. [engine_status()]")
	nuke_team.overmap_war_declared_at = world.time
	TEST_ASSERT(leave_berth(navigation), "The Shershen must finish a normal departure with the declaration active. [navigation.status]")
	TEST_ASSERT(nuke_team.overmap_has_departed, "A successful departure must close the war declaration window")
	TEST_ASSERT(!is_infiltrator_docked_at_syndiebase(nuke_team), "A ship in flight must not count as back at the base")

	// Scope the flight test to real dock movement by starting each approach at its chart coordinates.
	navigation.stop()
	var/datum/overmap/site/space/station_dock = navigation.sector.sites["cyberiad"]
	TEST_ASSERT_NOTNULL(station_dock?.docking_target, "Cyberiad needs a boardable station destination")
	if(!exercise_eva(navigation, station_dock, cargo))
		return
	navigation.stop()
	TEST_ASSERT(navigation.select_site(station_dock.docking_target.id), "The pilot must be able to select Cyberiad")
	navigation.sector.place_ship(navigation, station_dock.sector_x, station_dock.sector_y, navigation.motion.heading)
	var/datum/overmap/site/space/other_berth = navigation.sector.sites["cyberiadm2"]
	TEST_ASSERT(other_berth?.docking_target == station_dock.docking_target && !other_berth.berth_reservation, "Cyberiad must have a second available arrivals berth")
	reserved_arrivals_berth = other_berth
	reserved_arrivals_berth.reserve_berth(src, cargo)
	if(!exercise_drop_pod(navigation, station_dock))
		return
	clear_station_occupancy()
	TEST_ASSERT(navigation.request_station_boarding(station_dock.docking_target.id), "The shipped hull must be able to initiate boarding")
	var/datum/overmap/boarding_attempt/station/boarding = navigation.boarding_attempt
	TEST_ASSERT_NOTNULL(boarding, "The station boarding request must reserve a real berth")
	deltimer(boarding.commit_timer)
	boarding.complete()
	TEST_ASSERT_EQUAL(navigation.docked, station_dock, "Boarding must dock the Shershen at the real station. [navigation.status]")
	var/obj/docking_port/stationary/overmap_site/standard/station_berth = shershen.get_docked()
	TEST_ASSERT(istype(station_berth) && length(station_berth.gangways), "The station's actual berth must deploy a passage")
	TEST_ASSERT(!is_infiltrator_docked_at_syndiebase(nuke_team), "Docking at Cyberiad must not count as evacuation")
	// A native move clears the old gas and power tick before the destination grid starts producing.
	var/settled_air_cycle = SSair.times_fired + 2
	var/settled_power_cycle = SSmachines.times_fired + 2
	var/departure_deadline = world.time + 15 SECONDS
	UNTIL((SSair.times_fired >= settled_air_cycle && SSmachines.times_fired >= settled_power_cycle && navigation.propulsion_available()) || world.time >= departure_deadline)
	TEST_ASSERT(SSair.times_fired >= settled_air_cycle && SSmachines.times_fired >= settled_power_cycle, "The moved hull's gas and power grid must finish their native updates")
	TEST_ASSERT(navigation.propulsion_available(), "Propulsion must resume on the station's deck. [engine_status()]")
	TEST_ASSERT(leave_berth(navigation), "The same ship must be able to leave Cyberiad. [navigation.status]. [engine_status()]")

	navigation.stop()
	navigation.sector.place_ship(navigation, base_dock.sector_x, base_dock.sector_y, navigation.motion.heading)
	TEST_ASSERT(navigation.select_site(base_dock.id), "The pilot must be able to select home for the return")
	TEST_ASSERT(navigation.dock(instant = TRUE), "The Shershen must return to the real base berth. [navigation.status]")
	TEST_ASSERT(is_infiltrator_docked_at_syndiebase(nuke_team), "Returning the same ship must satisfy the evacuation check")
	verify_team_capacity()

/// Move the original hull to open space on the station level, then take the normal helm back out.
/datum/unit_test/overmap_nukeops/proc/exercise_eva(datum/overmap/navigation/space/navigation, datum/overmap/site/space/station_dock, datum/overmap/navigation/space/cargo)
	var/datum/overmap/site/space/nukeops_berth/eva/eva_site = navigation.sector.sites["nukeops_eva"]
	TEST_ASSERT(istype(eva_site) && eva_site.physical_docking, "The Shershen needs a physical EVA chart site")
	TEST_ASSERT(!cargo.knows_site(eva_site) && !cargo.select_site(eva_site.id), "An ordinary ship must not see or select the private EVA site")
	var/obj/docking_port/stationary/overmap_site/nukeops_eva/eva_berth = eva_site.berth
	TEST_ASSERT(istype(eva_berth) && eva_berth.z == station_dock.berth.z && is_station_level(eva_berth.z), "The EVA berth must be on Cyberiad's main level")
	for(var/turf/tile as anything in eva_berth.return_turfs())
		TEST_ASSERT(isspaceturf(tile), "Before arrival, the entire EVA footprint must be open space")
	TEST_ASSERT(navigation.select_site(eva_site.id), "The nuke crew must be able to select the EVA site")
	navigation.sector.place_ship(navigation, eva_site.sector_x, eva_site.sector_y, navigation.motion.heading)
	if(!exercise_station_radar(navigation))
		return
	TEST_ASSERT(!navigation.dock(), "The EVA fallback must stay unavailable while the station's M berth is free")
	TEST_ASSERT_EQUAL(shershen.get_docked(), navigation.flight_berth, "A rejected EVA order must leave the hull in free flight")

	var/obj/docking_port/stationary/overmap_berth/standard/station_slot = station_dock.berth
	TEST_ASSERT(istype(station_slot) && !station_slot.active_berth, "Cyberiad's M slot must be clear before adding the competing hull")
	var/turf/anchor = get_turf(station_slot)
	berth_occupant = new(anchor, list())
	occupied_berth = new(anchor)
	occupied_berth.slot = station_slot
	occupied_berth.ship = berth_occupant
	station_slot.active_berth = occupied_berth
	TEST_ASSERT_EQUAL(occupied_berth.get_docked(), berth_occupant, "The M slot must be physically occupied during the fallback")
	var/turf/vacuum = get_turf(eva_berth)
	var/vacuum_type = vacuum.type
	var/turf/obstruction = vacuum.ChangeTurf(/turf/open/floor/plating)
	var/entered_obstruction = navigation.dock()
	obstruction.ChangeTurf(vacuum_type)
	TEST_ASSERT(!entered_obstruction && shershen.get_docked() == navigation.flight_berth, "The outer approach must reject any station floor in the landing footprint")
	TEST_ASSERT_NULL(eva_site.berth_reservation, "A blocked approach must release the fallback reservation")
	TEST_ASSERT(navigation.dock(), "An occupied M berth must permit a normal EVA approach. [navigation.status]")
	TEST_ASSERT(navigation.docked == eva_site && shershen.get_docked() == eva_berth && shershen.z == station_dock.berth.z, "The actual hull must move from flight to Cyberiad's level")
	TEST_ASSERT(!navigation.connection?.active && station_slot.active_berth == occupied_berth && occupied_berth.get_docked() == berth_occupant, "EVA arrival must leave M occupied and build no remote passage")
	TEST_ASSERT(!is_infiltrator_docked_at_syndiebase(nuke_team), "An EVA approach cannot count as returning to base")

	var/obj/machinery/door/airlock/external/eva_hatch
	for(var/turf/tile as anything in shershen.return_turfs())
		eva_hatch = locate(/obj/machinery/door/airlock/external) in tile
		if(eva_hatch)
			break
	TEST_ASSERT_NOTNULL(eva_hatch, "The actual hull must have its ordinary exterior airlock")
	var/turf/exterior = get_step(eva_hatch, eva_hatch.dir)
	TEST_ASSERT(isspaceturf(exterior) && exterior.z == station_dock.berth.z && !shershen.is_in_shuttle_bounds(exterior), "The airlock must lead to real station space beyond the hull")
	var/turf/chamber = get_step(eva_hatch, REVERSE_DIR(eva_hatch.dir))
	TEST_ASSERT(isfloorturf(chamber) && shershen.shuttle_areas[get_area(chamber)], "The outer airlock must be reachable from inside the ship")
	var/mob/living/carbon/human/consistent/operative = allocate(/mob/living/carbon/human/consistent, chamber)
	var/obj/item/clothing/under/syndicate/uniform = allocate(/obj/item/clothing/under/syndicate)
	TEST_ASSERT(operative.equip_to_slot_if_possible(uniform, ITEM_SLOT_ICLOTHING), "The operative needs the normal uniform to wear credentials")
	var/obj/item/card/id/advanced/chameleon/elite/card = allocate(/obj/item/card/id/advanced/chameleon/elite)
	SSid_access.apply_trim_to_card(card, /datum/id_trim/chameleon/operative)
	TEST_ASSERT(operative.equip_to_slot_if_possible(card, ITEM_SLOT_ID), "The operative must wear a normal Syndicate ID")
	var/action_deadline = world.time + 15 SECONDS
	UNTIL(eva_hatch.hasPower() || world.time >= action_deadline)
	TEST_ASSERT(eva_hatch.hasPower() && eva_hatch.try_to_activate_door(operative), "The operative must be able to open the powered exterior airlock")
	action_deadline = world.time + 5 SECONDS
	UNTIL((!eva_hatch.density && !eva_hatch.operating) || world.time >= action_deadline)
	TEST_ASSERT(!eva_hatch.density && step(operative, eva_hatch.dir) && step(operative, eva_hatch.dir) && operative.loc == exterior, "The operative must be able to walk out into Cyberiad's space")
	qdel(operative)
	TEST_ASSERT(eva_hatch.close(), "The crew must be able to close the exterior airlock before departure")
	action_deadline = world.time + 15 SECONDS
	UNTIL(navigation.propulsion_available() || world.time >= action_deadline)
	TEST_ASSERT(navigation.propulsion_available(), "Propulsion must resume after the airlock cycle. [engine_status()]")
	TEST_ASSERT(leave_berth(navigation), "The original hull must sail back to its native flight berth. [navigation.status]")
	TEST_ASSERT_NULL(eva_berth.get_docked(), "Departure must release the EVA berth")
	TEST_ASSERT_NULL(eva_site.berth_reservation, "Departure must clear the EVA site's reservation")
	for(var/turf/tile as anything in eva_berth.return_turfs())
		TEST_ASSERT(isspaceturf(tile), "Departure must restore the station's open space beneath the hull")
	TEST_ASSERT(station_slot.active_berth == occupied_berth && occupied_berth.get_docked() == berth_occupant, "Returning to flight must leave the other hull on M")
	TEST_NOTICE(src, "Verified physical arrival, exterior airlock exit and return from the occupied-berth EVA route")
	return TRUE

/// A real assault shuttle in range must give the station an echo without exposing its private destinations.
/datum/unit_test/overmap_nukeops/proc/exercise_station_radar(datum/overmap/navigation/space/navigation)
	var/datum/overmap/sector/space/sector = navigation.sector
	var/datum/overmap/station/station = sector.stations["traffic:station"]
	TEST_ASSERT(station?.radar?.sample(active = TRUE), "The station's initial radar pulse must start")
	var/list/chart = station.radar.chart_data()
	TEST_ASSERT(length(chart["ship_contacts"]), "A nearby Shershen must produce an echo")
	var/found_shershen = FALSE
	for(var/list/contact as anything in chart["ship_contacts"])
		if(contact["x"] == navigation.motion.sector_x && contact["y"] == navigation.motion.sector_y)
			found_shershen = TRUE
	TEST_ASSERT(found_shershen, "Radar must report the measured position on the public station chart")
	for(var/list/site as anything in chart["routes"])
		TEST_ASSERT(!(site["id"] in list("nukeops_base", "nukeops_eva")), "The station chart must never disclose private destinations")
	var/list/radar = chart["radar"]
	TEST_ASSERT(chart["scan_ready"], "The crew must be able to switch radar mode between pulses")
	TEST_ASSERT(radar["cooldown"] > 0 && !station.radar.sample(active = TRUE), "Consecutive pulses must share the station cooldown")
	return TRUE

/// Use the mapped launcher, payload, and station while physical boarding has no compatible slot.
/datum/unit_test/overmap_nukeops/proc/exercise_drop_pod(datum/overmap/navigation/space/navigation, datum/overmap/site/space/station_dock)
	var/obj/docking_port/stationary/overmap_berth/standard/station_slot = station_dock.berth
	var/target_id = station_dock.docking_target.id
	TEST_ASSERT(!navigation.request_station_boarding(target_id), "Physical boarding must wait while both M berths are busy")

	var/obj/machinery/computer/overmap_drop_pod_console/console
	for(var/obj/machinery/computer/overmap_drop_pod_console/candidate as anything in SSmachines.get_machines_by_type(/obj/machinery/computer/overmap_drop_pod_console))
		if(candidate.current_vessel() == shershen)
			console = candidate
			break
	TEST_ASSERT_NOTNULL(console, "The ship must carry a working launch console")
	var/mob/living/carbon/human/consistent/operator = allocate(/mob/living/carbon/human/consistent, get_turf(console))
	var/list/launch_data = console.ui_data(operator)
	TEST_ASSERT(launch_data["launch_ready"] && (target_id in launch_data["drop_sites"]), "The drop console must offer Cyberiad while its M berths are busy")
	TEST_ASSERT_EQUAL(length(shershen.drop_launchers), 5, "Five mapped racks must support the whole ten-person team")
	var/obj/machinery/overmap_drop_launcher/nukeops/rack = shershen.drop_launchers[1]
	TEST_ASSERT(istype(rack) && rack.assemble_pod(), "A mapped assault rack must accept an assembly order with its shipped iron")
	var/assembly_deadline = world.time + 15 SECONDS
	UNTIL(rack.mounted_pod() || world.time >= assembly_deadline)
	var/obj/structure/closet/overmap_drop_pod/nukeops/pod = rack.mounted_pod()
	TEST_ASSERT(istype(pod), "The rack must assemble a capsule capable of carrying the bomb")
	allocated += pod
	var/obj/machinery/nuclearbomb/syndicate/shershen/bomb = nuke_team.tracked_nuke
	TEST_ASSERT(istype(bomb) && shershen.is_in_shuttle_bounds(bomb), "The assigned bomb must be the actual Shershen payload")
	allocated += bomb
	TEST_ASSERT(bomb.r_code == nuke_team.memorized_code && bomb.r_code != NUKE_CODE_UNSET, "The team's code must unlock the assigned bomb")
	TEST_ASSERT(!bomb.anchored, "The team must be able to move the bomb before recovering the station disk")
	var/turf/pad = get_turf(pod)
	var/turf/loading_tile
	for(var/direction in GLOB.cardinals)
		var/turf/candidate = get_step(pad, direction)
		if(isfloorturf(candidate) && !candidate.is_blocked_turf())
			loading_tile = candidate
			break
	TEST_ASSERT_NOTNULL(loading_tile, "The mapped rack needs a clear neighbouring loading tile")
	operator.forceMove(loading_tile)
	operator.mock_client = allocate(/datum/client_interface)
	bomb.forceMove(loading_tile)
	var/mob/previous_usr = usr
	bomb.set_anchored(TRUE)
	usr = operator
	bomb.MouseDrop(pod)
	usr = previous_usr
	TEST_ASSERT_EQUAL(bomb.loc, loading_tile, "The assault pod must refuse to take a secured bomb")
	bomb.set_anchored(FALSE)
	usr = operator
	bomb.MouseDrop(pod)
	usr = previous_usr
	TEST_ASSERT_EQUAL(bomb.loc, pod, "A nearby crew member must be able to stow the bomb in the open capsule")
	var/mob/living/carbon/human/consistent/passenger = allocate(/mob/living/carbon/human/consistent, pad)
	var/mob/living/carbon/human/consistent/second_passenger = allocate(/mob/living/carbon/human/consistent, pad)
	TEST_ASSERT(pod.close(operator), "The crew must be able to close the loaded capsule")
	TEST_ASSERT(passenger.loc == pod && second_passenger.loc == pod && bomb.loc == pod, "The capsule must take two passengers and their released bomb")
	TEST_ASSERT_EQUAL(bomb.ui_status(passenger, bomb.ui_state(passenger)), UI_CLOSE, "The bomb must remain inaccessible inside the capsule")
	operator.forceMove(get_turf(console))
	TEST_ASSERT(console.launch_pod(navigation, pod, target_id, "site", operator), "The console must launch at the station when docking is blocked")
	var/datum/overmap/drop_flight/flight = pod.flight
	TEST_ASSERT(flight?.result == "flying" && !pod.can_open(passenger), "The native flight must seal the capsule during transit")
	allocated += flight
	var/landing_deadline = flight.arrives_at + 10 SECONDS
	UNTIL(flight.result != "flying" || world.time >= landing_deadline)
	TEST_ASSERT_EQUAL(flight.result, "landed", "The native flight timer must land the capsule on Cyberiad")
	var/turf/landing = get_turf(pod)
	TEST_ASSERT(is_station_level(landing.z) && istype(get_area(landing), /area/station), "The capsule must land on a station deck")
	TEST_ASSERT(pod.open(passenger), "Touchdown must allow the passenger to open the hatch")
	TEST_ASSERT(passenger.loc == landing && second_passenger.loc == landing && bomb.loc == landing, "The passengers and bomb must exit onto Cyberiad together")
	TEST_ASSERT_EQUAL(station_slot.active_berth, occupied_berth, "The capsule must leave the competing berth occupied")
	TEST_ASSERT(!navigation.docked && shershen.get_docked() == navigation.flight_berth, "The Shershen must stay in flight throughout the assault insertion")
	return TRUE

/datum/unit_test/overmap_nukeops/proc/clear_station_occupancy()
	qdel(berth_occupant, force = TRUE)
	qdel(occupied_berth, force = TRUE)
	berth_occupant = null
	occupied_berth = null

/// Check the real ruleset constructors and the loaded crew starting tiles.
/datum/unit_test/overmap_nukeops/proc/verify_team_capacity()
	var/list/operative_rulesets = list(
		/datum/dynamic_ruleset/roundstart/nukies,
		/datum/dynamic_ruleset/midround/from_ghosts/nukies,
	)
	for(var/ruleset_type in operative_rulesets)
		var/datum/dynamic_ruleset/live_ruleset = allocate(ruleset_type, list())
		TEST_ASSERT_EQUAL(live_ruleset.get_antag_cap(60, live_ruleset.max_antag_cap || live_ruleset.min_antag_cap), 10, "Cyberiad Overmap must offer ten slots for [live_ruleset.config_tag]")
		TEST_ASSERT_EQUAL(live_ruleset.get_antag_cap(60, live_ruleset.min_antag_cap), 5, "The larger team must still start with the existing minimum")
		TEST_ASSERT_EQUAL(live_ruleset.get_antag_cap(200, live_ruleset.min_antag_cap), 10, "High population must not make the minimum exceed the ten available slots")
		var/datum/dynamic_ruleset/exported_ruleset = allocate(ruleset_type)
		TEST_ASSERT_EQUAL(exported_ruleset.get_antag_cap(60, exported_ruleset.max_antag_cap || exported_ruleset.min_antag_cap), 5, "Exported defaults must keep the original maximum")

	var/list/clown_rulesets = list(
		/datum/dynamic_ruleset/roundstart/nukies/clown,
		/datum/dynamic_ruleset/midround/from_ghosts/nukies/clown,
	)
	for(var/ruleset_type in clown_rulesets)
		var/datum/dynamic_ruleset/ruleset = allocate(ruleset_type, list())
		TEST_ASSERT_EQUAL(ruleset.get_antag_cap(60, ruleset.max_antag_cap || ruleset.min_antag_cap), 5, "The clown variant must retain its original maximum")

	var/list/operative_starts = list()
	for(var/turf/start as anything in GLOB.nukeop_base_start)
		TEST_ASSERT(isopenturf(start), "Each operative needs a walkable starting tile at the base")
		operative_starts |= start
	TEST_ASSERT_EQUAL(length(operative_starts), 10, "Every ordinary team index must have its own base start")
	TEST_ASSERT_EQUAL(length(GLOB.nukeop_base_leader_start), 1, "The base must have its separate leader start")
	TEST_ASSERT(!(GLOB.nukeop_base_leader_start[1] in operative_starts), "The leader must not overlap an ordinary base start")

	var/datum/turf_reservation/elevator = SSmapping.lazy_load_template(LAZY_TEMPLATE_KEY_NUKIEELEVATOR)
	TEST_ASSERT_NOTNULL(elevator, "The roundstart elevator must load")
	var/list/elevator_starts = list()
	for(var/turf/start as anything in GLOB.nukeop_elevator_start)
		TEST_ASSERT(isopenturf(start) && (start in elevator.reserved_turfs), "Each elevator start must be a walkable tile in the loaded elevator")
		elevator_starts |= start
	TEST_ASSERT_EQUAL(length(elevator_starts), 10, "The roundstart elevator must have ten distinct starting tiles")

/// Exercise the player helm and wait for the native move and approach to finish.
/datum/unit_test/overmap_nukeops/proc/leave_berth(datum/overmap/navigation/space/navigation)
	if(!navigation.sail())
		return FALSE
	var/departure_deadline = world.time + 40 SECONDS
	UNTIL((!navigation.docked && !navigation.berth_operation) || world.time >= departure_deadline)
	return !navigation.docked && !navigation.berth_operation && shershen.get_docked() == navigation.flight_berth

/datum/unit_test/overmap_nukeops/proc/engine_status()
	var/list/nozzle_status = list()
	for(var/obj/machinery/power/shuttle_engine/engine as anything in shershen.engine_list)
		var/obj/machinery/atmospherics/components/unary/ship_engine_heater/feed = engine.combustion_feed?.resolve()
		var/reason = feed ? feed.unavailable_reason() || "ready" : "unbound"
		nozzle_status += "[COORD(engine)] [reason]"
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/reactor = shershen.propulsion_core()
	var/obj/machinery/overmap_combat_power/distributor = shershen.combat_power_ref?.resolve()
	var/area/distributor_area = get_area(distributor)
	var/obj/machinery/power/apc/distributor_apc = distributor_area?.apc
	var/datum/powernet/distributor_grid = distributor_apc?.terminal?.powernet
	return "Core [reactor?.output]. Nozzles [jointext(nozzle_status, ", ")]. Distributor [distributor?.available_watts], routing [distributor?.can_route(shershen)], APC operating [distributor_apc?.operating], net [distributor_grid?.avail]/[distributor_grid?.load]."

/datum/unit_test/overmap_nukeops/proc/discard_shershen()
	clear_station_occupancy()
	if(reserved_arrivals_berth)
		reserved_arrivals_berth.berth_reservation?.release(src)
		reserved_arrivals_berth = null
	if(QDELETED(shershen))
		return
	var/datum/overmap/navigation/space/navigation = shershen.get_navigation()
	var/datum/overmap/site/space/nukeops_base/base_dock = navigation?.sector?.sites["nukeops_base"]
	var/obj/docking_port/stationary/overmap_berth/standard/base_slot = base_dock?.berth
	if(navigation?.docked && navigation.set_engines_running(TRUE))
		var/departure_deadline = world.time + 15 SECONDS
		UNTIL(navigation.propulsion_available() || world.time >= departure_deadline)
		if(navigation.propulsion_available())
			navigation.depart(instant = TRUE)
	qdel(shershen, force = TRUE)
	if(!QDELETED(base_slot) && !base_slot.active_berth)
		qdel(base_slot, force = TRUE)
	shershen = null
	nuke_team = null
