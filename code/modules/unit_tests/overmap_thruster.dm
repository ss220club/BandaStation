/// Physical maneuvering thrusters on the small docking fixture hull.
/datum/unit_test/overmap_thruster
	parent_type = /datum/unit_test/overmap_docking
	abstract_type = /datum/unit_test/overmap_thruster

/datum/unit_test/overmap_thruster/New()
	..()
	// Nose north, so forward=(0,1) and right=(1,0); thruster x/y give their arms directly.
	navigation.motion.heading = 0
	hull_area.requires_power = TRUE
	hull_area.power_equip = TRUE

/// A nose nozzle pushing right must spin the hull clockwise even though it also shoves it sideways.
/datum/unit_test/overmap_thruster/nose_sign/Run()
	spawn_thruster(ship.x, ship.y + 2, WEST)
	var/list/rcs = navigation.rcs_motion(0, 1)
	TEST_ASSERT(rcs[3] > 0, "A nose nozzle pushing right must produce clockwise (positive) yaw")
	TEST_ASSERT(rcs[1] > 0, "The same lone nozzle must also push the hull right")

/// Mirrored nozzles pushing the same way give a clean lateral push with no net spin.
/datum/unit_test/overmap_thruster/lateral_pair/Run()
	spawn_thruster(ship.x, ship.y + 2, WEST)
	spawn_thruster(ship.x, ship.y, WEST)
	var/list/rcs = navigation.rcs_motion(1, 0)
	TEST_ASSERT(rcs[1] > 0, "A lateral pair must push the hull right")
	TEST_ASSERT(abs(rcs[3]) < 0.001, "A symmetric lateral pair must not spin the hull")

/// Opposite nozzles on separated arms give a clean spin with no net lateral push.
/datum/unit_test/overmap_thruster/torque_pair/Run()
	spawn_thruster(ship.x, ship.y + 2, WEST)
	spawn_thruster(ship.x, ship.y, EAST)
	var/list/rcs = navigation.rcs_motion(0, 1)
	TEST_ASSERT(rcs[3] > 0, "An opposing pair must spin the hull clockwise")
	TEST_ASSERT(abs(rcs[1]) < 0.001, "An opposing pair must cancel its lateral push")
	var/list/turned = navigation.rcs_motion(0, 1, 90)
	TEST_ASSERT_EQUAL(turned[3], rcs[3], "Virtual yaw must not change the lever arms of physical nozzles")

/// Losing one side of a pair must not leave a fake clean spin: force and torque stay coupled.
/datum/unit_test/overmap_thruster/broken_pair/Run()
	spawn_thruster(ship.x, ship.y + 2, WEST)
	var/list/rcs = navigation.rcs_motion(0, 1)
	TEST_ASSERT(rcs[3] > 0 && rcs[1] > 0, "A lone pair member must keep its residual lateral push with the spin")

/// A nozzle whose compartment lost equipment power gives no thrust at all.
/datum/unit_test/overmap_thruster/dead_compartment/Run()
	var/obj/machinery/ship_engine/thruster/thruster = spawn_thruster(ship.x, ship.y + 2, WEST)
	TEST_ASSERT_EQUAL(thruster.thrust_fraction(), 1, "The powered fixture must ready the nozzle")
	hull_area.power_equip = FALSE
	hull_area.power_change()
	var/list/rcs = navigation.rcs_motion(1, 0)
	TEST_ASSERT_EQUAL(rcs[1], 0, "A dead equipment channel must cancel lateral thrust")
	TEST_ASSERT_EQUAL(rcs[3], 0, "A dead equipment channel must cancel yaw")
	TEST_ASSERT_EQUAL(ship.thruster_display()[1]["status"], "unpowered", "The cached marker must follow the equipment channel")
	hull_area.power_equip = TRUE
	hull_area.power_change()
	TEST_ASSERT_EQUAL(ship.thruster_display()[1]["status"], "ready", "Power restoration must clear the fault")
	qdel(thruster)
	TEST_ASSERT_EQUAL(ship.thruster_display()[1]["status"], "missing", "Destruction must leave a visible fault at the mount")
	spawn_thruster(ship.x, ship.y + 2, WEST)
	TEST_ASSERT_EQUAL(length(ship.thruster_display()), 1, "Replacing a thruster must reuse its marker")
	TEST_ASSERT_EQUAL(ship.thruster_display()[1]["status"], "ready", "A working replacement must clear the fault")

