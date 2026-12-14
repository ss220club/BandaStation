/// Real gas networks supplying interchangeable nozzles on the existing isolated hull fixture.
/datum/unit_test/overmap_standard_dock/nozzles
	abstract_type = /datum/unit_test/overmap_standard_dock/nozzles
	/// Standard nozzle size under test.
	var/obj/machinery/power/shuttle_engine/nozzle_type = /obj/machinery/power/shuttle_engine/propulsion/standard
	/// Core size and working fluid can vary while the nozzle and hull stay fixed.
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/reactor_type = /obj/machinery/atmospherics/components/binary/overmap_fusion_core
	/// Actual nozzle, registered through the native construction hook.
	var/obj/machinery/power/shuttle_engine/nozzle
	/// Actual core producing helium for the fusion converter cases.
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/reactor
	/// Current replaceable converter.
	var/obj/machinery/atmospherics/components/unary/ship_engine_heater/feed
	/// Native inlet and outlet pipes shared across converter replacements.
	var/obj/machinery/atmospherics/pipe/smart/inlet
	var/obj/machinery/atmospherics/pipe/smart/outlet
	/// Remove the gas installation before the parent restores its fixture turfs.
	var/list/installation = list()

/datum/unit_test/overmap_standard_dock/nozzles/New()
	..()
	var/nozzle_y = ship.y + 7 - initial(nozzle_type.bound_height) / ICON_SIZE_Y
	nozzle = allocate(nozzle_type, locate(ship.x + 3, nozzle_y, ship.z))
	nozzle.anchored = TRUE
	nozzle.on_construction()
	nozzle.engine_state = initial(nozzle.engine_state)
	nozzle.alter_engine_power(nozzle.engine_power)
	reactor = allocate(reactor_type, locate(ship.x + 3, ship.y + 10, ship.z))
	STOP_PROCESSING(SSmachines, reactor)
	inlet = allocate(/obj/machinery/atmospherics/pipe/smart, locate(reactor.x, reactor.y + 2, reactor.z))
	outlet = allocate(/obj/machinery/atmospherics/pipe/smart, locate(reactor.x, reactor.y - 2, reactor.z))
	installation += list(nozzle, reactor, inlet, outlet)
	reactor.connect_to_shuttle(FALSE, ship)
	reactor.auto = FALSE
	navigation.helm_engaged = TRUE
	navigation.throttle = 100
	ship.engines_running = TRUE

/datum/unit_test/overmap_standard_dock/nozzles/Destroy()
	QDEL_LIST(installation)
	nozzle = null
	reactor = null
	feed = null
	inlet = null
	outlet = null
	return ..()

/// Replace a real converter and rebuild its native pipenet, without assigning fake nodes or parents.
/datum/unit_test/overmap_standard_dock/nozzles/proc/replace_feed(local_heat = FALSE)
	if(feed)
		qdel(feed)
	var/datum/pipeline/old_network = outlet.return_pipenet()
	if(old_network)
		qdel(old_network)
	feed = allocate(/obj/machinery/atmospherics/components/unary/ship_engine_heater, locate(reactor.x, reactor.y - 3, reactor.z))
	installation += feed
	SSair.stop_processing_machine(feed)
	// Runtime rebuilds may run across yields; finish node discovery before queuing the complete installation.
	var/list/parts = list(reactor, inlet, outlet, feed)
	for(var/obj/machinery/atmospherics/part as anything in parts)
		part.atmos_init()
		SSair.add_to_rebuild_queue(part)
	var/deadline = world.time + 5 SECONDS
	UNTIL((reactor.parents[1] && reactor.parents[2] && feed.parents[1] && !reactor.parents[1].building && !reactor.parents[2].building && !feed.parents[1].building) || world.time >= deadline)
	TEST_ASSERT(reactor.parents[1] && reactor.parents[2] && feed.parents[1], "The native runtime rebuild must connect the complete installation")
	ship.central_propulsion = !local_heat
	ship.fusion_cores = local_heat ? list() : list(reactor)
	if(local_heat)
		ship.bind_local_converters()
	else
		reactor.bind_converters()

