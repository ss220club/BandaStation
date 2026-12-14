/// Pause the real native preflight at a deterministic point; retain all movement and occupancy checks.
/obj/docking_port/mobile/overmap_ship/unit_test_docking
	width = 2
	height = 3
	/// One-shot callback run inside the real native preflight, after its yield.
	var/datum/callback/preflight_action
	/// The ascent had already started when native cleanup first gained a chance to yield.
	var/launched_before_cleanup = FALSE

/obj/docking_port/mobile/overmap_ship/unit_test_docking/cleanup_runway(obj/docking_port/stationary/new_dock, list/old_turfs, list/new_turfs, list/areas_to_move, list/underlying_areas, list/moved_atoms, rotation, movement_direction, area/fallback_area, list/shuttle_depths)
	var/datum/overmap/navigation/space/navigation = get_navigation()
	if(navigation?.berth_operation?.departing)
		launched_before_cleanup = !!navigation.planet_ascent?.liftoff
	return ..()

/obj/docking_port/mobile/overmap_ship/unit_test_docking/preflight_check(list/old_turfs, list/new_turfs, list/areas_to_move, list/underlying_areas, rotation)
	. = ..()
	if(. || !preflight_action)
		return
	var/datum/callback/action = preflight_action
	preflight_action = null
	sleep(0)
	action.Invoke()

/obj/docking_port/mobile/overmap_ship/unit_test_docking/Destroy(force)
	preflight_action = null
	return ..()

/// A small real shuttle and two physical berths, without loading a map template.
/area/space/overmap_flight/unit_test_docking
	area_flags_mapping = NONE

/// Hull area of the fixture shuttle.
/area/shuttle/overmap_ship/unit_test_docking
	area_flags_mapping = NONE

/// A free physical berth belongs to a charted destination. Dispatcher tests publish the berth itself.
/datum/unit_test/overmap_berth_fixture
	abstract_type = /datum/unit_test/overmap_berth_fixture
	/// Set when the scenario registers its own receiving facility or supplies its own pad parent.
	var/standalone_fixture_berth = FALSE

/datum/unit_test/overmap_berth_fixture/proc/chart_berth(datum/overmap/navigation/space/navigation, obj/docking_port/stationary/bay, id, label)
	RETURN_TYPE(/datum/overmap/site/space)
	var/datum/overmap/sector/space/chart = navigation.sector
	var/datum/overmap/site/space/destination = allocate(__IMPLIED_TYPE__)
	destination.id = id
	destination.name = label
	destination.sector_x = navigation.motion.sector_x
	destination.sector_y = navigation.motion.sector_y
	chart.sites[id] = destination
	var/datum/overmap/site/space/berth = destination
	if(!standalone_fixture_berth)
		chart.add_pads(destination, 1)
		berth = destination.pads[1]
		allocated += berth
	berth.physical_docking = TRUE
	berth.berth = bay
	return berth

/// Shared fixture: a two-by-three shuttle with a real engine and a physical bay in reserved space.
/datum/unit_test/overmap_docking
	parent_type = /datum/unit_test/overmap_berth_fixture
	abstract_type = /datum/unit_test/overmap_docking
	/// Most scenarios only need the ship's deck. Ceiling tests also reserve the level above it.
	var/reservation_decks = 1
	/// Reserved space holding the fixture; released in Destroy().
	var/datum/turf_reservation/space
	/// The fixture shuttle.
	var/obj/docking_port/mobile/overmap_ship/unit_test_docking/ship
	/// Shared station bay the ship docks at.
	var/obj/docking_port/stationary/overmap_berth/bay
	/// Native evacuation home port on the same turf as the bay.
	var/obj/docking_port/stationary/home
	/// A specialized fixture may provide a headless pilot instead of a connected client.
	var/navigation_type = /datum/overmap/navigation/space
	/// Overmap navigation of the fixture ship, registered in its own sector.
	var/datum/overmap/navigation/space/navigation
	/// Docking site backed by the bay.
	var/datum/overmap/site/space/site
	/// Flight-level exterior area covering the reservation.
	var/area/space/overmap_flight/exterior
	/// Area of the fixture hull tiles.
	var/area/shuttle/overmap_ship/hull_area
	/// Native stationary port ID counters, restored after the test.
	var/list/stationary_ids
	/// Native mobile port ID counters, restored after the test.
	var/list/mobile_ids
	/// Reserved turf -> its area before the fixture took it over.
	var/list/original_areas = list()

/datum/unit_test/overmap_docking/New()
	..()
	stationary_ids = SSshuttle.assoc_stationary.Copy()
	mobile_ids = SSshuttle.assoc_mobile.Copy()
	space = SSmapping.request_turf_block_reservation(18, 10, z_size = reservation_decks)
	exterior = new /area/space/overmap_flight/unit_test_docking
	hull_area = new /area/shuttle/overmap_ship/unit_test_docking
	allocated += exterior
	allocated += hull_area
	for(var/turf/tile as anything in space.reserved_turfs)
		original_areas[tile] = get_area(tile)
		tile.change_area(get_area(tile), exterior)
	var/turf/corner = space.bottom_left_turfs[reservation_decks]
	var/turf/anchor = locate(corner.x + 2, corner.y + 2, corner.z)
	for(var/turf/tile as anything in block(anchor, locate(anchor.x + 1, anchor.y + 2, anchor.z)))
		tile = tile.ChangeTurf(/turf/open/floor/plating)
		tile.change_area(get_area(tile), hull_area)
	anchor = locate(corner.x + 2, corner.y + 2, corner.z)
	ship = allocate(/obj/docking_port/mobile/overmap_ship/unit_test_docking, anchor, list(hull_area))
	ship.register()
	for(var/turf/tile as anything in ship.return_ordered_turfs(ship.x, ship.y, ship.z, ship.dir))
		TEST_ASSERT_EQUAL(get_area(tile), hull_area, "Every fixture hull tile must belong to the shuttle area")
		ship.underlying_areas_by_turf[tile] = exterior
	var/obj/machinery/power/shuttle_engine/engine = allocate(/obj/machinery/power/shuttle_engine, anchor)
	engine.anchored = TRUE
	engine.engine_state = initial(engine.engine_state)
	engine.connect_to_shuttle(TRUE, ship)
	var/datum/overmap/ship/entity = allocate(/datum/overmap/ship, ship)
	entity.navigation = allocate(navigation_type, ship)
	navigation = entity.navigation
	navigation.exterior = exterior
	navigation.preparing = FALSE
	var/datum/overmap/sector/space/fixture_sector = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT(fixture_sector.register(ship.shuttle_id, navigation), "The fixture hull must join its private sector.")
	var/turf/destination = locate(corner.x + 11, corner.y + 5, corner.z)
	bay = allocate(/obj/docking_port/stationary/overmap_berth, destination)
	bay.width = ship.width
	bay.height = ship.height
	bay.setDir(EAST)
	home = allocate(/obj/docking_port/stationary, destination)
	site = chart_berth(navigation, bay, "unit_test_dock", "Unit test bay")
	navigation.selected_site_id = site.id
	navigation.prepared_site = site

/// Place an actual registered thruster on a hull tile, facing out through dir.
/datum/unit_test/overmap_docking/proc/spawn_thruster(x, y, dir)
	var/turf/tile = locate(x, y, ship.z)
	var/obj/machinery/ship_engine/thruster/thruster = allocate(/obj/machinery/ship_engine/thruster, tile)
	thruster.setDir(dir)
	thruster.connect_to_shuttle(FALSE, ship)
	return thruster

/// Symmetric six-nozzle arrangement with the native unmetered equipment policy.
/datum/unit_test/overmap_docking/proc/install_flight_thrusters()
	hull_area.requires_power = FALSE
	spawn_thruster(ship.x, ship.y, EAST)
	spawn_thruster(ship.x, ship.y + 2, EAST)
	spawn_thruster(ship.x + 1, ship.y, WEST)
	spawn_thruster(ship.x + 1, ship.y + 2, WEST)
	spawn_thruster(ship.x, ship.y + 2, NORTH)
	spawn_thruster(ship.x + 1, ship.y + 2, NORTH)

/datum/unit_test/overmap_docking/Destroy()
	qdel(navigation)
	qdel(ship, force = TRUE)
	qdel(bay, force = TRUE)
	qdel(home, force = TRUE)
	// Native registration keeps counters after ports are deleted.
	SSshuttle.assoc_stationary = stationary_ids
	SSshuttle.assoc_mobile = mobile_ids
	stationary_ids = null
	mobile_ids = null
	navigation = null
	ship = null
	bay = null
	home = null
	site = null
	for(var/turf/tile as anything in original_areas)
		tile.change_area(get_area(tile), original_areas[tile])
	original_areas.Cut()
	qdel(space)
	space = null
	return ..()

/// The radar chart rotates its outline from nose-up even when the mapped nose points east.
/datum/unit_test/overmap_docking/east_facing_radar_outline/Run()
	ship.setDir(NORTH)
	ship.preferred_direction = EAST
	var/turf/nose_corner = locate(ship.x + 1, ship.y + 2, ship.z)
	nose_corner.change_area(hull_area, exterior)
	var/list/outline = ship.radar_hull_outline()
	TEST_ASSERT_EQUAL(length(outline), 2, "The east-facing hull must have one radar row per mapped column")
	var/list/bow = outline[1]
	var/list/stern = outline[2]
	TEST_ASSERT_EQUAL(bow[2] - bow[1] + 1, 2, "The narrower eastern bow must appear at the top")
	TEST_ASSERT_EQUAL(stern[2] - stern[1] + 1, 3, "The wider western stern must appear at the bottom")

/// The shuttle's movement force must reach a zombie passenger without interrupting mooring.
/datum/unit_test/overmap_docking/zombie_passenger/Run()
	var/mob/living/carbon/human/consistent/passenger = allocate(__IMPLIED_TYPE__, get_turf(ship))
	passenger.set_species(/datum/species/zombie)
	TEST_ASSERT(navigation.dock(instant = TRUE, station_authorized = TRUE), "A zombie passenger must arrive with the hull: [navigation.status]")
	TEST_ASSERT_EQUAL(get_turf(passenger), get_turf(bay), "The passenger must arrive on the target berth")
	TEST_ASSERT_EQUAL(passenger.spec_stun(4 SECONDS), 4 SECONDS, "The uninfected zombie's stun handler must return the species-adjusted duration")

/// A faulty cargo item still travels on both legs, and records which cleanup callbacks ran.
/obj/item/unit_test_docking_fault
	/// Fail the arrival notification on the outward leg.
	var/after_moves = 0
	/// Fail the final notification on the return leg.
	var/late_moves = 0

/obj/item/unit_test_docking_fault/afterShuttleMove(turf/old_turf, list/movement_force, shuttle_dir, shuttle_preferred_direction, move_dir, rotation)
	. = ..()
	after_moves++
	if(after_moves == 1)
		throw EXCEPTION("Unit test cargo failure after arrival")

/obj/item/unit_test_docking_fault/lateShuttleMove(turf/old_turf, list/movement_force, move_dir)
	. = ..()
	late_moves++
	if(late_moves == 2)
		throw EXCEPTION("Unit test cargo failure during departure cleanup")

/// Isolated errors after takeoff must leave the physical and overmap berths in agreement.
/datum/unit_test/overmap_docking/cargo_callback_failure/Run()
	var/obj/item/unit_test_docking_fault/cargo = allocate(__IMPLIED_TYPE__, get_turf(ship))
	var/obj/item/wrench/tool = allocate(__IMPLIED_TYPE__, get_step(ship, NORTH))
	// Isolate the callback order from space wind on the open test deck.
	cargo.anchored = TRUE
	tool.anchored = TRUE
	tool.setDir(ship.dir)
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The hull needs working propulsion to depart")
	TEST_ASSERT(navigation.dock(instant = TRUE, station_authorized = TRUE), "A cargo arrival callback must not cancel the committed move: [navigation.status]")
	TEST_ASSERT_EQUAL(ship.get_docked(), bay, "The hull must be physically docked")
	TEST_ASSERT_EQUAL(navigation.docked, site, "The helm must publish the occupied berth")
	TEST_ASSERT_EQUAL(site.berth_reservation?.ship, navigation, "The berth must remain reserved for this hull")
	TEST_ASSERT_EQUAL(tool.dir, EAST, "Cargo on a later hull tile must still rotate toward the east-facing berth")
	TEST_ASSERT_EQUAL(cargo.late_moves, 1, "Late cleanup must still run after the earlier callback fails")
	var/mob/living/carbon/human/consistent/passenger = allocate(__IMPLIED_TYPE__, get_turf(tool))
	passenger.pressure_resistance = INFINITY
	ship.movement_force = list("KNOCKDOWN" = 20 SECONDS, "THROW" = 0)
	TEST_ASSERT(navigation.depart(instant = TRUE), "A cargo departure callback must not strand the hull: [navigation.status]")
	TEST_ASSERT_EQUAL(ship.get_docked(), navigation.flight_berth, "The hull must return to its flight berth")
	TEST_ASSERT_EQUAL(get_turf(cargo), get_turf(ship), "The faulty item must return with the hull")
	TEST_ASSERT_EQUAL(cargo.late_moves, 2, "The failing departure callback must have run")
	TEST_ASSERT(ship.is_in_shuttle_bounds(passenger) && get_turf(passenger) == get_turf(tool), "The passenger must return on the tool's hull tile")
	TEST_ASSERT(passenger.IsParalyzed(), "The movement force must still reach a passenger processed after the faulty cargo")
	TEST_ASSERT(!site.berth_reservation && !navigation.docked && !navigation.preparing && !navigation.berth_operation, "Departure must release the berth and the helm")

/// Fail on opposite sides of the actual relocation. Retrying the hook would repeat its side effects.
/obj/item/unit_test_transfer_fault
	/// Number of times the ship asked this item to move.
	var/transfer_calls = 0
	/// Successful physical relocations, including when a subsequent notification throws.
	var/relocations = 0

/obj/item/unit_test_transfer_fault/onShuttleMove(turf/new_turf, turf/old_turf, list/movement_force, move_dir, obj/docking_port/stationary/old_dock, obj/docking_port/mobile/moving_dock)
	transfer_calls++
	if(transfer_calls == 1)
		throw EXCEPTION("Unit test item failed before moving")
	. = ..()
	throw EXCEPTION("Unit test item failed after moving")

/obj/item/unit_test_transfer_fault/abstract_move(atom/destination)
	. = ..()
	relocations++
	if(transfer_calls == 1)
		throw EXCEPTION("Unit test notification failed after the recovery moved the item")

/// Check the complete, rotated footprint after each leg, including the vacated tiles.
/datum/unit_test/overmap_docking/hull_transfer
	abstract_type = /datum/unit_test/overmap_docking/hull_transfer
	/// Cargo midway through the native traversal.
	var/cargo_type = /obj/item/wrench

/datum/unit_test/overmap_docking/hull_transfer/Run()
	var/list/flight_tiles = ship.return_ordered_turfs(ship.x, ship.y, ship.z, ship.dir)
	var/list/berth_tiles = ship.return_ordered_turfs(bay.x, bay.y, bay.z, bay.dir)
	var/middle = 3
	var/last = length(flight_tiles)
	var/list/hull_types = list()
	for(var/turf/tile as anything in flight_tiles)
		hull_types += tile.type
	var/obj/item/cargo = allocate(cargo_type, flight_tiles[middle])
	cargo.anchored = TRUE // This test checks relocation independently of pressure differences on the open test deck.
	var/mob/living/carbon/human/consistent/passenger = allocate(__IMPLIED_TYPE__, flight_tiles[last])
	passenger.pressure_resistance = INFINITY // Keep space wind from moving the passenger off the exposed deck.
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The round trip requires functioning propulsion")
	for(var/leg in 1 to 2)
		var/arriving = leg == 1
		var/list/from_tiles = arriving ? flight_tiles : berth_tiles
		var/list/to_tiles = arriving ? berth_tiles : flight_tiles
		var/completed = arriving ? navigation.dock(instant = TRUE, station_authorized = TRUE) : navigation.depart(instant = TRUE)
		TEST_ASSERT(completed, "An occupant fault must not interrupt leg [leg]: [navigation.status]")
		for(var/index in 1 to last)
			var/turf/destination = to_tiles[index]
			var/turf/source = from_tiles[index]
			TEST_ASSERT(destination.type == hull_types[index] && get_area(destination) == hull_area && ship.has_docking_layer(destination), "Leg [leg] left hull tile [index] behind")
			TEST_ASSERT(get_area(source) == exterior && !isshuttleturf(source), "Leg [leg] left a duplicate hull tile at [COORD(source)]")
		var/turf/expected_cargo_tile = to_tiles[middle]
		TEST_ASSERT_EQUAL(get_turf(cargo), expected_cargo_tile, "Leg [leg] cargo at [COORD(cargo)] must arrive at [COORD(expected_cargo_tile)]")
		var/turf/expected_passenger_tile = to_tiles[last]
		TEST_ASSERT_EQUAL(get_turf(passenger), expected_passenger_tile, "Leg [leg] passenger at [COORD(passenger)] must arrive at [COORD(expected_passenger_tile)]")
		TEST_ASSERT_EQUAL(ship.get_docked(), arriving ? bay : navigation.flight_berth, "The native port must agree with the completed move")
		TEST_ASSERT_EQUAL(navigation.docked, arriving ? site : null, "The helm must agree with the physical berth")
		TEST_ASSERT_EQUAL(site.berth_reservation?.ship, arriving ? navigation : null, "Only the docked hull may hold the berth")
		TEST_ASSERT(!navigation.relocating && !navigation.berth_operation && !navigation.preparing, "The helm must be available after each leg")
		if(istype(cargo, /obj/item/unit_test_transfer_fault))
			var/obj/item/unit_test_transfer_fault/faulty = cargo
			TEST_ASSERT_EQUAL(faulty.transfer_calls, leg, "A failed move hook must never be replayed")
			TEST_ASSERT_EQUAL(faulty.relocations, leg, "An item already at its destination must only be moved once")

