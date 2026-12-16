/** Native engine registration stays nominal; the overmap reads delivered gas power separately. */
/obj/machinery/power/shuttle_engine
	/// Ordinary shuttle engines retain their original unlimited propellant behaviour.
	var/requires_combustion = FALSE
	/// Gas receiver supplying this nozzle, without retaining a dismantled machine.
	var/datum/weakref/combustion_feed
	/// Exhaust plume shown while the nozzle delivers commanded thrust.
	var/mutable_appearance/exhaust
	/// Plume colours from the nozzle outward; bluespace drives by default.
	var/list/exhaust_gradient = list("#FFFFFF", "#9FF4FF", "#2F8CFF")
	/// Last feed palette, so changing converters refreshes an already firing plume.
	var/list/last_exhaust_gradient
	/// Engineer's switch on the engine console; a switched-off nozzle gives no thrust and takes no gas.
	var/crew_enabled = TRUE

/obj/machinery/power/shuttle_engine/Destroy(force)
	exhaust = null
	return ..()

/obj/machinery/power/shuttle_engine/shuttleRotate(rotation, params)
	if((params & ROTATE_OFFSET) && (bound_width != ICON_SIZE_X || bound_height != ICON_SIZE_Y))
		// The native rotation only recalculates multitile offsets when the bounds start at the anchor.
		bound_x = 0
		bound_y = 0
	return ..()

/**
 * Display a looping flame at the outlet, scaled to the nozzle width.
 *
 * Arguments:
 * * thrust - Fraction of full thrust currently delivered
 * * boosted - Whether the supplying fusion core is in overdrive
 * * gradient - Core, middle and rim colours supplied by the converter
 */
/obj/machinery/power/shuttle_engine/proc/set_exhaust(thrust, boosted = FALSE, list/gradient)
	if(thrust <= 0)
		if(exhaust)
			cut_overlay(exhaust)
			exhaust = null
			last_exhaust_gradient = null
			set_light(0)
		return

	var/static/list/afterburner_gradient = list("#FFFFFF", "#C9FFB8", "#2BD23C")
	gradient = boosted ? afterburner_gradient : (gradient || exhaust_gradient)
	var/flame_state = "[clamp(CEILING(thrust * 3, 1), 1, 3)]"
	if(exhaust && exhaust.icon_state == flame_state && exhaust.dir == dir && last_exhaust_gradient == gradient)
		return
	if(exhaust)
		cut_overlay(exhaust)
	last_exhaust_gradient = gradient
	exhaust = make_mutable_appearance_directional(mutable_appearance('modular_bandastation/overmap/icons/nozzle_flame.dmi', flame_state), dir)
	// The sprite starts at the near edge of the tile immediately outside the nozzle.
	var/list/offset = dir2offset(dir)
	exhaust.pixel_x = (bound_width - ICON_SIZE_X + offset[1] * (bound_width + ICON_SIZE_X)) / 2
	exhaust.pixel_y = (bound_height - ICON_SIZE_Y + offset[2] * (bound_height + ICON_SIZE_Y)) / 2
	exhaust.transform = matrix().Scale(offset[1] ? 1 : bound_width / ICON_SIZE_X, offset[2] ? 1 : bound_height / ICON_SIZE_Y)
	// The sprite's RGB channels mask the hot core, middle flame and outer rim.
	exhaust.color = gradient
	add_overlay(exhaust)
	set_light(2, 1, gradient[2])

/** Standard small nozzle; the converter determines its working fluid and delivered thrust. */
/obj/machinery/power/shuttle_engine/propulsion/standard
	name = "малое корабельное сопло"
	desc = "Стандартное сопло двигательной установки. Требует подачи рабочего тела от преобразователя тяги."
	requires_combustion = TRUE
	circuit = /obj/item/circuitboard/machine/engine/propulsion/standard
	engine_power = 2
	integrity_failure = 0.5

/** Standard small nozzle retaining the native left appearance. */
/obj/machinery/power/shuttle_engine/propulsion/standard/left
	name = "левое малое корабельное сопло"
	icon_state = /obj/machinery/power/shuttle_engine/propulsion/left::icon_state
	circuit = /obj/item/circuitboard/machine/engine/propulsion/standard/left