/datum/unit_test/overmap_standard_dock/nozzles/Run()
	TEST_ASSERT_EQUAL(ship.engine_output(nozzle), 0, "An unfed standard nozzle must not provide free thrust")
	for(var/is_plasma in list(TRUE, FALSE))
		replace_feed(is_plasma)
		TEST_ASSERT_EQUAL(nozzle.combustion_feed?.resolve(), feed, "The universal converter must bind to [nozzle.type]")
		TEST_ASSERT(feed.parents[1] && feed.nodes[1], "The universal converter needs a real pipe connection")
		for(var/datum/gas_mixture/parcel as anything in feed.parents[1].return_air())
			var/datum/gas_mixture/discarded = parcel.remove(parcel.total_moles())
			qdel(discarded)
		var/datum/gas_mixture/pipe_gas = feed.parents[1].air
		if(is_plasma)
			reactor.active = FALSE
			pipe_gas.temperature = T20C
			pipe_gas.adjust_gas(/datum/gas/plasma, 100)
		else
			reactor.active = TRUE
			var/datum/gas_mixture/fuel = reactor.airs[1]
			fuel.adjust_gas(/datum/gas/tritium, 100)
			// Share each hot parcel with the pipe before the core checks its outlet pressure again.
			for(var/interval in 1 to 15)
				reactor.process(2)
				feed.parents[1].reconcile_air()
			TEST_ASSERT(reactor.output > 0, "The fusion case needs an actual tritium reaction")
		feed.parents[1].reconcile_air()
		feed.process_atmos(1)
		var/delivered_power = nozzle.engine_power * ship.engine_output(nozzle)
		TEST_ASSERT(delivered_power > 0, "The universal converter did not deliver actual gas-powered thrust")
		var/power_limit = is_plasma ? 1 : nozzle.engine_power
		TEST_ASSERT(delivered_power <= power_limit, "The nozzle must stay within the output supported by its supply")
		if(!is_plasma)
			TEST_ASSERT_EQUAL(delivered_power, power_limit, "One converter on an adequate central supply must reach the nozzle's rating")
			reactor.overdrive = TRUE
			TEST_ASSERT_EQUAL(nozzle.engine_power * ship.engine_output(nozzle), power_limit * 1.5, "The shared source hook must preserve the existing fusion afterburner gain")
			reactor.overdrive = FALSE
		navigation.refresh_engine_exhaust()
		TEST_ASSERT(nozzle.exhaust, "The fed nozzle must display an actual exhaust emitter")
		TEST_ASSERT_EQUAL(nozzle.last_exhaust_gradient, feed.exhaust_gradient(), "Changing the converter must change the same nozzle's plume palette")
		if(is_plasma)
			var/area/hull_area = get_area(feed)
			hull_area.requires_power = TRUE
			hull_area.power_equip = FALSE
			hull_area.power_environ = FALSE
			feed.power_change()
			var/remaining_gas = feed.airs[1].total_moles()
			feed.process_atmos(1)
			TEST_ASSERT_EQUAL(ship.engine_output(nozzle), 0, "The plasma converter must lose thrust during a real equipment-power failure")
			TEST_ASSERT_EQUAL(feed.airs[1].total_moles(), remaining_gas, "An unpowered converter must stop consuming propellant")
			hull_area.requires_power = FALSE
			feed.power_change()
		qdel(feed)
		feed = null
		TEST_ASSERT_EQUAL(ship.engine_output(nozzle), 0, "Removing a converter must immediately remove its delivered thrust")
		navigation.refresh_engine_exhaust()
		TEST_ASSERT_NULL(nozzle.exhaust, "An unfed nozzle must stop its exhaust emitter")
	rebuild_nozzle()

