/// Total allowed allocation across the three tactical circuits, in percent.
#define OVERMAP_COMBAT_ALLOCATION_LIMIT 200

/** Shipboard distributor, fed by the grid after the SMES. The passive radar needs it during quiet running. */
/obj/machinery/overmap_combat_power
	name = "распределитель боевого питания"
	desc = "Распределяет мощность бортовой сети между щитом, корабельными системами и накопителями орудий."
	icon = 'modular_bandastation/space_combat/icons/patrol_machines.dmi'
	icon_state = "distributor"
	anchored = TRUE
	integrity_failure = 0.5
	circuit = /obj/item/circuitboard/machine/overmap_combat_power
	use_power = IDLE_POWER_USE
	power_channel = AREA_USAGE_ENVIRON
	idle_power_usage = BASE_MACHINE_IDLE_CONSUMPTION
	processing_flags = NONE
	/// Physical hull supplied by this distributor.
	var/datum/weakref/vessel_ref
	var/shield_share = 30
	var/system_share = 40
	var/weapon_share = 30
	/// Revision prevents a stale console draft from overwriting a second operator's changes.
	var/allocation_revision = 0
	/// Thrust ceiling paid for by the drive regulators in the last power interval.
	var/engine_limit = 0
	/// Capacity to start the regulators, sampled on the same power interval as their running grant.
	var/start_engine_limit = 0
	/// Fractions of the rated radar loads paid in the last power interval.
	var/passive_radar_fraction = 0
	var/active_radar_fraction = 0
	/// Energy reserved for the next pulse by the Systems allocation.
	var/radar_charge = 0
	/// Total power supplied on the equipment grid in the last interval, before ordinary loads.
	var/bus_watts = 0
	var/available_watts = 0
	var/shield_watts = 0
	var/system_watts = 0
	var/weapon_watts = 0
	/// Paid regulator power in the most recent distribution interval.
	var/engine_watts = 0
	/// Full-load electrical rating of the available engines in the last interval.
	var/engine_rated_watts = 0
	/// Paid receiver and pulse capacitor power in the most recent interval.
	var/passive_radar_watts = 0
	var/active_radar_watts = 0
	/// Uncapped requests from the equipment in the last distribution interval.
	var/engine_requested_watts = 0
	var/shield_requested_watts = 0
	var/weapon_requested_watts = 0
	var/active_radar_requested_watts = 0

/obj/docking_port/mobile/overmap_ship
	/// Equipped hulls retain their managed power circuit even if the distributor is destroyed.
	var/combat_power_managed = FALSE
	var/datum/weakref/combat_power_ref
	var/datum/weakref/combat_shield_ref

/obj/machinery/overmap_combat_power/post_machine_initialize()
	. = ..()
	// Tactical circuits use the surplus after APCs and ordinary machines have drawn power.
	SSmachines.processing_late += src
	connect_to_shuttle(FALSE, SSshuttle.get_containing_shuttle(src))

/obj/machinery/overmap_combat_power/connect_to_shuttle(mapload, obj/docking_port/mobile/port, obj/docking_port/stationary/dock)
	. = ..()
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	if(ship && ship.combat_power_ref == weak_reference)
		if(port == ship && ship.is_in_shuttle_bounds(src) && ship.shuttle_areas[get_area(src)])
			return
		ship.combat_power_ref = null
		cut_power(ship)
	vessel_ref = null
	if(!istype(port, /obj/docking_port/mobile/overmap_ship))
		return
	ship = port
	if(ship.is_in_shuttle_bounds(src) && ship.shuttle_areas[get_area(src)] && !ship.combat_power_ref?.resolve())
		ship.combat_power_managed = TRUE
		ship.combat_power_ref = WEAKREF(src)
		vessel_ref = WEAKREF(ship)
		var/obj/machinery/overmap_ship_shield/new_shield = ship.combat_shield_ref?.resolve()
		new_shield?.update_appearance(UPDATE_ICON_STATE)