/** Standard small nozzle retaining the native right appearance. */
/obj/machinery/power/shuttle_engine/propulsion/standard/right
	name = "правое малое корабельное сопло"
	icon_state = /obj/machinery/power/shuttle_engine/propulsion/right::icon_state
	circuit = /obj/item/circuitboard/machine/engine/propulsion/standard/right

/** Standard small nozzle retaining the native burst appearance. */
/obj/machinery/power/shuttle_engine/propulsion/standard/burst
	name = "малое корабельное сопло «Burst»"
	icon_state = /obj/machinery/power/shuttle_engine/propulsion/burst::icon_state
	circuit = /obj/item/circuitboard/machine/engine/propulsion/standard/burst

/** Standard small nozzle retaining the native burst/left appearance. */
/obj/machinery/power/shuttle_engine/propulsion/standard/burst/left
	name = "левое корабельное сопло «Burst»"
	icon_state = /obj/machinery/power/shuttle_engine/propulsion/burst/left::icon_state
	circuit = /obj/item/circuitboard/machine/engine/propulsion/standard/burst/left

/** Standard small nozzle retaining the native burst/right appearance. */
/obj/machinery/power/shuttle_engine/propulsion/standard/burst/right
	name = "правое корабельное сопло «Burst»"
	icon_state = /obj/machinery/power/shuttle_engine/propulsion/burst/right::icon_state
	circuit = /obj/item/circuitboard/machine/engine/propulsion/standard/burst/right

/** Standard heavy nozzle retaining the native two-by-two footprint. */
/obj/machinery/power/shuttle_engine/large/standard
	name = "большое корабельное сопло"
	desc = "Тяжёлое стандартное сопло. При полной тяге требует вчетверо больше рабочего тела, чем малое."
	requires_combustion = TRUE
	circuit = /obj/item/circuitboard/machine/engine/propulsion/standard/large
	integrity_failure = 0.5
	// Four small nozzles' footprint.
	engine_power = 8

/** Standard three-by-three nozzle, with the same capacity per tile as the smaller sizes. */
/obj/machinery/power/shuttle_engine/huge/standard
	name = "огромное корабельное сопло"
	desc = "Стандартное сопло для крупных кораблей. Требует подачи рабочего тела от преобразователя тяги."
	requires_combustion = TRUE
	circuit = /obj/item/circuitboard/machine/engine/propulsion/standard/huge
	integrity_failure = 0.5
	engine_power = 18

/** Compatibility for maps using the former fuel-specific nozzle paths. */
/obj/machinery/power/shuttle_engine/propulsion/tritium
	parent_type = /obj/machinery/power/shuttle_engine/propulsion/standard

/** Compatibility for the former heavy fusion nozzle. */
/obj/machinery/power/shuttle_engine/large/tritium
	parent_type = /obj/machinery/power/shuttle_engine/large/standard

/**
 * Fuel gauges of real supply networks; each mixture and canister is counted once, including those behind inlet pumps.
 *
 * Arguments:
 * * networks - Pipelines feeding the drive; the list is extended while walking
 * * gases - Gas type to crew-facing name
 *
 * Returns a list of gauges: name, amount in moles and the nominal fill of the connected storage of that gas.
 */
/proc/overmap_fuel_gauges(list/networks, list/gases)
	var/list/mixtures = list()
	var/list/canisters = list()
	var/list/tanks = list()
	for(var/index = 1; index <= length(networks); index++)
		var/datum/pipeline/network = networks[index]
		if(!network)
			continue
		mixtures |= network.return_air()
		for(var/obj/machinery/atmospherics/components/component as anything in network.other_atmos_machines)
			mixtures |= component.return_airs_for_reconcilation(network)
			networks |= component.return_pipenets_for_reconcilation(network)
			if(istype(component, /obj/machinery/atmospherics/components/binary/pump))
				if(component.parents[2] == network && component.parents[1])
					networks |= component.parents[1]
			else if(istype(component, /obj/machinery/atmospherics/components/tank))
				tanks |= component
			else if(istype(component, /obj/machinery/atmospherics/components/unary/portables_connector))
				var/obj/machinery/atmospherics/components/unary/portables_connector/connector = component
				if(istype(connector.connected_device, /obj/machinery/portable_atmospherics/canister))
					canisters |= connector.connected_device
	var/list/gauges = list()
	for(var/gas in gases)
		var/amount = 0
		for(var/datum/gas_mixture/mixture as anything in mixtures)
			amount += mixture.moles[gas]
		// A standard filled canister is the full mark, as TG fills them in create_gas().
		var/capacity = 0
		for(var/obj/machinery/portable_atmospherics/canister/canister as anything in canisters)
			if(canister.gas_type == gas)
				capacity += canister.maximum_pressure * canister.filled * canister.air_contents.volume / (R_IDEAL_GAS_EQUATION * T20C)
		for(var/obj/machinery/atmospherics/components/tank/tank as anything in tanks)
			if(tank.gas_type == gas)
				capacity += tank.max_pressure * tank.starting_pressure_percent * tank.volume / (R_IDEAL_GAS_EQUATION * T20C)
		gauges += list(list("name" = gases[gas], "amount" = round(amount, 0.1), "capacity" = round(capacity, 0.1)))
	return gauges

