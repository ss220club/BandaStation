/// A powered compartment and an unmetered engine bay on the same real hull.
/datum/unit_test/overmap_docking/power
	abstract_type = /datum/unit_test/overmap_docking/power

/datum/unit_test/overmap_docking/power/New()
	..()
	hull_area.requires_power = TRUE
	hull_area.power_equip = FALSE
	var/area/shuttle/overmap_ship/engine_bay = new /area/shuttle/overmap_ship/unit_test_docking
	allocated += engine_bay
	engine_bay.requires_power = FALSE
	var/turf/bay_tile = get_step(ship, NORTH)
	bay_tile.change_area(get_area(bay_tile), engine_bay)
	ship.shuttle_areas[engine_bay] = TRUE
	navigation.sector.set_ship_velocity(navigation, 1, 0)

/// An unmetered engine bay cannot energize the emergency thrusters of a dead ship grid.
/datum/unit_test/overmap_docking/power/dead_grid

/datum/unit_test/overmap_docking/power/dead_grid/Run()
	TEST_ASSERT(!ship.has_power(), "An unmetered engine bay must not energize a hull with a dead equipment grid")

/// A lost equipment grid must leave a powerless hull drifting even after a brake order.
/datum/unit_test/overmap_docking/power/grid_loss

/datum/unit_test/overmap_docking/power/grid_loss/Run()
	hull_area.power_equip = TRUE
	TEST_ASSERT(ship.has_power(), "The fixture must start with a live equipment grid")
	hull_area.power_equip = FALSE
	navigation.request_brake()
	navigation.sector.advance_to(world.time + 1 SECONDS)
	TEST_ASSERT_EQUAL(navigation.motion.velocity_x, 1, "An unfunded brake order must preserve drift")

/// Hulls entirely configured for unmetered power retain their native free-power behaviour.
/datum/unit_test/overmap_docking/unmetered_power

/datum/unit_test/overmap_docking/unmetered_power/Run()
	hull_area.power_equip = FALSE
	TEST_ASSERT(ship.has_power(), "A hull without any metered compartments must retain free equipment power")

/// A powered helm's limited forecast and its physical exterior must follow the same sector step.
/datum/unit_test/overmap_docking/sector_flight/Run()
	var/datum/overmap/sector/space/chart = navigation.sector
	navigation.sites.Cut()
	navigation.selected_site_id = null
	navigation.prepared_site = null
	ship.measure_hull()
	var/datum/overmap/sector/space/other = allocate(__IMPLIED_TYPE__)
	var/datum/overmap/motion/state = navigation.motion
	var/start_x = state.sector_x
	var/start_y = state.sector_y
	var/heading = state.heading
	var/timestamp = state.last_update
	TEST_ASSERT(!other.place_ship(navigation, start_x + 10, start_y + 20, heading + 90), "A different sector cannot place the hull.")
	TEST_ASSERT(!other.set_ship_velocity(navigation, 3, 4) && !other.start_motion_interval(navigation, timestamp + 1), "A different sector cannot change the impulse or the flight clock.")
	TEST_ASSERT(state.sector_x == start_x && state.sector_y == start_y && state.heading == heading && state.last_update == timestamp, "A rejected placement must preserve the pose and its timestamp.")
	TEST_ASSERT(state.velocity_x == 0 && state.velocity_y == 0 && state.speed == 0, "A rejected impulse must leave the hull at rest.")
	TEST_ASSERT(chart.set_ship_velocity(navigation, 3, 4), "The owning sector must accept the hull's impulse.")
	TEST_ASSERT(state.velocity_x == 3 && state.velocity_y == 4 && state.speed == 5 && state.last_update == world.time, "Both components and their magnitude must describe the same instant.")
	chart.set_ship_velocity(navigation, 0, 0)
	exterior.navigation_ref = WEAKREF(navigation)
	var/turf/adjacent = get_step(ship, WEST)
	adjacent = adjacent.ChangeTurf(/turf/open/space)
	adjacent.change_area(get_area(adjacent), exterior)
	var/obj/item/loose = allocate(/obj/item/pen, adjacent)
	TEST_ASSERT_NULL(loose.GetComponent(/datum/component/shuttle_cling), "The stationary hull must leave exterior objects at rest.")
	var/obj/machinery/power/shuttle_engine/main_engine = ship.engine_list[1]
	var/obj/machinery/power/shuttle_engine/auxiliary = allocate(/obj/machinery/power/shuttle_engine, get_turf(ship))
	auxiliary.engine_power = 0.1
	auxiliary.anchored = TRUE
	auxiliary.engine_state = initial(auxiliary.engine_state)
	auxiliary.connect_to_shuttle(TRUE, ship)
	TEST_ASSERT(navigation.set_engines_running(TRUE) && navigation.command_throttle(50), "The real helm must engage the available engines.")
	var/list/full_forecast = navigation.predict_trajectory()
	main_engine.crew_enabled = FALSE
	var/list/limited_forecast = navigation.predict_trajectory()
	TEST_ASSERT(limited_forecast[1]["x"] < full_forecast[1]["x"], "The forecast must respond when one of the working engines stops delivering thrust.")
	var/start = world.time
	chart.advance_to(start + 1 SECONDS)
	TEST_ASSERT(loose.GetComponent(/datum/component/shuttle_cling), "Starting to move must also catch an object already outside the hull.")
	for(var/second in 2 to 20)
		chart.advance_to(start + second SECONDS)
	var/x = navigation.motion.sector_x
	TEST_ASSERT(abs(x - limited_forecast[1]["x"]) < 0.02 && abs(navigation.motion.sector_y - limited_forecast[1]["y"]) < 0.02, "At the same constant order and available thrust, the sector must reach the displayed 20-second position.")
	chart.advance_to(start + 20 SECONDS)
	TEST_ASSERT_EQUAL(navigation.motion.sector_x, x, "Reading the sector again at the same time cannot move the hull twice.")
	var/vx = state.velocity_x
	TEST_ASSERT(navigation.command_throttle(0), "Neutral is a valid throttle order")
	var/list/coast = navigation.predict_trajectory()
	TEST_ASSERT(vx > 0 && length(coast) == 3 && !navigation.braking && !navigation.helm_engaged && abs(coast[1]["x"] - (x + 20 * vx)) < 0.02, "The released throttle must forecast inertial flight without the helm")
	chart.advance_to(start + 25 SECONDS)
	TEST_ASSERT(state.velocity_x == vx && abs(state.sector_x - (x + 5 * vx)) < 0.02, "Neutral must preserve the attained speed and continue moving")