/datum/unit_test/overmap_thruster/corner_mount/Run()
	var/turf/cabin = locate(ship.x, ship.y + 1, ship.z)
	for(var/direction in list(NORTH, EAST, NORTHEAST))
		var/turf/tile = get_step(cabin, direction)
		tile.ChangeTurf(/turf/closed/wall)
	var/turf/mount = get_step(cabin, NORTHEAST)
	mount = mount.ChangeTurf(/turf/closed/indestructible/riveted)
	var/obj/machinery/ship_engine/thruster/original = spawn_thruster(mount.x, mount.y, EAST)
	TEST_ASSERT(get_turf(original) == mount, "Map placement must keep the physical mount on the wall")
	qdel(original)
	var/mob/living/carbon/human/engineer = allocate(/mob/living/carbon/human/consistent, cabin)
	engineer.setDir(NORTHEAST)
	var/obj/structure/frame/machine/frame = allocate(/obj/structure/frame/machine, cabin)
	frame.set_anchored(TRUE)
	frame.state = FRAME_STATE_WIRED
	var/obj/item/circuitboard/machine/maneuvering_thruster/board = allocate(__IMPLIED_TYPE__, cabin)
	TEST_ASSERT(frame.install_board(engineer, board, by_hand = FALSE), "The printed board must fit a wired machine frame")
	var/obj/item/stock_parts/capacitor/capacitor = allocate(__IMPLIED_TYPE__, cabin)
	var/obj/item/stock_parts/servo/servo = allocate(__IMPLIED_TYPE__, cabin)
	var/obj/item/stack/cable_coil/cable = allocate(__IMPLIED_TYPE__, cabin, 2)
	TEST_ASSERT(capacitor.melee_attack_chain(engineer, frame, list()), "The frame must accept the capacitor")
	TEST_ASSERT(servo.melee_attack_chain(engineer, frame, list()), "The frame must accept the servo")
	TEST_ASSERT(cable.melee_attack_chain(engineer, frame, list()), "The frame must accept the cable")
	var/obj/item/screwdriver/screwdriver = allocate(__IMPLIED_TYPE__, cabin)
	TEST_ASSERT(frame.finalize_construction(engineer, screwdriver), "The assembled frame must mount a replacement at the hull corner")
	var/obj/machinery/ship_engine/thruster/replacement = locate() in cabin
	TEST_ASSERT_NOTNULL(replacement, "Construction must keep the control panel inside the cabin")
	allocated += replacement
	TEST_ASSERT_EQUAL(replacement.nozzle_turf(), mount, "The force must still act at the original hull tile")
	TEST_ASSERT_EQUAL(replacement.dir, NORTHEAST, "The panel must mount toward the wall from its service tile")
	TEST_ASSERT_EQUAL(replacement.exhaust_dir, EAST, "Replacement must preserve the mapped exhaust direction")
	TEST_ASSERT_EQUAL(replacement.pixel_x, 25, "The panel must reach the wall like other wall-mounted machines")
	TEST_ASSERT_EQUAL(replacement.pixel_y, 25, "A diagonal mount must reach the corner on both axes")
	TEST_ASSERT(replacement.IsReachableBy(engineer), "The service panel must be reachable from its diagonal cabin tile")
	TEST_ASSERT_EQUAL(ship.thruster_display()[1]["status"], "ready", "The rebuilt mount must become ready")
	replacement.take_damage(160, BRUTE, NONE, FALSE)
	TEST_ASSERT_EQUAL(ship.thruster_display()[1]["status"], "broken", "A damaged machine must report a fault")
	replacement.repair_damage(replacement.max_integrity)
	TEST_ASSERT_EQUAL(ship.thruster_display()[1]["status"], "ready", "Repair must restore the cached marker")