/** Buildable converter using the existing heater appearance. */
/obj/item/circuitboard/machine/engine/heater/combustion
	name = "преобразователь тяги"
	build_path = /obj/machinery/atmospherics/components/unary/ship_engine_heater

// Boards from earlier installations rebuild the universal converter.
/obj/item/circuitboard/machine/engine/heater/combustion/large

/obj/item/circuitboard/machine/engine/heater/plasma
	parent_type = /obj/item/circuitboard/machine/engine/heater/combustion

/obj/item/circuitboard/machine/engine/heater/plasma_block
	parent_type = /obj/item/circuitboard/machine/engine/heater/combustion

/** Rebuilding a standard nozzle retains its requirement for a real converter. */
/obj/item/circuitboard/machine/engine/propulsion/standard
	name = "малое корабельное сопло"
	build_path = /obj/machinery/power/shuttle_engine/propulsion/standard

/** Board preserving the left nozzle during native rebuilding. */
/obj/item/circuitboard/machine/engine/propulsion/standard/left
	name = "левое малое корабельное сопло"
	build_path = /obj/machinery/power/shuttle_engine/propulsion/standard/left

/** Board preserving the right nozzle during native rebuilding. */
/obj/item/circuitboard/machine/engine/propulsion/standard/right
	name = "правое малое корабельное сопло"
	build_path = /obj/machinery/power/shuttle_engine/propulsion/standard/right

/** Board preserving the burst nozzle during native rebuilding. */
/obj/item/circuitboard/machine/engine/propulsion/standard/burst
	name = "малое корабельное сопло «Burst»"
	build_path = /obj/machinery/power/shuttle_engine/propulsion/standard/burst

/** Board preserving the burst/left nozzle during native rebuilding. */
/obj/item/circuitboard/machine/engine/propulsion/standard/burst/left
	name = "левое корабельное сопло «Burst»"
	build_path = /obj/machinery/power/shuttle_engine/propulsion/standard/burst/left

/** Board preserving the burst/right nozzle during native rebuilding. */
/obj/item/circuitboard/machine/engine/propulsion/standard/burst/right
	name = "правое корабельное сопло «Burst»"
	build_path = /obj/machinery/power/shuttle_engine/propulsion/standard/burst/right

/** Heavy standard nozzle board, usable with any compatible converter. */
/obj/item/circuitboard/machine/engine/propulsion/standard/large
	name = "большое корабельное сопло"
	build_path = /obj/machinery/power/shuttle_engine/large/standard

/** Three-by-three nozzle board using the native machine frame. */
/obj/item/circuitboard/machine/engine/propulsion/standard/huge
	name = "огромное корабельное сопло"
	build_path = /obj/machinery/power/shuttle_engine/huge/standard

/** Existing boards rebuild the same standardized hardware as newly printed boards. */
/obj/item/circuitboard/machine/engine/propulsion/tritium
	parent_type = /obj/item/circuitboard/machine/engine/propulsion/standard

/** Compatibility for the former heavy fusion nozzle board. */
/obj/item/circuitboard/machine/engine/propulsion/tritium/large
	parent_type = /obj/item/circuitboard/machine/engine/propulsion/standard/large