/obj/machinery/overmap_combat_power/Moved(atom/old_loc, movement_dir, forced, list/old_locs, momentum_change = TRUE)
	. = ..()
	// Shuttle relocation updates the hull and its contents separately.
	if(momentum_change && old_loc != loc && !QDELETED(src))
		connect_to_shuttle(FALSE, isturf(loc) ? SSshuttle.get_containing_shuttle(src) : null)

/obj/machinery/overmap_combat_power/screwdriver_act(mob/living/user, obj/item/tool)
	return default_deconstruction_screwdriver(user, tool)

/obj/machinery/overmap_combat_power/crowbar_act(mob/living/user, obj/item/tool)
	return default_deconstruction_crowbar(user, tool)

/obj/item/circuitboard/machine/overmap_combat_power
	name = /obj/machinery/overmap_combat_power::name
	greyscale_colors = CIRCUIT_COLOR_ENGINEERING
	build_path = /obj/machinery/overmap_combat_power
	req_components = list(
		/datum/stock_part/capacitor = 2,
		/datum/stock_part/matter_bin = 1,
	)

/datum/design/board/overmap_combat_power
	parent_type = /datum/design/board/stationtrauma_engine
	name = /obj/machinery/overmap_combat_power::name
	desc = /obj/machinery/overmap_combat_power::desc
	build_path = /obj/item/circuitboard/machine/overmap_combat_power

/obj/machinery/overmap_combat_power/Destroy()
	SSmachines.processing_late -= src
	connect_to_shuttle(FALSE, null)
	return ..()

/obj/machinery/overmap_combat_power/on_set_machine_stat(old_value)
	. = ..()
	if(!is_operational)
		cut_power(vessel_ref?.resolve())

/// Revoke every live grant when the distributor loses its hull or its supply.
/obj/machinery/overmap_combat_power/proc/cut_power(obj/docking_port/mobile/overmap_ship/ship, synchronize = TRUE)
	if(engine_limit && synchronize)
		ship?.get_navigation()?.advance()
	bus_watts = available_watts = shield_watts = system_watts = weapon_watts = 0
	engine_watts = passive_radar_watts = active_radar_watts = 0
	engine_rated_watts = 0
	engine_requested_watts = shield_requested_watts = weapon_requested_watts = active_radar_requested_watts = 0
	engine_limit = start_engine_limit = passive_radar_fraction = active_radar_fraction = radar_charge = 0
	var/obj/machinery/overmap_ship_shield/shield = ship?.combat_shield_ref?.resolve()
	shield?.set_raised(FALSE)
	var/obj/machinery/computer/overmap_stealth/cloak = ship?.get_navigation()?.stealth_equipment(requested_only = TRUE)
	if(cloak && !cloak.admin_cloak)
		cloak.disable_cloak()

/obj/machinery/overmap_combat_power/proc/can_route(obj/docking_port/mobile/overmap_ship/ship)
	if(QDELETED(ship) || !anchored || panel_open || !is_operational || vessel_ref?.resolve() != ship || !ship.is_in_shuttle_bounds(src) || !ship.shuttle_areas[get_area(src)])
		return FALSE
	var/area/home = get_area(src)
	return home?.requires_power && home.apc?.operating && home.apc.terminal?.powernet?.avail > 0

/// Report the instantaneous transmitter allocation or draw the full energy of one permitted pulse.
/obj/machinery/overmap_combat_power/proc/transmitter_fraction(obj/docking_port/mobile/overmap_ship/ship, pay = FALSE)
	if(!can_route(ship))
		return 0
	if(pay)
		if(active_radar_fraction < OVERMAP_RADAR_MIN_ACTIVE_POWER || radar_charge < OVERMAP_RADAR_PULSE_ENERGY)
			return 0
		radar_charge -= OVERMAP_RADAR_PULSE_ENERGY
	return active_radar_fraction