/// Real reverse thrust drives the gauge and consumes only the energy actually available.
/datum/unit_test/overmap_thruster/reverse_thrust/Run()
	var/turf/mount = get_turf(ship)
	var/obj/machinery/power/apc/apc = allocate(/obj/machinery/power/apc, mount)
	apc.cell = allocate(/obj/item/stock_parts/power_store/cell, apc)
	apc.operating = TRUE
	hull_area.power_equip = TRUE
	spawn_thruster(ship.x, ship.y + 2, NORTH)
	apc.cell.charge = 10 JOULES
	navigation.helm_engaged = TRUE
	navigation.throttle = -100
	var/datum/overmap/sector/chart = navigation.sector
	var/start = chart.simulated_until
	chart.advance_to(start + 0.2 SECONDS)
	TEST_ASSERT(navigation.motion.velocity_y < 0 && navigation.forward_thrust < 0, "Thrust from a north-facing exhaust must move the hull south and show a negative reading")
	TEST_ASSERT_EQUAL(apc.cell.charge, 0, "A partially funded impulse must debit the remaining cell energy")
	var/list/forecast = navigation.predict_trajectory()
	var/coast_y = navigation.motion.sector_y + 20 * navigation.motion.velocity_y
	TEST_ASSERT(abs(forecast[1]["y"] - coast_y) < 0.001, "A depleted cell must forecast drift even before the next simulation step")
	var/speed = navigation.motion.speed
	chart.advance_to(start + 0.4 SECONDS)
	TEST_ASSERT_EQUAL(navigation.motion.speed, speed, "Once the cell is depleted, the same held order must coast")
	TEST_ASSERT_EQUAL(navigation.forward_thrust, 0, "An unfunded request must show zero thrust")

/datum/unit_test/overmap_thruster/flight_assist/Run()
	install_flight_thrusters()
	var/datum/overmap/sector/chart = navigation.sector
	var/start = chart.simulated_until
	navigation.flight_assist = TRUE
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 0, 3, start)
	chart.advance_to(start + 1 SECONDS)
	TEST_ASSERT_EQUAL(navigation.motion.speed, 3, "Aligned drift must retain speed with FA on")
	TEST_ASSERT_EQUAL(navigation.forward_thrust, 0, "FA must not command forward thrust during drift")
	TEST_ASSERT_EQUAL(navigation.lateral_thrust, 0, "Aligned drift needs no lateral impulse")
	var/next = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 2, 3, next)
	chart.advance_to(next + 1 SECONDS)
	TEST_ASSERT(abs(navigation.motion.velocity_x) < 2, "FA must reduce sideways drift using the mounted nozzles")
	TEST_ASSERT_EQUAL(navigation.motion.velocity_y, 3, "Correcting sideways drift must preserve forward speed")

/// A brief loss of power to the maneuvering nozzles must leave automatic braking armed.
/datum/unit_test/overmap_thruster/cruise_brake_waits/Run()
	install_flight_thrusters()
	hull_area.requires_power = TRUE
	hull_area.power_equip = FALSE
	var/datum/overmap/sector/chart = navigation.sector
	var/start = chart.simulated_until
	var/speed = navigation.flight_speed_limit() + 1
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 0, speed, start)
	navigation.cruise_phase = 2 // Active cruise, as published to the helm.
	TEST_ASSERT(navigation.request_brake(), "The pilot must be able to command a powered exit")
	chart.advance_to(start + 1 SECONDS)
	TEST_ASSERT_EQUAL(navigation.motion.velocity_y, speed, "An unfunded brake must retain the entire velocity")
	TEST_ASSERT(navigation.cruise_phase && navigation.braking, "The brake must stay armed")
	TEST_ASSERT(!navigation.request_brake(), "A second pilot command must not replace the forced brake")
	TEST_ASSERT(!navigation.kinetic_flight_ready(), "Weapons must remain locked throughout braking")
	hull_area.requires_power = FALSE
	chart.advance_to(start + 2 SECONDS)
	TEST_ASSERT(navigation.motion.velocity_y < speed, "Restoring the supply must resume brake thrust")
	chart.advance_to(start + 6 SECONDS)
	TEST_ASSERT(navigation.cruise_phase && !navigation.braking, "Actual counterthrust must bring the ship into reboot")
	TEST_ASSERT(navigation.motion.speed <= navigation.flight_speed_limit(), "The reboot must begin at normal speed")
	TEST_ASSERT(navigation.cruise_reboot_stage && !navigation.kinetic_flight_ready(), "Power allocation must recover before the weapons")
	chart.advance_to(start + 20 SECONDS)
	TEST_ASSERT_EQUAL(navigation.cruise_phase, 0, "Reboot must finish on the sector clock")