/** Standard nozzle boards available through shuttle engineering. */
/datum/design/board/stationtrauma_engine
	name = "Плата малого корабельного сопла"
	desc = "Плата стандартного сопла с подачей рабочего тела от преобразователя."
	build_path = /obj/item/circuitboard/machine/engine/propulsion/standard
	build_type = IMPRINTER
	category = list(
		RND_CATEGORY_MACHINE + RND_SUBCATEGORY_MACHINE_ENGINEERING
	)
	departmental_flags = DEPARTMENT_BITFLAG_CARGO | DEPARTMENT_BITFLAG_SCIENCE | DEPARTMENT_BITFLAG_ENGINEERING

/** Printable board for the left small nozzle. */
/datum/design/board/stationtrauma_engine/left
	name = "Плата: левое малое корабельное сопло"
	build_path = /obj/item/circuitboard/machine/engine/propulsion/standard/left

/** Printable board for the right small nozzle. */
/datum/design/board/stationtrauma_engine/right
	name = "Плата: правое малое корабельное сопло"
	build_path = /obj/item/circuitboard/machine/engine/propulsion/standard/right

/** Printable board for the burst small nozzle. */
/datum/design/board/stationtrauma_engine/burst
	name = "Плата: малое корабельное сопло «Burst»"
	build_path = /obj/item/circuitboard/machine/engine/propulsion/standard/burst

/** Printable board for the burst/left small nozzle. */
/datum/design/board/stationtrauma_engine/burst_left
	name = "Плата: левое корабельное сопло «Burst»"
	build_path = /obj/item/circuitboard/machine/engine/propulsion/standard/burst/left

/** Printable board for the burst/right small nozzle. */
/datum/design/board/stationtrauma_engine/burst_right
	name = "Плата: правое корабельное сопло «Burst»"
	build_path = /obj/item/circuitboard/machine/engine/propulsion/standard/burst/right

/** Printable board for the three-by-three standard nozzle. */
/datum/design/board/stationtrauma_engine/huge
	name = "Плата огромного корабельного сопла"
	build_path = /obj/item/circuitboard/machine/engine/propulsion/standard/huge

/** Keep the existing research design identity for heavy nozzles. */
/datum/design/board/stationtrauma_large_engine
	parent_type = /datum/design/board/stationtrauma_engine
	name = "Плата большого корабельного сопла"
	build_path = /obj/item/circuitboard/machine/engine/propulsion/standard/large

/** Universal converter board for the fleet's standard nozzles. */
/datum/design/board/stationtrauma_converter
	parent_type = /datum/design/board/stationtrauma_engine
	name = "Плата универсального преобразователя тяги"
	desc = "Плата преобразователя тяги для гелия и плазмы."
	build_path = /obj/item/circuitboard/machine/engine/heater/combustion

// Keep previously researched designs printable in saved techwebs.
/datum/design/board/stationtrauma_large_converter
	parent_type = /datum/design/board/stationtrauma_converter
	build_path = /obj/item/circuitboard/machine/engine/heater/combustion/large

/datum/design/board/stationtrauma_plasma_converter
	parent_type = /datum/design/board/stationtrauma_converter
	build_path = /obj/item/circuitboard/machine/engine/heater/plasma_block

/** One native pipe inlet, directed toward a separately installed physical nozzle. */
/obj/machinery/atmospherics/components/unary/ship_engine_heater
	name = "преобразователь тяги"
	desc = "Подаёт в сопло горячий гелий или плазму от ядра. На корабле без ядра может греть плазму от бортовой сети."
	icon = 'icons/turf/shuttle.dmi'
	icon_state = "heater"
	dir = SOUTH
	layer = OBJ_LAYER
	density = TRUE
	// It sits in the exhaust bay, as the native nozzles do.
	resistance_flags = FIRE_PROOF
	max_integrity = 300
	integrity_failure = 0.5
	use_power = IDLE_POWER_USE
	idle_power_usage = BASE_MACHINE_IDLE_CONSUMPTION * 0.25
	circuit = /obj/item/circuitboard/machine/engine/heater/combustion
	/// Physical nozzle; its footprint may contain several turfs.
	var/datum/weakref/nozzle
	/// Delivered power remains available between native atmosphere ticks.
	var/delivered_fraction = 0

// Existing installations retain their native pipe layers and use the source's working fluid.
/obj/machinery/atmospherics/components/unary/ship_engine_heater/large

/obj/machinery/atmospherics/components/unary/ship_engine_heater/layer4
	piping_layer = 4