/datum/unit_test/overmap_docking/hull_transfer/preparation
	/// Both the approach and the departure must encounter the injected engine fault.
	var/preparations = 0

/datum/unit_test/overmap_docking/hull_transfer/preparation/Run()
	var/obj/machinery/power/shuttle_engine/engine = ship.engine_list[1]
	RegisterSignal(engine, COMSIG_ATOM_BEFORE_SHUTTLE_MOVE, PROC_REF(fail_preparation))
	..()
	TEST_ASSERT_EQUAL(preparations, 2, "The real engine's preparation hook must have run on both legs")

/datum/unit_test/overmap_docking/hull_transfer/preparation/proc/fail_preparation(datum/source)
	SIGNAL_HANDLER
	preparations++
	throw EXCEPTION("Unit test engine failed during preparation")

/datum/unit_test/overmap_docking/hull_transfer/movement
	cargo_type = /obj/item/unit_test_transfer_fault

/datum/unit_test/overmap_docking/hull_transfer/airblock/Run()
	var/list/tiles = ship.return_ordered_turfs(ship.x, ship.y, ship.z, ship.dir)
	var/turf/middle = tiles[3]
	var/turf/open/indestructible/airblock/barrier = middle.ChangeTurf(/turf/open/indestructible/airblock, middle.baseturfs, CHANGETURF_IGNORE_AIR)
	TEST_ASSERT(isnull(barrier.air) && barrier.blocks_air, "The fixture must start with an air barrier without a gas mixture")
	..()
	TEST_ASSERT(istype(barrier) && isnull(barrier.air) && barrier.blocks_air, "The same air barrier must return without creating air")

/// Both of the object's overridable move hooks fail before assigning its new location.
/obj/item/unit_test_immovable_cargo
	anchored = TRUE
	resistance_flags = SHUTTLE_CRUSH_PROOF
	/// Recovery attempts from its original turf.
	var/attempts = 0
	/// Arrival notifications after the native location change.
	var/arrivals = 0

/obj/item/unit_test_immovable_cargo/onShuttleMove()
	throw EXCEPTION("Unit test immovable cargo failed its move hook")

/obj/item/unit_test_immovable_cargo/abstract_move(atom/destination)
	attempts++
	throw EXCEPTION("Unit test immovable cargo refused recovery")

/obj/item/unit_test_immovable_cargo/afterShuttleMove()
	. = ..()
	arrivals++

/datum/unit_test/overmap_docking/hull_transfer/immovable_cargo/Run()
	var/turf/origin = get_step(ship, NORTH)
	var/obj/item/unit_test_immovable_cargo/stuck = allocate(__IMPLIED_TYPE__, origin)
	..()
	TEST_ASSERT_EQUAL(stuck.loc, origin, "The item with two failing hooks must make the round trip")
	TEST_ASSERT_EQUAL(stuck.attempts, 2, "Each leg may try the item's custom recovery once")
	TEST_ASSERT_EQUAL(stuck.arrivals, 2, "The recovered item must receive each arrival once")

/// Two attachments on the same tile request a special move. One can fail independently of the other.
/datum/component/unit_test_shuttle_attachment
	can_transfer = TRUE
	dupe_mode = COMPONENT_DUPE_ALLOWED
	/// Fail this attachment's notifications while the other one continues.
	var/faulty = FALSE
	/// Number of special moves delivered after all preparation listeners have run.
	var/moves = 0

/datum/component/unit_test_shuttle_attachment/RegisterWithParent()
	RegisterSignal(parent, COMSIG_SHUTTLE_TURF_SHOULD_MOVE_SPECIAL, PROC_REF(prepare))
	RegisterSignal(parent, COMSIG_SHUTTLE_TURF_ON_MOVE_SPECIAL, PROC_REF(move_attachment))

/datum/component/unit_test_shuttle_attachment/UnregisterFromParent()
	UnregisterSignal(parent, list(COMSIG_SHUTTLE_TURF_SHOULD_MOVE_SPECIAL, COMSIG_SHUTTLE_TURF_ON_MOVE_SPECIAL))

/datum/component/unit_test_shuttle_attachment/PostTransfer(datum/new_parent)
	return NONE

/datum/component/unit_test_shuttle_attachment/proc/prepare(datum/source)
	SIGNAL_HANDLER
	if(faulty)
		throw EXCEPTION("Unit test turf listener failed during preparation")
	return TRUE

/datum/component/unit_test_shuttle_attachment/proc/move_attachment(datum/source)
	SIGNAL_HANDLER
	moves++
	if(faulty)
		throw EXCEPTION("Unit test turf listener failed during transfer")

/// Fail the physical transfer of a different component before its source registrations are removed.
/datum/component/unit_test_stuck_attachment
	can_transfer = TRUE

/datum/component/unit_test_stuck_attachment/PreTransfer(datum/new_parent)
	throw EXCEPTION("Unit test attachment could not detach")

/datum/unit_test/overmap_docking/hull_transfer/turf_attachments/Run()
	var/turf/tile = get_step(ship, NORTH)
	var/datum/component/stuck = tile.AddComponent(/datum/component/unit_test_stuck_attachment)
	var/datum/component/unit_test_shuttle_attachment/broken = tile.AddComponent(/datum/component/unit_test_shuttle_attachment)
	var/datum/component/unit_test_shuttle_attachment/working = tile.AddComponent(/datum/component/unit_test_shuttle_attachment)
	broken.faulty = TRUE
	allocated += list(stuck, broken, working)
	..()
	TEST_ASSERT_EQUAL(broken.moves, 2, "The failing listener must encounter both transfers")
	TEST_ASSERT_EQUAL(working.moves, 2, "The healthy attachment must receive both special moves")
	TEST_ASSERT_EQUAL(working.parent, tile, "The healthy attachment must return on the same hull tile")

/// Nearby machinery can observe a tile replacement or an area change in the middle of copying the hull.
/datum/unit_test/overmap_docking/hull_transfer/tile_observer
	/// Each observed change schedules a second, failing post-change notification.
	var/tile_changes = 0
	var/post_changes = 0
	/// Changes reported after the area has already acquired the tile.
	var/area_changes = 0
	/// Each stationary port sees its underlying flight or berth tile initialized on arrival.
	var/occupant_notifications = 0

/datum/unit_test/overmap_docking/hull_transfer/tile_observer/Run()
	var/turf/flight = get_turf(ship)
	var/turf/berth = get_turf(bay)
	RegisterSignal(flight, COMSIG_TURF_CHANGE, PROC_REF(fail_tile_change))
	RegisterSignal(berth, COMSIG_TURF_CHANGE, PROC_REF(fail_tile_change))
	RegisterSignal(hull_area, COMSIG_AREA_TURF_ADDED, PROC_REF(fail_area_change))
	RegisterSignal(bay, COMSIG_MOVABLE_TURF_INITIALIZING, PROC_REF(fail_occupant_notification))
	RegisterSignal(navigation.flight_berth, COMSIG_MOVABLE_TURF_INITIALIZING, PROC_REF(fail_occupant_notification))
	..()
	UnregisterSignal(flight, COMSIG_TURF_CHANGE)
	UnregisterSignal(berth, COMSIG_TURF_CHANGE)
	UnregisterSignal(hull_area, COMSIG_AREA_TURF_ADDED)
	UnregisterSignal(bay, COMSIG_MOVABLE_TURF_INITIALIZING)
	UnregisterSignal(navigation.flight_berth, COMSIG_MOVABLE_TURF_INITIALIZING)
	TEST_ASSERT(tile_changes >= 2 && area_changes >= 2, "Both legs must reach the failing map observers")
	TEST_ASSERT_EQUAL(post_changes, tile_changes, "Each replaced tile must still run its queued notification")
	TEST_ASSERT(occupant_notifications >= 2, "Both stationary ports must see the arriving hull floor")

/datum/unit_test/overmap_docking/hull_transfer/tile_observer/proc/fail_tile_change(turf/source, path, list/bases, flags, list/callbacks)
	SIGNAL_HANDLER
	tile_changes++
	callbacks += CALLBACK(src, PROC_REF(fail_post_change))
	throw EXCEPTION("Unit test machinery observed a changing tile")

/datum/unit_test/overmap_docking/hull_transfer/tile_observer/proc/fail_post_change(turf/replacement)
	post_changes++
	throw EXCEPTION("Unit test machinery failed after a tile changed")

/datum/unit_test/overmap_docking/hull_transfer/tile_observer/proc/fail_area_change(area/source)
	SIGNAL_HANDLER
	area_changes++
	throw EXCEPTION("Unit test machinery observed a changing area")

/datum/unit_test/overmap_docking/hull_transfer/tile_observer/proc/fail_occupant_notification(atom/movable/source)
	SIGNAL_HANDLER
	occupant_notifications++
	throw EXCEPTION("Unit test machinery failed when its turf was initialized")

/// A failed copy that also invalidates the receiver's ownership. Even recovery must refuse this move.
/turf/open/floor/plating/unit_test_hull_copy_fault
	var/turf/first_destination
	var/fail_after_write = FALSE
	var/saw_partial_copy = FALSE
	/// The partially written copy may also refuse to change its type during rollback.
	var/turf/open/floor/plating/unit_test_hull_copy_fault/original
	var/rejected_rollback = FALSE

/turf/open/floor/plating/unit_test_hull_copy_fault/copyTurf(turf/destination, copy_air = FALSE, flags)
	if(!first_destination)
		return ..()
	saw_partial_copy = isshuttleturf(first_destination)
	if(fail_after_write)
		. = ..()
		var/turf/open/floor/plating/unit_test_hull_copy_fault/partial = destination
		partial.original = src
	destination.change_area(get_area(destination), get_area(src), shuttle_move = TRUE)
	throw EXCEPTION("Unit test structural failure while copying a hull tile")

/turf/open/floor/plating/unit_test_hull_copy_fault/ChangeTurf(path, list/new_baseturfs, flags)
	if(original && (flags & CHANGETURF_SHUTTLE_MOVE))
		original.rejected_rollback = TRUE
		throw EXCEPTION("Unit test partially written tile rejected rollback")
	return ..()

/datum/unit_test/overmap_docking/structural_copy
	abstract_type = /datum/unit_test/overmap_docking/structural_copy
	var/departing = FALSE

/datum/unit_test/overmap_docking/structural_copy/arrival

/datum/unit_test/overmap_docking/structural_copy/departure
	departing = TRUE

/datum/unit_test/overmap_docking/structural_copy/Run()
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The round trip requires working propulsion")
	if(departing)
		TEST_ASSERT(navigation.dock(instant = TRUE, station_authorized = TRUE), "Moor before testing the failed departure")
	var/obj/docking_port/stationary/origin = ship.get_docked()
	var/obj/docking_port/stationary/target = departing ? navigation.flight_berth : bay
	var/list/sources = ship.return_ordered_turfs(ship.x, ship.y, ship.z, ship.dir)
	var/list/targets = ship.return_ordered_turfs(target.x, target.y, target.z, target.dir)
	var/turf/middle = sources[3]
	var/turf/open/floor/plating/unit_test_hull_copy_fault/fault = middle.ChangeTurf(/turf/open/floor/plating/unit_test_hull_copy_fault, middle.baseturfs)
	var/turf/first = targets[1]
	var/turf/open/floor/marked = first.ChangeTurf(/turf/open/floor/iron, first.baseturfs, CHANGETURF_NO_AREA_CHANGE)
	marked.color = COLOR_ORANGE
	var/original_color = marked.color
	var/list/source_bases = list()
	var/list/target_bases = list()
	var/list/target_types = list()
	for(var/index in 1 to length(sources))
		var/turf/source = sources[index]
		var/turf/destination = targets[index]
		source_bases[source] = source.baseturfs
		target_bases[destination] = destination.baseturfs
		target_types[destination] = destination.type
	var/turf/cargo_tile = sources[1]
	var/obj/item/wrench/cargo = allocate(__IMPLIED_TYPE__, cargo_tile)
	cargo.anchored = TRUE
	var/turf/crew_tile = sources[length(sources)]
	var/mob/living/carbon/human/consistent/crew = allocate(__IMPLIED_TYPE__, crew_tile)
	fault.first_destination = first
	fault.fail_after_write = departing
	var/completed = departing ? navigation.depart(instant = TRUE) : navigation.dock(instant = TRUE, station_authorized = TRUE)
	TEST_ASSERT(fault.saw_partial_copy, "The failure must occur after an earlier hull tile has physically been written")
	TEST_ASSERT(!completed, "A receiving tile that changed ownership must refuse the manoeuvre")
	for(var/index in 1 to length(sources))
		var/turf/source = sources[index]
		var/turf/destination = targets[index]
		TEST_ASSERT(ship.has_docking_layer(source) && get_area(source) == hull_area && source.baseturfs == source_bases[source], "Lost source hull tile [index]")
		TEST_ASSERT(destination.type == target_types[destination] && destination.baseturfs == target_bases[destination] && get_area(destination) == exterior && !ship.has_docking_layer(destination), "Failed to restore receiving tile [index]")
	TEST_ASSERT_EQUAL(first.color, original_color, "Restore the landing floor under the first copied tile")
	TEST_ASSERT_EQUAL(fault.rejected_rollback, departing, "A partially written receiver must exercise the native replacement fallback")
	TEST_ASSERT_EQUAL(ship.get_docked(), origin, "The port must stay at the original berth")
	TEST_ASSERT_EQUAL(cargo.loc, cargo_tile, "Cargo on the first tile must stay aboard")
	TEST_ASSERT_EQUAL(crew.loc, crew_tile, "The crew must stay aboard")
	TEST_ASSERT_EQUAL(navigation.docked, departing ? site : null, "Physical and navigation berths must agree")
	TEST_ASSERT_EQUAL(site.berth_reservation?.ship, departing ? navigation : null, "The berth claim must match the failed manoeuvre")
	TEST_ASSERT(!navigation.relocating && !navigation.berth_operation && !navigation.preparing, "A failed manoeuvre must release the helm")
	fault.first_destination = null
	var/retried = departing ? navigation.depart(instant = TRUE) : navigation.dock(instant = TRUE, station_authorized = TRUE)
	TEST_ASSERT(retried && ship.get_docked() == target, "A fresh helm command must move the entire hull")
	for(var/index in 1 to length(targets))
		var/turf/destination = targets[index]
		var/turf/source = sources[index]
		TEST_ASSERT(ship.has_docking_layer(destination) && !ship.has_docking_layer(source) && !isshuttleturf(source), "Retry must move tile [index] exactly once")

/// The fault belongs to the turf type and survives every relocation. Its cargo observes both attempts.
/turf/open/floor/plating/unit_test_persistent_copy/copyTurf(turf/destination, copy_air = FALSE, flags)
	var/obj/item/unit_test_copy_recorder/recorder = locate() in src
	if(recorder)
		recorder.attempted_from += src
		if(length(recorder.attempted_from) == 2)
			. = ..()
			destination.icon_state = initial(icon_state)
	throw EXCEPTION("Unit test hull tile always rejects copying")

/obj/item/unit_test_copy_recorder
	var/list/attempted_from = list()
	var/list/arrived_on = list()
	var/list/arrived_states = list()

/obj/item/unit_test_copy_recorder/afterShuttleMove()
	. = ..()
	var/turf/floor = get_turf(src)
	arrived_on += floor.type
	arrived_states += floor.icon_state

/datum/unit_test/overmap_docking/hull_transfer/persistent_copy
	cargo_type = /obj/item/unit_test_copy_recorder

/datum/unit_test/overmap_docking/hull_transfer/persistent_copy/Run()
	var/list/flight = ship.return_ordered_turfs(ship.x, ship.y, ship.z, ship.dir)
	var/list/berth = ship.return_ordered_turfs(bay.x, bay.y, bay.z, bay.dir)
	var/turf/middle = flight[3]
	middle.ChangeTurf(/turf/open/floor/plating/unit_test_persistent_copy, middle.baseturfs)
	middle.icon_state = "platingdmg1"
	..()
	var/obj/item/unit_test_copy_recorder/recorder = locate() in middle
	TEST_ASSERT_NOTNULL(recorder, "The recorder must come home on the still-faulty tile")
	TEST_ASSERT(compare_list(recorder.attempted_from, list(middle, berth[3])), "The same persistent fault must occur once at each end")
	TEST_ASSERT(compare_list(recorder.arrived_on, list(/turf/open/floor/plating/unit_test_persistent_copy, /turf/open/floor/plating/unit_test_persistent_copy)), "Both legs must deliver the exact defective turf type")
	TEST_ASSERT(compare_list(recorder.arrived_states, list("platingdmg1", "platingdmg1")), "Both legs must deliver the actual surface, including after a partial write")