/// A lost reverse bank must release a stalled cruise brake without changing the hull's momentum.
/datum/unit_test/overmap_thruster/cruise_brake_loses_reverse/Run()
	install_flight_thrusters()
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The original main drive must still work")
	var/datum/overmap/sector/chart = navigation.sector
	var/start = chart.simulated_until
	var/speed = navigation.flight_speed_limit() + 1
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 0, speed, start)
	navigation.cruise_phase = 2 // Start with an active cruise before ordering a powered exit.
	TEST_ASSERT(navigation.request_brake(), "The pilot must be able to order cruise braking")
	for(var/obj/machinery/ship_engine/thruster/nozzle as anything in ship.thruster_list)
		if(nozzle.exhaust_dir == NORTH)
			nozzle.set_machine_stat(nozzle.machine_stat | BROKEN)
	chart.advance_to(start + 6 SECONDS)
	TEST_ASSERT(!navigation.braking && navigation.cruise_phase, "A brake with no counterthrust must give way to the staged reboot")
	TEST_ASSERT_EQUAL(navigation.motion.velocity_y, speed, "Rebooting above normal speed must preserve inertial drift")
	TEST_ASSERT(!navigation.kinetic_flight_ready(), "Weapons must still wait for their own reboot stage")
	chart.advance_to(start + 20 SECONDS)
	TEST_ASSERT(!navigation.cruise_phase && navigation.kinetic_flight_ready(), "The systems must recover while the hull is still drifting")
	TEST_ASSERT(navigation.command_throttle(0), "The helm must accept manual orders again")

/// A region narrower than one step must still earn exactly one delayed impact.
/datum/unit_test/overmap_thruster/cruise_swept_impact/Run()
	var/datum/overmap/sector/chart = navigation.sector
	var/start = chart.simulated_until
	var/speed = navigation.flight_speed_limit() + 10
	var/travel = speed * 0.2
	navigation.zones = list(allocate(/datum/overmap/zone, "Поток", "meteors", 0, travel / 2, travel / 4))
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 0, speed, start)
	navigation.cruise_phase = 2 // Active cruise, as published to the helm.
	navigation.end_cruise("Перегрев ядра")
	chart.advance_to(start + 0.2 SECONDS)
	TEST_ASSERT(navigation.motion.sector_y > 0.75 * travel, "The hull must pass completely across the narrow zone")
	TEST_ASSERT_EQUAL(navigation.motion.velocity_y, speed, "The forced exit must preserve the hull's drift")
	TEST_ASSERT(!navigation.braking, "The cruise cutoff must not apply counterthrust")
	TEST_ASSERT_EQUAL(length(navigation.cruise_impacts), 1, "A crossing must commit an impact even with neither endpoint inside")
	var/list/countdown = navigation.cruise_data()
	TEST_ASSERT(countdown["impact_seconds"] > 0, "Show the countdown before dealing damage")
	navigation.resolve_cruise_impacts()
	TEST_ASSERT_EQUAL(length(navigation.cruise_impacts), 1, "Leaving the zone must not skip the countdown")
	chart.advance_to(start + 1 SECONDS)
	TEST_ASSERT_EQUAL(length(navigation.cruise_impacts), 1, "The same crossing must not be scheduled again")

/datum/unit_test/overmap_thruster/emergency_brake/Run()
	install_flight_thrusters()
	var/datum/overmap/sector/chart = navigation.sector
	var/start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 4, 2, start)
	var/expected_distance = navigation.get_braking_distance()
	TEST_ASSERT_NOTNULL(expected_distance, "The available axes must support a finite stopping distance")
	TEST_ASSERT(navigation.request_brake(emergency = TRUE), "The emergency order must work with the main engines switched off")
	chart.advance_to(start + 1 SECONDS)
	var/datum/overmap/motion/state = navigation.motion
	TEST_ASSERT(state.velocity_x < 4 && state.velocity_y < 2 && abs(state.velocity_x - 2 * state.velocity_y) < 0.001, "Healthy RCS must brake directly against diagonal drift")
	TEST_ASSERT(navigation.emergency_braking && !navigation.commanded_thrust(), "The emergency brake must never command main thrust")
	chart.advance_to(start + 20 SECONDS)
	TEST_ASSERT(!state.speed && !navigation.braking && !navigation.emergency_braking, "The brake must stop exactly once, without accelerating backwards")
	TEST_ASSERT(abs(sqrt(state.sector_x ** 2 + state.sector_y ** 2) - expected_distance) < 0.01, "The measured distance must match the brake prediction")
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The second drift requires a ready main drive")
	start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 0, -1, start)
	navigation.request_brake(emergency = TRUE)
	chart.advance_to(start + 1 SECONDS)
	TEST_ASSERT_EQUAL(state.velocity_y, -1, "The emergency brake must leave a drift only the main drive can counter")
	navigation.request_brake()
	chart.advance_to(start + 3 SECONDS)
	TEST_ASSERT_EQUAL(state.speed, 0, "The ordinary brake must use the ready main drive against the same drift")

