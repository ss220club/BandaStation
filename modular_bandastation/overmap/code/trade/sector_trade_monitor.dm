/// Delay between requests for a fresh station-sector trade report.
#define SECTOR_TRADE_REPORT_INTERVAL (5 MINUTES)

/datum/overmap/sector/space
	/// Last collected trade report, shared by the station's consoles.
	var/list/trade_report
	/// World time at which the last report was collected.
	var/trade_report_at

/// Fixed items in one shipment. For generated assortments the supplier description is the manifest.
/datum/supply_pack/proc/trade_manifest()
	var/static/list/variable_packs = typecacheof(list(
		/datum/supply_pack/costumes_toys/randomised,
		/datum/supply_pack/costumes_toys/costume,
		/datum/supply_pack/imports/russian,
		/datum/supply_pack/medical/supplies,
		/datum/supply_pack/organic/randomized,
		/datum/supply_pack/service/randomized,
	))
	var/list/manifest = list()
	if(is_type_in_typecache(src, variable_packs))
		return manifest
	var/list/quantities = list()
	for(var/atom/movable/item_type as anything in contains)
		// Spawners resolve at delivery, and livestock packs can replace or add animals in generate().
		if(ispath(item_type, /obj/effect/spawner) || ispath(item_type, /mob))
			return list()
		var/amount = contains[item_type] || 1
		if(ispath(item_type, /obj/item/stack))
			var/obj/item/stack/stack_type = item_type
			amount *= initial(stack_type.amount)
		var/item_name = format_text(initial(item_type.name))
		var/display_name = declent_ru_initial(item_name, override_backup = item_name)
		quantities[display_name] += amount
	for(var/item_name, amount in quantities)
		manifest += list(list(
			"name" = item_name,
			"amount" = amount,
		))
	return manifest

/// Keep only a DMI reference and state in the report, without spawning the goods.
/proc/trade_report_preview(atom/movable/product_type)
	if(!product_type || !icon_exists(initial(product_type.icon), initial(product_type.icon_state)))
		return null
	return list("icon" = initial(product_type.icon), "icon_state" = initial(product_type.icon_state))

/** Snapshot demand, stock and base prices before applying any individual trading terms. */
/datum/overmap/sector/space/proc/refresh_trade_report()
	if(!isnull(trade_report_at) && world.time < trade_report_at + SECTOR_TRADE_REPORT_INTERVAL)
		return FALSE

	var/static/list/reward_types = list(
		"bounty_cube" = /obj/item/bounty_cube,
		"decrypted_cache" = /obj/structure/closet/crate/secure/bitrunning/decrypted,
	)
	var/list/hubs = list()
	var/list/manifests = list()
	for(var/obj/machinery/trade_hub_core/core as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/trade_hub_core))
		if(QDELETED(core))
			continue
		var/turf/location = get_turf(core)
		var/outpost_name = trade_outpost_names?["[location?.z]"]
		if(!outpost_name)
			continue

		var/list/offers = list()
		if(core.ensure_catalog())
			for(var/pack_id in core.stock)
				var/datum/supply_pack/pack = SSshuttle.trade_hub_supply_packs[pack_id]
				if(pack)
					manifests[pack_id] ||= pack.trade_manifest()
					// A random assortment only guarantees the container.
					var/preview_type = length(manifests[pack_id]) ? pack.contains[1] : (pack.storage_override || pack.crate_type)
					offers[pack_id] = list(
						"stock" = core.stock[pack_id], "price" = pack.get_cost(),
						"preview" = trade_report_preview(preview_type),
						"contents" = manifests[pack_id],
					)

		var/list/requests = list()
		for(var/request_type in core.requests)
			var/datum/trade_hub_request/request = core.requests[request_type]
			var/status = "open"
			if(request.renew_at || (!isnull(request.remaining) && request.remaining <= 0))
				status = "renewing"
			else if(request.ready_at)
				status = "restocking"
			requests += list(list(
				"id" = "[request_type]",
				"name" = request.name,
				"preview" = trade_report_preview(request.item_type),
				"status" = status,
				"quantity" = isnull(request.remaining) ? null : min(request.remaining, request.batch_size - request.delivered),
				"unit_reward" = request.unit_reward,
				"high_demand" = request.high_demand,
			))
		var/list/reward_market = core.reward_market_data(reputation = 50)
		for(var/list/quote as anything in reward_market["quotes"])
			requests += list(list(
				"id" = quote["id"],
				"name" = quote["name"],
				"preview" = trade_report_preview(reward_types[quote["id"]]),
				"status" = "open",
				"quantity" = null,
				"rate_percent" = quote["rate"],
				"rate_seconds_left" = reward_market["seconds_left"],
			))
		hubs += list(list(
			"core" = WEAKREF(core),
			"name" = outpost_name,
			"input_problem" = trade_hub_machine_reason(core, "Ядро узла") || core.get_input_reason(),
			"output_problem" = trade_hub_machine_reason(core, "Ядро узла") || core.get_output_reason(),
			"offers" = offers,
			"requests" = requests,
		))
	trade_report = hubs
	trade_report_at = world.time
	return TRUE