/// Dismantle the actual nozzle and rebuild it with its dropped board and parts through native frame/tool entry points.
/datum/unit_test/overmap_standard_dock/nozzles/proc/rebuild_nozzle()
	var/turf/mount = get_turf(nozzle)
	var/mob/living/carbon/human/builder = allocate(/mob/living/carbon/human/consistent, get_step(mount, WEST))
	ADD_TRAIT(builder, TRAIT_NOBREATH, TRAIT_SOURCE_UNIT_TESTS)
	ADD_TRAIT(builder, TRAIT_RESISTLOWPRESSURE, TRAIT_SOURCE_UNIT_TESTS)
	ADD_TRAIT(builder, TRAIT_RESISTCOLD, TRAIT_SOURCE_UNIT_TESTS)
	var/obj/item/screwdriver/screwdriver = allocate(/obj/item/screwdriver)
	var/obj/item/weldingtool/experimental/welder = allocate(/obj/item/weldingtool/experimental)
	// Tool duration is unrelated to the board and registration contract.
	welder.toolspeed = 0
	nozzle.deconstruct(TRUE)
	nozzle = null
	var/obj/structure/frame/machine/frame = locate() in mount
	TEST_ASSERT(frame, "Dismantling a standard nozzle must leave a rebuildable machine frame")
	installation += frame
	var/obj/item/circuitboard/machine/board = locate() in mount
	TEST_ASSERT(board, "Dismantling the nozzle must preserve its circuit board")
	builder.put_in_hands(board)
	TEST_ASSERT(frame.install_board(builder, board), "The dropped standard board must fit back in the native frame")
	for(var/obj/item/stock_parts/part in mount.contents.Copy())
		builder.put_in_hands(part)
		part.melee_attack_chain(builder, frame, list())
	builder.put_in_hands(screwdriver)
	screwdriver.melee_attack_chain(builder, frame, list())
	nozzle = locate(nozzle_type) in mount
	TEST_ASSERT(nozzle, "Native construction must rebuild the correct standard nozzle size")
	installation += nozzle
	builder.put_in_hands(welder)
	welder.attack_self(builder)
	welder.melee_attack_chain(builder, nozzle, list())
	TEST_ASSERT_EQUAL(nozzle.connected_ship, ship, "The rebuilt nozzle must register on its actual hull")
	TEST_ASSERT_EQUAL(ship.engine_output(nozzle), 0, "Rebuilding a nozzle must not grant thrust without a converter")
	replace_feed(TRUE)
	var/datum/gas_mixture/supply = feed.parents[1].air
	supply.temperature = T20C
	supply.adjust_gas(/datum/gas/plasma, 100)
	feed.parents[1].reconcile_air()
	feed.process_atmos(1)
	TEST_ASSERT(ship.engine_output(nozzle) > 0, "The rebuilt standard nozzle must resume actual plasma-powered thrust")

/// Small standard nozzle accepts either feed while retaining its own thrust ceiling.
/datum/unit_test/overmap_standard_dock/nozzles/small

/// The funded boost must change the velocity of the hull, beyond the converter's output meter.
/datum/unit_test/overmap_standard_dock/nozzles/boost_impulse/Run()
	replace_feed()
	reactor.active = TRUE
	reactor.airs[1].adjust_gas(/datum/gas/tritium, 1000)
	for(var/interval in 1 to 15)
		reactor.process(2)
	feed.parents[1].reconcile_air()
	feed.process_atmos(1)
	TEST_ASSERT(navigation.get_drive_acceleration() > 0, "The comparison needs a working standard drive")
	var/datum/overmap/sector/chart = navigation.sector
	var/start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 0, 0, start)
	chart.advance_to(start + 0.2 SECONDS)
	var/standard_speed = navigation.motion.speed
	TEST_ASSERT(navigation.toggle_boost(), "The pilot must be able to engage the warmed drive")
	start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 0, 0, start)
	chart.advance_to(start + 0.2 SECONDS)
	TEST_ASSERT(navigation.motion.speed > standard_speed, "The same funded forward command must accelerate faster in boost")
	var/boost_speed = navigation.motion.speed
	TEST_ASSERT(navigation.toggle_boost(), "The pilot must be able to release boost")
	TEST_ASSERT_EQUAL(navigation.motion.speed, boost_speed, "Switching out of boost must not change accumulated velocity")

	// Losing the feed must revoke the previous grant even with unfinished motion.
	var/datum/gas_mixture/drained = feed.airs[1].remove(feed.airs[1].total_moles())
	qdel(drained)
	chart.simulated_until = world.time - 10 SECONDS
	chart.start_motion_interval(navigation, chart.simulated_until)
	feed.process_atmos(1)
	TEST_ASSERT(chart.simulated_until < world.time, "Atmos processing cannot force a full sector catch-up")
	TEST_ASSERT_EQUAL(feed.delivered_fraction, 0, "A dry inlet must not retain the last powered interval")