/datum/unit_test/overmap_thruster/partial_brake/Run()
	hull_area.requires_power = FALSE
	spawn_thruster(ship.x, ship.y + 2, NORTH)
	spawn_thruster(ship.x + 1, ship.y + 2, NORTH)
	var/datum/overmap/sector/chart = navigation.sector
	var/start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 2, 1, start)
	TEST_ASSERT_NULL(navigation.get_braking_distance(), "A missing side axis must suppress the full-stop distance")
	TEST_ASSERT(navigation.request_brake(), "The service brake must accept available counterthrust")
	chart.advance_to(start + 2 SECONDS)
	TEST_ASSERT_EQUAL(navigation.motion.velocity_x, 2, "Unavailable counterthrust must preserve the lateral drift")
	TEST_ASSERT(abs(navigation.motion.velocity_y) < 0.00001 && !navigation.braking, "The available axis must stop without reversing and release the order")

/datum/unit_test/overmap_thruster/stabilization/Run()
	install_flight_thrusters()
	var/obj/machinery/power/apc/apc = allocate(/obj/machinery/power/apc, get_turf(ship))
	apc.cell = allocate(/obj/item/stock_parts/power_store/cell, apc)
	apc.operating = TRUE
	hull_area.requires_power = TRUE
	hull_area.power_equip = TRUE
	var/datum/overmap/sector/chart = navigation.sector
	var/datum/overmap/motion/state = navigation.motion
	var/start = chart.simulated_until
	var/list/counterthrust = navigation.rcs_motion(0, -1, 0)
	var/spin = -counterthrust[3] * 0.3
	TEST_ASSERT(spin > 0, "The fixture must have counterclockwise torque")
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 4, 2, start, spin)
	var/charge = apc.cell.charge
	TEST_ASSERT(navigation.request_stabilization(), "The stabilizer must accept a spinning hull with the main drive off")
	chart.advance_to(start + 0.2 SECONDS)
	TEST_ASSERT(state.angular_velocity > 0 && state.angular_velocity < spin && navigation.stabilizing, "Rotation must slow over a funded step")
	TEST_ASSERT(apc.cell.charge < charge, "The opposing pulse must consume electricity")
	var/first_pulse = charge - apc.cell.charge
	charge = apc.cell.charge
	chart.advance_to(start + 0.4 SECONDS)
	TEST_ASSERT_EQUAL(state.angular_velocity, 0, "The last pulse must stop at zero without reversing rotation")
	TEST_ASSERT(!navigation.stabilizing && !navigation.braking, "The stabilizer must release without enabling the translational brake")
	TEST_ASSERT(apc.cell.charge < charge && charge - apc.cell.charge < first_pulse, "The final partial pulse must consume less power")
	TEST_ASSERT(abs(state.velocity_x - 4) < 0.00001 && abs(state.velocity_y - 2) < 0.00001, "Balanced yaw thrusters must preserve translational drift")

	start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 0, 0, start, -spin)
	TEST_ASSERT(navigation.request_stabilization(), "Pure rotation in the other direction must also be controllable")
	chart.advance_to(start + 1 SECONDS)
	TEST_ASSERT_EQUAL(state.angular_velocity, 0, "The opposite pair must stop counterclockwise rotation")
	start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 0, 0, start, -spin)
	hull_area.power_equip = FALSE
	navigation.request_stabilization()
	chart.advance_to(start + 0.2 SECONDS)
	TEST_ASSERT_EQUAL(state.angular_velocity, -spin, "An unfunded request must leave the original rotation intact")
	TEST_ASSERT(!navigation.stabilizing, "A failed attempt must release the stabilizer")