/// Fail inside the state hook shared by the ordinary copy and the old recovery, after dirtying the receiver.
/turf/closed/wall/r_wall/unit_test_state_fault/copy_turf_state(turf/copy_to_turf)
	var/obj/item/unit_test_copy_recorder/recorder = locate() in src
	if(recorder)
		recorder.attempted_from += src
	var/turf/closed/wall/r_wall/wall = copy_to_turf
	wall.d_state = INTACT
	wall.icon_state = initial(icon_state)
	wall.color = COLOR_BLUE
	wall.alpha = 255
	wall.set_density(FALSE)
	wall.set_opacity(FALSE)
	wall.setDir(turn(dir, 180))
	throw EXCEPTION("Unit test reinforced wall always fails while copying its state")

/datum/unit_test/overmap_docking/state_copy
	abstract_type = /datum/unit_test/overmap_docking/state_copy
	var/start_docked = FALSE
	var/wall_type = /turf/closed/wall/r_wall/unit_test_state_fault
	var/material_type = /datum/material/gold

/datum/unit_test/overmap_docking/state_copy/arrival

/datum/unit_test/overmap_docking/state_copy/departure
	start_docked = TRUE

/datum/unit_test/overmap_docking/state_copy/Run()
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The test ship needs propulsion")
	if(start_docked)
		TEST_ASSERT(navigation.dock(instant = TRUE, station_authorized = TRUE), "Moor before installing the permanently faulty wall")
	var/list/sources = ship.return_ordered_turfs(ship.x, ship.y, ship.z, ship.dir)
	var/turf/middle = sources[3]
	var/turf/closed/wall/r_wall/wall = middle.ChangeTurf(wall_type, middle.baseturfs)
	var/datum/material/material = SSmaterials.get_material(material_type)
	wall.set_custom_materials(list((material) = SHEET_MATERIAL_AMOUNT))
	wall.d_state = COVER
	wall.update_appearance()
	wall.setDir(ship.dir)
	wall.color = COLOR_ORANGE
	wall.alpha = 193
	var/wall_state = wall.icon_state
	var/wall_color = wall.color
	var/obj/item/unit_test_copy_recorder/cargo = allocate(__IMPLIED_TYPE__, wall)
	cargo.anchored = TRUE
	var/mob/living/carbon/human/consistent/crew = allocate(__IMPLIED_TYPE__, sources[length(sources)])
	crew.pressure_resistance = INFINITY
	var/legs = start_docked ? 1 : 2
	for(var/leg in 1 to legs)
		var/arriving = !navigation.docked
		var/obj/docking_port/stationary/target = arriving ? bay : navigation.flight_berth
		var/list/targets = ship.return_ordered_turfs(target.x, target.y, target.z, target.dir)
		var/completed = arriving ? navigation.dock(instant = TRUE, station_authorized = TRUE) : navigation.depart(instant = TRUE)
		TEST_ASSERT(completed, "A hull state exception must allow the manoeuvre to finish: [navigation.status]")
		TEST_ASSERT(length(cargo.attempted_from) == leg && cargo.attempted_from[leg] == sources[3], "Each manoeuvre must encounter the persistent state fault exactly once")
		for(var/index in 1 to length(targets))
			var/turf/destination = targets[index]
			var/turf/source = sources[index]
			TEST_ASSERT(get_area(destination) == hull_area && ship.has_docking_layer(destination), "The destination lost hull tile [index]")
			TEST_ASSERT(get_area(source) == exterior && !isshuttleturf(source), "Hull tile [index] remained at the source")
		wall = targets[3]
		TEST_ASSERT(istype(wall, wall_type) && wall.density && wall.opacity && wall.d_state == COVER, "Recover the same solid, light-blocking, partly dismantled reinforced wall")
		TEST_ASSERT_EQUAL(wall.smoothing_flags, NONE, "A partly dismantled wall must keep its dismantling sprite")
		TEST_ASSERT_EQUAL(wall.icon_state, wall_state, "Undo the partial icon write")
		TEST_ASSERT_EQUAL(wall.color, wall_color, "Recover the hull paint")
		TEST_ASSERT_EQUAL(wall.alpha, 193, "Recover the original opacity")
		TEST_ASSERT_EQUAL(wall.dir, target.dir, "Restore the direction and rotate it with the hull exactly once")
		TEST_ASSERT_EQUAL(wall.custom_materials?[material], SHEET_MATERIAL_AMOUNT, "Recover the actual material and quantity")
		if(istype(material, /datum/material/bananium))
			var/datum/component/squeak/squeak = wall.GetComponent(/datum/component/squeak)
			TEST_ASSERT(squeak && ('sound/items/bikehorn.ogg' in squeak.override_squeak_sounds), "The material must install its horn on the arrived wall")
		TEST_ASSERT_EQUAL(cargo.loc, wall, "Cargo must arrive at the repaired cell")
		TEST_ASSERT_EQUAL(crew.loc, targets[length(targets)], "The passenger on the last cell must travel with the entire hull")
		TEST_ASSERT_EQUAL(ship.get_docked(), target, "The mobile port must be on the destination berth")
		TEST_ASSERT_EQUAL(navigation.docked, arriving ? site : null, "The helm must publish the physical outcome")
		TEST_ASSERT_EQUAL(site.berth_reservation?.ship, arriving ? navigation : null, "The reservation must match the new location")
		sources = targets

/// Use the normal wall copier with real material notifications enabled on each new destination.
/turf/closed/wall/r_wall/unit_test_docking_material
	material_flags = MATERIAL_EFFECTS

/datum/unit_test/overmap_docking/state_copy/property_callbacks
	wall_type = /turf/closed/wall/r_wall/unit_test_docking_material
	material_type = /datum/material/bananium
	var/list/watched = list()
	var/list/rotations = list()
	var/obj/item/unit_test_copy_recorder/recorder

/datum/unit_test/overmap_docking/state_copy/property_callbacks/Run()
	ship.preflight_action = CALLBACK(src, PROC_REF(watch_wall))
	..()
	TEST_ASSERT_EQUAL(length(rotations), 2, "Both rotated destinations must exercise the direction listener")

/datum/unit_test/overmap_docking/state_copy/property_callbacks/proc/watch_wall()
	var/list/flight = ship.return_ordered_turfs(ship.x, ship.y, ship.z, ship.dir)
	var/list/berth = ship.return_ordered_turfs(bay.x, bay.y, bay.z, bay.dir)
	var/turf/source = flight[3]
	recorder = locate() in source
	watched = list(source, berth[3])
	for(var/turf/tile as anything in watched)
		RegisterSignal(tile, COMSIG_ATOM_SINGLE_MATERIAL_EFFECT_APPLY, PROC_REF(fail_material))
		RegisterSignal(tile, COMSIG_ATOM_DIR_CHANGE, PROC_REF(fail_rotation))

/datum/unit_test/overmap_docking/state_copy/property_callbacks/proc/fail_material(turf/tile)
	SIGNAL_HANDLER
	recorder.attempted_from += get_turf(recorder)
	tile.color = COLOR_BLUE
	tile.alpha = 255
	throw EXCEPTION("Unit test material listener failed before committing the material set")

/datum/unit_test/overmap_docking/state_copy/property_callbacks/proc/fail_rotation(turf/tile)
	SIGNAL_HANDLER
	if(istype(tile, wall_type))
		rotations[tile] = TRUE
		throw EXCEPTION("Unit test direction listener failed before committing the angle")

/datum/unit_test/overmap_docking/state_copy/property_callbacks/Destroy()
	for(var/turf/tile as anything in watched)
		UnregisterSignal(tile, list(COMSIG_ATOM_SINGLE_MATERIAL_EFFECT_APPLY, COMSIG_ATOM_DIR_CHANGE))
	watched = null
	rotations = null
	recorder = null
	return ..()

/// Fail the first native scrape before replacing the source and the second one after the replacement.
/turf/open/floor/plating/unit_test_scrape_fault
	var/list/audit
	var/refuse_replacement = FALSE

/turf/open/floor/plating/unit_test_scrape_fault/copyTurf(turf/destination, copy_air = FALSE, flags)
	. = ..()
	var/turf/open/floor/plating/unit_test_scrape_fault/arrived = destination
	arrived.audit = audit

/turf/open/floor/plating/unit_test_scrape_fault/ScrapeAway(amount, flags)
	if(!audit || !(flags & CHANGETURF_SHUTTLE_MOVE))
		return ..()
	audit["scrapes"]++
	if(audit["scrapes"] == 1)
		refuse_replacement = TRUE
	else
		. = ..()
	throw EXCEPTION("Unit test structural failure while uncovering the source")

/turf/open/floor/plating/unit_test_scrape_fault/ChangeTurf(path, list/new_baseturfs, flags)
	if(refuse_replacement && (flags & CHANGETURF_SHUTTLE_MOVE))
		audit["rejected"]++
		throw EXCEPTION("Unit test broken source also rejected ChangeTurf")
	return ..()

/turf/open/floor/plating/unit_test_scrape_fault/Destroy(force)
	var/list/cleanup_audit = (changing_turf && refuse_replacement) ? audit : null
	. = ..()
	if(cleanup_audit)
		cleanup_audit["teardowns"]++
		throw EXCEPTION("Unit test source failed during native turf teardown")

/turf/open/floor/plating/unit_test_scrape_fault/change_area(area/old_area, area/new_area, shuttle_move)
	if(audit && shuttle_move)
		audit["areas"]++
		if(audit["areas"] == 2)
			..()
		throw EXCEPTION("Unit test structural failure while changing hull area")
	return ..()

/datum/unit_test/overmap_docking/hull_transfer/source_scrape/Run()
	var/list/tiles = ship.return_ordered_turfs(ship.x, ship.y, ship.z, ship.dir)
	var/turf/middle = tiles[3]
	var/turf/open/floor/plating/unit_test_scrape_fault/fault = middle.ChangeTurf(/turf/open/floor/plating/unit_test_scrape_fault, middle.baseturfs)
	var/list/audit = list("scrapes" = 0, "rejected" = 0, "areas" = 0, "teardowns" = 0)
	fault.audit = audit
	..()
	TEST_ASSERT_EQUAL(audit["scrapes"], 2, "Both real manoeuvres must reach source cleanup")
	TEST_ASSERT_EQUAL(audit["rejected"], 1, "The first source must require native substrate recovery")
	TEST_ASSERT_EQUAL(audit["teardowns"], 1, "A failed teardown must still replace the tile and finish the other cells")
	TEST_ASSERT_EQUAL(audit["areas"], 2, "Area ownership must recover before and after the membership change")

/// Fail after exposing the expected stack, while the old turf and its damaged state still occupy the coordinates.
/turf/open/floor/plating/unit_test_source_cleanup
	var/list/audit
	var/cleanup_started = FALSE

/turf/open/floor/plating/unit_test_source_cleanup/copyTurf(turf/destination, copy_air = FALSE, flags)
	. = ..()
	var/turf/open/floor/plating/unit_test_source_cleanup/arrived = destination
	arrived.audit = audit

/turf/open/floor/plating/unit_test_source_cleanup/ScrapeAway(amount, flags)
	if(!audit || !(flags & CHANGETURF_SHUTTLE_MOVE))
		return ..()
	var/turf/last_receiver = audit[src]
	audit["staged"] = last_receiver.type == /turf/open/floor/plating ? src : null
	if(!cleanup_started)
		var/list/exposed = scraped_layers(amount)
		baseturfs = baseturfs_string_list(exposed[2], src)
		density = TRUE
		opacity = TRUE
		alpha = 19
		cleanup_started = TRUE
	throw EXCEPTION("Unit test source always fails after exposing its stack")

/turf/open/floor/plating/unit_test_source_cleanup/ChangeTurf(path, list/new_baseturfs, flags)
	if(cleanup_started && (flags & CHANGETURF_SHUTTLE_MOVE))
		audit["changes"]++
		throw EXCEPTION("Unit test source always rejects its replacement")
	return ..()

/turf/open/floor/plating/unit_test_source_cleanup/get_explosive_block()
	if(cleanup_started && get_area(src) == audit["exterior"])
		audit["native"]++
		throw EXCEPTION("Unit test old turf also fails inside native replacement")
	return ..()

/datum/unit_test/overmap_docking/source_cleanup
	abstract_type = /datum/unit_test/overmap_docking/source_cleanup
	var/start_docked = FALSE
	var/turf/watched_floor
	var/decal_failures = 0

/datum/unit_test/overmap_docking/source_cleanup/arrival

/datum/unit_test/overmap_docking/source_cleanup/departure
	start_docked = TRUE

/datum/unit_test/overmap_docking/source_cleanup/Run()
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The test ship needs propulsion")
	var/list/flight = ship.return_ordered_turfs(ship.x, ship.y, ship.z, ship.dir)
	var/list/berth = ship.return_ordered_turfs(bay.x, bay.y, bay.z, bay.dir)
	var/fault_type = /turf/open/floor/plating/unit_test_source_cleanup
	var/list/ground_bases = list(/turf/baseturf_bottom, /turf/open/space)
	var/list/substrates = list()
	for(var/index in 1 to length(flight))
		var/flight_type = index == 4 ? fault_type : /turf/open/space
		var/berth_type = index == 4 ? fault_type : /turf/open/floor/iron
		var/turf/deck = flight[index]
		deck.baseturfs = baseturfs_string_list(ground_bases + list(flight_type, /turf/baseturf_skipover/shuttle), deck)
		ship.docking_layer_indices[deck] = length(deck.baseturfs)
		var/turf/pad = berth[index]
		pad.ChangeTurf(berth_type, ground_bases, CHANGETURF_NO_AREA_CHANGE)
		substrates[deck] = flight_type
		substrates[pad] = berth_type
	var/turf/marked_pad = berth[4]
	marked_pad.color = COLOR_ORANGE
	marked_pad.alpha = 181
	var/pad_color = marked_pad.color
	if(start_docked)
		TEST_ASSERT(navigation.dock(instant = TRUE, station_authorized = TRUE), "Moor before installing the permanent source faults")
	var/list/sources = start_docked ? berth : flight
	var/list/audits = list()
	for(var/index in 3 to 4)
		var/turf/source = sources[index]
		var/turf/open/floor/plating/unit_test_source_cleanup/fault = source.ChangeTurf(fault_type, source.baseturfs)
		fault.audit = list("changes" = 0, "native" = 0, "exterior" = exterior)
		fault.audit[flight[index]] = berth[length(berth)]
		fault.audit[berth[index]] = flight[length(flight)]
		audits += list(fault.audit)
	var/obj/item/wrench/cargo = allocate(__IMPLIED_TYPE__, sources[3])
	cargo.anchored = TRUE
	var/mob/living/carbon/human/consistent/crew = allocate(__IMPLIED_TYPE__, sources[length(sources)])
	crew.pressure_resistance = INFINITY
	var/legs = start_docked ? 1 : 2
	for(var/leg in 1 to legs)
		var/departing = !!navigation.docked
		var/list/targets = departing ? flight : berth
		if(departing)
			watched_floor = marked_pad
			RegisterSignal(watched_floor, COMSIG_ATOM_GET_DECALS, PROC_REF(fail_decal_lookup))
		var/list/middle_audit = audits[1]
		var/old_changes = middle_audit["changes"]
		var/old_native = middle_audit["native"]
		var/completed = departing ? navigation.depart(instant = TRUE) : navigation.dock(instant = TRUE, station_authorized = TRUE)
		TEST_ASSERT(completed, "A permanent source fault must allow the manoeuvre to finish: [navigation.status]")
		TEST_ASSERT(middle_audit["changes"] > old_changes && middle_audit["native"] > old_native, "The source of the different type must fail inside both replacement paths on this leg")
		for(var/index in 1 to length(audits))
			var/list/audit = audits[index]
			TEST_ASSERT_EQUAL(audit["staged"], sources[index + 2], "Both permanent scrape faults must occur after the last receiver already contains its hull tile")
		for(var/index in 1 to length(sources))
			var/turf/source = sources[index]
			var/turf/destination = targets[index]
			TEST_ASSERT_EQUAL(source.type, substrates[source], "Expose the original physical substrate at [COORD(source)]")
			TEST_ASSERT(compare_list(source.baseturfs, ground_bases), "Restore the complete original stack at [COORD(source)]")
			TEST_ASSERT(get_area(source) == exterior && !ship.docking_layer_indices[source] && !ship.underlying_areas_by_turf[source], "Return all ownership of vacated tile [index]")
			var/hull_type = (index == 3 || index == 4) ? fault_type : /turf/open/floor/plating
			TEST_ASSERT_EQUAL(destination.type, hull_type, "Deliver the physical hull at [COORD(destination)]")
			var/list/expected_stack = ground_bases + list(substrates[destination], /turf/baseturf_skipover/shuttle)
			TEST_ASSERT(compare_list(destination.baseturfs, expected_stack), "Install the exact hull stack at [COORD(destination)]")
			TEST_ASSERT(get_area(destination) == hull_area && ship.has_docking_layer(destination) && ship.underlying_areas_by_turf[destination] == exterior, "Transfer the ownership of hull tile [index]")
		var/turf/open/floor/plating/unit_test_source_cleanup/uncovered = sources[4]
		TEST_ASSERT(!uncovered.density && !uncovered.opacity && isnull(uncovered.audit), "A matching type and stack must still expose a fresh, passable substrate")
		if(departing)
			TEST_ASSERT(decal_failures > 0, "The permanent decal failure must occur while revealing the berth")
			TEST_ASSERT_EQUAL(uncovered.color, pad_color, "Recover the original berth paint despite the failed decal listener")
			TEST_ASSERT_EQUAL(uncovered.alpha, 181, "Restore the original floor alpha after the partial scrape")
		TEST_ASSERT_EQUAL(cargo.loc, targets[3], "Move cargo from the tile which refuses replacement")
		TEST_ASSERT_EQUAL(crew.loc, targets[length(targets)], "Move the passenger from the final tile")
		TEST_ASSERT_EQUAL(ship.get_docked(), departing ? navigation.flight_berth : bay, "The native port must reach its destination")
		TEST_ASSERT_EQUAL(navigation.docked, departing ? null : site, "The helm must publish the physical result")
		TEST_ASSERT_EQUAL(site.berth_reservation?.ship, departing ? null : navigation, "Only the docked hull may own the reservation")
		TEST_ASSERT(!navigation.relocating && !navigation.berth_operation && !navigation.preparing, "Release the helm after source cleanup")
		sources = targets