/** Apply an entire allocation as one operation. A circuit can be set to zero. */
/obj/machinery/overmap_combat_power/proc/set_allocation(shields, systems, weapons, revision)
	if(!IS_FINITE(shields) || !IS_FINITE(systems) || !IS_FINITE(weapons) || !IS_FINITE(revision) || revision != allocation_revision)
		return FALSE
	if(min(shields, systems, weapons) < 0 || max(shields, systems, weapons) > 100 || shields + systems + weapons > OVERMAP_COMBAT_ALLOCATION_LIMIT)
		return FALSE
	if(shields != round(shields) || systems != round(systems) || weapons != round(weapons))
		return FALSE
	if(shields == shield_share && systems == system_share && weapons == weapon_share)
		return FALSE
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	var/datum/overmap/navigation/space/navigation = ship?.get_navigation()
	navigation?.advance()
	if(navigation && !navigation.cruise_system_available(OVERMAP_CRUISE_POWER))
		return FALSE
	if(systems < system_share)
		passive_radar_fraction = 0
		active_radar_fraction = 0
	shield_share = shields
	system_share = systems
	weapon_share = weapons
	allocation_revision++
	var/passive_watts = ship?.get_navigation()?.radar_power_source() ? OVERMAP_RADAR_PASSIVE_POWER : 0
	var/system_budget = min(bus_watts * system_share / 100, available_watts)
	var/obj/machinery/computer/overmap_stealth/cloak = ship?.get_navigation()?.stealth_equipment(requested_only = TRUE)
	if(cloak?.paid_watts > max(0, system_budget - passive_watts))
		cloak.disable_cloak()
	var/engine_budget = max(0, system_budget - passive_watts - (cloak?.paid_watts || 0))
	if(engine_requested_watts)
		engine_limit = min(engine_limit, engine_budget / engine_requested_watts)
	if(engine_rated_watts)
		start_engine_limit = min(start_engine_limit, engine_budget / (engine_rated_watts * OVERMAP_COMBAT_ENGINE_IDLE_LOAD))
	if(!engine_requested_watts)
		engine_limit = start_engine_limit
	var/obj/machinery/overmap_ship_shield/shield = ship?.combat_shield_ref?.resolve()
	if(shield && bus_watts * shields / 100 < OVERMAP_SHIP_SHIELD_HOLD_POWER)
		shield.set_raised(FALSE)
	return TRUE