/datum/unit_test/overmap_thruster/autopilot_departure/Run()
	install_flight_thrusters()
	TEST_ASSERT(navigation.set_engines_running(TRUE), "Departure requires the main drive")
	TEST_ASSERT(navigation.dock(instant = TRUE, station_authorized = TRUE), "Start at the station berth")
	var/datum/overmap/sector/chart = navigation.sector
	var/datum/overmap/site/space/target = allocate(__IMPLIED_TYPE__)
	target.id = "autopilot-departure-target"
	target.sector_x = navigation.motion.sector_x + 200
	target.sector_y = navigation.motion.sector_y
	chart.sites[target.id] = target
	navigation.discover_site(target)
	TEST_ASSERT(navigation.select_site(target.id), "Select a different destination while moored")
	TEST_ASSERT(navigation.engage_autopilot(), "The autopilot must start departure with a planned route")
	var/deadline = world.time + 35 SECONDS
	UNTIL((!navigation.docked && !navigation.berth_operation) || world.time >= deadline)
	TEST_ASSERT(!navigation.docked && !navigation.berth_operation, "The departure must complete and release the helm")
	TEST_ASSERT(navigation.autopilot_is_steering() && navigation.flight_destination() == target, "The selected route must survive automatic departure")

/datum/unit_test/overmap_thruster/braking_yaw_limit/Run()
	install_flight_thrusters()
	var/datum/overmap/sector/chart = navigation.sector
	var/start = chart.simulated_until
	var/rated_spin = navigation.turn_rate()
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 0, 4, start, rated_spin)
	TEST_ASSERT(navigation.request_brake(emergency = TRUE), "The yaw test requires active counterthrust")
	navigation.yaw_order = 1
	chart.advance_to(start + 0.2 SECONDS)
	TEST_ASSERT(navigation.braking && navigation.motion.speed < 4, "Holding yaw must still permit braking")
	TEST_ASSERT_EQUAL(navigation.motion.angular_velocity, rated_spin, "Powered yaw must respect the same turn limit during braking")
	navigation.yaw_order = -1
	chart.advance_to(start + 0.4 SECONDS)
	TEST_ASSERT(navigation.motion.angular_velocity < rated_spin, "Opposite thrust must still reduce spin during braking")

/datum/unit_test/overmap_thruster/rotating_brake/Run()
	install_flight_thrusters()
	var/datum/overmap/sector/chart = navigation.sector
	var/start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 2, 2, start, 5)
	var/expected_distance = navigation.get_braking_distance()
	TEST_ASSERT_NOTNULL(expected_distance, "The brake must predict a stop with both axes available")
	var/travelled = navigation.travelled
	TEST_ASSERT(navigation.request_brake(), "Engage the normal brake")
	chart.advance_to(start + 5 SECONDS)
	TEST_ASSERT_EQUAL(navigation.motion.speed, 0, "A rotating hull must stop its translation without reversing")
	TEST_ASSERT(abs(navigation.motion.angular_velocity - 5) < 0.00001, "Balanced translational braking must preserve spin")
	TEST_ASSERT(abs(navigation.travelled - travelled - expected_distance) < 0.001, "The real braking distance must match the predicted distance")

/datum/unit_test/overmap_thruster/autopilot_turn/Run()
	install_flight_thrusters()
	TEST_ASSERT(navigation.set_engines_running(TRUE), "The route fixture needs a working main drive")
	var/datum/overmap/sector/chart = navigation.sector
	var/start = chart.simulated_until
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 0, 0, start)
	site.sector_x = 200
	site.sector_y = 0
	TEST_ASSERT(navigation.engage_autopilot(), "The route must engage with symmetric yaw and real reverse authority")
	chart.advance_to(start + 0.2 SECONDS)
	TEST_ASSERT(navigation.motion.angular_velocity > 0 && !navigation.motion.speed, "The true RCS must build clockwise angular velocity before the ship accelerates")
	chart.advance_to(start + 35 SECONDS)
	TEST_ASSERT(navigation.motion.sector_x > 20 && abs(navigation.motion.sector_y) < 3, "The turned hull must travel along the planned eastbound leg")
	chart.advance_to(start + 160 SECONDS)
	TEST_ASSERT(navigation.in_arrival_range(site) && navigation.motion.speed <= 0.05 && navigation.motion.can_latch(), "The route must reach the berth envelope slowly enough to latch")