/datum/unit_test/overmap_docking/source_cleanup/proc/fail_decal_lookup(turf/source)
	SIGNAL_HANDLER
	if(get_area(source) == exterior)
		decal_failures++
		throw EXCEPTION("Unit test cannot enumerate decals on the exposed berth")

/datum/unit_test/overmap_docking/source_cleanup/Destroy()
	if(watched_floor)
		UnregisterSignal(watched_floor, COMSIG_ATOM_GET_DECALS)
	watched_floor = null
	return ..()

/// Fail the visible roof scrape before the normal replacement can remove it.
/turf/open/floor/engine/hull/ceiling/unit_test_scrape
	var/list/audit

/turf/open/floor/engine/hull/ceiling/unit_test_scrape/ScrapeAway(amount, flags)
	if(!(flags & CHANGETURF_SHUTTLE_MOVE))
		return ..()
	audit[src] = TRUE
	throw EXCEPTION("Unit test hull ceiling always rejects its scrape")

/// The roof is hidden under an independent upper floor; a failed removal clobbers unrelated layers too.
/turf/open/floor/iron/unit_test_hidden_ceiling
	var/list/audit

/turf/open/floor/iron/unit_test_hidden_ceiling/remove_baseturfs_from_typecache(list/typecache)
	if(!audit || !typecache[/turf/open/floor/engine/hull/ceiling] || !depth_to_find_baseturf(/turf/open/floor/engine/hull/ceiling))
		return ..()
	audit[src] = TRUE
	baseturfs = /turf/baseturf_bottom
	throw EXCEPTION("Unit test upper floor always fails after damaging its stack")

/datum/unit_test/overmap_docking/source_ceiling
	reservation_decks = 2

/datum/unit_test/overmap_docking/source_ceiling/Run()
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The round trip requires working propulsion")
	var/list/flight = ship.return_ordered_turfs(ship.x, ship.y, ship.z, ship.dir)
	var/list/berth = ship.return_ordered_turfs(bay.x, bay.y, bay.z, bay.dir)
	var/roof_type = /turf/open/floor/engine/hull/ceiling
	var/open_type = /turf/open/space/openspace
	var/list/opening_bases = list(/turf/baseturf_bottom, open_type)
	var/list/upper_bases = list(/turf/baseturf_bottom, open_type, /turf/open/floor/plating)
	var/list/covered_bases = list(/turf/baseturf_bottom, open_type, roof_type, /turf/open/floor/plating)
	var/list/failures = list()
	var/list/paint = list()
	var/list/foreign_roofs = list()
	// These coordinates are outside the hull at both berths. No shuttle layer or underlying area belongs to it.
	for(var/index in list(2, 5))
		var/turf/cutout = flight[index]
		cutout.ChangeTurf(/turf/open/space, /turf/open/space, CHANGETURF_NO_AREA_CHANGE)
		cutout.change_area(get_area(cutout), exterior)
		ship.docking_layer_indices -= cutout
		ship.underlying_areas_by_turf -= cutout
	for(var/list/deck as anything in list(flight, berth))
		var/turf/opening = get_step_multiz(deck[3], UP)
		var/turf/covered = get_step_multiz(deck[4], UP)
		TEST_ASSERT(opening && covered && get_step_multiz(opening, DOWN) == deck[3] && get_step_multiz(covered, DOWN) == deck[4], "Each upper cell must connect to its real deck coordinate")
		opening.ChangeTurf(open_type, /turf/baseturf_bottom, CHANGETURF_NO_AREA_CHANGE)
		var/turf/open/floor/iron/unit_test_hidden_ceiling/floor = covered.ChangeTurf(/turf/open/floor/iron/unit_test_hidden_ceiling, upper_bases, CHANGETURF_NO_AREA_CHANGE)
		floor.audit = failures
		floor.color = deck == flight ? COLOR_BLUE : COLOR_ORANGE
		paint[floor] = floor.color
		var/turf/above_cutout = get_step_multiz(deck[2], UP)
		var/turf/open/floor/engine/hull/ceiling/unit_test_scrape/foreign_visible = above_cutout.ChangeTurf(/turf/open/floor/engine/hull/ceiling/unit_test_scrape, opening_bases, CHANGETURF_NO_AREA_CHANGE)
		foreign_visible.audit = failures
		var/turf/above_other_cutout = get_step_multiz(deck[5], UP)
		var/turf/open/floor/iron/unit_test_hidden_ceiling/foreign_hidden = above_other_cutout.ChangeTurf(/turf/open/floor/iron/unit_test_hidden_ceiling, upper_bases, CHANGETURF_NO_AREA_CHANGE)
		TEST_ASSERT(foreign_hidden.add_shuttle_ceiling(exterior, CHANGETURF_SHUTTLE_MOVE) && compare_list(foreign_hidden.baseturfs, covered_bases), "The exterior must generate a real roof of its own beneath this independent upper floor")
		foreign_hidden.audit = failures
		var/turf/above_solid_deck = get_step_multiz(deck[1], UP)
		if(deck == flight)
			above_solid_deck.ChangeTurf(open_type, /turf/baseturf_bottom, CHANGETURF_NO_AREA_CHANGE)
			above_solid_deck.add_shuttle_ceiling(hull_area, CHANGETURF_SHUTTLE_MOVE)
			TEST_ASSERT_EQUAL(above_solid_deck.type, roof_type, "Generate the ship roof before replacing it with an independent roof")
			above_solid_deck.ScrapeAway(flags = CHANGETURF_NO_AREA_CHANGE)
			TEST_ASSERT_EQUAL(above_solid_deck.type, open_type, "Fully remove the generated roof before rebuilding on the same spot")
		var/turf/open/floor/engine/hull/ceiling/unit_test_scrape/foreign_intact = above_solid_deck.ChangeTurf(/turf/open/floor/engine/hull/ceiling/unit_test_scrape, opening_bases, CHANGETURF_NO_AREA_CHANGE)
		foreign_intact.audit = failures
		for(var/turf/foreign as anything in list(foreign_visible, foreign_hidden, foreign_intact))
			foreign.color = floor.color
			foreign.alpha = 179
			foreign_roofs[foreign] = list(foreign.type, foreign.baseturfs.Copy(), foreign.color, get_area(foreign))
		var/turf/above_intact_tile = get_step_multiz(deck[6], UP)
		above_intact_tile.ChangeTurf(open_type, /turf/baseturf_bottom, CHANGETURF_NO_AREA_CHANGE)
		if(deck == flight)
			opening.add_shuttle_ceiling(hull_area, CHANGETURF_SHUTTLE_MOVE)
			floor.add_shuttle_ceiling(hull_area, CHANGETURF_SHUTTLE_MOVE)
	for(var/leg in 1 to 2)
		var/arriving = leg == 1
		var/list/from_tiles = arriving ? flight : berth
		var/list/to_tiles = arriving ? berth : flight
		var/turf/old_roof = get_step_multiz(from_tiles[3], UP)
		var/turf/new_roof = get_step_multiz(to_tiles[3], UP)
		var/turf/old_floor = get_step_multiz(from_tiles[4], UP)
		var/turf/new_floor = get_step_multiz(to_tiles[4], UP)
		TEST_ASSERT_EQUAL(old_roof.type, roof_type, "Begin each leg with the roof actually generated at the ship")
		var/list/old_bases = old_roof.baseturfs.Copy()
		var/turf/open/floor/engine/hull/ceiling/unit_test_scrape/failing = old_roof.ChangeTurf(/turf/open/floor/engine/hull/ceiling/unit_test_scrape, old_roof.baseturfs, CHANGETURF_NO_AREA_CHANGE)
		failing.audit = failures
		TEST_ASSERT(istype(failing) && compare_list(failing.baseturfs, old_bases), "Inject the scrape failure without removing or adding a ceiling layer")
		var/completed = arriving ? navigation.dock(instant = TRUE, station_authorized = TRUE) : navigation.depart(instant = TRUE)
		TEST_ASSERT(completed, "An upper-level cleanup failure must allow leg [leg] to finish: [navigation.status]")
		TEST_ASSERT(failures[old_roof] && failures[old_floor], "Both failing upper-level cleanup hooks must run at the vacated coordinates on leg [leg]")
		TEST_ASSERT(old_roof.type == open_type && old_roof.baseturfs == /turf/baseturf_bottom, "Expose the original opening at [COORD(old_roof)]")
		TEST_ASSERT_EQUAL(new_roof.type, roof_type, "Generate the visible ceiling at [COORD(new_roof)]")
		TEST_ASSERT(compare_list(new_roof.baseturfs, opening_bases), "Only one visible ceiling may cover the opening")
		TEST_ASSERT(compare_list(old_floor.baseturfs, upper_bases), "Remove the buried ceiling and recover the original layers at [COORD(old_floor)]")
		TEST_ASSERT(compare_list(new_floor.baseturfs, covered_bases), "Generate exactly one hidden ceiling at [COORD(new_floor)]")
		for(var/turf/floor as anything in list(old_floor, new_floor))
			TEST_ASSERT(floor.type == /turf/open/floor/iron/unit_test_hidden_ceiling && floor.color == paint[floor] && get_area(floor) == exterior, "Preserve the independent upper floor at [COORD(floor)]")
		TEST_ASSERT_EQUAL(ship.get_docked(), arriving ? bay : navigation.flight_berth, "The lower ship must reach the requested berth")
		for(var/index in 1 to length(to_tiles))
			var/should_move = index != 2 && index != 5 && (arriving || index != 6)
			TEST_ASSERT(!!ship.has_docking_layer(to_tiles[index]) == should_move && !ship.has_docking_layer(from_tiles[index]), "Move only intact hull tile [index] on leg [leg]")
		for(var/turf/foreign as anything in foreign_roofs)
			var/list/original = foreign_roofs[foreign]
			if(failures[foreign] || foreign.type != original[1] || !compare_list(foreign.baseturfs, original[2]) || foreign.color != original[3] || foreign.alpha != 179 || get_area(foreign) != original[4])
				TEST_FAIL("Leg [leg] touched the independent [original[1]] at [COORD(foreign)]")
		var/turf/berth_roof = get_step_multiz(berth[6], UP)
		var/turf/flight_roof = get_step_multiz(flight[6], UP)
		if(arriving)
			TEST_ASSERT(berth_roof.type == roof_type && compare_list(berth_roof.baseturfs, opening_bases), "Docking must really generate the roof before the hull is breached")
			var/turf/breached = berth[6]
			breached.ScrapeAway(breached.depth_to_find_baseturf(/turf/baseturf_skipover/shuttle), CHANGETURF_NO_AREA_CHANGE)
			TEST_ASSERT(isspaceturf(breached) && !ship.has_docking_layer(breached) && berth_roof.type == roof_type, "Destroy the lower hull while its generated roof still stands")
		else
			TEST_ASSERT(berth_roof.type == open_type && berth_roof.baseturfs == /turf/baseturf_bottom, "Remove the roof generated by this ship above its later breach")
			TEST_ASSERT(flight_roof.type == open_type && flight_roof.baseturfs == /turf/baseturf_bottom, "The breach must not grow a new roof in flight")

/// A rotated hull must display the new wall states before the smoothing subsystem runs.
/datum/unit_test/overmap_docking/immediate_wall_rotation
	/// Wall sprites observed as each turf is copied.
	var/list/copied_wall_states = list()

/datum/unit_test/overmap_docking/immediate_wall_rotation/Run()
	var/turf/south_wall = get_step(ship, NORTH)
	var/turf/corner = get_step(south_wall, NORTH)
	var/turf/east_wall = get_step(corner, EAST)
	corner = corner.ChangeTurf(/turf/closed/wall/mineral/titanium)
	east_wall = east_wall.ChangeTurf(/turf/closed/wall/mineral/titanium/nodiagonal)
	south_wall.ChangeTurf(/turf/closed/wall/mineral/titanium/nodiagonal)
	corner.smooth_icon()
	east_wall.smooth_icon()
	TEST_ASSERT_EQUAL(corner.icon_state, "shuttle_wall-6-diagonal", "The source wall must connect south and east")
	TEST_ASSERT_EQUAL(east_wall.icon_state, "shuttle_wall-8", "The east wall must connect west to the corner")
	RegisterSignal(corner, COMSIG_TURF_ON_SHUTTLE_MOVE, PROC_REF(record_copied_wall))
	RegisterSignal(east_wall, COMSIG_TURF_ON_SHUTTLE_MOVE, PROC_REF(record_copied_wall))
	TEST_ASSERT(navigation.relocate(bay), "The shuttle must complete its real relocation to the east-facing berth")
	TEST_ASSERT_EQUAL(copied_wall_states[corner], "shuttle_wall-10-diagonal", "The copied corner must already connect west and south")
	TEST_ASSERT_EQUAL(copied_wall_states[east_wall], "shuttle_wall-1", "The copied end wall must already connect north")

/datum/unit_test/overmap_docking/immediate_wall_rotation/proc/record_copied_wall(turf/source, turf/destination)
	SIGNAL_HANDLER
	copied_wall_states[source] = destination.icon_state

/// A receiver can return normally without writing the requested layer at all.
/turf/open/space/unit_test_no_hull_copy/CopyOnTop(turf/copytarget, ignore_bottom, depth, copy_air, flags)
	return src

/datum/unit_test/overmap_docking/immediate_wall_rotation/receiver_failure/Run()
	var/turf/corner = get_step(get_step(ship, NORTH), NORTH)
	var/list/sources = ship.return_ordered_turfs(ship.x, ship.y, ship.z, ship.dir)
	var/list/targets = ship.return_ordered_turfs(bay.x, bay.y, bay.z, bay.dir)
	var/turf/receiver = targets[sources.Find(corner)]
	receiver.ChangeTurf(/turf/open/space/unit_test_no_hull_copy, receiver.baseturfs, CHANGETURF_NO_AREA_CHANGE)
	..()

/// An S/M hull moors at a free corner pad of a ruin through the ordinary docking order, leaving the ruin itself free.
/datum/unit_test/overmap_docking/ruin_pads
	/// The two corner pad slots, cleared before the fixture deletes the hull.
	var/list/slots = list()

/datum/unit_test/overmap_docking/ruin_pads/Destroy()
	for(var/obj/docking_port/stationary/overmap_berth/standard/ruin_pad/slot as anything in slots)
		slot.clear_berth()
	slots.Cut()
	return ..()

/datum/unit_test/overmap_docking/ruin_pads/Run()
	var/turf/corner = space.bottom_left_turfs[1]
	var/datum/overmap/site/space/ruin = allocate(/datum/overmap/site/space)
	ruin.id = "unit_test_ruin"
	ruin.name = "Unit test ruin"
	ruin.sector_x = navigation.motion.sector_x
	ruin.sector_y = navigation.motion.sector_y
	navigation.sites[ruin.id] = ruin
	for(var/index in 1 to 2)
		var/datum/overmap/site/space/pad = allocate(/datum/overmap/site/space)
		pad.id = "[ruin.id]:pad[index]"
		pad.name = ruin.name
		pad.discovered = TRUE
		pad.physical_docking = TRUE
		pad.pad_parent = ruin
		LAZYADD(ruin.pads, pad)
		navigation.sites[pad.id] = pad
		// The fixture hull is tiny, so the pads shrink to fit the reservation while staying open space.
		var/obj/docking_port/stationary/overmap_berth/standard/ruin_pad/slot = allocate(/obj/docking_port/stationary/overmap_berth/standard/ruin_pad, locate(corner.x + 2 + index * 4, corner.y + 1, corner.z))
		slot.width = 3
		slot.height = 4
		slots += slot
		pad.berth = slot
	var/datum/overmap/site/space/taken = ruin.pads[1]
	var/datum/overmap/site/space/free = ruin.pads[2]
	// Another hull already holds the first pad.
	var/datum/overmap/berth_reservation/taken_claim = taken.reserve_berth(src)
	navigation.selected_site_id = ruin.id
	navigation.prepared_site = ruin
	TEST_ASSERT_EQUAL(navigation.selected_docking_site(), free, "The ruin must offer its free corner pad, not the taken one or the seam")
	TEST_ASSERT(navigation.dock(instant = TRUE), "An S/M hull must moor at the ruin's free corner pad")
	TEST_ASSERT_EQUAL(navigation.docked, free, "The hull must be docked at the pad it took")
	var/obj/docking_port/stationary/overmap_berth/standard/ruin_pad/free_slot = free.berth
	TEST_ASSERT(free_slot.active_berth && ship.get_docked() == free_slot.active_berth, "The hull must physically stand on the pad")
	TEST_ASSERT_NULL(ruin.berth_reservation, "Mooring at a pad must leave the ruin free for another hull")
	var/obj/machinery/computer/overmap_navigation/console = allocate(/obj/machinery/computer/overmap_navigation, get_turf(ship))
	console.vessel = ship
	TEST_ASSERT_EQUAL(console.ui_data(null)["docked"], ruin.id, "The helm must read a pad mooring as docked at the ruin")
	taken_claim.release(src)