/obj/machinery/overmap_combat_power/process_late(seconds_per_tick)
	var/obj/docking_port/mobile/overmap_ship/ship = vessel_ref?.resolve()
	var/datum/overmap/navigation/space/map = ship?.get_navigation()
	// A deferred sector still pays for each power cycle using its last published load.
	map?.advance(budgeted = TRUE)
	var/obj/machinery/overmap_ship_shield/shield = ship?.combat_shield_ref?.resolve()
	if(seconds_per_tick <= 0 || !can_route(ship))
		cut_power(ship, synchronize = FALSE)
		return

	var/area/home = get_area(src)
	var/bus_capacity = home.apc.terminal.powernet.avail
	var/budget = available_energy(consider_cell = FALSE)
	var/system_capacity = bus_capacity * system_share / 100
	var/has_radar = !!map?.radar_power_source()
	var/passive_rating = OVERMAP_RADAR_PASSIVE_POWER * seconds_per_tick
	var/passive_energy = has_radar ? min(budget, system_capacity, passive_rating) : 0
	var/obj/machinery/computer/overmap_stealth/cloak = map?.stealth_equipment(requested_only = TRUE)
	var/cloak_demand = cloak?.cloak_power_demand(seconds_per_tick) || 0
	var/remaining = budget - passive_energy
	var/cloak_energy = cloak_demand <= min(remaining, system_capacity - passive_energy) ? cloak_demand : 0
	remaining -= cloak_energy
	var/shield_demand = shield?.power_demand(ship, seconds_per_tick) || 0
	var/shield_energy = min(bus_capacity * shield_share / 100, shield_demand)
	var/engine_capacity = system_capacity - passive_energy - cloak_energy
	// Compute demand before applying the previous grant, so recovery from a brownout cannot feed back on itself.
	var/engine_rating = ship.delivered_engine_power(regulated = FALSE, boost = map?.boost_thrust_available()) * OVERMAP_COMBAT_ENGINE_UNIT_POWER * seconds_per_tick
	var/synchronizing = map?.cruise_phase == OVERMAP_CRUISE_PREPARING
	if(synchronizing || map?.cruise_phase == OVERMAP_CRUISE_ACTIVE)
		engine_rating *= OVERMAP_CRUISE_POWER_GAIN
	// Reserve the initial impulse during synchronization so it can use the previous tick's grant.
	var/engine_load = synchronizing ? 1 : (map?.commanded_thrust() || 0)
	var/engine_idle = engine_rating * OVERMAP_COMBAT_ENGINE_IDLE_LOAD
	var/coast_load = map?.quiet_running.phase ? 0 : engine_idle
	var/engine_demand = ship.engines_running ? max(coast_load, engine_rating * engine_load) : 0
	var/engine_energy = min(engine_capacity, engine_demand)
	var/weapon_demand = 0
	if(!map || map.cruise_system_available(OVERMAP_CRUISE_WEAPONS))
		for(var/obj/machinery/overmap_autocannon/gun as anything in ship.ship_autocannons)
			weapon_demand += gun.charge_demand(ship)
	var/weapon_energy = min(bus_capacity * weapon_share / 100, weapon_demand)
	var/requested = shield_energy + engine_energy + weapon_energy
	// The field cannot use a grant below its upkeep. Leave that energy for the other circuits.
	var/shield_maintenance = OVERMAP_SHIP_SHIELD_HOLD_POWER * seconds_per_tick
	if(shield_energy && shield_energy * min(1, remaining / requested) < shield_maintenance)
		requested -= shield_energy
		shield_energy = 0
	var/delivered = requested ? min(1, remaining / requested) : 0
	// radar_can_emit reads the receiver fraction for this same interval. A failed debit revokes both grants.
	passive_radar_fraction = passive_energy / passive_rating
	var/active_rating = OVERMAP_RADAR_ACTIVE_POWER * seconds_per_tick
	var/active_capacity = 0
	var/active_demand = 0
	if(passive_energy && map.observer.active_radar_enabled && map.observer.radar_can_emit())
		active_demand = min(active_rating, max(0, OVERMAP_RADAR_PULSE_ENERGY - radar_charge))
		active_capacity = min(active_rating, remaining - requested * delivered, system_capacity - passive_energy - cloak_energy - engine_energy * delivered)
		if(active_capacity < active_rating * OVERMAP_RADAR_MIN_ACTIVE_POWER)
			active_capacity = 0
	var/active_energy = min(active_capacity, max(0, OVERMAP_RADAR_PULSE_ENERGY - radar_charge))
	var/total = passive_energy + cloak_energy + requested * delivered + active_energy
	if(total && !use_energy(min(budget, total), ignore_apc = TRUE, force = FALSE))
		cut_power(ship, synchronize = FALSE)
		return
	active_radar_fraction = active_capacity / active_rating
	radar_charge = min(OVERMAP_RADAR_PULSE_ENERGY, radar_charge + active_energy)
	start_engine_limit = engine_idle ? min(1, min(engine_capacity, remaining) / engine_idle) : 0
	engine_limit = engine_demand ? engine_energy * delivered / engine_demand : start_engine_limit
	bus_watts = bus_capacity / seconds_per_tick
	available_watts = budget / seconds_per_tick
	system_watts = (passive_energy + cloak_energy + engine_energy * delivered + active_energy) / seconds_per_tick
	engine_watts = engine_energy * delivered / seconds_per_tick
	passive_radar_watts = passive_energy / seconds_per_tick
	active_radar_watts = active_energy / seconds_per_tick
	engine_rated_watts = engine_rating / seconds_per_tick
	engine_requested_watts = engine_demand / seconds_per_tick
	shield_requested_watts = shield_demand / seconds_per_tick
	weapon_requested_watts = weapon_demand / seconds_per_tick
	active_radar_requested_watts = active_demand / seconds_per_tick
	shield_watts = shield_energy * delivered / seconds_per_tick
	weapon_watts = weapon_energy * delivered / seconds_per_tick
	shield?.receive_power(shield_energy * delivered, seconds_per_tick)
	if(cloak_demand)
		cloak.receive_cloak_power(cloak_energy, seconds_per_tick)
	if(weapon_energy > 0 && delivered > 0)
		for(var/obj/machinery/overmap_autocannon/gun as anything in ship.ship_autocannons)
			gun.capacitor_charge += gun.charge_demand(ship) * weapon_energy * delivered / weapon_demand