/// Several console reads can straddle a change of power without a sector step.
/datum/unit_test/overmap_thruster/forecast_power/Run()
	install_flight_thrusters()
	var/obj/machinery/power/apc/apc = allocate(/obj/machinery/power/apc, get_turf(ship))
	apc.cell = allocate(/obj/item/stock_parts/power_store/cell, apc)
	apc.operating = TRUE
	hull_area.requires_power = TRUE
	hull_area.power_equip = TRUE
	var/datum/overmap/sector/chart = navigation.sector
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 2, 2, chart.simulated_until, 5)
	TEST_ASSERT(navigation.request_brake(), "The forecast needs an active braking order")
	var/charge = apc.cell.charge
	var/distance = navigation.get_braking_distance()
	TEST_ASSERT_NOTNULL(distance, "The funded rotating hull should stop")
	var/list/first = navigation.predict_trajectory()
	var/first_json = json_encode(first)
	var/stop_x = first[1]["x"]
	first[1]["x"] = -100
	var/list/second = navigation.predict_trajectory()
	TEST_ASSERT_EQUAL(second[1]["x"], stop_x, "One viewer must not change another viewer's trajectory")
	TEST_ASSERT_EQUAL(json_encode(second), first_json, "TGUI must receive the same array of points from a cached forecast")
	TEST_ASSERT_EQUAL(apc.cell.charge, charge, "Forecasts must not consume power")

	apc.cell.charge = 1 JOULES
	var/list/limited = navigation.predict_trajectory()
	TEST_ASSERT(limited[1]["x"] > stop_x, "A brownout must lengthen the projected drift immediately")
	var/limited_distance = navigation.get_braking_distance()
	TEST_ASSERT(isnull(limited_distance) || limited_distance > distance, "An underfunded brake must lose the old stopping distance")

/// The scheduler may spread work over ticks, but no interval may be skipped or run twice.
/datum/unit_test/overmap_thruster/sector_catchup/Run()
	var/datum/overmap/sector/chart = navigation.sector
	var/start = chart.simulated_until
	var/target = start + 10 SECONDS
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 2, 1, start, 5)
	TEST_ASSERT(!chart.advance_to(target, budgeted = TRUE), "A busy sector must yield during a long catch-up")
	var/boundary = chart.simulated_until
	TEST_ASSERT(boundary > start && boundary < target, "A slice must publish only its completed steps")
	TEST_ASSERT_EQUAL(navigation.motion.last_update, boundary, "Hull and sector must agree after a partial interval")
	TEST_ASSERT(!chart.advance_to(target, budgeted = TRUE), "A second processor cannot take another slice on the same tick")
	TEST_ASSERT_EQUAL(chart.simulated_until, boundary, "Repeated polling must not spend the budget twice")
	TEST_ASSERT(chart.advance_to(target), "A synchronous command must close the remaining interval")
	TEST_ASSERT(abs(navigation.motion.sector_x - 20) < 0.001 && abs(navigation.motion.sector_y - 10) < 0.001, "All drift must be integrated exactly once")
	TEST_ASSERT_EQUAL(navigation.motion.heading, 50, "A deferred hull must retain angular momentum")
	TEST_ASSERT_EQUAL(navigation.motion.last_update, target, "The command must see the final pose")

/// A forced exit on the first old step must finish rebooting on the same clock.
/datum/unit_test/overmap_thruster/cruise_late_exit/Run()
	install_flight_thrusters()
	TEST_ASSERT(navigation.set_engines_running(TRUE), "Start the fixture drive")
	var/datum/overmap/sector/chart = navigation.sector
	var/start = world.time - 10 SECONDS
	chart.simulated_until = start
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 0, 0, start)
	navigation.cruise_phase = 2 // Active, without a working controller.
	navigation.cruise_deadline = start + 1 SECONDS
	navigation.helm_engaged = TRUE
	chart.advance_to(world.time)
	TEST_ASSERT_EQUAL(navigation.cruise_phase, 0, "A stale forced exit must not restart the reboot at the end of catch-up")

/// A crew cannot react to a warning dated before its discovery.
/datum/unit_test/overmap_thruster/cruise_late_warning/Run()
	var/datum/overmap/sector/chart = navigation.sector
	var/start = world.time - 6 SECONDS
	var/speed = navigation.flight_speed_limit() + 10
	var/travel = speed * 0.2
	navigation.zones = list(allocate(/datum/overmap/zone, "Поток", "meteors", 0, travel / 2, travel / 4))
	chart.simulated_until = start
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 0, speed, start)
	navigation.cruise_phase = 2
	navigation.end_cruise("Перегрев ядра")
	chart.advance_to(world.time)
	var/list/countdown = navigation.cruise_data()
	TEST_ASSERT_EQUAL(countdown["impact_seconds"], 4, "A delayed crossing must still give the full warning")
	navigation.resolve_cruise_impacts()
	TEST_ASSERT_EQUAL(length(navigation.cruise_impacts), 1, "The newly announced crossing cannot resolve immediately")