/obj/machinery/atmospherics/components/unary/ship_engine_heater/large/layer4
	piping_layer = 4

/obj/machinery/atmospherics/components/unary/ship_engine_heater/plasma

/obj/machinery/atmospherics/components/unary/ship_engine_heater/plasma_block

/obj/machinery/atmospherics/components/unary/ship_engine_heater/Initialize(mapload)
	. = ..()
	var/datum/gas_mixture/air = airs[1]
	air.volume = UNARY_PIPE_VOLUME

/obj/machinery/atmospherics/components/unary/ship_engine_heater/Destroy()
	var/obj/machinery/power/shuttle_engine/engine = nozzle?.resolve()
	if(engine?.combustion_feed?.resolve() == src)
		engine.combustion_feed = null
	nozzle = null
	return ..()

/obj/machinery/atmospherics/components/unary/ship_engine_heater/set_init_directions()
	// The pipe enters behind the receiver; dir points toward its nozzle.
	initialize_directions = REVERSE_DIR(dir)

/obj/machinery/atmospherics/components/unary/ship_engine_heater/update_icon_nopipes()
	icon_state = "heater"

/** Bind once per start/reconnection; no world or range scans in atmosphere processing. */
/obj/machinery/atmospherics/components/unary/ship_engine_heater/proc/bind_nozzle(obj/docking_port/mobile/ship)
	var/obj/machinery/power/shuttle_engine/previous = nozzle?.resolve()
	if(previous?.combustion_feed?.resolve() == src)
		previous.combustion_feed = null
	nozzle = null
	var/turf/nozzle_tile = get_step(src, dir)
	for(var/obj/machinery/power/shuttle_engine/engine as anything in ship.engine_list)
		if(!engine.requires_combustion || engine.dir != dir || !(nozzle_tile in engine.locs))
			continue
		if(engine.combustion_feed?.resolve())
			continue
		nozzle = WEAKREF(engine)
		engine.combustion_feed = WEAKREF(src)
		return TRUE
	return FALSE

/** Find the first turf outside the nozzle's actual bounds, including rotated large engines. */
/obj/machinery/atmospherics/components/unary/ship_engine_heater/proc/exhaust_turf()
	var/obj/machinery/power/shuttle_engine/engine = nozzle?.resolve()
	if(!engine)
		return null
	var/turf/exhaust = get_step(engine, engine.dir)
	while(exhaust && (exhaust in engine.locs))
		exhaust = get_step(exhaust, engine.dir)
	return exhaust

/** Receiver and nozzle hardware faults shared by every feed type. */
/obj/machinery/atmospherics/components/unary/ship_engine_heater/proc/hardware_fault()
	var/obj/machinery/power/shuttle_engine/engine = nozzle?.resolve()
	if(machine_stat & BROKEN)
		return "Преобразователь повреждён"
	if(!is_operational)
		return "Преобразователь обесточен или отключён"
	if(panel_open || !anchored)
		return "Преобразователь не собран"
	if(!nodes[1] || !parents[1])
		return "Нет подключения к трубе"
	if(!engine)
		return "Сопло не подключено"
	if(!engine.crew_enabled)
		return "Отключено с пульта"
	if(!engine.anchored || engine.engine_state != initial(engine.engine_state))
		return "Сопло не собрано"
	if((engine.machine_stat & BROKEN) || engine.get_integrity() <= 0)
		return "Сопло повреждено"
	return null

/// A converter uses the available central source attached to its own gas line.
/obj/machinery/atmospherics/components/unary/ship_engine_heater/proc/connected_core()
	if(!parents[1])
		return null
	var/obj/machinery/power/shuttle_engine/engine = nozzle?.resolve()
	var/obj/docking_port/mobile/overmap_ship/ship = engine?.connected_ship
	return istype(ship) && ship.central_propulsion ? ship.propulsion_core(parents[1]) : null