/obj/docking_port/mobile/overmap_ship/proc/combat_engine_limit(available = FALSE)
	if(!combat_power_managed)
		return 1
	var/obj/machinery/overmap_combat_power/distributor = combat_power_ref?.resolve()
	if(!distributor?.can_route(src))
		return 0
	return available ? distributor.start_engine_limit : distributor.engine_limit

/obj/docking_port/mobile/overmap_ship/proc/combat_shield_active()
	var/obj/machinery/overmap_ship_shield/shield = combat_shield_ref?.resolve()
	var/obj/machinery/overmap_combat_power/distributor = combat_power_ref?.resolve()
	return shield?.raised && shield.can_project(src) && distributor?.can_route(src)

/// Read the last paid interval and the current hardware restrictions for engineering.
/datum/overmap/navigation/space/proc/engineering_system_data()
	if(QDELETED(vessel))
		return null
	var/obj/machinery/overmap_combat_power/distributor = vessel.combat_power_ref?.resolve()
	var/metered = distributor?.can_route(vessel)
	var/obj/machinery/overmap_ship_shield/shield = vessel.combat_shield_ref?.resolve()
	var/obj/machinery/computer/overmap_stealth/cloak = stealth_equipment()
	var/list/cloak_status = cloak?.radar_status()
	var/engine_limit = engine_fraction()
	var/engine_status = "Готовы"
	if(!length(vessel.engine_list))
		engine_status = "Сопла отсутствуют"
	else if(!vessel.engines_running)
		var/obj/machinery/atmospherics/components/binary/overmap_fusion_core/core = vessel.propulsion_core()
		engine_status = core?.thrust_block_reason() || "Выключены"
	else if(!engine_limit)
		engine_status = "Нет тяги. Проверьте подачу газа, сопла и питание"
	else if(engine_limit < engine_fraction(regulated = FALSE))
		engine_status = "Тяга ограничена боевым питанием"

	var/list/nozzles = list()
	for(var/obj/machinery/power/shuttle_engine/engine as anything in sortTim(vessel.engine_list.Copy(), GLOBAL_PROC_REF(cmp_overmap_engine_position)))
		var/thrust = round(vessel.engine_output(engine) * 100)
		nozzles += list(list("name" = engine.name, "status" = vessel.engine_readiness(engine, thrust), "thrust" = thrust))

	var/shield_status = "Поле поднято"
	if(!shield)
		shield_status = "Генератор отсутствует"
	else if(!shield.hardware_ready(vessel))
		shield_status = "Генератор повреждён, обесточен или разобран"
	else if(!shield.enabled || quiet_running.phase)
		shield_status = quiet_running.phase ? "Тихий режим" : "Выключены"
	else if(!metered || distributor.shield_watts < OVERMAP_SHIP_SHIELD_HOLD_POWER)
		shield_status = "Не хватает питания"
	else if(!shield.raised)
		shield_status = world.time < shield.recover_at ? "Восстановление поля" : "Накопление заряда"

	var/list/weapons = list()
	for(var/obj/machinery/overmap_autocannon/gun as anything in vessel.ship_autocannons)
		weapons += list(list("name" = gun.name, "status" = quiet_running.phase ? "quiet" : gun.readiness(src)))

	var/receiver_ready = !!radar_power_source()
	var/list/radar = observer.radar_data()
	var/passive_status = radar["online"] ? "Принимает" : (receiver_ready ? "Не хватает питания" : "Нет рабочего приёмника")
	var/active_status = "Готов к импульсу"
	var/datum/overmap/sector/space/current_sector = sector
	if(!observer.active_radar_enabled)
		active_status = "Выключен"
	else if(quiet_running.phase)
		active_status = "Тихий режим"
	else if(istype(current_sector) && current_sector.zone_kind_at(motion.sector_x, motion.sector_y) == "nebula")
		active_status = "Подавлен туманностью"
	else if(!observer.radar_can_emit())
		active_status = radar["online"] ? "Манёвр блокирует импульс" : passive_status
	else if(!radar["active_powered"])
		active_status = "Не хватает питания"
	else if(radar["cooldown"] > 0 || (metered && distributor.radar_charge < OVERMAP_RADAR_PULSE_ENERGY))
		active_status = "Восстановление между импульсами"

	return list(
		"available" = metered ? distributor.available_watts : null,
		"engine" = list("status" = engine_status, "watts" = metered ? distributor.engine_watts : null, "requested" = metered ? distributor.engine_requested_watts : null, "effect" = round(engine_limit * 100)),
		"nozzles" = nozzles,
		"shield" = list("status" = shield_status, "watts" = metered ? distributor.shield_watts : null, "requested" = metered ? distributor.shield_requested_watts : null, "effect" = shield ? round(shield.charge / OVERMAP_SHIP_SHIELD_CAPACITY * 100) : null),
		"weapon" = list("watts" = metered ? distributor.weapon_watts : null, "requested" = metered ? distributor.weapon_requested_watts : null),
		"weapons" = weapons,
		"passive_radar" = list("status" = passive_status, "watts" = metered ? distributor.passive_radar_watts : null, "requested" = receiver_ready ? OVERMAP_RADAR_PASSIVE_POWER : 0, "effect" = sensor_range > 0 ? round(passive_radar_range() / sensor_range * 100) : 0),
		"active_radar" = list("status" = active_status, "watts" = metered ? distributor.active_radar_watts : null, "requested" = metered ? distributor.active_radar_requested_watts : null, "effect" = metered ? round(distributor.active_radar_fraction * 100) : null),
		"stealth" = cloak_status,
	)