/// Simulate two connected pilots in CI without bypassing server-side order handling.
/datum/overmap/navigation/space/helm_test/manual_pilot_can_fly(datum/tgui/ui)
	return !!ui?.user

/datum/unit_test/overmap_thruster/cruise_blocked_axis
	navigation_type = /datum/overmap/navigation/space/helm_test

/datum/unit_test/overmap_thruster/cruise_blocked_axis/Run()
	var/turf/helm = get_turf(ship)
	var/datum/tgui/first = allocate(/datum/tgui, allocate(/mob/living/carbon/human/consistent, helm), allocate(/obj/machinery/computer/overmap_navigation, helm), "SpaceNavigation")
	var/datum/tgui/second = allocate(/datum/tgui, allocate(/mob/living/carbon/human/consistent, helm), allocate(/obj/machinery/computer/overmap_navigation, helm), "SpaceNavigation")
	navigation.cruise_phase = 2
	for(var/order in list(-1, 1))
		TEST_ASSERT(navigation.command_manual_helm(first, list("forward" = order, "side" = 0, "yaw" = 0)), "A cruise-only forward or reverse input must be treated as zero")
		TEST_ASSERT_NULL(navigation.manual_ui, "A forbidden axis must not own the helm")
		TEST_ASSERT(!navigation.command_manual_helm(first, list("renew" = TRUE)), "Renewal must not resurrect a blocked order")
	TEST_ASSERT(navigation.command_manual_helm(second, list("forward" = -1, "side" = 1, "yaw" = 0)), "The other console must still be able to steer")
	TEST_ASSERT_EQUAL(navigation.throttle, 0, "A mixed order must drop only the blocked axis")
	TEST_ASSERT_EQUAL(navigation.maneuver_direction, EAST, "Keep the permitted steering axis")
	TEST_ASSERT(!navigation.command_manual_helm(first, list("forward" = -1, "side" = 0, "yaw" = 0)), "A different pilot cannot release the owner")
	TEST_ASSERT(navigation.command_manual_helm(second, list("renew" = TRUE)), "Only the owner can renew steering")
	TEST_ASSERT(navigation.command_manual_helm(second, list("forward" = -1, "side" = 0, "yaw" = 0)), "Dropping steering while holding reverse releases the owner")
	TEST_ASSERT_NULL(navigation.manual_ui, "The helm must be free")

/// A zone crossed entirely before a held order expires must still be recorded.
/datum/unit_test/overmap_thruster/cruise_split_step
	navigation_type = /datum/overmap/navigation/space/helm_test

/datum/unit_test/overmap_thruster/cruise_split_step/Run()
	var/datum/overmap/sector/chart = navigation.sector
	var/start = chart.simulated_until
	var/speed = navigation.flight_speed_limit() + 10
	var/turf/helm = get_turf(ship)
	var/datum/tgui/ui = allocate(/datum/tgui, allocate(/mob/living/carbon/human/consistent, helm), allocate(/obj/machinery/computer/overmap_navigation, helm), "SpaceNavigation")
	navigation.zones = list(allocate(/datum/overmap/zone, "Поток", "meteors", 0, speed * 0.05, speed * 0.025))
	chart.place_ship_at_boundary(navigation, 0, 0, 0, 0, speed, start)
	navigation.cruise_phase = 2
	navigation.end_cruise("Перегрев ядра")
	TEST_ASSERT(navigation.command_manual_helm(ui, list("forward" = 0, "side" = 1, "yaw" = 0)), "Begin a held order in drift")
	navigation.manual_until = start + 0.1 SECONDS
	chart.advance_to(start + 0.2 SECONDS)
	TEST_ASSERT_NULL(navigation.manual_ui, "The order must expire between endpoints")
	TEST_ASSERT_EQUAL(length(navigation.cruise_impacts), 1, "The first half of the movement must be swept exactly once")
	TEST_ASSERT_EQUAL(navigation.motion.last_update, start + 0.2 SECONDS, "Release must not discard the remainder of the step")