/** The same interlocks explain lost thrust to the engineer and prevent gas consumption. */
/obj/machinery/atmospherics/components/unary/ship_engine_heater/proc/unavailable_reason(obj/machinery/atmospherics/components/binary/overmap_fusion_core/reactor = connected_core())
	. = hardware_fault()
	if(.)
		return
	var/obj/machinery/power/shuttle_engine/engine = nozzle.resolve()
	var/obj/docking_port/mobile/overmap_ship/ship = engine.connected_ship
	if(!istype(ship))
		return "Нет связи с кораблём"
	if(engine.dir != dir || !(get_step(src, dir) in engine.locs))
		return "Нарушено соединение с соплом"
	if(ship.central_propulsion && !reactor)
		return "Нет связи с ядром по газовой магистрали"
	var/turf/open/exhaust = exhaust_turf()
	if(!istype(exhaust))
		return "Выпуск сопла перекрыт"
	var/core_fault = reactor?.thrust_block_reason()
	if(core_fault)
		return core_fault
	// A delivered parcel powers its interval even if it emptied the inlet.
	if(ship.engines_running && delivered_fraction > 0)
		return null
	var/datum/gas_mixture/air = airs[1]
	if(!air.moles[reactor?.propellant_gas || /datum/gas/plasma])
		return "Нет подачи газа"
	if(reactor && air.temperature <= (reactor.propellant_gas == /datum/gas/helium ? PLASMA_MINIMUM_BURN_TEMPERATURE : T20C))
		return "Газ остыл"
	var/datum/gas_mixture/environment = exhaust.return_air()
	if(air.return_pressure() <= (environment?.return_pressure() || 0))
		return "Недостаточный напор"
	return null

/** Hot gas, an intact installation and an unobstructed exhaust are required for thrust. */
/obj/machinery/atmospherics/components/unary/ship_engine_heater/proc/ready_fraction(obj/machinery/atmospherics/components/binary/overmap_fusion_core/reactor = connected_core())
	if(unavailable_reason(reactor))
		return 0
	var/obj/machinery/power/shuttle_engine/engine = nozzle.resolve()
	var/obj/docking_port/mobile/overmap_ship/ship = engine.connected_ship
	if(ship.engines_running && delivered_fraction > 0)
		return delivered_fraction
	var/datum/gas_mixture/air = airs[1]
	return reactor ? propellant_fraction(air.temperature, reactor) : 1

/** The off-engine preview permits a start; powered flight uses only gas already delivered, raised by core overdrive. */
/obj/machinery/atmospherics/components/unary/ship_engine_heater/proc/propulsion_fraction(boost = TRUE)
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/reactor = connected_core()
	var/ready = ready_fraction(reactor)
	var/obj/machinery/power/shuttle_engine/engine = nozzle?.resolve()
	var/obj/docking_port/mobile/overmap_ship/ship = engine?.connected_ship
	var/capacity = reactor ? 1 : 1 / max(1, engine?.engine_power)
	if(!ship?.engines_running)
		return ready * capacity
	. = min(ready, delivered_fraction) * capacity
	if(. && boost)
		. *= reactor ? reactor.thrust_multiplier() : (ship.get_navigation()?.local_boost ? 1 + SHIP_AFTERBURNER_THRUST : 1)

/obj/machinery/atmospherics/components/unary/ship_engine_heater/process_atmos(seconds_per_tick)
	var/obj/machinery/power/shuttle_engine/engine = nozzle?.resolve()
	var/obj/docking_port/mobile/overmap_ship/ship = engine?.connected_ship
	var/datum/overmap/navigation/space/map
	if(istype(ship) && ship.engines_running)
		map = ship.get_navigation()
		// Meter the latest published thrust every atmos cycle, even during sector catch-up.
		map?.advance(budgeted = TRUE)
	delivered_fraction = 0
	if(!istype(ship) || !ship.engines_running || seconds_per_tick <= 0)
		return
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/reactor = connected_core()
	if(!ready_fraction(reactor))
		return
	var/load = map?.commanded_thrust() || 0
	var/gas_type = reactor?.propellant_gas || /datum/gas/plasma
	var/flow = reactor ? reactor.converter_flow_per_thrust * engine.engine_power : 1.56
	var/boosting = reactor ? reactor.overdrive_active() && map?.manual_forward_order() : map?.boost_thrust_available()
	if((load > 0 && boosting) || map?.cruise_phase == OVERMAP_CRUISE_ACTIVE)
		flow *= OVERMAP_CORE_OVERDRIVE_OUTPUT
	var/requested = flow * max(0.15, load) * seconds_per_tick
	var/datum/gas_mixture/air = airs[1]
	var/datum/gas_mixture/exhausted = air.remove(requested)
	if(!exhausted)
		return
	if(!reactor)
		var/capacity = exhausted.heat_capacity()
		var/heating_budget = (boosting ? 75 KILO WATTS : 50 KILO WATTS) * seconds_per_tick
		var/heating = min((500 - exhausted.temperature) * capacity, heating_budget)
		if(heating > 0)
			exhausted.temperature += use_energy(heating) / capacity
	delivered_fraction = min(1, exhausted.moles[gas_type] / requested) * propellant_fraction(exhausted.temperature, reactor)
	var/turf/exhaust = exhaust_turf()
	// Large nozzles may exhaust beyond the template into uninitialized map-loader space.
	if(istype(exhaust, /turf/open/space/basic) && !(exhaust.flags_1 & INITIALIZED_1))
		exhaust = exhaust.ChangeTurf(/turf/open/space)
	exhaust.assume_air(exhausted)
	update_parents()