/// An emergency engine stop during native relocation keeps the committed arrival and blocks racing helm orders.
/datum/unit_test/overmap_docking/engine_stop
	/// Set once the stop ran inside preflight.
	var/interrupted = FALSE
	/// Helm revision right after the stop; arrival must not advance it.
	var/revision_after_stop

/datum/unit_test/overmap_docking/engine_stop/Run()
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The real engine must start before docking")
	ship.preflight_action = CALLBACK(src, PROC_REF(stop_during_preflight))
	var/result = navigation.dock(instant = TRUE)
	TEST_ASSERT(interrupted, "The stop action must execute while native relocation is suspended")
	TEST_ASSERT(!ship.engines_running, "Emergency engine shutdown must remain effective during relocation")
	TEST_ASSERT_EQUAL(ship.get_docked(), bay, "Native docking must actually move the hull into the bay")
	TEST_ASSERT_EQUAL(navigation.docked, site, "A committed physical arrival must retain its dock state despite a newer helm revision")
	TEST_ASSERT_EQUAL(site.berth_reservation?.ship, navigation, "The physically occupied site must remain owned")
	TEST_ASSERT(result, "Committed docking must report success")
	TEST_ASSERT_EQUAL(navigation.control_revision, revision_after_stop, "Arrival must not overwrite the stop action with another helm order")
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The engine must be restartable after docking")
	TEST_ASSERT(navigation.depart(instant = TRUE), "Departure after the interrupted arrival must remain possible")
	TEST_ASSERT_EQUAL(ship.get_docked(), navigation.flight_berth, "Departure must physically return the hull to flight space")
	TEST_ASSERT_NULL(navigation.docked, "Departure must clear the virtual dock")
	TEST_ASSERT_NULL(site.berth_reservation, "Departure must release site ownership")

/** Stop the engines and try racing orders while native relocation is suspended. */
/datum/unit_test/overmap_docking/engine_stop/proc/stop_during_preflight()
	TEST_ASSERT(navigation.relocating && navigation.preparing, "The callback must run within native docking")
	interrupted = TRUE
	TEST_ASSERT(navigation.set_engines_running(FALSE), "Emergency stop must be accepted during native docking")
	revision_after_stop = navigation.control_revision
	TEST_ASSERT(!navigation.dock(), "A repeated dock request cannot start another relocation")
	TEST_ASSERT(!navigation.sail(), "Departure cannot race an unfinished native relocation")
	TEST_ASSERT(!navigation.select_site("missing"), "Selection cannot change during native relocation")

/// A rejected native approach releases its own claim; its callback cannot affect the next attempt.
/datum/unit_test/overmap_docking/berth_operation_ownership
	var/datum/callback/stale_commit
	var/interrupted = FALSE
	var/retried = FALSE

/datum/unit_test/overmap_docking/berth_operation_ownership/Run()
	ship.preflight_action = CALLBACK(src, PROC_REF(cancel_first))
	TEST_ASSERT(!navigation.dock(instant = TRUE) && interrupted, "Cancelling before takeoff must reject the first approach")
	TEST_ASSERT(!navigation.berth_operation && !navigation.preparing && !site.berth_reservation, "The cancelled worker must release its helm and claim")
	TEST_ASSERT_EQUAL(ship.get_docked(), navigation.flight_berth, "A cancelled approach must leave the native hull at its original berth")
	ship.preflight_action = CALLBACK(src, PROC_REF(check_retry))
	TEST_ASSERT(navigation.dock(instant = TRUE) && retried, "A fresh approach to the same site must succeed")
	TEST_ASSERT_EQUAL(ship.get_docked(), bay, "Only the new operation may move the hull")
	TEST_ASSERT_EQUAL(site.berth_reservation?.phase, "occupied", "The new exact claim must own the physical berth")
	TEST_ASSERT_NULL(navigation.berth_operation, "A completed approach must detach from the helm")
	stale_commit = null

/datum/unit_test/overmap_docking/berth_operation_ownership/proc/cancel_first()
	var/datum/overmap/operation/berth/approach/first = navigation.berth_operation
	TEST_ASSERT(istype(first) && first.claim == site.berth_reservation, "Even an instant approach must own its native preflight")
	stale_commit = CALLBACK(first, TYPE_PROC_REF(/datum/overmap/operation/berth/approach, commit_ordinary_berth))
	first.finish()
	TEST_ASSERT_EQUAL(navigation.berth_operation, first, "A cancelled native worker must retain its helm until it unwinds")
	TEST_ASSERT(!navigation.dock(instant = TRUE), "Another attempt must wait until the native preflight returns")
	interrupted = TRUE

/datum/unit_test/overmap_docking/berth_operation_ownership/proc/check_retry()
	var/datum/overmap/operation/berth/approach/current = navigation.berth_operation
	TEST_ASSERT(istype(current) && current.is_current(), "The retry must own this hull")
	TEST_ASSERT(!stale_commit.Invoke(), "The old callback cannot commit a retried berth")
	TEST_ASSERT(current.claim == site.berth_reservation && current.claim.phase == "reserved", "The retry's reservation must remain available to its own native callback")
	retried = TRUE

/// Losing a fixed port during native runway cleanup must leave the physically arrived hull able to depart.
/datum/unit_test/overmap_docking/lost_occupied_berth
	standalone_fixture_berth = TRUE
	var/saw_native_commit = FALSE

/datum/unit_test/overmap_docking/lost_occupied_berth/Destroy()
	UnregisterSignal(ship, COMSIG_ATOM_AFTER_SHUTTLE_MOVE)
	return ..()

/datum/unit_test/overmap_docking/lost_occupied_berth/Run()
	var/datum/overmap/sector/space/sector = navigation.sector
	TEST_ASSERT(sector.register_docking_berth(site, "traffic:test_installation", "Test installation"), "The fixed receiver must publish its real bay")
	var/datum/overmap/docking_service/service = site.docking_target.docking_service
	TEST_ASSERT(navigation.select_site(service.target.id) && navigation.request_station_docking(service.target.id), "The pilot must request this installation through its chart target")
	var/datum/overmap/docking_request/request = navigation.get_station_docking_request()
	TEST_ASSERT(service.respond(ship.shuttle_id, request.token, TRUE, site.id), "The receiver must approve the real physical berth")
	var/datum/overmap/berth_reservation/claim = request.reservation
	var/turf/destination = get_turf(bay)
	var/turf/origin = get_turf(ship)
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The hull must be able to depart under its own power")
	RegisterSignal(ship, COMSIG_ATOM_AFTER_SHUTTLE_MOVE, PROC_REF(delete_arrival_port))
	var/arrived = navigation.dock(instant = TRUE)
	TEST_ASSERT(saw_native_commit && QDELETED(bay), "The receiving port must disappear during the committed native move")
	TEST_ASSERT_EQUAL(get_turf(ship), destination, "The native shuttle moved its hull onto the receiving berth")
	TEST_ASSERT(arrived && navigation.docked == site, "A physically arrived hull must retain the orphaned site for departure")
	TEST_ASSERT(site.failed && !site.berth && !sector.sites[site.id], "A lost port must immediately withdraw its chart entry")
	TEST_ASSERT(site.berth_reservation == claim && claim.phase == "occupied", "The original committed claim must reach occupancy")
	TEST_ASSERT(navigation.depart(instant = TRUE), "The moored hull must still be able to return to its flight berth")
	TEST_ASSERT(get_turf(ship) == origin && ship.get_docked() == navigation.flight_berth, "Departure must physically return the shuttle to its original anchor")
	TEST_ASSERT(!navigation.docked && QDELETED(site) && QDELETED(claim), "Departure must retire the orphan and its exact claim")

/datum/unit_test/overmap_docking/lost_occupied_berth/proc/delete_arrival_port(obj/docking_port/mobile/source)
	SIGNAL_HANDLER
	UnregisterSignal(source, COMSIG_ATOM_AFTER_SHUTTLE_MOVE)
	saw_native_commit = site.berth_reservation?.phase == "committed" && !navigation.docked && get_turf(source) == get_turf(bay)
	qdel(bay, force = TRUE)

/// A berth occupied during the yielding preflight rejects the arrival without moving the occupant.
/datum/unit_test/overmap_docking/blocked_preflight
	/// Item dropped on the bay during preflight.
	var/obj/item/blocker

/datum/unit_test/overmap_docking/blocked_preflight/Run()
	ship.preflight_action = CALLBACK(src, PROC_REF(block_during_preflight))
	var/result = navigation.dock(instant = TRUE)
	TEST_ASSERT_NOTNULL(blocker, "The blocking action must execute during real native preflight")
	TEST_ASSERT(!result, "A destination occupied during yielding preflight must reject the arrival")
	TEST_ASSERT_EQUAL(ship.get_docked(), navigation.flight_berth, "Rejected arrival must leave the physical hull at its old berth")
	TEST_ASSERT_NULL(navigation.docked, "Rejected arrival cannot publish a dock")
	TEST_ASSERT_NULL(site.berth_reservation, "Rejected arrival must release its reservation")
	TEST_ASSERT_EQUAL(get_turf(blocker), get_turf(bay), "The late blocker must not be moved or crushed")

/** Occupy the bay while native preflight is suspended. */
/datum/unit_test/overmap_docking/blocked_preflight/proc/block_during_preflight()
	blocker = allocate(/obj/item, get_turf(bay))

/// A real landing orders engine thrust and aborts in flight space if the engines stop before touchdown.
/datum/unit_test/overmap_docking/powered_landing
	/// Whether the asynchronous docking call has returned.
	var/finished = FALSE
	/// Result of the real docking call.
	var/landed = FALSE

/datum/unit_test/overmap_docking/powered_landing/Run()
	site.landing = TRUE
	TEST_ASSERT(!navigation.can_dock(site, navigation.control_revision), "Landing must require running engines")
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The landing fixture needs its real engine")
	INVOKE_ASYNC(src, PROC_REF(land))
	var/deadline = world.time + 5 SECONDS
	UNTIL(!isnull(navigation.berth_operation?.started) || finished || world.time >= deadline)
	var/thrust = navigation.commanded_thrust()
	var/obj/machinery/computer/overmap_navigation/console = allocate(/obj/machinery/computer/overmap_navigation, get_turf(ship))
	console.vessel = ship
	var/list/data = console.ui_data(null)
	navigation.set_engines_running(FALSE)
	deadline = world.time + 5 SECONDS
	UNTIL(finished || world.time >= deadline)
	TEST_ASSERT(finished, "Engine failure must end the landing without waiting for the full descent")
	TEST_ASSERT_EQUAL(thrust, 1, "The automatic descent must demand full thrust despite an idle manual lever")
	TEST_ASSERT_EQUAL(data["forward_thrust"], 100, "The longitudinal gauge must show the automatic descent thrust")
	TEST_ASSERT(!landed, "A landing without thrust must not commit")
	TEST_ASSERT_EQUAL(ship.get_docked(), navigation.flight_berth, "An interrupted descent must leave the hull in flight space")
	TEST_ASSERT_NULL(site.berth_reservation, "An interrupted descent must release its surface reservation")
	TEST_ASSERT_EQUAL(navigation.commanded_thrust(), 0, "Cancelled automatic thrust must not remain latched")

/** Exercise the real asynchronous landing, including its waiting and final revalidation. */
/datum/unit_test/overmap_docking/powered_landing/proc/land()
	landed = navigation.dock()
	finished = TRUE

/// Shared timed departure check: the hull must leave early while automatic flight still locks the helm.
/datum/unit_test/overmap_docking/early_departure
	abstract_type = /datum/unit_test/overmap_docking/early_departure
	/// Whether this departure is an ascent from a planetary surface.
	var/planetary = FALSE
	/// Whether the asynchronous departure call has returned.
	var/finished = FALSE
	/// Result of the real departure call.
	var/departed = FALSE

/datum/unit_test/overmap_docking/early_departure/Run()
	site.landing = planetary
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The departure fixture needs its real engine")
	TEST_ASSERT(navigation.dock(instant = TRUE, station_authorized = TRUE), "Place the hull at its real starting berth with station clearance")
	INVOKE_ASYNC(src, PROC_REF(depart))
	TEST_ASSERT_EQUAL(hull_area.parallax_movedir, NONE, "Spooling up at the old berth must keep the parallax still")
	TEST_ASSERT_NULL(hull_area.space_flight_parallax, "The old berth must not subscribe to the in-flight stars")
	var/deadline = world.time + 12 SECONDS
	UNTIL(isnull(navigation.docked) || finished || world.time >= deadline)
	var/left_early = isnull(navigation.docked) && ship.get_docked() == navigation.flight_berth
	var/in_flight = left_early && !isnull(navigation.berth_operation?.started) && !finished
	var/thrust = navigation.commanded_thrust()
	var/locked = navigation.preparing && !navigation.sail()
	var/moving_parallax = hull_area.space_flight_parallax?.resolve() == navigation.flight_parallax && navigation.flight_parallax
	var/departure_x = navigation.motion.sector_x
	var/departure_y = navigation.motion.sector_y
	var/duration = navigation.berth_operation?.duration
	sleep(2 SECONDS)
	var/opening_distance = navigation.motion.sector_x != departure_x || navigation.motion.sector_y != departure_y
	if(planetary || !left_early)
		navigation.set_engines_running(FALSE)
	deadline = world.time + 25 SECONDS
	UNTIL(finished || world.time >= deadline)
	TEST_ASSERT(finished, "The departure coroutine must finish or safely abort")
	TEST_ASSERT(left_early, "The native hull must already be in flight space before the departure timer ends")
	TEST_ASSERT(in_flight && locked, "Automatic flight must continue after the berth is freed, without allowing racing helm orders")
	TEST_ASSERT_EQUAL(thrust, planetary ? 1 : 0.5, "Automatic thrust must continue after docked is cleared")
	TEST_ASSERT_EQUAL(duration, planetary ? 14 SECONDS : 20 SECONDS, "The full manoeuvre must retain its agreed duration")
	TEST_ASSERT(opening_distance, "The ship must physically open overmap distance while the remaining departure still locks the helm")
	TEST_ASSERT(moving_parallax, "Only the released hull's flight phase starts the moving parallax")
	TEST_ASSERT_NULL(navigation.docked, "The old virtual dock must stay released")
	TEST_ASSERT_NULL(site.berth_reservation, "Another ship must be able to reserve the freed berth")
	TEST_ASSERT_EQUAL(ship.get_docked(), navigation.flight_berth, "Neither completion nor engine failure may return the hull to the old berth")
	TEST_ASSERT(!navigation.berth_operation && !navigation.preparing, "Completion must release the manoeuvre lock")
	TEST_ASSERT_EQUAL(departed, !planetary, "The powered departure completes; the ascent interrupted in space does not")

/** Run the normal departure rather than bypassing the timing with the admin instant path. */
/datum/unit_test/overmap_docking/early_departure/proc/depart()
	departed = navigation.depart()
	finished = TRUE

/// A station departure completes its remaining manoeuvre in flight space before engaging the helm.
/datum/unit_test/overmap_docking/early_departure/station

/// Losing engines after takeoff leaves the hull in space and safely cancels the remaining climb.
/datum/unit_test/overmap_docking/early_departure/planet
	planetary = TRUE

/// A newer stop after native departure commits must not be overwritten by automatic outward flight.
/datum/unit_test/overmap_docking/stop_after_departure_move
	/// Whether the stop executed inside the real native movement.
	var/interrupted = FALSE

/datum/unit_test/overmap_docking/stop_after_departure_move/Destroy()
	UnregisterSignal(ship, COMSIG_ATOM_AFTER_SHUTTLE_MOVE)
	return ..()

/datum/unit_test/overmap_docking/stop_after_departure_move/Run()
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The departure fixture needs its real engine")
	TEST_ASSERT(navigation.dock(instant = TRUE), "The fixture must first be physically moored")
	var/origin_x = navigation.motion.sector_x
	var/origin_y = navigation.motion.sector_y
	RegisterSignal(ship, COMSIG_ATOM_AFTER_SHUTTLE_MOVE, PROC_REF(stop_after_move))
	TEST_ASSERT(!navigation.depart(), "A newer stop must cancel automatic flight after the committed native release")
	TEST_ASSERT(interrupted, "The stop must run during real relocation")
	TEST_ASSERT_EQUAL(ship.get_docked(), navigation.flight_berth, "The stop must retain the already committed physical departure")
	TEST_ASSERT_NULL(navigation.docked, "The physically vacated berth must stay released")
	TEST_ASSERT(!navigation.helm_engaged && !navigation.preparing && !navigation.berth_operation, "Automatic flight must not relaunch a stopped hull")
	TEST_ASSERT_EQUAL(navigation.motion.sector_x, origin_x, "The old departure must not move the stopped hull east or west")
	TEST_ASSERT_EQUAL(navigation.motion.sector_y, origin_y, "The old departure must not move the stopped hull north or south")
	TEST_ASSERT_EQUAL(hull_area.parallax_movedir, NONE, "The stopped hull must retain stationary parallax")