/// A long tick keeps the full elapsed time and the same curved motion as individual ticks.
/datum/unit_test/overmap_docking/newtonian_long_tick

/datum/unit_test/overmap_docking/newtonian_long_tick/Run()
	var/datum/overmap/sector/space/chart = navigation.sector
	var/datum/overmap/motion/state = navigation.motion
	TEST_ASSERT(navigation.set_engines_running(TRUE) && navigation.command_throttle(100), "Start from a real powered helm order")
	var/start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 3, 0, start, 20)
	chart.advance_to(start + 5 SECONDS)
	var/long_x = state.sector_x
	var/long_y = state.sector_y
	var/long_vx = state.velocity_x
	var/long_vy = state.velocity_y
	TEST_ASSERT(abs(state.heading - 100) < 0.01 && state.angular_velocity == 20 && long_vx > 3 && long_vy > 0, "Inertial spin and rotating thrust must affect different state components")
	start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 3, 0, start, 20)
	for(var/interval in 1 to 50)
		chart.advance_to(start + interval)
	TEST_ASSERT(abs(state.sector_x - long_x) < 0.01 && abs(state.sector_y - long_y) < 0.01 && abs(state.velocity_x - long_vx) < 0.01 && abs(state.velocity_y - long_vy) < 0.01, "A five-second stall must agree with 0.1-second samples")
	TEST_ASSERT(navigation.set_engines_running(FALSE) && !navigation.helm_engaged, "Switching off the main drive must release its order")
	start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 350, 0.01, -0.02, start, 20)
	chart.advance_to(start + 1 SECONDS)
	TEST_ASSERT(state.velocity_x == 0.01 && state.velocity_y == -0.02 && state.angular_velocity == 20, "Power loss must preserve both linear components below the dock speed and preserve spin")
	TEST_ASSERT(abs(state.sector_x - 0.01) < 0.001 && abs(state.sector_y + 0.02) < 0.001 && abs(state.heading - 10) < 0.01, "Slow coasting motion must move and rotate through north")
	TEST_ASSERT(!navigation.can_dock(site, navigation.control_revision), "A berth cannot accept a spinning hull even below the linear tolerance")
	chart.set_ship_velocity(navigation, 0.01, -0.02, 0)
	TEST_ASSERT(navigation.can_dock(site, navigation.control_revision), "The same low linear speed permits docking without spin")
	start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 90, 0, 0, start, -10)
	chart.advance_to(start + 2 SECONDS)
	TEST_ASSERT(state.sector_x == 0 && state.sector_y == 0 && abs(state.heading - 70) < 0.01 && state.angular_velocity == -10, "Spin alone must turn the hull in place")
	start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 90, 300, 0, start, 20)
	var/datum/overmap/terrain/obstacle = allocate(__IMPLIED_TYPE__, 120, -40, 120, 40)
	chart.contacts += obstacle
	chart.advance_to(start + 5 SECONDS)
	TEST_ASSERT(state.sector_x > 0 && state.sector_x < 120 && !state.speed && !state.angular_velocity, "A long tick must sweep through a fast collision and clear momentum at impact")