/// Fraction of rated thrust due to the propellant temperature alone.
/obj/machinery/atmospherics/components/unary/ship_engine_heater/proc/propellant_fraction(temperature, obj/machinery/atmospherics/components/binary/overmap_fusion_core/reactor)
	if(reactor?.propellant_gas == /datum/gas/helium)
		return min(1, temperature / reactor.propellant_temperature)
	return clamp((temperature - T20C) / ((reactor?.propellant_temperature || 500) - T20C), 0, 1)

/// The plume follows the propellant, whether warmed at the nozzle or by a central source.
/obj/machinery/atmospherics/components/unary/ship_engine_heater/proc/exhaust_gradient()
	var/static/list/helium = list("#FFFFFF", "#FCE6B6", "#FD481C")
	var/static/list/plasma = list("#FFFFFF", "#F2B8FF", "#9B3DFF")
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/reactor = connected_core()
	return reactor?.propellant_gas == /datum/gas/helium ? helium : plasma

/obj/machinery/atmospherics/components/unary/ship_engine_heater/screwdriver_act(mob/living/user, obj/item/tool)
	var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/reactor = connected_core()
	if(reactor?.active)
		balloon_alert(user, "остановите ядро!")
		return ITEM_INTERACT_BLOCKING
	if(get_integrity() < max_integrity)
		if(do_after(user, 5 SECONDS, src))
			reactor = connected_core()
			if(!reactor?.active)
				repair_damage(max_integrity)
		return ITEM_INTERACT_SUCCESS
	return default_deconstruction_screwdriver(user, tool)

/obj/machinery/atmospherics/components/unary/ship_engine_heater/crowbar_act(mob/living/user, obj/item/tool)
	return crowbar_deconstruction_act(user, tool)

/** Compatibility for mapped plasma engines; plasma behaviour belongs to their converter. */
/obj/machinery/power/shuttle_engine/propulsion/plasma
	parent_type = /obj/machinery/power/shuttle_engine/propulsion/standard

/** Existing plasma boards now rebuild the standard small nozzle. */
/obj/item/circuitboard/machine/engine/propulsion/plasma
	parent_type = /obj/item/circuitboard/machine/engine/propulsion/standard

/** Circuit board for the engine console. */
/obj/item/circuitboard/computer/overmap_engine_console
	name = "пульт двигателей"
	greyscale_colors = CIRCUIT_COLOR_ENGINEERING
	build_path = /obj/machinery/computer/overmap_engine_console

/** Engine console: every nozzle of the hull by number and size, its condition, thrust and an on/off switch. */
/obj/machinery/computer/overmap_engine_console
	name = "пульт двигателей"
	desc = "Список сопел корабля по номерам: размер, техническое состояние и тяга. Каждое сопло можно отключить и включить."
	icon_state = MAP_SWITCH("computer", "/obj/machinery/computer/overmap_engine_console")
	icon_screen = "shuttle"
	icon_keyboard = "atmos_key"
	circuit = /obj/item/circuitboard/computer/overmap_engine_console

/** The hull this console stands in, resolved on demand so a rebuilt console needs no linking. */
/obj/machinery/computer/overmap_engine_console/proc/vessel()
	var/obj/docking_port/mobile/overmap_ship/ship = SSshuttle.get_containing_shuttle(src)
	return istype(ship) ? ship : null