/** Stop with the engines still lit, after relocation committed but before the old departure starts flight. */
/datum/unit_test/overmap_docking/stop_after_departure_move/proc/stop_after_move(obj/docking_port/mobile/source, turf/old_tile)
	SIGNAL_HANDLER
	UnregisterSignal(source, COMSIG_ATOM_AFTER_SHUTTLE_MOVE)
	interrupted = navigation.relocating
	navigation.stop("Departure interrupted by the engineer")

/// Evacuation frees the shared bay even when the old flight footprint is occupied, harming nobody left outside.
/datum/unit_test/overmap_docking/evacuation

/datum/unit_test/overmap_docking/evacuation/Run()
	TEST_ASSERT(navigation.dock(instant = TRUE), "The expedition ship must first physically dock at the shared bay")
	var/turf/old_flight_anchor = get_turf(navigation.flight_berth)
	var/obj/item/blocker = allocate(/obj/item, old_flight_anchor)
	var/mob/living/carbon/human/consistent/eva = allocate(/mob/living/carbon/human/consistent, old_flight_anchor)
	ADD_TRAIT(eva, TRAIT_GODMODE, TRAIT_GENERIC)
	var/old_health = eva.health
	var/old_maxz = world.maxz
	TEST_ASSERT(!ship.check_dock(navigation.flight_berth, TRUE), "The abandoned flight footprint must actually block native return")
	TEST_ASSERT_EQUAL(SSshuttle.emergency.canDock(home), SHUTTLE_SOMEONE_ELSE_DOCKED, "The emergency shuttle must not crush the expedition hull")
	SSshuttle.emergency.clear_overmap_bay(home)
	var/deadline = world.time + 10 SECONDS
	UNTIL((!navigation.relocating && !navigation.preparing) || world.time >= deadline)
	TEST_ASSERT(!navigation.relocating && !navigation.preparing, "Service departure must finish within its bounded search")
	TEST_ASSERT_NULL(home.get_docked(), "Evacuation must clear the shared bay even when the old flight footprint is occupied")
	TEST_ASSERT_EQUAL(SSshuttle.emergency.canDock(home), SHUTTLE_CAN_DOCK, "The evacuation shuttle must be allowed to arrive after the service departure")
	TEST_ASSERT_EQUAL(ship.get_docked(), navigation.flight_berth, "Service departure must move the hull to its retained flight berth")
	TEST_ASSERT_EQUAL(world.maxz, old_maxz, "An available berth on the existing flight level must not allocate another z-level")
	TEST_ASSERT_NULL(navigation.docked, "Service departure must release the virtual dock")
	TEST_ASSERT_NULL(site.berth_reservation, "Service departure must release site ownership")
	TEST_ASSERT_NULL(navigation.selected_site_id, "Service departure must clear the old arrival order")
	TEST_ASSERT(!QDELETED(eva) && get_turf(eva) == old_flight_anchor && eva.health == old_health, "The stranded EVA occupant must remain alive and unmoved")
	TEST_ASSERT(!QDELETED(blocker) && get_turf(blocker) == old_flight_anchor, "The item left outside must remain intact and unmoved")
	SSshuttle.emergency.clear_overmap_bay(home)
	TEST_ASSERT_EQUAL(world.maxz, old_maxz, "Repeated evacuation attempts must not allocate new space")

/// With every flight berth blocked, evacuation keeps the hull at the bay and moves nothing.
/datum/unit_test/overmap_docking/no_safe_berth

/datum/unit_test/overmap_docking/no_safe_berth/Run()
	TEST_ASSERT(navigation.dock(instant = TRUE), "The expedition ship must first dock at the shared bay")
	var/turf/original_position = get_turf(navigation.flight_berth)
	var/old_maxz = world.maxz
	var/list/blockers = list()
	for(var/turf/tile as anything in space.reserved_turfs)
		if(get_area(tile) == exterior)
			var/obj/item/blocker = allocate(/obj/item, tile)
			blockers[blocker] = tile
	SSshuttle.emergency.clear_overmap_bay(home)
	var/deadline = world.time + 10 SECONDS
	UNTIL((!navigation.relocating && !navigation.preparing) || world.time >= deadline)
	TEST_ASSERT(!navigation.relocating && !navigation.preparing, "An exhausted search must release its preparation lock")
	TEST_ASSERT_EQUAL(home.get_docked(), ship, "With no safe destination the expedition hull must stay at the bay")
	TEST_ASSERT_EQUAL(get_turf(navigation.flight_berth), original_position, "An exhausted search must restore the old flight marker")
	TEST_ASSERT_EQUAL(site.berth_reservation?.ship, navigation, "A failed departure cannot release the occupied site")
	TEST_ASSERT_EQUAL(world.maxz, old_maxz, "An exhausted search must not grow world.maxz on retries")
	for(var/obj/item/blocker as anything in blockers)
		TEST_ASSERT(!QDELETED(blocker) && get_turf(blocker) == blockers[blocker], "Searching for a berth must preserve every blocking object")

/// A service departure whose new berth is occupied during preflight keeps the hull and its dock state.
/datum/unit_test/overmap_docking/service_preflight_blocked
	/// Item dropped on the alternative berth during preflight.
	var/obj/item/late_blocker
	/// Alternative berth found by the service departure.
	var/turf/rejected_position

/datum/unit_test/overmap_docking/service_preflight_blocked/Run()
	TEST_ASSERT(navigation.dock(instant = TRUE), "The expedition ship must first dock at the shared bay")
	var/turf/original_position = get_turf(navigation.flight_berth)
	allocate(/obj/item, original_position)
	ship.preflight_action = CALLBACK(src, PROC_REF(block_service_departure))
	SSshuttle.emergency.clear_overmap_bay(home)
	var/deadline = world.time + 10 SECONDS
	UNTIL((!navigation.relocating && !navigation.preparing) || world.time >= deadline)
	TEST_ASSERT(!navigation.relocating && !navigation.preparing, "A rejected service departure must release its preparation lock")
	TEST_ASSERT_NOTNULL(late_blocker, "The new service berth must reach native yielding preflight")
	TEST_ASSERT_NOTEQUAL(rejected_position, original_position, "The service departure must have found an alternative berth")
	TEST_ASSERT_EQUAL(home.get_docked(), ship, "A late blocker must keep the hull at the original bay")
	TEST_ASSERT_EQUAL(get_turf(navigation.flight_berth), original_position, "Failed physical relocation must restore the old flight marker")
	TEST_ASSERT_EQUAL(navigation.docked, site, "A failed service departure must retain its dock state")
	TEST_ASSERT_EQUAL(site.berth_reservation?.ship, navigation, "A failed service departure must retain ownership")
	TEST_ASSERT(!QDELETED(late_blocker) && get_turf(late_blocker) == rejected_position, "Late occupants must not be crushed or moved")

/** Occupy the alternative berth and retry evacuation while the service departure is suspended. */
/datum/unit_test/overmap_docking/service_preflight_blocked/proc/block_service_departure()
	TEST_ASSERT(navigation.relocating && navigation.preparing, "The callback must run during the service departure")
	rejected_position = get_turf(navigation.flight_berth)
	late_blocker = allocate(/obj/item, rejected_position)
	SSshuttle.emergency.clear_overmap_bay(home)
	TEST_ASSERT_EQUAL(home.get_docked(), ship, "Repeated evacuation cannot start a second relocation during preflight")

/// A service departure must leave the ship able to visit a virtual site through a real map seam.
/datum/unit_test/overmap_docking/evacuation_then_virtual_dock
	/// Borrowed turf -> list(type, baseturfs, area, turf_flags, destination x/y/z) to restore.
	var/list/borrowed_turfs = list()
	/// Berth of the virtual site on another level.
	var/obj/docking_port/stationary/virtual_berth

/datum/unit_test/overmap_docking/evacuation_then_virtual_dock/Destroy()
	// Remove passages and the moved hull before restoring their borrowed coordinates.
	qdel(navigation)
	qdel(ship, force = TRUE)
	qdel(virtual_berth, force = TRUE)
	virtual_berth = null
	for(var/turf/tile as anything in borrowed_turfs)
		var/list/original = borrowed_turfs[tile]
		tile = tile.ChangeTurf(original[1], original[2])
		tile.change_area(get_area(tile), original[3])
		tile.turf_flags = original[4]
		if(isopenturf(tile))
			var/turf/open/open_tile = tile
			open_tile.destination_x = original[5]
			open_tile.destination_y = original[6]
			open_tile.destination_z = original[7]
	borrowed_turfs.Cut()
	return ..()

/** Record a turf for restoration and turn it into plain space, optionally inside the flight exterior. */
/datum/unit_test/overmap_docking/evacuation_then_virtual_dock/proc/borrow_space(turf/tile, add_to_exterior = FALSE)
	var/turf/open/open_tile = isopenturf(tile) ? tile : null
	if(!borrowed_turfs[tile])
		borrowed_turfs[tile] = list(tile.type, islist(tile.baseturfs) ? tile.baseturfs.Copy() : tile.baseturfs, get_area(tile), tile.turf_flags, open_tile?.destination_x, open_tile?.destination_y, open_tile?.destination_z)
	if(!isspaceturf(tile))
		tile = tile.ChangeTurf(/turf/open/space)
	open_tile = tile
	open_tile.destination_x = 0
	open_tile.destination_y = 0
	open_tile.destination_z = 0
	if(add_to_exterior)
		tile.change_area(get_area(tile), exterior)

/datum/unit_test/overmap_docking/evacuation_then_virtual_dock/Run()
	TEST_ASSERT(navigation.dock(instant = TRUE), "The expedition hull must first dock at the shared bay")
	var/turf/original_flight = get_turf(navigation.flight_berth)
	var/obj/item/blocker = allocate(/obj/item, original_flight)
	// Restrict this test's exterior to two real positions, with the world-edge candidate first.
	for(var/turf/tile as anything in space.reserved_turfs)
		if(get_area(tile) == exterior)
			tile.change_area(exterior, original_areas[tile])
	var/flight_z = original_flight.z
	var/remote_z = run_loc_floor_bottom_left.z
	TEST_ASSERT_NOTEQUAL(flight_z, remote_z, "A virtual site must be on another physical level")
	// x < SHUTTLE_TRANSIT_BORDER is outside every reservation, so these cells have no other owner.
	for(var/anchor_x in list(1, 12))
		for(var/turf/tile as anything in block(locate(anchor_x, 32, flight_z), locate(anchor_x + 1, 34, flight_z)))
			TEST_ASSERT_NULL(SSmapping.used_turfs[tile], "Borrowed flight cells must not belong to another reservation")
			borrow_space(tile, TRUE)
	// Native seams span the entire level. Prepare and later restore both real gate/landing columns.
	for(var/gate_z in list(flight_z, remote_z))
		for(var/turf/tile as anything in block(locate(10, 1, gate_z), locate(11, world.maxy, gate_z)))
			borrow_space(tile)
	virtual_berth = allocate(/obj/docking_port/stationary/overmap_site, locate(10, 32, remote_z))
	var/datum/overmap/site/space/virtual_site = allocate(/datum/overmap/site/space)
	virtual_site.id = "unit_test_virtual_dock"
	virtual_site.name = "Unit test virtual site"
	virtual_site.berth = virtual_berth
	virtual_site.sector_x = navigation.motion.sector_x
	virtual_site.sector_y = navigation.motion.sector_y
	navigation.sites[virtual_site.id] = virtual_site
	SSshuttle.emergency.clear_overmap_bay(home)
	var/deadline = world.time + 10 SECONDS
	UNTIL((!navigation.relocating && !navigation.preparing) || world.time >= deadline)
	TEST_ASSERT(!navigation.relocating && !navigation.preparing, "Service departure must complete")
	TEST_ASSERT_NULL(home.get_docked(), "The shared bay must be physically vacated")
	TEST_ASSERT(!QDELETED(blocker) && get_turf(blocker) == original_flight, "The original flight blocker must stay intact")
	TEST_ASSERT(navigation.select_site(virtual_site.id), "The crew must be able to select a virtual destination after evacuation")
	TEST_ASSERT(navigation.dock(instant = TRUE), "The post-evacuation hull position must permit a real virtual-site seam")
	TEST_ASSERT(navigation.connection.active, "The post-evacuation seam must publish its passages")
	var/obj/item/coin/traveller = allocate(/obj/item/coin, locate(11, 32, flight_z))
	TEST_ASSERT(traveller.Move(locate(10, 32, flight_z)), "The traveller must enter the actual ship-side passage")
	deadline = world.time + 5 SECONDS
	UNTIL(traveller.z == remote_z || world.time >= deadline)
	TEST_ASSERT_EQUAL(get_turf(traveller), locate(10, 32, remote_z), "The published seam must transport the traveller to the virtual site")

/datum/unit_test/overmap_docking/console_sessions/Run()
	var/turf/console_turf = get_turf(ship)
	var/obj/machinery/computer/overmap_navigation/console = allocate(/obj/machinery/computer/overmap_navigation, console_turf)
	console.vessel = ship
	var/mob/living/carbon/human/consistent/pilot = allocate(/mob/living/carbon/human/consistent, get_step(console_turf, NORTH))
	ADD_TRAIT(pilot, TRAIT_PRESERVE_UI_WITHOUT_CLIENT, TRAIT_SOURCE_UNIT_TESTS)
	var/datum/tgui/overmap_chart/pilot_window = allocate(__IMPLIED_TYPE__, pilot, console, "SpaceNavigation")
	pilot_window.process_status()
	TEST_ASSERT_EQUAL(pilot_window.status, UI_INTERACTIVE, "A pilot adjacent to the helm should be able to operate it")

	pilot.forceMove(locate(console_turf.x, console_turf.y + 2, console_turf.z))
	pilot_window.on_message("ready", null, list())
	TEST_ASSERT(pilot_window.closing && !pilot_window.initialized, "A pilot who stepped away before ready must lose the opening chart")

	var/mob/dead/observer/observer = allocate(/mob/dead/observer)
	observer.mock_client = allocate(/datum/client_interface)
	observer.forceMove(get_step(console_turf, NORTH))
	var/datum/tgui/overmap_chart/observer_window = allocate(__IMPLIED_TYPE__, observer, console, "SpaceNavigation")
	observer_window.on_message("ping/reply", null, list())
	TEST_ASSERT(observer_window.initialized && !observer_window.closing, "A pooled chart must accept its authorized observer's handshake")
	TEST_ASSERT_EQUAL(observer_window.status, UI_UPDATE, "An observer nearby should receive helm updates without control")
	TEST_ASSERT(console.ui_act("interface_click", list(), observer_window, observer_window.state), "The UI action should be consumed by the read-only check")

	observer.forceMove(console_turf.z == 1 ? locate(console_turf.x, console_turf.y, 2) : locate(console_turf.x, console_turf.y, 1))
	console.ui_interact(observer, observer_window)
	TEST_ASSERT(observer_window.closing && observer_window.status == UI_CLOSE, "Refreshing after an observer leaves this deck must close the open helm window")

/// The jump effect follows the native drive phases without using the fast star field.
/datum/unit_test/overmap_docking/bluespace_parallax/Run()
	ship.preferred_direction = EAST
	navigation.sector.set_ship_velocity(navigation, 1, 0)
	navigation.update_parallax()
	TEST_ASSERT_NOTNULL(hull_area.space_flight_parallax?.resolve(), "Ordinary flight must publish the free-flight stars")
	var/datum/overmap/sector/space/target = allocate(__IMPLIED_TYPE__)
	target.id = "unit_test_jump"
	navigation.jump = allocate(/datum/overmap/operation/jump, navigation, target)
	TEST_ASSERT(navigation.jump.set_phase(HYPERSPACE_WARMUP), "The drive must start warming up")
	TEST_ASSERT_EQUAL(hull_area.parallax_movedir, NONE, "The tunnel must not inherit the star scroll")
	TEST_ASSERT_NULL(hull_area.space_flight_parallax, "The jump must detach the free-flight pose")
	TEST_ASSERT_EQUAL(exterior.space_bluespace_stage, HYPERSPACE_WARMUP, "An outside viewer must share the jump phase")
	TEST_ASSERT_EQUAL(hull_area.space_bluespace_heading, EAST, "Streaks must follow the direction of travel")
	hull_area.space_bluespace_at -= hull_area.space_bluespace_duration / 2
	var/mid_warmup = hull_area.space_bluespace_opacity()
	TEST_ASSERT(mid_warmup > 0 && mid_warmup < hull_area.space_bluespace_target, "The tunnel must fade in gradually during warmup")
	TEST_ASSERT(navigation.jump.set_phase(HYPERSPACE_LAUNCH), "The warmed drive must enter bluespace")
	TEST_ASSERT_EQUAL(hull_area.space_bluespace_from, mid_warmup, "Launch must blend continuously from the current opacity")
	TEST_ASSERT_EQUAL(hull_area.space_bluespace_target, 255, "Flight must cover the normal stars")
	hull_area.space_bluespace_at -= hull_area.space_bluespace_duration
	var/launch_at = hull_area.space_bluespace_at
	TEST_ASSERT(navigation.jump.set_phase(HYPERSPACE_END), "The drive must begin its final effects")
	TEST_ASSERT_EQUAL(hull_area.space_bluespace_at, launch_at, "The exit audio must not restart the tunnel")
	navigation.cancel_jump()
	TEST_ASSERT_EQUAL(exterior.space_bluespace_heading, EAST, "Fading streaks must retain their last heading")
	TEST_ASSERT_EQUAL(hull_area.space_bluespace_opacity(), 255, "Leaving bluespace must start with the fully visible tunnel")
	hull_area.space_bluespace_at -= hull_area.space_bluespace_duration / 2
	var/mid_fade = hull_area.space_bluespace_opacity()
	TEST_ASSERT(mid_fade > 0 && mid_fade < 255, "The tunnel must fade over the restored star field")
	hull_area.space_bluespace_at -= hull_area.space_bluespace_duration
	TEST_ASSERT_EQUAL(hull_area.space_bluespace_opacity(), 0, "The tunnel must disappear after the fade")