/// The engineer sheds only the hull's ordinary loads and restores them in order.
/datum/unit_test/overmap_docking/power/quiet_recovery/Run()
	var/turf/mount = get_turf(ship)
	var/obj/machinery/power/apc/apc = allocate(/obj/machinery/power/apc, mount)
	apc.cell = allocate(/obj/item/stock_parts/power_store/battery/upgraded, apc)
	apc.lighting = APC_CHANNEL_ON
	apc.equipment = APC_CHANNEL_ON
	apc.environ = APC_CHANNEL_ON
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/core = allocate(__IMPLIED_TYPE__, mount)
	core.connect_to_shuttle(FALSE, ship)
	var/datum/overmap/quiet_running/mode = ship.overmap_ship.quiet_running
	TEST_ASSERT_EQUAL(navigation.quiet_running, mode, "The helm and reactor must share the hull's quiet-running state.")
	TEST_ASSERT(core.control("quiet_running", list("enabled" = TRUE)), "The engineer must be able to request quiet running on a hull with an APC.")
	TEST_ASSERT(!core.control("quiet_running", list("enabled" = TRUE)), "A repeated request cannot restart entry.")
	mode.deadline = world.time
	mode.process_quiet_running()
	TEST_ASSERT_EQUAL(apc.environ, APC_CHANNEL_ON, "Shedding loads must preserve environmental power.")
	TEST_ASSERT_EQUAL(apc.lighting, APC_CHANNEL_OFF, "Entry disconnects the lighting channel.")
	TEST_ASSERT_EQUAL(apc.equipment, APC_CHANNEL_OFF, "Entry disconnects the equipment channel.")
	TEST_ASSERT(core.control("quiet_running", list("enabled" = FALSE)), "The same engineering control must start recovery.")
	mode.deadline = world.time + 1
	mode.process_quiet_running()
	TEST_ASSERT_EQUAL(apc.lighting, APC_CHANNEL_ON, "A charged APC must restore its saved lighting setting first.")
	TEST_ASSERT_EQUAL(apc.equipment, APC_CHANNEL_OFF, "Equipment must wait for full recovery.")
	mode.deadline = world.time
	mode.process_quiet_running()
	TEST_ASSERT_EQUAL(apc.equipment, APC_CHANNEL_ON, "A charged APC must restore its saved equipment setting.")
	TEST_ASSERT_NULL(mode.phase, "Recovery must finish once both channels are returned.")

/// A second generator aboard must be addressable through the engineer's console.
/datum/unit_test/overmap_docking/power/two_cores/Run()
	var/turf/mount = get_turf(ship)
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/port_core = allocate(__IMPLIED_TYPE__, mount)
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/starboard_core = allocate(__IMPLIED_TYPE__, mount)
	port_core.connect_to_shuttle(FALSE, ship)
	starboard_core.connect_to_shuttle(FALSE, ship)
	TEST_ASSERT_EQUAL(starboard_core.vessel_ref?.resolve(), ship, "The second reactor must be connected to the same hull")
	var/obj/machinery/computer/overmap_fusion_monitor/console = allocate(__IMPLIED_TYPE__, mount)
	var/list/readings = console.ui_data(null)["reactors"]
	TEST_ASSERT_EQUAL(length(readings), 2, "The console must see both connected reactors")
	TEST_ASSERT(console.reactor_command("power", list("reactor" = REF(starboard_core)), null), "The console must accept the selected reactor's ID")
	TEST_ASSERT(starboard_core.active && !port_core.active, "Only the selected reactor should start")
	TEST_ASSERT(!console.reactor_command("power", list(), null), "An unaddressed command must leave both reactors alone")
	var/stale_id = REF(starboard_core)
	qdel(starboard_core)
	TEST_ASSERT(!console.reactor_command("power", list("reactor" = stale_id), null) && !port_core.active, "A stale selection cannot change the remaining reactor")