/** Nozzles in a stable order: from the port side to starboard, then from the stern forward. */
/proc/cmp_overmap_engine_position(atom/first, atom/second)
	return first.x - second.x || first.y - second.y

/obj/machinery/computer/overmap_engine_console/ui_interact(mob/user, datum/tgui/ui)
	. = ..()
	open_overmap_console(user, ui, "OvermapEngines")

/obj/machinery/computer/overmap_engine_console/ui_status(mob/user, datum/ui_state/state)
	return overmap_console_status(user, ..())

/// Describe an installed nozzle's actual blocker using the propulsion interlocks.
/obj/docking_port/mobile/overmap_ship/proc/engine_readiness(obj/machinery/power/shuttle_engine/engine, thrust_percent)
	if(!engine.crew_enabled)
		return "Отключено с пульта"
	if(engine.requires_combustion)
		var/obj/machinery/atmospherics/components/unary/ship_engine_heater/feed = engine.combustion_feed?.resolve()
		if(!feed)
			return "Преобразователь не подключён"
		var/fault = feed.unavailable_reason()
		if(fault)
			return fault
	else if(engine.machine_stat & BROKEN)
		return "Повреждено"
	if(!engines_running)
		return "Готово"
	return thrust_percent >= 100 ? "Работает" : "Ограниченная тяга"

/obj/machinery/computer/overmap_engine_console/ui_data(mob/user)
	var/obj/docking_port/mobile/overmap_ship/ship = vessel()
	if(!ship?.get_navigation())
		return list("missing" = TRUE)
	var/list/engines = list()
	for(var/obj/machinery/power/shuttle_engine/engine as anything in sortTim(ship.engine_list.Copy(), GLOBAL_PROC_REF(cmp_overmap_engine_position)))
		var/thrust = round(ship.engine_output(engine) * 100)
		var/size = "Малое"
		if(engine.bound_width > 2 * ICON_SIZE_X)
			size = "Огромное"
		else if(engine.bound_width > ICON_SIZE_X)
			size = "Большое"
		engines += list(list(
			"id" = REF(engine), "number" = length(engines) + 1,
			"size" = size,
			"power" = engine.engine_power,
			"enabled" = engine.crew_enabled,
			"integrity" = round(100 * engine.get_integrity() / engine.max_integrity),
			"status" = ship.engine_readiness(engine, thrust),
			"thrust" = thrust,
		))
	return list(
		"missing" = FALSE,
		"engines_running" = ship.engines_running,
		"total" = round(ship.get_navigation().engine_fraction() * 100),
		"engines" = engines,
	)

/obj/machinery/computer/overmap_engine_console/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || action != "toggle")
		return
	var/obj/docking_port/mobile/overmap_ship/ship = vessel()
	var/obj/machinery/power/shuttle_engine/engine = locate(params["id"]) in ship?.engine_list
	if(!engine)
		return FALSE
	ship.get_navigation()?.advance()
	engine.crew_enabled = !engine.crew_enabled
	return TRUE

/** Apply the single ship-wide regulator to the combined output of the working nozzles. */
/obj/docking_port/mobile/overmap_ship/proc/delivered_engine_power(regulated = TRUE, boost = TRUE)
	var/limit = regulated ? combat_engine_limit(available = !engines_running) : 1
	if(!limit)
		return 0
	var/power = 0
	for(var/obj/machinery/power/shuttle_engine/engine as anything in engine_list)
		power += engine.engine_power * engine_output(engine, regulated = FALSE, boost = boost)
	return power * limit

/** Share of one intact engine's nominal power; gas-fed nozzles depend on their delivered feed. */
/obj/docking_port/mobile/overmap_ship/proc/engine_output(obj/machinery/power/shuttle_engine/engine, regulated = TRUE, boost = TRUE)
	if(QDELETED(engine) || !engine.crew_enabled || !engine.anchored || engine.engine_state != initial(engine.engine_state) || (engine.machine_stat & BROKEN) || engine.get_integrity() <= 0)
		return 0
	var/limit = regulated ? combat_engine_limit(available = !engines_running) : 1
	if(!engine.requires_combustion)
		return limit
	var/obj/machinery/atmospherics/components/unary/ship_engine_heater/feed = engine.combustion_feed?.resolve()
	return (feed?.propulsion_fraction(boost) || 0) * limit