/// Protection and shutdown must leave time to recover from a deliberate nuclear-core safety bypass.
/datum/unit_test/overmap_standard_dock/nozzles/fusion_safety/Run()
	replace_feed()
	var/datum/gas_mixture/fuel = reactor.airs[1]
	fuel.adjust_gas(/datum/gas/tritium, 10000)
	reactor.auto = FALSE
	reactor.control("level", list("value" = 150))
	reactor.control("power", list())
	reactor.process(2)
	feed.parents[1].reconcile_air()
	feed.process_atmos(1)
	TEST_ASSERT(!ship.engine_output(nozzle), "A cold reactor must not allow thrust")
	for(var/interval in 1 to 15)
		if(!reactor.thrust_block_reason())
			break
		reactor.process(2)
	TEST_ASSERT(reactor.toggle_overdrive(), "The warm reaction must enable afterburner")
	reactor.process(200)
	TEST_ASSERT(!QDELETED(reactor) && reactor.tripped && !reactor.active, "Working protection must trip safely even after a long processing interval")
	TEST_ASSERT_EQUAL(reactor.meltdown_deadline, 0, "Working protection must not arm a catastrophic countdown")
	TEST_ASSERT(!reactor.control("power", list()), "The still-hot trip must refuse a restart")
	for(var/interval in 1 to 90)
		if(!reactor.tripped)
			break
		reactor.process(2)
	reactor.control("interlock", list())
	reactor.control("power", list())
	reactor.control("level", list("value" = 150))
	reactor.heat = 199
	reactor.process(2)
	TEST_ASSERT(reactor.toggle_overdrive(), "A hot unprotected reaction can still enter overdrive")
	var/turf/open/reactor_floor = reactor.loc
	var/datum/gas_mixture/chamber = reactor_floor.return_air()
	var/chamber_temperature = chamber.temperature
	chamber.temperature = T20C + 200
	reactor.heat = 200
	reactor.process(2)
	TEST_ASSERT(!QDELETED(reactor), "The first unprotected critical tick must warn rather than explode")
	var/deadline = reactor.meltdown_deadline
	TEST_ASSERT_EQUAL(deadline, world.time + 60 SECONDS, "The engineer must have a real minute after the warning")
	reactor.process(120)
	TEST_ASSERT(!QDELETED(reactor), "A large physics interval must not skip the real warning grace period")
	chamber.temperature = chamber_temperature
	reactor.control("power", list())
	reactor.process(2)
	TEST_ASSERT(!QDELETED(reactor) && !reactor.active, "An engineer must be able to stop the hot reaction")
	TEST_ASSERT_EQUAL(reactor.meltdown_deadline, deadline + 2 SECONDS, "Stopping a still-hot reaction must pause its remaining countdown")
	TEST_ASSERT(reactor.control("power", list()), "The still-hot core must not be locked out by a previous warning")
	reactor.control("power", list())
	reactor.process(300)
	TEST_ASSERT_EQUAL(reactor.meltdown_deadline, 0, "Stopping and actually cooling the core must clear the emergency")

/// A large standard nozzle reaches full thrust with a single converter on a central supply.
/datum/unit_test/overmap_standard_dock/nozzles/large
	nozzle_type = /obj/machinery/power/shuttle_engine/large/standard

/// A heavy nozzle must follow the hull footprint through docking and the reverse turn.
/datum/unit_test/overmap_docking/nozzle_rotation/Run()
	var/turf/mount = get_step(ship, NORTH)
	var/obj/machinery/power/shuttle_engine/large/standard/nozzle = allocate(/obj/machinery/power/shuttle_engine/large/standard, mount)
	nozzle.anchored = TRUE
	nozzle.setDir(SOUTH)
	var/list/original_footprint = nozzle.locs.Copy()
	for(var/side in list(EAST, WEST))
		bay.setDir(side)
		TEST_ASSERT(navigation.relocate(bay), "The ship must physically dock sideways")
		TEST_ASSERT_EQUAL(ship.dir, side, "The berth must still rotate the hull")
		TEST_ASSERT_EQUAL(nozzle.dir, REVERSE_DIR(side), "The nozzle must turn with the hull")
		TEST_ASSERT(!length(nozzle.locs - ship.return_turfs()), "The sideways nozzle must stay on the hull")
		TEST_ASSERT(navigation.relocate(navigation.flight_berth), "The ship must physically return to its north-facing berth")
		TEST_ASSERT_EQUAL(ship.dir, NORTH, "The flight berth must turn the hull back north")
		TEST_ASSERT_EQUAL(nozzle.dir, SOUTH, "The nozzle must face aft again")
		TEST_ASSERT_EQUAL(nozzle.loc, mount, "The nozzle must return to its original mount")
		TEST_ASSERT(!length(nozzle.locs ^ original_footprint), "The nozzle must cover exactly its original tiles")
		TEST_ASSERT(!nozzle.pixel_x && !nozzle.pixel_y, "The nozzle sprite must return to the original mount without an offset")

/// A three-by-three nozzle must bind beyond its full footprint and reach its rated flow.
/datum/unit_test/overmap_standard_dock/nozzles/huge
	nozzle_type = /obj/machinery/power/shuttle_engine/huge/standard