/// Spin changes the view through north while external drift depends on translation alone.
/datum/unit_test/overmap_docking/free_flight_parallax/Run()
	var/datum/overmap/sector/chart = navigation.sector
	var/start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 359.5, 0, 0, start, 4)
	navigation.update_parallax()
	var/datum/overmap/flight_parallax/pose = hull_area.space_flight_parallax?.resolve()
	TEST_ASSERT_NOTNULL(pose, "A stationary spinning hull must have a free-flight source")
	TEST_ASSERT_EQUAL(exterior.space_flight_parallax?.resolve(), pose, "Outside and inboard eyes must share the same sample")
	chart.advance_to(start + 0.1 SECONDS)
	chart.advance_to(start + 0.2 SECONDS)
	TEST_ASSERT_EQUAL(pose.at, start, "Synchronous advances between processing ticks must not send any animation")
	navigation.update_instruments(0.2)
	TEST_ASSERT_EQUAL(pose.at, start + 0.2 SECONDS, "The processing tick must send the latest pose")
	TEST_ASSERT(abs(pose.turn + 0.8) < 0.01 && !pose.x && !pose.y, "Crossing north by a fractional angle must not introduce a full turn or translation")
	TEST_ASSERT_EQUAL(navigation.exterior_motion_direction, NONE, "Pure spin must not pull EVA objects")
	chart.place_ship_at_boundary(navigation, 0, 0, 90, 2, 0, chart.simulated_until)
	navigation.update_parallax()
	TEST_ASSERT_EQUAL(navigation.exterior_motion_direction, NORTH, "An eastbound hull pointing east must move forward in its physical grid")
	chart.advance_to(start + 1.2 SECONDS)
	navigation.update_instruments(1)
	TEST_ASSERT_EQUAL(pose.previous_at, start + 0.2 SECONDS, "Catching up after a stalled tick must still send only one new pose")
	TEST_ASSERT(pose.x > 0 && !pose.y, "The star pose must preserve eastward translation in sector coordinates")

/// A fresh held order applies a partial impulse and projects less travel than sustained full thrust.
/datum/unit_test/overmap_docking/held_main_thrust/Run()
	navigation.initialize_ship_audio()
	ship.measure_hull()
	TEST_ASSERT(navigation.set_engines_running(TRUE) && navigation.command_throttle(100), "The fixture needs an operational drive")
	var/turf/helm_turf = get_turf(ship)
	var/mob/living/carbon/human/pilot = allocate(/mob/living/carbon/human/consistent, helm_turf)
	var/obj/machinery/computer/overmap_navigation/console = allocate(/obj/machinery/computer/overmap_navigation, helm_turf)
	var/datum/tgui/ui = allocate(/datum/tgui, pilot, console, "SpaceNavigation")
	// CI has no connected client. Begin at the physics boundary with an accepted order.
	var/start = navigation.motion.last_update
	navigation.manual_ui = WEAKREF(ui)
	navigation.manual_forward_at = start
	var/datum/overmap/sector/chart = navigation.sector
	TEST_ASSERT(chart.start_motion_interval(navigation, start + 0.2 SECONDS), "Align the pose with the first powered interval")
	var/list/partial = navigation.propulsion_step(0.2)
	var/first_thrust = navigation.forward_thrust
	TEST_ASSERT(navigation.engine_sound.manual_burn, "The first applied manual main impulse must activate the sound")
	TEST_ASSERT_EQUAL(length(navigation.predict_trajectory()), 0, "A held command at rest must not jump to a future full-thrust position")
	chart.place_ship_at_boundary(navigation, navigation.motion.sector_x, navigation.motion.sector_y, navigation.motion.heading, partial[3], partial[4], start + 0.2 SECONDS)
	TEST_ASSERT(chart.start_motion_interval(navigation, start + 1.2 SECONDS), "Align the pose with an interval of sustained thrust")
	var/list/full = navigation.propulsion_step(0.2)
	TEST_ASSERT(first_thrust > 0 && first_thrust < navigation.forward_thrust, "A short hold must apply less thrust than a sustained hold")
	TEST_ASSERT(abs(partial[3]) + abs(partial[4]) < abs(full[3]) + abs(full[4]), "The ramp must change the physical impulse")
	chart.place_ship_at_boundary(navigation, navigation.motion.sector_x, navigation.motion.sector_y, navigation.motion.heading, full[3], full[4], start + 1.2 SECONDS)
	var/list/held_forecast = navigation.predict_trajectory()
	navigation.release_manual_helm()
	var/list/drift_forecast = navigation.predict_trajectory()
	TEST_ASSERT(length(held_forecast) == 3 && length(drift_forecast) == 3, "A moving hull must show all horizons")
	for(var/index in 1 to 3)
		var/list/held_point = held_forecast[index]
		var/list/drift_point = drift_forecast[index]
		TEST_ASSERT(abs(held_point["x"] - drift_point["x"]) < 0.01 && abs(held_point["y"] - drift_point["y"]) < 0.01, "Releasing a manual command must not jump the markers")
	TEST_ASSERT(!navigation.engine_sound.manual_burn, "Releasing the order must end the manual burn sound state")

/// A viewer with a movable camera and the client-side image list used by landing views.
/datum/client_interface/landing_view
	/// Position followed by the landing scene.
	var/turf/eye
	/// World images currently attached to this viewer.
	var/list/images = list()

/// Exercise one landing and launch at a cardinally rotated berth through native movement.
/datum/unit_test/overmap_docking/planet_flight_picture
	standalone_fixture_berth = TRUE
	var/obj/docking_port/stationary/planet_berth
	var/landing_finished = FALSE
	var/landed = FALSE

/datum/unit_test/overmap_docking/planet_flight_picture/proc/land()
	landed = navigation.dock()
	landing_finished = TRUE

/datum/unit_test/overmap_docking/planet_flight_picture/Destroy()
	qdel(planet_berth, force = TRUE)
	return ..()

/datum/unit_test/overmap_docking/planet_flight_picture/Run()
	var/datum/landing_view_piece/sample = allocate(/datum/landing_view_piece)
	sample.scale.mark(0, 1).mark(10, 1).mark(11, 2)
	sample.sample_animation(0)
	var/list/frames = sample.animation_steps
	TEST_ASSERT_EQUAL(length(frames), 1, "A still interval should be stored as one hold")
	var/list/frame = frames[1]
	TEST_ASSERT_EQUAL(frame[3], 10, "Sharing keyframes must preserve the full hold before motion")
	sample.sample_animation(0)
	TEST_ASSERT(sample.animation_steps == frames, "Every image started in the same tick must reuse the sampled frames")
	sample.sample_animation(11)
	TEST_ASSERT_EQUAL(sample.animation_start[1], 2, "An image starting later must start at the current scale")

	var/turf/corner = space.bottom_left_turfs[1]
	for(var/turf/tile as anything in block(locate(corner.x + 8, corner.y + 1, corner.z), locate(corner.x + 16, corner.y + 8, corner.z)))
		tile.ChangeTurf(/turf/open/floor/plating)
	var/list/berth_tiles = ship.return_ordered_turfs(bay.x, bay.y, bay.z, bay.dir)
	var/turf/marked_ground = berth_tiles[1]
	var/ground_tint = "#6c85a2"
	marked_ground.color = ground_tint
	site.landing = TRUE
	var/datum/overmap/site/space/planet/lava/planet = allocate(/datum/overmap/site/space/planet/lava)
	site.pad_parent = planet
	planet.id = "unit_test_planet"
	// The planet itself must be off the flight level even though the rotated child pad uses the fixture bay.
	planet_berth = new(run_loc_floor_top_right)
	planet.berth = planet_berth
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The fixture needs main propulsion to land")
	navigation.sector.place_ship(navigation, site.sector_x + 150, navigation.motion.sector_y, navigation.motion.heading)
	TEST_ASSERT(!navigation.can_dock(site, navigation.control_revision), "A planet must not be landed on before this ship has surveyed it")
	var/datum/overmap/planet_survey/survey = ship.overmap_ship.get_planet_survey(planet, begin = TRUE)
	// covered and mapped long enough ago; never zero, which reads as not covered
	survey.covered_at = (world.time - 3 MINUTES) || -1
	TEST_ASSERT(navigation.can_dock(site, navigation.control_revision), "A landing must be available on the helm ring")
	navigation.sector.place_ship(navigation, navigation.motion.sector_x + 1, navigation.motion.sector_y, navigation.motion.heading)
	TEST_ASSERT(!navigation.can_dock(site, navigation.control_revision), "A landing past the helm ring must be out of range")
	navigation.sector.place_ship(navigation, site.sector_x, navigation.motion.sector_y, navigation.motion.heading)

	// A generated planet supplies a clearing, then fits a separate native port for the ship.
	var/obj/docking_port/stationary/overmap_berth/standard/planet_pad/clearing = allocate(/obj/docking_port/stationary/overmap_berth/standard/planet_pad, locate(corner.x + 9, corner.y + 2, corner.z))
	clearing.width = 7
	clearing.height = 7
	site.berth = null
	site.loading_map = TRUE
	var/datum/overmap/operation/berth/approach/approach = new(navigation, site)
	TEST_ASSERT(approach.begin() && approach.start_clock(2 MINUTES), "The approach must own its planetary view")
	var/datum/overmap/planet_flight/flight = approach.planet_flight
	TEST_ASSERT_NOTNULL(navigation.planet_hover, "The disk must already be visible when the map is still loading")
	TEST_ASSERT(!flight.descent && !navigation.entry_heat(), "Atmospheric entry must wait for the terrain")
	// the orbital zoom is planned once: it grows, then barely creeps on while the descent waits to take over
	var/datum/landing_track/zoom = navigation.planet_hover.size
	var/opening_scale = zoom.at(world.time)
	TEST_ASSERT(zoom.at(world.time + 14 SECONDS) > opening_scale, "The planet must grow on the orbital approach")
	var/settled = zoom.at(world.time + 20 SECONDS)
	var/later = zoom.at(world.time + 50 SECONDS)
	TEST_ASSERT(later > settled, "The ship must not hang still while the descent waits for its ground")
	TEST_ASSERT((later - settled) / 30 < 0.02, "The planet must close in too slowly for the descent's handover to jerk")
	approach.started -= 2 MINUTES
	flight.next_zoom = 0
	TEST_ASSERT(!flight.update(), "Passing the estimated load time cannot start atmosphere against an unbuilt planet")
	site.berth = clearing
	site.loading_map = FALSE
	flight.update()
	TEST_ASSERT_NOTNULL(clearing.active_berth, "The first approach must fit the real ship into the generated clearing")
	TEST_ASSERT_EQUAL(flight.berth, clearing.active_berth, "The picture must use the physical port under the ship")
	approach.finish()
	clearing.clear_berth()
	site.berth = bay

	approach = new(navigation, site)
	TEST_ASSERT(approach.begin() && approach.start_clock(2 MINUTES), "The loaded landing must have its own scene")
	var/datum/landing_animation/descent = approach.planet_flight?.descent
	TEST_ASSERT_NOTNULL(descent?.inside_view, "A planetary descent must use the full inside view")
	TEST_ASSERT_EQUAL(descent.inside_view.palette.heat, "#ff8a3c", "A lava planet must use the imported volcanic palette")
	descent.start(12 SECONDS, navigation.take_planet_hover())
	descent.show_shadow()
	descent.show_proxies()
	var/obj/effect/abstract/landing_proxy/cancelled = descent.proxy
	TEST_ASSERT_NOTNULL(cancelled, "A descent must have a proxy visible from the ground")
	TEST_ASSERT_NOTNULL(descent.shadow, "A descent must cast a blurred shadow on the berth")
	TEST_ASSERT(!cancelled.density && cancelled.mouse_opacity == MOUSE_OPACITY_TRANSPARENT, "The picture cannot obstruct or intercept gameplay")
	var/datum/landing_view/descent/cancelled_view = descent.inside_view
	approach.finish()
	TEST_ASSERT(QDELETED(cancelled) && cancelled_view.ended, "Cancelling must clear the ground picture and fade the crew's view")
	var/deadline = world.time + 3 SECONDS
	UNTIL(QDELETED(cancelled_view) || world.time >= deadline)
	TEST_ASSERT(QDELETED(cancelled_view), "A cancelled descent must release its view after fading")

	INVOKE_ASYNC(src, PROC_REF(land))
	deadline = world.time + 5 SECONDS
	UNTIL(navigation.berth_operation?.planet_flight?.descent || landing_finished || world.time >= deadline)
	approach = navigation.berth_operation
	descent = approach?.planet_flight?.descent
	TEST_ASSERT_NOTNULL(descent, "A second approach needs its own scene")
	// The ground pictures are built in a tenth of each tick beside the game: about 25 seconds on a test runner, not a contract.
	var/picture_wait = 60 SECONDS
	deadline = world.time + picture_wait
	UNTIL(!descent.inside_view.ground_jobs || world.time >= deadline)
	TEST_ASSERT(!descent.inside_view.ground_jobs, "Atmospheric entry must have its complete view ready")
	var/datum/landing_view/descent/scene = descent.inside_view
	var/list/crew = list()
	for(var/i in 1 to 10)
		var/datum/client_interface/landing_view/passenger = allocate(__IMPLIED_TYPE__)
		passenger.eye = get_turf(ship)
		scene.add_viewer(passenger, passenger.eye)
		crew += passenger
	approach.started -= 14 SECONDS
	TEST_ASSERT(!approach.planet_flight.update() && descent.touchdown_time > world.time, "Readiness must start the atmospheric sequence before allowing the move")
	// Both cloud layers must be shared, while moving one camera must only shift that passenger's anchors.
	var/datum/client_interface/landing_view/pilot = crew[1]
	pilot.eye = get_step(pilot.eye, NORTH)
	scene.move_viewer(scene.viewers[pilot], pilot.eye)
	var/list/veils = list()
	var/atom/movable/landing_view_part/shared
	for(var/datum/landing_view_piece/piece as anything in scene.pieces)
		if(piece.sky || piece == scene.ground || piece == scene.close || piece == scene.light || piece == scene.shadow)
			continue
		veils += piece
		shared = null
		for(var/datum/client_interface/landing_view/passenger as anything in crew)
			var/datum/landing_view_viewer/viewer = scene.viewers[passenger]
			var/image/anchor = viewer.images[piece]
			TEST_ASSERT((anchor in passenger.images) && anchor.loc == passenger.eye, "Each passenger needs their own camera anchor")
			TEST_ASSERT(length(anchor.vis_contents) && length(anchor.vis_contents) < length(piece.parts), "Invisible clouds must arrive in batches")
			shared ||= anchor.vis_contents[1]
			TEST_ASSERT_EQUAL(anchor.vis_contents[1], shared, "The same moving cloud must serve all ten viewers")
	TEST_ASSERT_EQUAL(length(veils), 2, "Both the visible cloud and its light must reach the crew")
	scene.drop_viewer(pilot)
	TEST_ASSERT(!length(pilot.images) && !QDELETED(shared), "Leaving during handover must not destroy another viewer's cloud")
	TEST_ASSERT(!navigation.entry_heat(), "The hull must stay calm before the entry sparks")
	var/touchdown = descent.touchdown_time
	descent.touchdown_time = world.time + 12 SECONDS
	TEST_ASSERT(navigation.entry_heat() > 0, "The hull shakes in the donor's entry interval")
	descent.touchdown_time = touchdown
	descent.show_proxies()
	TEST_ASSERT(!navigation.dock(instant = TRUE), "A second order cannot take over an active planetary approach")
	// Rejoin while the first viewer's callbacks are still pending. Both layers must arrive before they fade in.
	scene.add_viewer(pilot, pilot.eye)
	var/datum/landing_view_viewer/rejoined = scene.viewers[pilot]
	for(var/datum/landing_view_piece/veil as anything in veils)
		var/image/anchor = rejoined.images[veil]
		deadline = veil.alpha.times[1]
		UNTIL(length(anchor.vis_contents) == length(veil.parts) || world.time >= deadline)
		TEST_ASSERT_EQUAL(length(anchor.vis_contents), length(veil.parts), "A returning viewer must receive the entire cloud layer")
	var/image/rejoined_light = rejoined.images[veils[2]]
	TEST_ASSERT(shared in rejoined_light.vis_contents, "Rejoining must reuse the animation already in flight")
	deadline = touchdown + 15 SECONDS
	UNTIL(landing_finished || world.time >= deadline)
	TEST_ASSERT(landed, "The pictured approach must complete its own native landing")
	TEST_ASSERT_EQUAL(ship.get_docked(), bay, "The real hull must land at the photographed berth")
	TEST_ASSERT(descent.frozen && descent.landed && QDELETED(descent.inside_view), "Touchdown must hand the view over to the real world")
	TEST_ASSERT(QDELETED(shared), "The shared animation must be released with its scene")
	for(var/datum/client_interface/landing_view/passenger as anything in crew)
		TEST_ASSERT(!length(passenger.images) && !length(passenger.screen), "Touchdown must remove every passenger's sky and world images")
	deadline = world.time + 4 SECONDS
	UNTIL(QDELETED(descent) || world.time >= deadline)
	TEST_ASSERT(QDELETED(descent), "The landing proxy must finish fading after touchdown")

	var/datum/overmap/operation/berth/departure/departure = new(navigation, site, site.berth_reservation)
	TEST_ASSERT(departure.begin() && departure.start_clock(1 MINUTES), "Ascent must own the launch picture")
	var/datum/landing_view/ascent/ascent = navigation.planet_ascent
	TEST_ASSERT_NOTNULL(ascent, "Ascent must prepare the real terrain beside the hull")
	var/turf/covered = ascent.berth_turfs[1]
	TEST_ASSERT(isfloorturf(covered) && ship.docking_surfaces[covered], "The rotated berth must conceal real ground beneath the hull")
	deadline = world.time + picture_wait
	UNTIL(!ascent.ground_jobs || world.time >= deadline)
	TEST_ASSERT(!ascent.ground_jobs, "The full launch picture must be ready while the hull is still on the ground")
	TEST_ASSERT(navigation.relocate(navigation.flight_berth), "The real hull must be able to depart the photographed berth")
	TEST_ASSERT_EQUAL(ship.get_docked(), navigation.flight_berth, "The native departure must reach the flight berth")
	TEST_ASSERT(ship.launched_before_cleanup, "The new view must attach before native docking cleanup can expose a frame of empty space")
	TEST_ASSERT(ascent.liftoff && length(ascent.close.parts), "The ascent must switch to the original ground in the move tick")
	var/turf/revealed = locate(covered.x, covered.y, covered.z)
	TEST_ASSERT_EQUAL(revealed.color, ground_tint, "The original ground beneath the hull must now be exposed")
	var/found_under_hull = FALSE
	for(var/list/part as anything in ascent.close.parts)
		var/mutable_appearance/group = part[1]
		for(var/mutable_appearance/tile_picture as anything in group.overlays)
			if(tile_picture.color == ground_tint)
				found_under_hull = TRUE
	TEST_ASSERT(found_under_hull, "The close-up picture must contain the exact tile that the hull concealed")
	departure.finish()
	TEST_ASSERT(!QDELETED(ascent) && !navigation.berth_operation, "Completing the manoeuvre must allow the ascent to finish playing")
	ascent.finish()
	deadline = world.time + 3 SECONDS
	UNTIL(QDELETED(ascent) || world.time >= deadline)
	TEST_ASSERT(QDELETED(ascent), "Ascent must release its flight pictures after the animation")
	TEST_ASSERT(isnull(navigation.planet_ascent), "The completed animation must clear its navigation reference")