/** A console changes priorities, while the separate distributor continues to operate on its own. */
/obj/machinery/computer/overmap_combat_power_console
	name = "консоль боевого питания"
	desc = "Выставляет лимиты питания щита, корабельных систем и орудий."
	icon = 'modular_bandastation/space_combat/icons/patrol_consoles.dmi'
	icon_state = MAP_SWITCH("computer", "power_map")
	icon_screen = "power"
	icon_keyboard = "tech_key"
	generate_map_preview = FALSE
	circuit = /obj/item/circuitboard/computer/overmap_combat_power

/obj/item/circuitboard/computer/overmap_combat_power
	name = "консоль боевого питания"
	greyscale_colors = CIRCUIT_COLOR_ENGINEERING
	build_path = /obj/machinery/computer/overmap_combat_power_console

/obj/machinery/computer/overmap_combat_power_console/proc/distributor()
	var/obj/docking_port/mobile/overmap_ship/ship = SSshuttle.get_containing_shuttle(src)
	if(istype(ship) && ship.shuttle_areas[get_area(src)])
		return ship.combat_power_ref?.resolve()

/obj/machinery/computer/overmap_combat_power_console/ui_interact(mob/user, datum/tgui/ui)
	. = ..()
	var/datum/tgui/window = open_overmap_console(user, ui, "ShipCombatPower")
	if(window)
		apply_overmap_console_refresh(window)

/// A settled bus only needs the slow heartbeat; charging fields, guns and scan countdowns keep the normal cycle.
/obj/machinery/computer/overmap_combat_power_console/overmap_console_refreshing()
	var/obj/machinery/overmap_combat_power/bus = distributor()
	if(QDELETED(bus))
		return FALSE
	var/obj/docking_port/mobile/overmap_ship/ship = bus.vessel_ref?.resolve()
	var/obj/machinery/overmap_ship_shield/shield = ship?.combat_shield_ref?.resolve()
	if(ship?.combat_shield_active() || (shield && (shield.charge < OVERMAP_SHIP_SHIELD_CAPACITY || world.time < shield.recover_at)))
		return TRUE
	for(var/obj/machinery/overmap_autocannon/gun as anything in ship?.ship_autocannons)
		if(gun.is_mounted(ship) && gun.capacitor_charge < gun.capacitor_capacity)
			return TRUE
	var/datum/overmap/navigation/space/map = ship?.get_navigation()
	if(map?.observer.active_radar_enabled || map?.observer.next_scan > world.time)
		return TRUE
	var/obj/machinery/computer/overmap_stealth/cloak = map?.stealth_equipment()
	if(cloak && (cloak.cloak_requested || world.time < cloak.recover_at))
		return TRUE
	return FALSE