/** Apply current operator credentials to a private copy of the last sector snapshot. */
/datum/overmap/sector/space/proc/trade_report_for(mob/user)
	if(isnull(trade_report))
		return null
	var/list/department_hubs = list()
	for(var/obj/machinery/computer/trade_hub/terminal as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/computer/trade_hub))
		if(!trade_outpost_names["[terminal.z]"] || trade_hub_cargo_payment_reason(user, terminal))
			continue
		var/obj/machinery/trade_hub_core/core = terminal.get_core()
		if(core)
			department_hubs[core] = TRUE

	var/list/personal_access = trade_hub_cash_access(user)
	var/list/hubs = list()
	for(var/list/snapshot as anything in trade_report)
		var/datum/weakref/core_ref = snapshot["core"]
		var/obj/machinery/trade_hub_core/core = core_ref.resolve()
		if(!core)
			continue
		var/reputation = core.get_reputation(user)
		var/list/access = department_hubs[core] ? null : personal_access
		var/list/offers = list()
		var/list/stock = snapshot["offers"]
		for(var/pack_id in stock)
			var/datum/supply_pack/pack = SSshuttle.trade_hub_supply_packs[pack_id]
			if(!(pack_id in core.stock) || !core.can_trade_pack(pack, access, reputation))
				continue
			var/list/offer = stock[pack_id]
			offers += list(list(
				"id" = "[pack_id]", "name" = pack.name, "group" = core.groups[pack_id],
				"stock" = offer["stock"], "price" = core.purchase_price(offer["price"], reputation),
				"preview" = offer["preview"],
				"description" = pack.desc, "contents" = offer["contents"],
			))
		var/list/requests = list()
		for(var/list/request as anything in snapshot["requests"])
			var/list/quote = request.Copy()
			var/price_key = isnull(quote["rate_percent"]) ? "unit_reward" : "rate_percent"
			quote[price_key] = core.sale_price(request[price_key], reputation)
			requests += list(quote)
		hubs += list(list(
			"id" = REF(core), "name" = snapshot["name"], "specialization" = core.specialization, "reputation" = reputation,
			"input_problem" = snapshot["input_problem"], "output_problem" = snapshot["output_problem"],
			"offers" = offers, "requests" = requests,
		))
	return hubs

/** Board used to repair or rebuild the station's trade monitor. */
/obj/item/circuitboard/computer/sector_trade_monitor
	name = "консоль торговых заявок"
	build_path = /obj/machinery/computer/sector_trade_monitor

/** Read-only access to the trade report of the sector containing the mapped station. */
/obj/machinery/computer/sector_trade_monitor
	name = "консоль торговых заявок"
	desc = "Показывает закупочные и отпускные цены, спрос и остатки товаров на узлах сектора станции."
	icon_state = MAP_SWITCH("computer", "/obj/machinery/computer/cargo")
	icon_screen = "supply"
	circuit = /obj/item/circuitboard/computer/sector_trade_monitor
	req_one_access = list(ACCESS_CARGO, ACCESS_COMMAND)

/** Match the configured station site to its actual native station berth. */
/obj/machinery/computer/sector_trade_monitor/proc/resolve_station_sector()
	var/station_id = SSmapping.current_map.overmap?["station_id"]
	if(!station_id)
		return null
	for(var/datum/overmap/sector/space/sector as anything in SSovermap.get_sectors())
		if(!sector.ready)
			continue
		var/datum/overmap/site/space/site = sector.sites[station_id]
		if(!QDELETED(site?.berth) && is_station_level(site.berth.z))
			return sector
	return null

/** Check the installation requirements for displaying the sector report. */
/obj/machinery/computer/sector_trade_monitor/proc/is_available()
	return anchored && is_operational && !panel_open && is_station_level(z) \
		&& !istype(get_area(src), /area/shuttle)

/obj/machinery/computer/sector_trade_monitor/can_interact(mob/user)
	return is_available() && ..()

/obj/machinery/computer/sector_trade_monitor/ui_interact(mob/user, datum/tgui/ui)
	. = ..()
	open_overmap_console(user, ui, "SectorTradeMonitor")

/obj/machinery/computer/sector_trade_monitor/ui_status(mob/user, datum/ui_state/state)
	var/can_view = (isobserver(user) && !isAdminGhostAI(user)) ? is_available() : can_interact(user)
	if(!can_view)
		return UI_CLOSE
	return overmap_console_status(user, ..())

/obj/machinery/computer/sector_trade_monitor/ui_data(mob/user)
	var/status = ui_status(user, ui_state(user))
	if(status < UI_UPDATE)
		return list()
	var/datum/overmap/sector/space/sector = resolve_station_sector()
	var/report_at = sector?.trade_report_at
	return list(
		"sector" = sector?.name,
		"hubs" = sector?.trade_report_for(user),
		"can_refresh" = status == UI_INTERACTIVE && allowed(user),
		"age_seconds" = isnull(report_at) ? null : floor((world.time - report_at) / (1 SECONDS)),
		"refresh_seconds" = isnull(report_at) ? 0 : max(0, ceil((report_at + SECTOR_TRADE_REPORT_INTERVAL - world.time) / (1 SECONDS))),
	)

/obj/machinery/computer/sector_trade_monitor/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	if(..())
		return TRUE
	if(action != "refresh" || ui_status(ui.user, state) != UI_INTERACTIVE || !allowed(ui.user))
		return FALSE
	var/datum/overmap/sector/space/sector = resolve_station_sector()
	return sector?.refresh_trade_report()

#undef SECTOR_TRADE_REPORT_INTERVAL