/// Probes fly the server's ballistics and cover both faces; the planet is mapped only once built, and a landing waits for the pilot's pad.
/datum/unit_test/overmap_docking/planet_survey/Run()
	// thrown from the launcher at the bottom of the orbit at the middle of the face
	var/list/centre = overmap_survey_flight(0, 0, 0.5)
	var/list/impact = centre[3]
	TEST_ASSERT_NOTNULL(impact, "A probe aimed at the middle of the face must strike the planet")
	TEST_ASSERT(impact[3] > 0, "A probe thrown at the front face must strike the front face")
	TEST_ASSERT(abs(impact[1] ** 2 + impact[2] ** 2 + impact[3] ** 2 - 1) < 0.001, "A probe must strike the planet's surface")
	TEST_ASSERT(impact[3] > 0.99, "A probe thrown at half power must strike where it was aimed")
	var/list/path = centre[1]
	var/list/midway = path[round(length(path) / 2)]
	TEST_ASSERT(midway[1] > 0.1, "A probe's flight must bend along the orbit, to the right of a straight throw")
	var/list/weak = overmap_survey_flight(0, 0, 0)
	var/list/strong = overmap_survey_flight(0, 0, 1)
	var/list/weak_impact = weak[3]
	var/list/strong_impact = strong[3]
	TEST_ASSERT(weak_impact && strong_impact && strong_impact[2] - weak_impact[2] > 0.1, "A weaker throw must fall short of the aim and a stronger one carry past it")
	var/list/wide = overmap_survey_flight(2.4, 2.4, 1)
	TEST_ASSERT_NULL(wide[3], "A full-power probe thrown wide of the planet must miss")

	var/datum/overmap/site/space/planet/lava/planet = allocate(/datum/overmap/site/space/planet/lava)
	planet.id = "unit_test_survey"
	planet.berth = bay
	planet.sector_x = navigation.motion.sector_x
	planet.sector_y = navigation.motion.sector_y
	navigation.sites[planet.id] = planet
	TEST_ASSERT_EQUAL(navigation.survey_target(), planet, "A stopped ship beside a charted planet must be able to survey it")
	var/datum/overmap/planet_survey/survey = ship.overmap_ship.get_planet_survey(planet, begin = TRUE)
	TEST_ASSERT(survey.launch(0, 0, 0.5, FALSE), "The launcher must fire")
	TEST_ASSERT(!survey.launch(0, 0, 0.5, FALSE), "The launcher must reload between probes")
	// one probe on each axis and each octant reads the whole sphere
	for(var/x in -1 to 1)
		for(var/y in -1 to 1)
			for(var/z in -1 to 1)
				if(x || y || z)
					var/norm = sqrt(x * x + y * y + z * z)
					survey.land("unit_test", list(x / norm, y / norm, z / norm))
	TEST_ASSERT(survey.coverage >= 0.9, "Probes all round must cover the planet")
	TEST_ASSERT(survey.covered_at && survey.efficient, "Covering both faces within the probe budget must start an efficient mapping")
	TEST_ASSERT(!survey.mapped(), "Mapping must take its time")
	survey.covered_at = (world.time - 3 MINUTES) || -1
	planet.loading_map = TRUE
	TEST_ASSERT(!survey.mapped(), "Mapping cannot finish before the planet is built")
	planet.loading_map = FALSE
	TEST_ASSERT(survey.mapped(), "Mapping must finish once its time has passed on a built planet")

	// a ship has only so many probes for a planet
	var/datum/overmap/planet_survey/spent = new(ship.overmap_ship, planet)
	for(var/shot in 1 to 14)
		spent.next_launch = 0
		spent.flights.Cut()
		TEST_ASSERT(spent.launch(0, 0, 0.5, FALSE), "Probe [shot] of fourteen must launch")
	spent.next_launch = 0
	spent.flights.Cut()
	TEST_ASSERT(!spent.launch(0, 0, 0.5, FALSE), "A fifteenth probe must not launch")
	// what a partial survey tells, and when it may be mapped
	spent.coverage = 0.4
	var/list/partial = spent.facts()
	TEST_ASSERT(partial["atmosphere"] && !partial["ore"], "Two fifths of the planet must show its air but not its ore")
	TEST_ASSERT(!spent.begin_mapping(), "Two fifths of the planet must be too little to map")
	spent.coverage = 0.5
	TEST_ASSERT(spent.begin_mapping(), "Half the planet must be enough to map")
	qdel(spent)

	planet.survey_map = list("pads" = list(list(0.1, 0.1, 0.2, 0.2, FALSE, TRUE)))
	navigation.selected_site_id = planet.id
	TEST_ASSERT_NULL(navigation.selected_docking_site(), "A surveyed planet must wait for the pilot to choose a pad")
	TEST_ASSERT(!navigation.choose_landing_pad(2), "A pad the planet does not have cannot be chosen")
	TEST_ASSERT(navigation.choose_landing_pad(1), "The pilot must be able to choose a free pad")
	TEST_ASSERT_EQUAL(navigation.selected_docking_site(), planet, "The chosen pad must be the landing site")
	var/list/pads = navigation.landing_pad_data(planet)
	TEST_ASSERT(length(pads) == 1 && pads[1]["chosen"], "The helm must show the chosen pad")
	TEST_ASSERT_EQUAL(pads[1]["label"], "у входа в пещеры", "A pad beside a cave entrance must say so")
	planet.berth = null
	navigation.selected_site_id = site.id

/// Both crews chart the same world independently and compete for the same physical pad.
/datum/unit_test/overmap_docking/planet_survey_crews
	parent_type = /datum/unit_test/overmap_docking/ship_pair

/datum/unit_test/overmap_docking/planet_survey_crews/proc/complete_survey(datum/overmap/planet_survey/survey, face)
	for(var/list/impact as anything in list(list(0, 0, face), list(0, 0, -face), list(0, 1, 0), list(0, -1, 0), list(1, 0, 0), list(-1, 0, 0)))
		survey.read_ground(impact)
	TEST_ASSERT(survey.begin_mapping(), "Probe coverage on the six axes must qualify this crew for mapping")
	survey.covered_at = (world.time - 3 MINUTES) || -1

/datum/unit_test/overmap_docking/planet_survey_crews/Run()
	var/datum/overmap/site/space/planet/planet = allocate(/datum/overmap/site/space/planet)
	planet.id = "shared_survey_planet"
	planet.berth = bay
	planet.survey_map = list("pads" = list(list(0, 0, 1, 1)))
	ship_sector.sites[planet.id] = planet
	navigation.selected_site_id = planet.id
	host_navigation.selected_site_id = planet.id
	var/datum/overmap/planet_survey/first = ship.overmap_ship.get_planet_survey(planet, begin = TRUE)
	complete_survey(first, 1)
	TEST_ASSERT(navigation.choose_landing_pad(1), "A crew with a completed map can select its pad")
	TEST_ASSERT_NULL(host_navigation.landing_pad_data(planet), "Another crew must not receive the first survey")
	TEST_ASSERT(!host_navigation.choose_landing_pad(1), "Knowing the pad number must not bypass surveying")
	var/datum/overmap/planet_survey/second = host_ship.overmap_ship.get_planet_survey(planet, begin = TRUE)
	complete_survey(second, -1)
	TEST_ASSERT(first.hits != second.hits && first.hits[1][3] != second.hits[1][3], "Crews must retain independent probe hits")
	TEST_ASSERT(host_navigation.choose_landing_pad(1), "The second survey grants its own pilot access")
	var/datum/overmap/berth_reservation/claim = planet.reserve_berth(navigation, navigation)
	TEST_ASSERT_NOTNULL(claim, "The first crew can reserve the physical pad")
	TEST_ASSERT_NULL(host_navigation.selected_docking_site(), "The second pilot must see the shared reservation")
	claim.release(navigation)
	TEST_ASSERT_EQUAL(host_navigation.selected_docking_site(), planet, "Releasing the berth restores the second pilot's selection")

/// Exercise the board, its published destination and the salvage step on two registered sector charts.
/area/ruin/space/unit_test_expedition_contract
	area_flags_mapping = NONE

/datum/unit_test/expedition_ruin_contract
	var/datum/overmap/sector/space/local_sector
	var/datum/overmap/sector/space/foreign_sector
	var/datum/expedition_contract_board/board
	var/turf/ruin_floor
	var/area/original_area
	var/obj/docking_port/stationary/port

/datum/unit_test/expedition_ruin_contract/Destroy()
	SSovermap.unregister_sector(local_sector)
	SSovermap.unregister_sector(foreign_sector)
	if(ruin_floor && original_area)
		ruin_floor.change_area(get_area(ruin_floor), original_area)
	QDEL_NULL(board)
	if(port)
		qdel(port, force = TRUE)
	return ..()

/datum/unit_test/expedition_ruin_contract/proc/publish_main(datum/overmap/site/space/planet/planet)
	RETURN_TYPE(/datum/expedition_contract)
	var/datum/expedition_contract/survey/main = new
	main.setup(board.customers[1], planet)
	main.id = "main-[length(board.contracts)]"
	board.contracts[main.id] = main
	board.offer_side(main, planet)
	return main

/datum/unit_test/expedition_ruin_contract/proc/load_ruin(datum/overmap/site/space/ruin/site)
	site.berth = port
	site.territory = new /datum/overmap/site_territory(ruin_floor.z, list(ruin_floor.x, ruin_floor.y, ruin_floor.z, ruin_floor.x, ruin_floor.y, ruin_floor.z))
	return TRUE

/datum/unit_test/expedition_ruin_contract/proc/chart_ruin(datum/overmap/sector/space/sector, id, distance)
	RETURN_TYPE(/datum/overmap/site/space/ruin)
	var/datum/overmap/site/space/ruin/site = new
	site.id = id
	site.sector_x = distance
	site.sector_y = 0
	site.map_loader = CALLBACK(src, PROC_REF(load_ruin), site)
	sector.sites[id] = site
	return site

/datum/unit_test/expedition_ruin_contract/Run()
	local_sector = allocate(/datum/overmap/sector/space)
	foreign_sector = allocate(/datum/overmap/sector/space)
	local_sector.id = "ruin_contract_sector"
	foreign_sector.id = "ruin_contract_neighbor"
	TEST_ASSERT(SSovermap.register_sector(local_sector) && SSovermap.register_sector(foreign_sector), "Both charts must be registered")
	board = new
	ruin_floor = run_loc_floor_bottom_left
	original_area = get_area(ruin_floor)
	var/area/ruin/space/unit_test_expedition_contract/ruin_area = new
	allocated += ruin_area
	ruin_floor.change_area(original_area, ruin_area)
	port = allocate(/obj/docking_port/stationary, ruin_floor)
	var/obj/item/disk/data/find = allocate(/obj/item/disk/data, ruin_floor)
	var/datum/overmap/site/space/planet/planet = new
	planet.id = "contract_planet"
	planet.sector_x = 0
	planet.sector_y = 0
	local_sector.sites[planet.id] = planet
	var/datum/overmap/site/space/ruin/foreign = chart_ruin(foreign_sector, "same-id", 1)
	planet.generator = allocate(/datum/map_generator/expedition_barren, 332)
	var/datum/expedition_contract/main = publish_main(planet)
	TEST_ASSERT_NULL(main.side_order, "Foreign ruins must not justify publishing a side order for an ungenerated planet")
	TEST_ASSERT_EQUAL(length(board.contracts), 1, "Only the main order may appear in the journal")
	TEST_ASSERT(planet.awaits_map() && !planet.loading_map && !planet.berth, "Offering an order must not start generating a surface")
	QDEL_NULL(planet.generator)
	planet.berth = port
	main = publish_main(planet)
	TEST_ASSERT(!main.side_order && board.serial == 0, "A loaded planet with no local ruin must not consume a side order ID")
	chart_ruin(local_sector, "further", 30)
	var/datum/overmap/site/space/ruin/near = chart_ruin(local_sector, foreign.id, 10)
	main = publish_main(planet)
	var/datum/expedition_contract/side/side = main.side_order
	TEST_ASSERT_NOTNULL(side, "The board must publish the local alternative")
	TEST_ASSERT(side.target_id == near.id && side.target_x == near.sector_x, "Pick the closest eligible local ruin despite a closer foreign ruin")
	var/mob/living/carbon/human/operator = allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT(main.accept(operator), "The side order is activated with the main order")
	foreign.load_map()
	TEST_ASSERT_EQUAL(length(side.bound), 0, "An identically named foreign destination cannot trigger placement")
	near.load_map()
	TEST_ASSERT_EQUAL(length(side.bound), 1, "Loading the chosen native footprint must bind one item")
	TEST_ASSERT_EQUAL(side.bound[1], find, "Prefer the real salvage item already present")
	var/datum/expedition_contract_step/salvage/step = side.steps[1]
	step.activate()
	near.on_map_loaded()
	TEST_ASSERT_EQUAL(length(side.bound), 1, "Repeated activation and load signals must preserve the original binding")
	planet.loaded_ruin_bounds = list(near.territory.footprint)
	main = publish_main(planet)
	TEST_ASSERT_EQUAL(main.side_order?.target_id, planet.id, "The planet's own usable ruin has priority over both charted alternatives")
	main.accept(operator)
	TEST_ASSERT_EQUAL(length(main.side_order.bound), 1, "Activation after ruin completion must place the item immediately")
	TEST_ASSERT_NOTEQUAL(main.side_order.bound[1], find, "Two active orders must not claim the same find")
	allocated += main.side_order.bound[1]

	var/datum/expedition_contract_board/closing_board = board
	QDEL_NULL(board)
	TEST_ASSERT_EQUAL(length(closing_board.contracts), 0, "A deleted board must release its contract registry")
	TEST_ASSERT(QDELETED(main) && QDELETED(side), "Deleting the board must also delete main and side contracts")

/// Some test maps and disabled ports have no stationary destination.
/datum/unit_test/shuttle_missing_destination
	var/obj/docking_port/mobile/shuttle

/datum/unit_test/shuttle_missing_destination/Run()
	shuttle = new(run_loc_floor_bottom_left)
	shuttle.create_ripples(null, 1 SECONDS)
	TEST_ASSERT(!length(shuttle.ripples), "A shuttle without a destination must not create ripples")
	TEST_ASSERT_EQUAL(shuttle.initiate_docking(null), DOCKING_NULL_DESTINATION, "Docking without a destination must report that the port is missing")

/datum/unit_test/shuttle_missing_destination/Destroy()
	qdel(shuttle, force = TRUE)
	shuttle = null
	return ..()