/obj/machinery/computer/overmap_combat_power_console/ui_status(mob/user, datum/ui_state/state)
	return overmap_console_status(user, ..())

/obj/machinery/computer/overmap_combat_power_console/ui_data(mob/user)
	var/obj/machinery/overmap_combat_power/bus = distributor()
	if(QDELETED(bus))
		return list("missing" = TRUE)
	var/obj/docking_port/mobile/overmap_ship/ship = bus.vessel_ref?.resolve()
	var/obj/machinery/overmap_ship_shield/shield = ship?.combat_shield_ref?.resolve()
	var/gun_charge = 0
	var/gun_capacity = 0
	for(var/obj/machinery/overmap_autocannon/gun as anything in ship?.ship_autocannons)
		if(gun.is_mounted(ship))
			gun_charge += gun.capacitor_charge
			gun_capacity += gun.capacitor_capacity
	var/online = bus.can_route(ship)
	return list(
		"missing" = FALSE,
		"vessel" = ship?.name,
		"online" = online,
		"revision" = bus.allocation_revision,
		"shares" = list("shields" = bus.shield_share, "engines" = bus.system_share, "weapons" = bus.weapon_share),
		"watts" = list("shields" = online ? bus.shield_watts : 0, "engines" = online ? bus.system_watts : 0, "weapons" = online ? bus.weapon_watts : 0),
		"available_watts" = online ? bus.available_watts : 0,
		"max_watts" = online ? bus.bus_watts : 0,
		"thrust_limit" = round(ship?.combat_engine_limit(available = !ship.engines_running) * 100),
		"engine_watts" = online ? bus.engine_watts : 0,
		"engine_requested_watts" = online ? bus.engine_requested_watts : 0,
		"engine_rated_watts" = online ? bus.engine_rated_watts : 0,
		"shield_present" = !!shield,
		"shield_working" = shield?.hardware_ready(ship),
		"shield_enabled" = shield?.enabled,
		"shield_raised" = ship?.combat_shield_active(),
		"shield_charge" = shield?.charge || 0,
		"shield_capacity" = OVERMAP_SHIP_SHIELD_CAPACITY,
		"shield_sustained" = online && bus.shield_watts >= OVERMAP_SHIP_SHIELD_HOLD_POWER,
		"shield_recovery" = shield ? max(0, shield.recover_at - world.time) / (1 SECONDS) : 0,
		"gun_charge" = gun_charge,
		"gun_capacity" = gun_capacity,
		"stealth" = ship?.get_navigation()?.stealth_equipment()?.radar_status(),
	)

/obj/machinery/computer/overmap_combat_power_console/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(!isliving(ui.user) || !Adjacent(ui.user) || !can_interact(ui.user) || panel_open || !is_operational || ui_status(ui.user, state) != UI_INTERACTIVE)
		return FALSE
	var/obj/machinery/overmap_combat_power/bus = distributor()
	if(QDELETED(bus))
		return FALSE
	switch(action)
		if("allocate")
			return bus.set_allocation(params["shields"], params["engines"], params["weapons"], params["revision"])
		if("stealth")
			var/obj/docking_port/mobile/overmap_ship/ship = bus.vessel_ref?.resolve()
			return ship?.get_navigation()?.toggle_stealth()
		if("toggle_shield")
			var/obj/docking_port/mobile/overmap_ship/ship = bus.vessel_ref?.resolve()
			var/obj/machinery/overmap_ship_shield/shield = ship?.combat_shield_ref?.resolve()
			if(!shield?.hardware_ready(ship) || !ship.get_navigation()?.cruise_system_available(OVERMAP_CRUISE_SHIELDS))
				return FALSE
			shield.enabled = !shield.enabled
			if(!shield.enabled)
				shield.set_raised(FALSE)
			return TRUE
	return FALSE

#undef OVERMAP_COMBAT_ALLOCATION_LIMIT