/// Direct APC power and a late distributor must both pay for a whole transmitter pulse.
/datum/unit_test/overmap_docking/power/radar_pulse/Run()
	var/turf/mount = get_turf(ship)
	var/obj/structure/cable/wire = allocate(/obj/structure/cable, mount)
	wire.propagate_if_no_network()
	var/obj/machinery/power/rtg/abductor/generator = allocate(__IMPLIED_TYPE__, mount)
	var/obj/machinery/power/apc/apc = allocate(/obj/machinery/power/apc, mount)
	var/obj/machinery/power/terminal/terminal = allocate(__IMPLIED_TYPE__, mount)
	apc.make_terminal()
	apc.connect_to_network()
	apc.cell = allocate(/obj/item/stock_parts/power_store/battery/upgraded, apc)
	apc.set_machine_stat(apc.machine_stat & ~MAINT)
	apc.toggle_breaker()
	TEST_ASSERT(apc.operating && generator.powernet && terminal.powernet == generator.powernet, "The generator must supply the APC over the cable")
	var/obj/machinery/computer/overmap_navigation/helm = allocate(__IMPLIED_TYPE__, mount)
	helm.connect_to_shuttle(FALSE, ship)
	apc.cell.use(apc.cell.charge - (6 KILO JOULES))
	TEST_ASSERT(!navigation.observer.begin_radar_pulse(), "A direct APC with only 6 kJ must refuse an 8 kJ pulse")
	TEST_ASSERT_EQUAL(apc.cell.charge, 6 KILO JOULES, "A refused pulse must leave the battery untouched")
	apc.cell.give(2 KILO JOULES)
	TEST_ASSERT(navigation.observer.begin_radar_pulse(), "A direct APC with exactly 8 kJ must fund a pulse")
	TEST_ASSERT_EQUAL(apc.cell.charge, 0, "The pulse must spend all 8 kJ from the APC battery")
	apc.cell.give(apc.cell.max_charge())
	navigation.observer.next_scan = world.time

	var/obj/machinery/overmap_combat_power/bus = allocate(__IMPLIED_TYPE__, mount)
	bus.connect_to_shuttle(FALSE, ship)
	navigation.set_engines_running(FALSE)
	TEST_ASSERT(bus.set_allocation(0, 100, 0, bus.allocation_revision), "The systems circuit must own the transmitter")
	TEST_ASSERT(helm.navigation_command("scan"), "The bridge must be able to request active radar")
	TEST_ASSERT(!navigation.observer.begin_radar_pulse(), "An empty transmitter must not emit")
	// The power processor must keep metering even if movement exhausts its slice.
	var/datum/overmap/sector/chart = navigation.sector
	chart.simulated_until = world.time - 10 SECONDS
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 1, 0, chart.simulated_until)
	var/active_draw = 0
	for(var/interval in 1 to 4)
		generator.process(2)
		wire.powernet.reset()
		apc.early_process()
		var/ordinary_load = wire.powernet.load
		bus.process_late(2)
		TEST_ASSERT(chart.simulated_until < world.time, "Power processing cannot force a full sector catch-up")
		active_draw += wire.powernet.load - ordinary_load - (2 KILO JOULES)
		if(interval < 4)
			TEST_ASSERT(!navigation.observer.begin_radar_pulse(), "A partial charge cannot fund the first transmission")
	TEST_ASSERT_EQUAL(active_draw, 8 KILO JOULES, "The four intervals must pay 8 kJ on top of the passive receiver")
	TEST_ASSERT_EQUAL(navigation.observer.radar_active_fraction(), bus.active_radar_fraction, "The radar must preview the distributor's numerical allocation.")
	TEST_ASSERT_EQUAL(bus.radar_charge, 8 KILO JOULES, "Reading the allocation must preserve the entire transmitter reserve.")
	TEST_ASSERT(navigation.observer.begin_radar_pulse(), "A fully paid transmitter must emit")
	TEST_ASSERT_EQUAL(bus.radar_charge, 0, "The successful pulse must spend its entire reserve")
	TEST_ASSERT(!navigation.observer.begin_radar_pulse(), "An immediate second pulse must be refused")
	var/remaining_charge = apc.cell.charge
	qdel(bus)
	navigation.observer.next_scan = world.time
	TEST_ASSERT(!navigation.observer.begin_radar_pulse(), "Removing a commissioned tactical bus cannot bypass it by drawing from the APC.")
	TEST_ASSERT_EQUAL(apc.cell.charge, remaining_charge, "A managed hull without its distributor must leave the APC untouched.")
	TEST_ASSERT_EQUAL(ship.delivered_engine_power(), 0, "Removing the tactical bus must revoke its thrust allocation.")