/// Cosmetic variants must retain their particular shape through the real board/frame rebuild.
/datum/unit_test/overmap_standard_dock/nozzles/variants/Run()
	var/list/variants = list(
		/obj/machinery/power/shuttle_engine/propulsion/standard/left,
		/obj/machinery/power/shuttle_engine/propulsion/standard/right,
		/obj/machinery/power/shuttle_engine/propulsion/standard/burst,
		/obj/machinery/power/shuttle_engine/propulsion/standard/burst/left,
		/obj/machinery/power/shuttle_engine/propulsion/standard/burst/right,
	)
	var/turf/mount = get_turf(nozzle)
	for(var/variant in variants)
		QDEL_NULL(feed)
		qdel(nozzle)
		nozzle_type = variant
		nozzle = allocate(nozzle_type, mount)
		nozzle.anchored = TRUE
		nozzle.on_construction()
		installation += nozzle
		rebuild_nozzle()

/// A half-turn must keep the tritium feed and the tank's other port on their original pipelines.
/datum/unit_test/overmap_standard_dock/nozzles/fusion_tank_rotation/Run()
	var/obj/machinery/atmospherics/components/tank/tritium/tank = allocate(/obj/machinery/atmospherics/components/tank/tritium, get_step(inlet, NORTH))
	tank.set_portdir_relative(NORTH, TRUE)
	tank.set_portdir_relative(SOUTH, TRUE)
	tank.set_init_directions()
	var/obj/machinery/atmospherics/pipe/smart/auxiliary = allocate(/obj/machinery/atmospherics/pipe/smart, get_step(tank, NORTH))
	installation += list(tank, auxiliary)
	for(var/obj/machinery/atmospherics/part as anything in list(reactor, inlet, outlet, tank, auxiliary))
		part.atmos_init()
		SSair.add_to_rebuild_queue(part)
	var/deadline = world.time + 5 SECONDS
	UNTIL((inlet.parent && auxiliary.parent && !inlet.parent.building && !auxiliary.parent.building && reactor.parents[2] && !reactor.parents[2].building) || world.time >= deadline)
	var/datum/pipeline/fuel = inlet.parent
	var/datum/pipeline/other = auxiliary.parent
	TEST_ASSERT(fuel && other && fuel != other && reactor.parents[1] == fuel, "The starting reactor feed and auxiliary line must be separate")
	TEST_ASSERT(tank.return_pipenet(inlet) == fuel && tank.return_pipenet(auxiliary) == other, "Both tank ports must be connected before docking")
	var/datum/gas_mixture/fuel_port_air = tank.airs[tank.nodes.Find(inlet)]
	var/datum/gas_mixture/auxiliary_port_air = tank.airs[tank.nodes.Find(auxiliary)]

	var/obj/docking_port/stationary/overmap_flight/origin = navigation.flight_berth
	var/turf/berth_tile = locate(37, 37, bay.z)
	prepare_vacuum(locate(berth_tile.x - hull_width, berth_tile.y - hull_length, berth_tile.z), berth_tile, navigation.exterior)
	var/obj/docking_port/stationary/overmap_flight/rotated_berth = allocate(/obj/docking_port/stationary/overmap_flight, berth_tile)
	rotated_berth.width = origin.width
	rotated_berth.height = origin.height
	rotated_berth.dwidth = origin.dwidth
	rotated_berth.dheight = origin.dheight
	rotated_berth.setDir(SOUTH)
	navigation.flight_berth = rotated_berth
	var/moved = navigation.relocate(rotated_berth)
	navigation.flight_berth = origin
	qdel(rotated_berth, force = TRUE)
	TEST_ASSERT(moved && ship.dir == SOUTH, "The hull must dock after turning 180 degrees")

	TEST_ASSERT(inlet.parent == fuel && auxiliary.parent == other, "Docking must preserve the two distinct gas networks")
	TEST_ASSERT(tank.return_pipenet(inlet) == fuel && tank.return_pipenet(auxiliary) == other, "Each tank port must keep its own pipeline")
	TEST_ASSERT(tank.airs[tank.nodes.Find(inlet)] == fuel_port_air && tank.airs[tank.nodes.Find(auxiliary)] == auxiliary_port_air, "Each tank port must keep its own gas buffer")
	fuel.reconcile_air()
	reactor.active = TRUE
	reactor.process(1)
	TEST_ASSERT(reactor.fuel_flow > 0, "Tritium from the moved tank must still feed the reactor")
