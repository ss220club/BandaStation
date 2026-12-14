/** A single known commodity keeps unrelated purchase and acceptance fixtures independent of weighted selection. */
/obj/machinery/trade_hub_core/industrial/trade_hub_test
	high_demand_chance = 0
	batch_credit_target = 400
	demand_multipliers = list("Сырьё" = 1)
	request_types = list(/datum/trade_hub_request/industrial_iron)

/** A fourth genuine commodity lets the history scenario exclude two recent goods without a random expectation. */
/datum/trade_hub_request/industrial_glass/trade_hub_test
	group = "Инструменты"

/** Real rods serve as another distinct commodity in the isolated selection pool. */
/datum/trade_hub_request/industrial_extra/trade_hub_test
	group = "Инструменты"

/** The history fixture retains production selection while isolating other groups and their active goods. */
/obj/machinery/trade_hub_core/industrial/trade_hub_test/history
	requests_per_group = 1
	request_types = list(
		/datum/trade_hub_request/industrial_iron,
		/datum/trade_hub_request/industrial_power_tools,
		/datum/trade_hub_request/industrial_glass/trade_hub_test,
		/datum/trade_hub_request/industrial_extra/trade_hub_test,
	)

/** Only the commodity choice is fixed; production industrial pricing and its target remain in effect. */
/obj/machinery/trade_hub_core/industrial/trade_hub_credit_test
	high_demand_chance = 0
	request_types = list(/datum/trade_hub_request/industrial_iron)

/** A fixed glass selection exposes the medical profile's premium through an actual delivery. */
/obj/machinery/trade_hub_core/medical/trade_hub_credit_test
	high_demand_chance = 0
	request_types = list(/datum/trade_hub_request/medical_glass)

/** A fixed component selection exposes the larger corporate batch through an actual delivery. */
/obj/machinery/trade_hub_core/corporate/trade_hub_credit_test
	high_demand_chance = 0
	request_types = list(/datum/trade_hub_request/corporate_bluespace_bins)

/** Shared real machinery fixture; restores the economic globals even after an assertion returns. */
/datum/unit_test/trade_hub
	abstract_type = /datum/unit_test/trade_hub
	/// Cargo account used by production transactions.
	var/datum/bank_account/department/cargo_account
	/// Restore balances and histories for cargo and every possible bonus recipient.
	var/list/account_snapshots = list()
	/// Generating a real supply order advances this global counter.
	var/original_order_number
	/// Departmental transactions may unlock the scrapheap shuttle as a side effect.
	var/list/original_purchase_requirements
	/// Live catalogue flags changed by unlock and wrapping scenarios.
	var/list/original_pack_flags = list()
	/// Real industrial core shared by each scenario's machinery.
	var/obj/machinery/trade_hub_core/industrial/core
	/// Goods offered through the production acceptance entry point.
	var/obj/machinery/trade_hub_pad/input/input_pad
	/// Actual purchased crates are generated here.
	var/obj/machinery/trade_hub_pad/output/output_pad
	/// A space tile outside the powered test room, for real area power transitions.
	var/turf/unpowered_tile

/datum/unit_test/trade_hub/New()
	..()
	cargo_account = SSeconomy.get_dep_account(ACCOUNT_CAR)
	original_order_number = SSshuttle.order_number
	original_purchase_requirements = SSshuttle.shuttle_purchase_requirements_met
	SSshuttle.shuttle_purchase_requirements_met = original_purchase_requirements.Copy()
	for(var/datum/bank_account/department/account as anything in SSeconomy.departmental_accounts)
		account_snapshots[account] = list(
			"balance" = account.account_balance,
			"debt" = account.account_debt,
			"history" = account.transaction_history,
			"ledger" = account.command_tablet_history,
			"reserved" = account.reserved_credits,
		)
		account.account_debt = 0
		account.transaction_history = account.transaction_history?.Copy()
		account.command_tablet_history = list()
		account.reserved_credits = 0
	core = allocate(/obj/machinery/trade_hub_core/industrial/trade_hub_test)
	core.hub_id = "unit_test_[REF(src)]"
	input_pad = allocate(/obj/machinery/trade_hub_pad/input, get_step(run_loc_floor_bottom_left, NORTH))
	input_pad.hub_id = core.hub_id
	output_pad = allocate(/obj/machinery/trade_hub_pad/output, get_step(run_loc_floor_bottom_left, EAST))
	output_pad.hub_id = core.hub_id
	unpowered_tile = locate(run_loc_floor_bottom_left.x + 20, run_loc_floor_bottom_left.y, run_loc_floor_bottom_left.z)
	core.power_change()
	input_pad.power_change()
	output_pad.power_change()

/datum/unit_test/trade_hub/Destroy()
	QDEL_LIST(allocated)
	for(var/datum/supply_pack/pack as anything in original_pack_flags)
		if(!QDELETED(pack))
			pack.order_flags = original_pack_flags[pack]
	original_pack_flags.Cut()
	for(var/datum/bank_account/department/account as anything in account_snapshots)
		var/list/snapshot = account_snapshots[account]
		account.account_balance = snapshot["balance"]
		account.account_debt = snapshot["debt"]
		account.transaction_history = snapshot["history"]
		account.command_tablet_history = snapshot["ledger"]
		account.reserved_credits = snapshot["reserved"]
	account_snapshots = null
	SSshuttle.order_number = original_order_number
	SSshuttle.shuttle_purchase_requirements_met = original_purchase_requirements
	cargo_account = null
	original_purchase_requirements = null
	core = null
	input_pad = null
	output_pad = null
	unpowered_tile = null
	return ..()

/** Preserve a registry pack's flags before exercising a live availability transition. */
/datum/unit_test/trade_hub/proc/remember_pack_flags(datum/supply_pack/pack)
	if(!(pack in original_pack_flags))
		original_pack_flags[pack] = pack.order_flags

/** Allocate a working terminal linked to the specified core. */
/datum/unit_test/trade_hub/proc/create_terminal(obj/machinery/trade_hub_core/hub)
	var/obj/machinery/computer/trade_hub/terminal = allocate(/obj/machinery/computer/trade_hub, get_step(get_turf(output_pad), NORTH))
	terminal.hub_id = hub.hub_id
	return terminal

/** Supply the real UI action with its operator and an interactive session. */
/datum/unit_test/trade_hub/proc/create_session(mob/user, obj/machinery/computer/trade_hub/terminal)
	var/datum/tgui/ui = allocate(/datum/tgui, user, terminal, "TradeHub")
	ui.status = UI_INTERACTIVE
	return ui

/** Read one catalogue entry through the terminal visible to the crew. */
/datum/unit_test/trade_hub/proc/find_entry(obj/machinery/computer/trade_hub/terminal, entry_id, section = "offers", mob/user)
	var/list/data = terminal.ui_data(user)
	return find_row(data[section], entry_id)

/// Find a named hub, offer or request in the list sent to a particular reader.
/datum/unit_test/trade_hub/proc/find_row(list/rows, entry_id)
	for(var/list/entry as anything in rows)
		if(entry["id"] == "[entry_id]")
			return entry
	return null

/** Create an exact batch with owned stacks below their split limit, or individual real items. */
/datum/unit_test/trade_hub/proc/offer_request_goods(datum/trade_hub_request/request)
	var/amount = request.batch_size
	if(ispath(request.item_type, /obj/item/stack))
		var/obj/item/stack/stack_type = request.item_type
		while(amount > 0)
			var/portion = min(amount, initial(stack_type.max_amount))
			allocate(request.item_type, get_turf(input_pad), portion, FALSE)
			amount -= portion
	else
		for(var/index in 1 to amount)
			allocate(request.item_type, get_turf(input_pad))

/** The last stocked unit creates one complete pack and cannot be bought a second time. */
/datum/unit_test/trade_hub/purchase_last_unit

/datum/unit_test/trade_hub/purchase_last_unit/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	var/pack_type = /datum/supply_pack/engineering/tools
	var/datum/supply_pack/pack = SSshuttle.supply_packs[pack_type]
	var/price = pack.get_cost()
	cargo_account.account_balance = price * 2
	core.stock[pack_type] = 1

	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	terminal.req_access = list()
	var/mob/living/carbon/human/consistent/buyer = allocate(/mob/living/carbon/human/consistent)
	var/datum/tgui/ui = create_session(buyer, terminal)
	TEST_ASSERT(terminal.ui_act("buy", list("id" = "[pack_type]"), ui), "The purchase did not update the terminal.")
	var/list/receipt = terminal.ui_data(buyer)["receipt"]
	TEST_ASSERT(receipt?["success"] && receipt["action"] == "buy" && receipt["id"] == "[pack_type]", "The buyer did not receive a receipt for the selected pack.")
	TEST_ASSERT(findtext(receipt["message"], "[price]"), "The receipt did not state the purchase price.")
	TEST_ASSERT_EQUAL(core.stock[pack_type], 0, "Purchasing the last unit did not exhaust local stock.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, price, "The purchase did not debit exactly its quoted price.")
	var/list/crates = list()
	for(var/obj/structure/closet/crate/crate in get_turf(output_pad))
		crates += crate
	TEST_ASSERT_EQUAL(length(crates), 1, "One purchase did not issue exactly one crate on the output pad.")
	var/obj/structure/closet/crate/delivered_crate = crates[1]
	var/electrical_toolboxes = 0
	var/mechanical_toolboxes = 0
	for(var/obj/item/storage/toolbox/toolbox in delivered_crate)
		if(istype(toolbox, /obj/item/storage/toolbox/electrical))
			electrical_toolboxes++
		if(istype(toolbox, /obj/item/storage/toolbox/mechanical))
			mechanical_toolboxes++
	TEST_ASSERT_EQUAL(electrical_toolboxes, 3, "The purchased pack did not contain its three electrical toolboxes.")
	TEST_ASSERT_EQUAL(mechanical_toolboxes, 3, "The purchased pack did not contain its three mechanical toolboxes.")
	// Clear the pad so the second purchase reaches the exhausted-stock validation.
	delivered_crate.forceMove(get_step(get_turf(output_pad), NORTH))
	TEST_ASSERT(!core.buy("[pack_type]"), "An exhausted offer could be purchased again.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, price, "An exhausted offer charged cargo again.")
	TEST_ASSERT_EQUAL(core.stock[pack_type], 0, "An exhausted offer decremented below zero.")
	TEST_ASSERT_NULL(locate(/obj/structure/closet/crate) in get_turf(output_pad), "The rejected repeat purchase issued another crate.")

/** Blockage, insufficient funds and loss of either machine's power must leave the transaction untouched. */
/datum/unit_test/trade_hub/purchase_denials

/datum/unit_test/trade_hub/purchase_denials/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	var/pack_type = /datum/supply_pack/engineering/tools
	var/datum/supply_pack/pack = SSshuttle.supply_packs[pack_type]
	var/price = pack.get_cost()
	cargo_account.account_balance = price
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	var/mob/living/carbon/human/consistent/operator = allocate(/mob/living/carbon/human/consistent)
	var/access_reason = terminal.ui_data(operator)["terminal_reason"]
	TEST_ASSERT(access_reason, "The terminal did not explain missing cargo access.")
	var/obj/item/card/id/advanced/card = allocate(/obj/item/card/id/advanced)
	card.set_access(list(ACCESS_CARGO), FORCE_ADD_ALL)
	TEST_ASSERT(operator.put_in_active_hand(card), "Could not hold the cargo ID.")
	TEST_ASSERT_NULL(terminal.ui_data(operator)["terminal_reason"], "Presenting valid cargo access did not clear the denial.")
	terminal.set_panel_open(TRUE)
	var/terminal_reason = terminal.ui_data(operator)["terminal_reason"]
	TEST_ASSERT(terminal_reason && terminal_reason != access_reason, "An open terminal reported the same problem as missing credentials.")
	terminal.set_panel_open(FALSE)
	input_pad.set_panel_open(TRUE)
	var/list/pad_state = terminal.ui_data(operator)
	TEST_ASSERT(pad_state["input_reason"] && !pad_state["output_reason"], "An unavailable input pad did not leave the output independently usable.")
	input_pad.set_panel_open(FALSE)
	var/obj/item/coin/blocker = allocate(/obj/item/coin, get_turf(output_pad))
	var/obstruction_reason = terminal.ui_data(operator)["output_reason"]
	TEST_ASSERT(obstruction_reason, "The terminal did not report the obstructed output pad.")
	TEST_ASSERT(!core.buy("[pack_type]"), "An item on the output pad did not block purchase.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, price, "An item-blocked purchase charged cargo.")
	TEST_ASSERT_EQUAL(core.stock[pack_type], 3, "An item-blocked purchase consumed stock.")
	qdel(blocker)
	var/mob/mob_blocker = allocate(/mob, get_turf(output_pad))
	TEST_ASSERT(!core.buy("[pack_type]"), "A mob on the output pad did not block purchase.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, price, "A mob-blocked purchase charged cargo.")
	TEST_ASSERT_EQUAL(core.stock[pack_type], 3, "A mob-blocked purchase consumed stock.")
	qdel(mob_blocker)

	cargo_account.account_balance = price - 1
	TEST_ASSERT(!core.buy("[pack_type]"), "A purchase succeeded without enough cargo funds.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, price - 1, "A rejected unaffordable purchase changed the balance.")
	TEST_ASSERT_EQUAL(core.stock[pack_type], 3, "A rejected unaffordable purchase consumed stock.")
	cargo_account.account_balance = price
	TEST_ASSERT(cargo_account.reserve_credits(1), "The fixture could not reserve one credit.")
	TEST_ASSERT(!core.buy("[pack_type]"), "An ordinary order bypassed a department reserve.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, price - 1, "A rejected order spent reserved credits.")
	TEST_ASSERT_EQUAL(core.stock[pack_type], 3, "A rejected order consumed stock.")
	TEST_ASSERT(cargo_account.release_credits(1), "The fixture could not release the reserved credit.")
	var/turf/output_tile = get_turf(output_pad)
	output_pad.forceMove(unpowered_tile)
	output_pad.power_change()
	var/pad_reason = terminal.ui_data(operator)["output_reason"]
	TEST_ASSERT(pad_reason && pad_reason != obstruction_reason, "The unpowered output pad was reported as obstructed.")
	TEST_ASSERT(!core.buy("[pack_type]"), "An unpowered output pad issued a purchase.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, price, "An unpowered output pad charged cargo.")
	TEST_ASSERT_EQUAL(core.stock[pack_type], 3, "An unpowered output pad consumed stock.")
	output_pad.forceMove(output_tile)
	output_pad.power_change()
	core.forceMove(unpowered_tile)
	core.power_change()
	var/core_reason = terminal.ui_data(operator)["terminal_reason"]
	TEST_ASSERT(core_reason && core_reason != terminal_reason && core_reason != access_reason, "An unpowered core did not have its own denial reason.")
	TEST_ASSERT(!core.buy("[pack_type]"), "An unpowered core issued a purchase.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, price, "An unpowered core charged cargo.")
	TEST_ASSERT_EQUAL(core.stock[pack_type], 3, "An unpowered core consumed stock.")
	TEST_ASSERT_NULL(locate(/obj/structure/closet/crate) in output_tile, "A denied purchase issued a crate.")

/** Two operators sharing one screen must each see the result of their own latest submission. */
/datum/unit_test/trade_hub/terminal_receipts/Run()
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	terminal.req_access = list()
	var/mob/living/carbon/human/consistent/supplier = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/consistent/colleague = allocate(/mob/living/carbon/human/consistent)
	var/datum/tgui/supplier_ui = create_session(supplier, terminal)
	var/datum/tgui/colleague_ui = create_session(colleague, terminal)
	var/iron_id = "[/datum/trade_hub_request/industrial_iron]"
	var/crate_id = "[/datum/trade_hub_request/crates]"
	TEST_ASSERT(terminal.ui_act("accept", list("id" = iron_id), supplier_ui), "An unsuccessful delivery did not request a UI update.")
	var/list/failure = terminal.ui_data(supplier)["receipt"]
	TEST_ASSERT(failure && !failure["success"] && failure["message"] && failure["id"] == iron_id, "The empty delivery did not return a failure to its operator.")
	TEST_ASSERT_NULL(terminal.ui_data(colleague)["receipt"], "An operator saw someone else's receipt.")
	terminal.ui_act("accept", list("id" = crate_id), colleague_ui)
	allocate(/obj/item/stack/sheet/iron, get_turf(input_pad), 1, FALSE)
	terminal.ui_act("accept", list("id" = iron_id), supplier_ui)
	var/list/success = terminal.ui_data(supplier)["receipt"]
	TEST_ASSERT(success?["success"] && success["action"] == "accept" && success["id"] == iron_id, "The delivered iron did not replace the operator's failure receipt.")
	TEST_ASSERT(success["sequence"] > failure["sequence"], "The next submission did not advance the receipt sequence.")
	terminal.ui_close(supplier)
	TEST_ASSERT_NULL(terminal.ui_data(supplier)["receipt"], "Closing a terminal left its last receipt visible on reopening.")
	var/list/other_receipt = terminal.ui_data(colleague)["receipt"]
	TEST_ASSERT_EQUAL(other_receipt?["id"], crate_id, "Another operator's submission or closure discarded the colleague's receipt.")

/** A certified core handed over at the corporate terminal closes its contract and pays the quoted credits. */
/datum/unit_test/trade_hub/contract_delivery
	/// Remove only this test's registration from the live board even on an assertion failure.
	var/contract_id

/datum/unit_test/trade_hub/contract_delivery/Destroy()
	if(contract_id)
		GLOB.expedition_contracts.contracts -= contract_id
	return ..()

/datum/unit_test/trade_hub/contract_delivery/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	cargo_account.account_balance = 1000
	var/datum/bank_account/department/expedition_account = SSeconomy.get_dep_account(ACCOUNT_EXP)
	TEST_ASSERT_NOTNULL(expedition_account, "Expedition account was unavailable.")
	var/balance_before = expedition_account.account_balance
	var/obj/machinery/trade_hub_core/corporate/hub = allocate(/obj/machinery/trade_hub_core/corporate)
	hub.hub_id = "contract_[REF(src)]"
	input_pad.hub_id = hub.hub_id
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(hub)
	terminal.req_access = list()
	var/mob/living/carbon/human/consistent/carrier = allocate(/mob/living/carbon/human/consistent)
	var/datum/tgui/ui = create_session(carrier, terminal)

	// Begin at the certified handover with a repeat customer to isolate delivery from first-contract tech unlocks.
	var/datum/expedition_contract/containment/contract = allocate(/datum/expedition_contract/containment)
	contract.customer = allocate(/datum/expedition_customer/tsf)
	contract.customer.rewarded = TRUE
	var/datum/expedition_contract_step/deliver/handover = new
	handover.contract = contract
	contract.steps += handover
	contract_id = "unit_test_[REF(contract)]"
	contract.id = contract_id
	GLOB.expedition_contracts.contracts[contract_id] = contract
	var/obj/structure/closet/crate/specimen/crate = allocate(/obj/structure/closet/crate/specimen, get_turf(input_pad))
	var/obj/item/assembly/signaler/anomaly/planetary/chrono/find = allocate(/obj/item/assembly/signaler/anomaly/planetary/chrono, crate)
	contract.bind(find, handover)
	TEST_ASSERT(contract.accept(carrier), "The contract did not enter its delivery step.")
	var/list/quote = find_entry(terminal, contract_id, "contracts")
	TEST_ASSERT(quote?["credits"] > 0, "The corporate terminal did not quote a payout for the certified core.")
	terminal.ui_act("deliver_contract", list("id" = contract_id, "payment" = "cash"), ui)
	TEST_ASSERT(!terminal.ui_data(carrier)["receipt"]["success"] && !QDELETED(find), "A private action handed over the corporate contract.")

	TEST_ASSERT(terminal.ui_act("deliver_contract", list("id" = contract_id), ui), "The contract action did not update the terminal.")
	var/list/receipt = terminal.ui_data(carrier)["receipt"]
	TEST_ASSERT(receipt?["success"] && receipt["action"] == "deliver_contract" && receipt["id"] == contract_id, "The carrier did not receive the completed contract's receipt.")
	TEST_ASSERT(QDELETED(find), "The paid contract left the certified find inside the crate.")
	TEST_ASSERT_NULL(find_entry(terminal, contract_id, "contracts"), "The fulfilled contract was still listed for handover.")
	TEST_ASSERT_EQUAL(expedition_account.account_balance, balance_before + quote["credits"], "The corporate delivery did not credit the quoted reward to expedition.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, 1000, "The corporate delivery credited cargo.")
	terminal.ui_act("deliver_contract", list("id" = contract_id), ui)
	receipt = terminal.ui_data(carrier)["receipt"]
	TEST_ASSERT(!receipt["success"], "Submitting the completed contract produced another success receipt.")
	TEST_ASSERT_EQUAL(expedition_account.account_balance, balance_before + quote["credits"], "A repeated contract delivery paid twice.")

/** Acceptance pays only for the current batch, preserving excess, wrong goods and a closed crate's contents. */
/datum/unit_test/trade_hub/accept_exact_goods

/datum/unit_test/trade_hub/accept_exact_goods/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	cargo_account.account_balance = 1000
	var/request_type = /datum/trade_hub_request/industrial_iron
	var/datum/trade_hub_request/request = core.requests[request_type]
	var/turf/input_tile = get_turf(input_pad)
	var/obj/item/stack/sheet/glass/wrong_goods = allocate(/obj/item/stack/sheet/glass, input_tile, 10, FALSE)
	var/obj/structure/closet/crate/closed_crate = allocate(/obj/structure/closet/crate, input_tile)
	var/obj/item/stack/sheet/iron/enclosed_goods = allocate(/obj/item/stack/sheet/iron, closed_crate, 20, FALSE)
	var/obj/item/stack/sheet/iron/cyborg_goods = allocate(/obj/item/stack/sheet/iron, input_tile, 20, FALSE)
	cyborg_goods.source = allocate(/datum/robot_energy_storage/material/iron)
	cyborg_goods.is_cyborg = TRUE
	var/obj/item/stack/sheet/iron/abstract_goods = allocate(/obj/item/stack/sheet/iron, input_tile, 20, FALSE)
	abstract_goods.item_flags |= ABSTRACT
	var/obj/item/stack/sheet/iron/hologram_goods = allocate(/obj/item/stack/sheet/iron, input_tile, 20, FALSE)
	hologram_goods.flags_1 |= HOLOGRAM_1
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	var/list/quote = find_entry(terminal, request_type, "requests")
	TEST_ASSERT_EQUAL(quote?["ready_quantity"], 0, "The terminal quoted inaccessible or ineligible goods.")
	TEST_ASSERT(!core.accept("[request_type]"), "Wrong, closed, cyborg, abstract or holographic goods were accepted.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, 1000, "Rejected goods generated a payment.")
	TEST_ASSERT_EQUAL(enclosed_goods.amount, 20, "Iron was consumed from a closed crate.")
	var/obj/structure/closet/crate/open_crate = allocate(/obj/structure/closet/crate, input_tile)
	open_crate.open(special_effects = FALSE)
	// Stacks inside an already open crate must use the same acceptance rules as loose cargo.
	var/obj/item/stack/sheet/iron/offered_goods = allocate(/obj/item/stack/sheet/iron/fifty, open_crate, 25, FALSE)
	quote = find_entry(terminal, request_type, "requests")
	TEST_ASSERT_EQUAL(quote?["ready_quantity"], 20, "The terminal did not cap a matching stack subtype at the outstanding batch size.")
	TEST_ASSERT_EQUAL(offered_goods.amount, 25, "Reading the delivery estimate consumed items.")
	TEST_ASSERT(core.accept("[request_type]"), "A batch inside an open crate could not be accepted.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, 1540, "Cargo did not receive the base reward and the 35 percent materials bonus for twenty sheets.")
	TEST_ASSERT_EQUAL(offered_goods.amount, 5, "Acceptance did not preserve excess stack units.")
	TEST_ASSERT_EQUAL(offered_goods.loc, open_crate, "Acceptance moved the unconsumed stack out of its crate.")
	TEST_ASSERT_EQUAL(wrong_goods.amount, 10, "Acceptance consumed a different requested commodity.")
	TEST_ASSERT_EQUAL(enclosed_goods.amount, 20, "Acceptance consumed the closed crate's contents.")
	TEST_ASSERT_EQUAL(cyborg_goods.source.energy, 60 * SHEET_MATERIAL_AMOUNT, "Acceptance consumed a cyborg synthesizer's resource.")
	TEST_ASSERT_EQUAL(abstract_goods.amount, 20, "Acceptance consumed an abstract item.")
	TEST_ASSERT_EQUAL(hologram_goods.amount, 20, "Acceptance consumed holographic sheets.")
	TEST_ASSERT_EQUAL(request.remaining, 40, "Acceptance did not deduct exactly one batch from finite demand.")
	TEST_ASSERT_EQUAL(core.stock[/datum/supply_pack/engineering/tools], 3, "Delivery replenished stock before its processing delay.")
	quote = find_entry(terminal, request_type, "requests")
	TEST_ASSERT_EQUAL(quote?["ready_quantity"], 0, "The terminal quoted leftover items while the filled batch was pending.")
	TEST_ASSERT(!core.accept("[request_type]"), "A pending batch accepted a duplicate submission.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, 1540, "A duplicate submission paid twice.")
	TEST_ASSERT_EQUAL(offered_goods.amount, 5, "A duplicate submission consumed excess goods.")

/** A general request must quote and pay the departments for the actual goods accepted from a mixed lot. */
/datum/unit_test/trade_hub/mixed_department_bonus/Run()
	var/datum/bank_account/department/expedition = SSeconomy.get_dep_account(ACCOUNT_EXP)
	var/datum/bank_account/department/science = SSeconomy.get_dep_account(ACCOUNT_SCI)
	TEST_ASSERT(expedition && science && cargo_account, "The required station budgets were unavailable.")
	var/expedition_before = expedition.account_balance
	var/science_before = science.account_balance
	var/cargo_before = cargo_account.account_balance
	var/request_type = /datum/trade_hub_request/expedition_gas_analyzers
	var/datum/trade_hub_request/request = new request_type
	core.requests[request_type] = request
	request.unit_reward = 19
	var/turf/input_tile = get_turf(input_pad)
	allocate(/obj/item/analyzer, input_tile)
	allocate(/obj/item/analyzer/ranged, input_tile)
	allocate(/obj/item/analyzer/ranged, input_tile)
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	terminal.req_access = list()
	var/mob/living/carbon/human/consistent/operator = allocate(/mob/living/carbon/human/consistent, get_turf(input_pad))
	var/list/quote = find_entry(terminal, request_type, "requests", operator)
	TEST_ASSERT_EQUAL(quote?["ready_quantity"], 3, "The mixed quote did not include both analyzer models.")
	var/list/bonuses = quote["department_bonuses"]
	TEST_ASSERT_EQUAL(length(bonuses), 2, "The mixed quote did not identify both bonus accounts.")
	TEST_ASSERT(core.accept("[request_type]"), "The general analyzer request did not accept the mixed lot.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, cargo_before + 57, "Cargo did not receive exactly the base payment.")
	TEST_ASSERT_EQUAL(expedition.account_balance, expedition_before + 6, "Expedition did not receive the rounded-down bonus for the standard analyzer.")
	TEST_ASSERT_EQUAL(science.account_balance, science_before + 13, "Science did not get one rounded bonus for both ranged analyzers.")

/** A real scheduled batch pauses without power, then replenishes the whole local stock up to capacity. */
/datum/unit_test/trade_hub/restock_timer

/datum/unit_test/trade_hub/restock_timer/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	cargo_account.account_balance = 1000
	var/obj/machinery/trade_hub_core/industrial/other_core = allocate(/obj/machinery/trade_hub_core/industrial, get_step(get_turf(input_pad), NORTH))
	other_core.hub_id = "other_[REF(src)]"
	var/request_type = /datum/trade_hub_request/industrial_iron
	var/datum/trade_hub_request/request = core.requests[request_type]
	request.restock_delay = 1 SECONDS
	core.stock[/datum/supply_pack/engineering/tools] = 8
	allocate(/obj/item/stack/sheet/iron, get_turf(input_pad), 20, FALSE)
	TEST_ASSERT(core.accept("[request_type]"), "The replenishment batch could not be delivered.")
	TEST_ASSERT_EQUAL(core.stock[/datum/supply_pack/engineering/tools], 8, "Stock replenished synchronously instead of through the timer.")
	var/turf/core_tile = get_turf(core)
	core.forceMove(unpowered_tile)
	core.power_change()
	// Allow the actual due callback to run while the core is unpowered.
	var/deadline = world.time + request.restock_delay + 2 SECONDS
	UNTIL(world.time >= deadline)
	TEST_ASSERT_EQUAL(core.stock[/datum/supply_pack/engineering/tools], 8, "The timer replenished an unpowered core.")
	var/list/quote = find_entry(create_terminal(core), request_type, "requests")
	TEST_ASSERT(quote?["restock_pending"] && quote["waiting_for_power"], "The terminal did not show a due replenishment waiting for power.")
	TEST_ASSERT_EQUAL(quote["ready_in"], 0, "An overdue replenishment displayed a continuing countdown.")
	core.forceMove(core_tile)
	core.power_change()
	deadline = world.time + 5 SECONDS
	UNTIL(core.stock[/datum/supply_pack/engineering/tools] == 9 || world.time >= deadline)
	TEST_ASSERT_EQUAL(core.stock[/datum/supply_pack/engineering/tools], 9, "The due batch did not replenish after power returned, or exceeded capacity.")
	TEST_ASSERT_EQUAL(core.stock[/datum/supply_pack/engineering/power], 3, "The due batch did not replenish electronics alongside tools.")
	TEST_ASSERT_EQUAL(other_core.stock[/datum/supply_pack/engineering/tools], 3, "A delivery replenished another core's inventory.")
	TEST_ASSERT_EQUAL(request.delivered, 0, "The completed batch did not reopen acceptance.")
	TEST_ASSERT_EQUAL(request.remaining, 40, "Replenishment restored exhausted demand.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, 1540, "Timer completion duplicated the delivery payment.")
	// The next batch must finish through its real timer while power remains uninterrupted.
	core.stock[/datum/supply_pack/engineering/tools] = 2
	allocate(/obj/item/stack/sheet/iron, get_turf(input_pad), 20, FALSE)
	TEST_ASSERT(core.accept("[request_type]"), "Acceptance did not reopen for the next batch.")
	deadline = world.time + 5 SECONDS
	UNTIL(core.stock[/datum/supply_pack/engineering/tools] == 4 || world.time >= deadline)
	TEST_ASSERT_EQUAL(core.stock[/datum/supply_pack/engineering/tools], 4, "The live timer did not replenish a continuously powered core exactly once.")
	TEST_ASSERT_EQUAL(core.stock[/datum/supply_pack/engineering/power], 5, "The live timer did not replenish electronics exactly once.")
	TEST_ASSERT_EQUAL(other_core.stock[/datum/supply_pack/engineering/tools], 3, "The live timer replenished another core.")
	TEST_ASSERT_EQUAL(request.remaining, 20, "The next batch did not preserve the finite quota.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, 2080, "The next batch was not paid exactly once.")

/** Removing a core releases its owned demand and removes its pending callback from the real timer queue. */
/datum/unit_test/trade_hub/delete_pending_batch

/datum/unit_test/trade_hub/delete_pending_batch/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	var/request_type = /datum/trade_hub_request/industrial_iron
	var/datum/trade_hub_request/request = core.requests[request_type]
	allocate(/obj/item/stack/sheet/iron, get_turf(input_pad), 20, FALSE)
	TEST_ASSERT(core.accept("[request_type]"), "The batch could not be delivered before core deletion.")
	var/pending_timer = request.restock_timer
	TEST_ASSERT_NOTNULL(timeleft(pending_timer), "The accepted batch did not create a cancellable timer.")
	qdel(core)
	TEST_ASSERT(QDELETED(request), "Deleting the core did not release its owned request.")
	TEST_ASSERT_NULL(timeleft(pending_timer), "Deleting the core left its replenishment callback queued.")

/** Runtime cargo-console offers must be assigned without losing generated IDs or corporate ownership. */
/datum/unit_test/trade_hub/catalogue_coverage

/datum/unit_test/trade_hub/catalogue_coverage/Run()
	var/list/hubs = list()
	for(var/profile in list(
		/obj/machinery/trade_hub_core/industrial,
		/obj/machinery/trade_hub_core/medical,
		/obj/machinery/trade_hub_core/agricultural,
		/obj/machinery/trade_hub_core/research,
		/obj/machinery/trade_hub_core/security,
		/obj/machinery/trade_hub_core/service,
		/obj/machinery/trade_hub_core/interdyne,
		/obj/machinery/trade_hub_core/corporate,
	))
		hubs += allocate(profile)
	var/list/assigned_ids = list()
	var/obj/machinery/trade_hub_core/corporate/corporate
	for(var/obj/machinery/trade_hub_core/hub as anything in hubs)
		hub.ensure_catalog()
		if(istype(hub, /obj/machinery/trade_hub_core/corporate))
			corporate = hub
		var/list/request_groups = list()
		var/list/request_items = list()
		TEST_ASSERT_NOTNULL(hub.requests[/datum/trade_hub_request/crates], "[hub.type] did not offer standing crate returns.")
		for(var/request_type in hub.requests - /datum/trade_hub_request/crates)
			var/datum/trade_hub_request/request = hub.requests[request_type]
			request_groups[request.group] = (request_groups[request.group] || 0) + 1
			TEST_ASSERT(request_groups[request.group] <= hub.requests_per_group, "[hub.type] exceeded its active demand limit for [request.group].")
			TEST_ASSERT(!(request.item_type in request_items), "[hub.type] selected the same commodity for concurrent demands.")
			request_items[request.item_type] = TRUE
		for(var/pack_id in hub.stock)
			assigned_ids[pack_id] = TRUE
			TEST_ASSERT(hub.groups[pack_id] in request_groups, "[hub.type] has no active demand in the catalogue group for [pack_id].")

	// The normal cargo console, rather than the hub's classifier, supplies the visibility oracle.
	var/obj/machinery/computer/cargo/cargo_console = allocate(/obj/machinery/computer/cargo)
	var/datum/asset/json/cargo_catalogue/catalogue = get_asset_datum(/datum/asset/json/cargo_catalogue)
	var/list/console_groups = cargo_console.get_packs_data_by_group(catalogue.ensure_ready())
	var/list/visible_indices = list()
	for(var/group in console_groups)
		var/list/entries = console_groups[group]
		for(var/index = 1; index <= length(entries); index += 2)
			visible_indices["[entries[index]]"] = TRUE
	var/normal_count = 0
	var/gated_count = 0
	var/excluded_count = 0
	var/generated_count = 0
	var/list/missing = list()
	var/list/unexpected = list()
	for(var/pack_id, pack_data in SSshuttle.supply_packs)
		var/datum/supply_pack/pack = pack_data
		// These paths require personal ordering, special transport or an adapter outside this feature.
		if((pack.order_flags & (ORDER_INVISIBLE | ORDER_EMAG_ONLY | ORDER_CONTRABAND | ORDER_GOODY | ORDER_POD_ONLY | ORDER_ADMIN_SPAWNED)) \
			|| istype(pack, /datum/supply_pack/custom) || istype(pack, /datum/supply_pack/imports/fan_upgrade) \
			|| !(pack.crate_type || pack.storage_override))
			excluded_count++
			if(pack_id in assigned_ids)
				unexpected += "[pack_id]"
			continue
		if((pack.order_flags & ORDER_SPECIAL) && !(pack.order_flags & ORDER_SPECIAL_ENABLED))
			gated_count++
		else
			var/catalogue_index = catalogue.pack_indices[pack]
			if(isnull(catalogue_index) || !visible_indices["[catalogue_index]"])
				continue
			normal_count++
		if(istext(pack_id))
			generated_count++
		if(!(pack_id in assigned_ids))
			missing += "[pack_id]"
	log_test("Trade hub catalogue: [normal_count] normal, [gated_count] gated, [excluded_count] excluded, [generated_count] generated IDs, [length(missing)] missing.")
	TEST_ASSERT(normal_count > 0 && generated_count > 0, "The cargo-console oracle contained no normal or generated offers.")
	var/list/sample = missing.Copy(1, min(length(missing) + 1, 11))
	var/missing_sample = sample.Join(", ")
	TEST_ASSERT_EQUAL(length(missing), 0, "Supported runtime cargo IDs were not assigned; first ten: [missing_sample]")
	TEST_ASSERT_EQUAL(length(unexpected), 0, "An unsupported cargo path was imported: [unexpected.Join(", ")]")
	var/list/corporate_ids = list(
		/datum/supply_pack/engineering/bsa,
		/datum/supply_pack/engineering/dna_vault,
		/datum/supply_pack/engineering/dna_probes,
		/datum/supply_pack/engineering/shield_sat,
		/datum/supply_pack/engineering/shield_sat_control,
	)
	for(var/pack_id in list(/datum/supply_pack/engineering/tools, /datum/supply_pack/medical/defibs, /datum/supply_pack/organic/food))
		TEST_ASSERT(pack_id in corporate.stock, "NT did not carry ordinary station supply [pack_id].")
	for(var/pack_id in corporate_ids)
		TEST_ASSERT(pack_id in corporate.stock, "The corporate supplier lost station-project offer [pack_id].")
		for(var/obj/machinery/trade_hub_core/hub as anything in hubs)
			if(hub == corporate)
				continue
			TEST_ASSERT(!(pack_id in hub.stock), "[hub.type] imported the corporate-only offer [pack_id].")

/** A generated registry string ID must purchase its actual gas canister rather than its prototype. */
/datum/unit_test/trade_hub/generated_pack_purchase

/datum/unit_test/trade_hub/generated_pack_purchase/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	var/gas_id
	var/datum/supply_pack/gas_pack
	for(var/pack_id, pack_data in SSshuttle.supply_packs)
		var/datum/supply_pack/pack = pack_data
		if(istext(pack_id) && (/obj/machinery/portable_atmospherics/canister/oxygen in pack.contains))
			gas_id = pack_id
			gas_pack = pack
			break
	TEST_ASSERT_NOTNULL(gas_pack, "The runtime cargo registry contained no generated oxygen-canister pack.")
	core.ensure_catalog()
	var/stock_before = core.stock[gas_id]
	var/price = gas_pack.get_cost()
	cargo_account.account_balance = price * 2
	TEST_ASSERT(core.buy(gas_id), "The generated oxygen pack's registry string ID could not be purchased.")
	TEST_ASSERT_EQUAL(core.stock[gas_id], stock_before - 1, "The generated offer did not consume exactly one local unit.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, price, "The generated offer did not charge exactly its quoted price.")
	var/obj/structure/closet/crate/crate = locate(/obj/structure/closet/crate) in get_turf(output_pad)
	TEST_ASSERT_NOTNULL(crate, "The generated gas order did not issue a crate.")
	TEST_ASSERT_NOTNULL(locate(/obj/machinery/portable_atmospherics/canister/oxygen) in crate, "The generated gas order issued something other than the selected oxygen canister.")

/** A late SPECIAL unlock must affect both display and purchase, and disabling it must close both paths again. */
/datum/unit_test/trade_hub/live_special_gate

/datum/unit_test/trade_hub/live_special_gate/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	var/datum/supply_pack/pack = SSshuttle.supply_packs[/datum/supply_pack/engineering/rad_nebula_shielding_kit]
	remember_pack_flags(pack)
	pack.order_flags &= ~ORDER_SPECIAL_ENABLED
	core.ensure_catalog()
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	var/price = pack.get_cost()
	cargo_account.account_balance = price * 3
	var/stock_before = core.stock[pack.id]
	terminal.req_access = list() // This scenario inspects the cargo catalogue independently of personal ID access.
	TEST_ASSERT_NULL(find_entry(terminal, pack.id), "A locked SPECIAL pack was displayed.")
	TEST_ASSERT(!core.buy("[pack.id]"), "A hostile direct ID purchased a locked SPECIAL pack.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, price * 3, "A locked SPECIAL purchase changed the balance.")
	pack.order_flags |= ORDER_SPECIAL_ENABLED
	TEST_ASSERT_NOTNULL(find_entry(terminal, pack.id), "A late SPECIAL unlock was absent from terminal offers.")
	TEST_ASSERT(core.buy("[pack.id]"), "A late SPECIAL unlock remained unavailable for purchase.")
	TEST_ASSERT_EQUAL(core.stock[pack.id], stock_before - 1, "The late unlock purchase did not consume its seeded stock.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, price * 2, "The late unlock purchase did not charge once.")
	var/obj/structure/closet/crate/crate = locate(/obj/structure/closet/crate) in get_turf(output_pad)
	TEST_ASSERT_NOTNULL(crate, "The unlocked SPECIAL pack did not produce a crate.")
	crate.forceMove(get_step(get_turf(output_pad), SOUTH))
	pack.order_flags &= ~ORDER_SPECIAL_ENABLED
	TEST_ASSERT_NULL(find_entry(terminal, pack.id), "A disabled SPECIAL pack remained displayed.")
	TEST_ASSERT(!core.buy("[pack.id]"), "A direct ID bypassed a SPECIAL pack's later relock.")
	TEST_ASSERT_EQUAL(core.stock[pack.id], stock_before - 1, "Relocking or reading the catalogue recreated local stock.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, price * 2, "A later relocked purchase changed the balance.")
	// The same still-stocked offer must also reject each unsupported flag at the real purchase boundary.
	for(var/forbidden_flag in list(ORDER_INVISIBLE, ORDER_EMAG_ONLY, ORDER_CONTRABAND, ORDER_GOODY, ORDER_POD_ONLY, ORDER_ADMIN_SPAWNED))
		pack.order_flags = ORDER_SPECIAL | ORDER_SPECIAL_ENABLED | forbidden_flag
		TEST_ASSERT_NULL(find_entry(terminal, pack.id), "An unsupported flag [forbidden_flag] remained visible.")
		TEST_ASSERT(!core.buy("[pack.id]"), "A direct ID bypassed unsupported flag [forbidden_flag].")
		TEST_ASSERT_EQUAL(core.stock[pack.id], stock_before - 1, "Unsupported flag [forbidden_flag] consumed stock.")
		TEST_ASSERT_EQUAL(cargo_account.account_balance, price * 2, "Unsupported flag [forbidden_flag] charged cargo.")

/** Exhausting all three batches preserves the final restock, then a real cooldown replaces the commodity without reward. */
/datum/unit_test/trade_hub/renew_exhausted_quota

/datum/unit_test/trade_hub/renew_exhausted_quota/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	cargo_account.account_balance = 1000
	core.ensure_catalog()
	core.stock[/datum/supply_pack/engineering/tools] = 0
	var/request_type = /datum/trade_hub_request/industrial_iron
	var/datum/trade_hub_request/request = core.requests[request_type]
	core.request_types = core.request_types.Copy()
	core.request_types += /datum/trade_hub_request/industrial_power_tools
	request.restock_delay = 1 SECONDS
	request.renewal_delay = 2 SECONDS
	var/list/expected_stock = list(2, 4, 6)
	var/list/expected_remaining = list(40, 20, 0)
	var/list/expected_balance = list(1540, 2080, 2620)
	for(var/batch in 1 to 3)
		allocate(/obj/item/stack/sheet/iron, get_turf(input_pad), 20, FALSE)
		TEST_ASSERT(core.accept("[request_type]"), "Quota batch [batch] could not be delivered.")
		var/deadline = world.time + 5 SECONDS
		UNTIL(!request.ready_at || world.time >= deadline)
		TEST_ASSERT_EQUAL(core.stock[/datum/supply_pack/engineering/tools], expected_stock[batch], "Quota batch [batch] did not complete its normal stock replenishment.")
		TEST_ASSERT_EQUAL(request.remaining, expected_remaining[batch], "Quota batch [batch] lost its finite demand boundary.")
		TEST_ASSERT_EQUAL(cargo_account.account_balance, expected_balance[batch], "Quota batch [batch] was not paid exactly once.")
	TEST_ASSERT(request.renew_at > world.time, "The exhausted quota did not enter a renewal cooldown after its final restock.")
	var/obj/item/stack/sheet/iron/next_batch = allocate(/obj/item/stack/sheet/iron, get_turf(input_pad), 20, FALSE)
	TEST_ASSERT(!core.accept("[request_type]"), "The exhausted request accepted goods during its renewal cooldown.")
	TEST_ASSERT_EQUAL(next_batch.amount, 20, "The cooldown consumed goods before demand renewed.")
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	var/list/request_data = find_entry(terminal, request_type, "requests")
	TEST_ASSERT_NOTNULL(request_data, "The exhausted request disappeared from the terminal.")
	TEST_ASSERT(request_data["renew_in"] > 0, "The terminal did not expose the renewal cooldown.")
	var/deadline = world.time + request.renewal_delay + 5 SECONDS
	UNTIL(QDELETED(request) || world.time >= deadline)
	TEST_ASSERT(QDELETED(request), "The live renewal timer retained the closed commodity.")
	var/datum/trade_hub_request/replacement = core.requests[/datum/trade_hub_request/industrial_power_tools]
	TEST_ASSERT_NOTNULL(replacement, "The live renewal timer did not install the other available commodity.")
	TEST_ASSERT_NULL(core.requests[request_type], "The old request remained addressable after rotation.")
	TEST_ASSERT_EQUAL(core.stock[/datum/supply_pack/engineering/tools], 6, "Renewing demand granted another stock replenishment.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, 2620, "Renewing demand granted another delivery payment.")
	TEST_ASSERT(!core.accept("[request_type]"), "A stale terminal ID accepted the old goods after rotation.")
	TEST_ASSERT_EQUAL(next_batch.amount, 20, "A stale terminal ID consumed goods after rotation.")
	TEST_ASSERT(!core.renew_request(request), "A replaced request accepted duplicate renewal.")
	TEST_ASSERT_EQUAL(core.stock[/datum/supply_pack/engineering/tools], 6, "Duplicate renewal replenished stock.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, 2620, "Duplicate renewal paid cargo.")
	offer_request_goods(replacement)
	TEST_ASSERT(core.accept("[replacement.type]"), "The replacement demand did not accept its real commodity.")
	TEST_ASSERT_EQUAL(replacement.remaining, 2, "The first batch did not consume the replacement's fresh quota.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, 2970, "The replacement batch was not paid exactly once.")

/** The terminal and the cargo account must quote and pay the same premium over this hub's ordinary price. */
/datum/unit_test/trade_hub/high_demand/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	cargo_account.account_balance = 1000
	var/obj/machinery/trade_hub_core/industrial/trade_hub_credit_test/hub = allocate(/obj/machinery/trade_hub_core/industrial/trade_hub_credit_test)
	hub.hub_id = "premium_[REF(src)]"
	input_pad.hub_id = hub.hub_id
	var/request_type = /datum/trade_hub_request/industrial_iron
	var/datum/trade_hub_request/ordinary = hub.requests[request_type]
	var/ordinary_price = ordinary.unit_reward
	TEST_ASSERT(!ordinary.high_demand, "The ordinary industrial quote was marked as high demand.")
	hub.high_demand_chance = 100
	var/datum/trade_hub_request/premium = hub.replace_request(ordinary.group, ordinary)
	TEST_ASSERT_NOTNULL(premium, "Rotation did not produce the new iron quote.")
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(hub)
	var/list/quote = find_entry(terminal, request_type, "requests")
	TEST_ASSERT_NOTNULL(quote, "The premium quote was missing from the terminal.")
	TEST_ASSERT(quote["highDemand"], "The terminal did not identify the high-demand quote.")
	TEST_ASSERT_EQUAL(quote["regular_unit_reward"], ordinary_price, "The comparison price did not include this hub's category multiplier.")
	TEST_ASSERT_EQUAL(quote["unit_reward"], ordinary_price * 1.5, "The quoted price did not include exactly the high-demand bonus.")
	allocate(/obj/item/stack/sheet/iron, get_turf(input_pad), 2, FALSE)
	TEST_ASSERT(hub.accept("[request_type]"), "The high-demand request rejected a partial iron delivery.")
	var/payment = 2 * quote["unit_reward"]
	TEST_ASSERT_EQUAL(cargo_account.account_balance, 1000 + payment + floor(payment * 0.35), "Cargo was not paid the premium and materials bonus for both sheets.")

/** Returning opened empty crates pays immediately on every delivery without replenishing stock. */
/datum/unit_test/trade_hub/standing_crate_returns/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	cargo_account.account_balance = 1000
	var/request_type = /datum/trade_hub_request/crates
	var/datum/trade_hub_request/request = core.requests[request_type]
	TEST_ASSERT_NOTNULL(request, "The terminal had no standing request for empty crates.")
	var/turf/input_tile = get_turf(input_pad)
	var/obj/structure/closet/crate/crate = allocate(/obj/structure/closet/crate, input_tile)
	TEST_ASSERT(!core.accept("[request_type]"), "A closed crate was accepted before its contents could be inspected.")
	crate.open(force = TRUE, special_effects = FALSE)
	var/obj/item/coin/contents = allocate(/obj/item/coin, crate)
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	var/list/quote = find_entry(terminal, request_type, "requests")
	TEST_ASSERT_EQUAL(quote?["ready_quantity"], 0, "The terminal quoted an open crate still holding cargo.")
	TEST_ASSERT(!core.accept("[request_type]"), "An open crate containing cargo was accepted.")
	TEST_ASSERT_EQUAL(contents.loc, crate, "A rejected crate lost its contents.")
	contents.forceMove(get_turf(output_pad))
	quote = find_entry(terminal, request_type, "requests")
	TEST_ASSERT_EQUAL(quote?["ready_quantity"], 1, "The terminal did not count an open, empty crate.")
	TEST_ASSERT(core.accept("[request_type]"), "The hub rejected the emptied crate.")
	TEST_ASSERT(QDELETED(crate), "The hub paid for an empty crate without consuming it.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, 1000 + CARGO_CRATE_VALUE / 5, "Returning one crate did not pay its recycling price.")
	TEST_ASSERT(!core.accept("[request_type]"), "Submitting an empty pad claimed the crate payment twice.")

	var/obj/structure/closet/crate/second = allocate(/obj/structure/closet/crate, input_tile)
	second.open(force = TRUE, special_effects = FALSE)
	second.set_anchored(TRUE)
	TEST_ASSERT(!core.accept("[request_type]"), "An anchored crate was accepted.")
	second.set_anchored(FALSE)
	second.flags_1 |= HOLOGRAM_1
	TEST_ASSERT(!core.accept("[request_type]"), "A holographic crate was accepted.")
	second.flags_1 &= ~HOLOGRAM_1
	var/previous_balance = cargo_account.account_balance
	var/debt = 12
	cargo_account.account_debt = debt
	var/list/receipt = list()
	TEST_ASSERT(core.accept("[request_type]", receipt), "Returning one crate prevented an immediate second delivery.")
	var/net = CARGO_CRATE_VALUE / 5 - debt
	TEST_ASSERT_EQUAL(cargo_account.account_balance, previous_balance + net, "The second return did not settle the outstanding debt.")
	TEST_ASSERT(findtext(receipt["message"], "Удержано в счёт долга: [debt] кр.") && findtext(receipt["message"], "Изменение баланса: +[net] кр."), "The debt receipt did not state the withheld and available amounts.")
	TEST_ASSERT_EQUAL(core.requests[request_type], request, "Returning crates replaced the standing request.")
	TEST_ASSERT_NULL(request.remaining, "Returning crates created a finite demand quota.")
	TEST_ASSERT_NULL(request.restock_timer, "Returning crates scheduled an inventory replenishment.")
	TEST_ASSERT_EQUAL(core.stock[/datum/supply_pack/engineering/tools], 3, "Returning crates replenished local stock.")

/** Different profile prices must change quantities while real batches pay approximately their target credits. */
/datum/unit_test/trade_hub/batch_credit_targets

/datum/unit_test/trade_hub/batch_credit_targets/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	cargo_account.account_balance = 1000
	var/obj/machinery/trade_hub_core/industrial/trade_hub_credit_test/industrial = allocate(/obj/machinery/trade_hub_core/industrial/trade_hub_credit_test)
	var/obj/machinery/trade_hub_core/medical/trade_hub_credit_test/medical = allocate(/obj/machinery/trade_hub_core/medical/trade_hub_credit_test)
	var/obj/machinery/trade_hub_core/corporate/trade_hub_credit_test/corporate = allocate(/obj/machinery/trade_hub_core/corporate/trade_hub_credit_test)
	var/datum/trade_hub_request/industrial_request = industrial.requests[/datum/trade_hub_request/industrial_iron]
	var/datum/trade_hub_request/medical_request = medical.requests[/datum/trade_hub_request/medical_glass]
	TEST_ASSERT_NOTNULL(industrial_request, "The fixed industrial commodity was not selected.")
	TEST_ASSERT_NOTNULL(medical_request, "The fixed medical commodity was not selected.")
	TEST_ASSERT(medical_request.unit_reward > industrial_request.unit_reward, "Medical raw materials did not receive the higher per-unit price.")
	TEST_ASSERT(medical_request.batch_size < industrial_request.batch_size, "The medical premium did not reduce the required bulk.")
	var/list/targets = list()
	targets[industrial] = 1000
	targets[medical] = 1000
	targets[corporate] = 2000
	for(var/obj/machinery/trade_hub_core/hub as anything in targets)
		hub.hub_id = "credits_[REF(hub)]"
		input_pad.hub_id = hub.hub_id
		var/request_type = hub.request_types[1]
		var/datum/trade_hub_request/request = hub.requests[request_type]
		TEST_ASSERT_NOTNULL(request, "The credit-target supplier had no selected demand.")
		var/balance_before = cargo_account.account_balance
		offer_request_goods(request)
		TEST_ASSERT(hub.accept("[request_type]"), "The selected credit-target batch could not be delivered.")
		var/payment = request.batch_size * request.unit_reward
		TEST_ASSERT(abs(payment - targets[hub]) <= 100, "[hub.type] paid [payment] for one batch instead of approximately [targets[hub]].")
		if(hub != corporate)
			payment += floor(payment * 0.35)
		TEST_ASSERT_EQUAL(cargo_account.account_balance, balance_before + payment, "The settled cargo payment did not match the batch.")
		TEST_ASSERT(request.ready_at > world.time, "Completing the credit-target batch did not schedule replenishment.")
		TEST_ASSERT(!hub.accept("[request_type]"), "A pending credit-target batch could be submitted twice.")
		TEST_ASSERT_EQUAL(cargo_account.account_balance, balance_before + payment, "A repeated credit-target submission paid twice.")

/** Four distinct goods leave a fresh choice after excluding the last two, regardless of the RNG outcome. */
/datum/unit_test/trade_hub/rotation_history

/datum/unit_test/trade_hub/rotation_history/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	var/obj/machinery/trade_hub_core/industrial/trade_hub_test/history/hub = allocate(/obj/machinery/trade_hub_core/industrial/trade_hub_test/history)
	var/list/quotas = hub.requests - /datum/trade_hub_request/crates
	var/request_type = quotas[1]
	var/datum/trade_hub_request/request = hub.requests[request_type]
	TEST_ASSERT_NOTNULL(request, "The history fixture had no initial demand.")
	var/list/recent_types = list(request.type)
	var/balance_before = cargo_account.account_balance
	for(var/rotation in 1 to 6)
		var/previous_item_type = request.item_type
		var/datum/trade_hub_request/previous = request
		request = hub.replace_request("Инструменты", previous)
		TEST_ASSERT_NOTNULL(request, "A populated pool failed to select replacement demand.")
		TEST_ASSERT(QDELETED(previous), "Replacing a demand retained its old owned datum.")
		TEST_ASSERT(request.item_type != previous_item_type, "Rotation immediately repeated the same commodity.")
		TEST_ASSERT(!(request.type in recent_types), "Rotation repeated one of the last two choices despite fresh alternatives.")
		TEST_ASSERT_EQUAL(length(hub.requests), 2, "Rotation changed the number of requests beside standing crate returns.")
		recent_types += request.type
		if(length(recent_types) > 2)
			recent_types.Cut(1, 2)
	TEST_ASSERT_EQUAL(cargo_account.account_balance, balance_before, "Selecting future demand paid cargo without any delivery.")
	TEST_ASSERT_EQUAL(hub.stock[/datum/supply_pack/engineering/tools], 3, "Selecting future demand replenished stock without any delivery.")

/** One quota's real deliveries and repeated rotation must retain the identities and progress of parallel demands. */
/datum/unit_test/trade_hub/parallel_demand

/datum/unit_test/trade_hub/parallel_demand/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	cargo_account.account_balance = 1000
	var/obj/machinery/trade_hub_core/medical/hub = allocate(/obj/machinery/trade_hub_core/medical)
	hub.hub_id = "parallel_[REF(src)]"
	input_pad.hub_id = hub.hub_id
	hub.ensure_catalog()
	var/list/quotas = hub.requests - /datum/trade_hub_request/crates
	var/total_requests = length(hub.requests)
	var/list/medical_groups = list()
	var/list/medical_items = list()
	var/list/medications = list()
	for(var/request_type in quotas)
		var/datum/trade_hub_request/request = hub.requests[request_type]
		medical_groups[request.group] = (medical_groups[request.group] || 0) + 1
		TEST_ASSERT(!(request.item_type in medical_items), "The colony supplier opened duplicate simultaneous commodities.")
		medical_items[request.item_type] = TRUE
		if(request.group == "Медикаменты")
			medications += request_type
	TEST_ASSERT_EQUAL(medical_groups["Медоборудование"], 3, "The medical equipment group did not have three independent quotas.")
	TEST_ASSERT_EQUAL(length(medications), 3, "The medication group did not have three independent quotas.")
	var/partial_type = medications[1]
	var/untouched_type = medications[2]
	var/rotating_type = medications[3]
	var/list/siblings = quotas - rotating_type
	var/datum/trade_hub_request/partial = hub.requests[partial_type]
	var/datum/trade_hub_request/untouched = hub.requests[untouched_type]
	var/datum/trade_hub_request/rotating = hub.requests[rotating_type]
	TEST_ASSERT_NULL(hub.replace_request(partial.group), "Creating another quota bypassed the per-group limit.")
	TEST_ASSERT_EQUAL(length(hub.requests), total_requests, "Rejecting an extra quota changed the number of requests.")
	TEST_ASSERT(partial.batch_size > 1, "The medication fixture could not offer an incomplete batch.")
	var/partial_remaining = partial.remaining - 1
	var/untouched_remaining = untouched.remaining
	if(ispath(partial.item_type, /obj/item/stack))
		allocate(partial.item_type, get_turf(input_pad), 1, FALSE)
	else
		allocate(partial.item_type, get_turf(input_pad))
	TEST_ASSERT(hub.accept("[partial_type]"), "The parallel quota could not receive its first real item.")
	TEST_ASSERT_EQUAL(partial.delivered, 1, "One item advanced the partial quota by more than one.")
	TEST_ASSERT_EQUAL(partial.remaining, partial_remaining, "One item consumed more than its own quota unit.")
	TEST_ASSERT_EQUAL(partial.ready_at, 0, "An incomplete parallel batch scheduled replenishment.")
	var/expected_balance = 1000 + partial.unit_reward
	TEST_ASSERT_EQUAL(cargo_account.account_balance, expected_balance, "The partial parallel delivery was not paid exactly once.")
	var/stock_type = /datum/supply_pack/medical/chemical
	hub.stock[stock_type] = 0
	var/expected_stock = 0
	var/first_expired_item = rotating.item_type
	for(var/rotation in 1 to 2)
		var/datum/trade_hub_request/expired = rotating
		var/expired_type = expired.type
		var/expired_item = expired.item_type
		// Start each rotation at its final batch; the full three-batch lifecycle has its own scenario.
		expired.remaining = expired.batch_size
		expired.restock_delay = 1 SECONDS
		expired.renewal_delay = 1 SECONDS
		var/payment = expired.batch_size * expired.unit_reward
		expected_stock += expired.restock_amount
		offer_request_goods(expired)
		TEST_ASSERT(hub.accept("[expired_type]"), "A parallel quota could not complete its last real batch.")
		expected_balance += payment
		TEST_ASSERT_EQUAL(cargo_account.account_balance, expected_balance, "Completing one parallel quota paid other deliveries again.")
		var/deadline = world.time + 5 SECONDS
		UNTIL(expired.renew_at || world.time >= deadline)
		TEST_ASSERT(expired.renew_at > world.time, "The last parallel batch did not reach its renewal cooldown.")
		TEST_ASSERT_EQUAL(hub.stock[stock_type], expected_stock, "The final parallel batch did not replenish the offer exactly once.")
		deadline = expired.renew_at + 5 SECONDS
		UNTIL(QDELETED(expired) || world.time >= deadline)
		TEST_ASSERT(QDELETED(expired), "The exhausted parallel quota did not rotate through its real timer.")
		TEST_ASSERT_EQUAL(length(hub.requests), total_requests, "Rotating one slot changed the number of requests.")
		TEST_ASSERT_NULL(hub.requests[expired_type], "An expired parallel request remained addressable.")
		var/list/replacements = hub.requests - siblings - /datum/trade_hub_request/crates
		TEST_ASSERT_EQUAL(length(replacements), 1, "Rotation did not install exactly one independent replacement.")
		rotating = hub.requests[replacements[1]]
		TEST_ASSERT(rotating.item_type != expired_item, "Rotation reused the expired commodity.")
		for(var/sibling_type in siblings)
			var/datum/trade_hub_request/sibling = siblings[sibling_type]
			TEST_ASSERT_EQUAL(hub.requests[sibling_type], sibling, "Rotation replaced another active request.")
			TEST_ASSERT(rotating.item_type != sibling.item_type, "Rotation reused another active commodity.")
		if(rotation == 2)
			TEST_ASSERT_EQUAL(rotating.item_type, first_expired_item, "History fallback did not choose the sole unused commodity from the four-item medication pool.")
		TEST_ASSERT_EQUAL(partial.delivered, 1, "Rotation reset or advanced another quota's partial progress.")
		TEST_ASSERT_EQUAL(partial.remaining, partial_remaining, "Rotation changed another quota's remaining demand.")
		TEST_ASSERT_EQUAL(partial.ready_at, 0, "Rotation scheduled a sibling's incomplete batch.")
		TEST_ASSERT_NULL(partial.restock_timer, "Rotation scheduled a sibling's replenishment callback.")
		TEST_ASSERT_EQUAL(untouched.delivered, 0, "Rotation advanced an untouched quota.")
		TEST_ASSERT_EQUAL(untouched.remaining, untouched_remaining, "Rotation changed an untouched quota.")
		TEST_ASSERT_EQUAL(hub.stock[stock_type], expected_stock, "Rotating a parallel quota replenished stock without a delivery.")
		TEST_ASSERT_EQUAL(cargo_account.account_balance, expected_balance, "Rotating a parallel quota added another payment.")
		var/obj/item/stale_goods = allocate(expired_item, get_turf(input_pad))
		TEST_ASSERT(!hub.accept("[expired_type]"), "A stale terminal ID submitted the expired parallel quota.")
		TEST_ASSERT(!QDELETED(stale_goods), "A stale terminal ID consumed a real item.")
		TEST_ASSERT_EQUAL(cargo_account.account_balance, expected_balance, "A stale parallel ID generated another payment.")
		qdel(stale_goods)

/** A due rotation waits through loss of power, then installs its replacement only once on restoration. */
/datum/unit_test/trade_hub/rotation_power_recovery

/datum/unit_test/trade_hub/rotation_power_recovery/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	cargo_account.account_balance = 1000
	core.stock[/datum/supply_pack/engineering/tools] = 0
	core.request_types = core.request_types.Copy()
	core.request_types += /datum/trade_hub_request/industrial_power_tools
	var/request_type = /datum/trade_hub_request/industrial_iron
	var/datum/trade_hub_request/request = core.requests[request_type]
	request.remaining = 20
	request.restock_delay = 1 SECONDS
	request.renewal_delay = 1 SECONDS
	allocate(/obj/item/stack/sheet/iron, get_turf(input_pad), 20, FALSE)
	TEST_ASSERT(core.accept("[request_type]"), "The final batch could not be submitted before power loss.")
	var/deadline = world.time + 5 SECONDS
	UNTIL(request.renew_at || world.time >= deadline)
	TEST_ASSERT(request.renew_at > world.time, "The final restock did not schedule a future rotation.")
	var/turf/core_tile = get_turf(core)
	core.forceMove(unpowered_tile)
	core.power_change()
	deadline = request.renew_at + 1 SECONDS
	UNTIL(world.time >= deadline)
	TEST_ASSERT_EQUAL(core.requests[request_type], request, "An unpowered core rotated its expired demand.")
	var/list/quote = find_entry(create_terminal(core), request_type, "requests")
	TEST_ASSERT(quote?["renewal_pending"] && quote["waiting_for_power"], "The terminal did not show a due rotation waiting for power.")
	TEST_ASSERT_EQUAL(quote["renew_in"], 0, "An overdue rotation displayed a continuing countdown.")
	TEST_ASSERT_EQUAL(core.stock[/datum/supply_pack/engineering/tools], 2, "The final batch did not replenish exactly once before rotation.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, 1540, "Waiting without power changed the delivery payment.")
	core.forceMove(core_tile)
	core.power_change()
	var/datum/trade_hub_request/replacement = core.requests[/datum/trade_hub_request/industrial_power_tools]
	TEST_ASSERT_NOTNULL(replacement, "Restoring power did not apply the due commodity rotation.")
	TEST_ASSERT(QDELETED(request), "Power restoration retained the expired request.")
	TEST_ASSERT(!core.renew_request(request), "An old callback could rotate the replacement demand again.")
	deadline = world.time + 1 SECONDS
	UNTIL(world.time >= deadline)
	TEST_ASSERT_EQUAL(core.requests[/datum/trade_hub_request/industrial_power_tools], replacement, "The expired timer replaced demand again after recovery.")
	TEST_ASSERT_EQUAL(core.stock[/datum/supply_pack/engineering/tools], 2, "Power recovery produced an extra stock replenishment.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, 1540, "Power recovery produced an extra payment.")

/** Deleting a core during renewal must remove its second-phase callback as well as its request. */
/datum/unit_test/trade_hub/delete_pending_renewal

/datum/unit_test/trade_hub/delete_pending_renewal/Run()
	var/request_type = /datum/trade_hub_request/industrial_iron
	var/datum/trade_hub_request/request = core.requests[request_type]
	// Start at the last batch; the complete three-batch lifecycle is covered by renew_exhausted_quota.
	request.remaining = 20
	request.restock_delay = 1 SECONDS
	allocate(/obj/item/stack/sheet/iron, get_turf(input_pad), 20, FALSE)
	TEST_ASSERT(core.accept("[request_type]"), "The last batch could not be delivered before deletion.")
	var/deadline = world.time + 5 SECONDS
	UNTIL(request.renewal_timer || world.time >= deadline)
	var/pending_timer = request.renewal_timer
	TEST_ASSERT_NOTNULL(timeleft(pending_timer), "The final batch did not schedule a cancellable renewal timer.")
	qdel(core)
	TEST_ASSERT(QDELETED(request), "Deleting the core retained a request waiting for renewal.")
	TEST_ASSERT_NULL(timeleft(pending_timer), "Deleting the core left its renewal callback queued.")

/** Existing pack generation may put the crate inside a parcel; delivery must retain that outer package. */
/datum/unit_test/trade_hub/wrapped_pack_purchase

/datum/unit_test/trade_hub/wrapped_pack_purchase/Run()
	TEST_ASSERT_NOTNULL(cargo_account, "Cargo account was unavailable.")
	var/datum/supply_pack/pack = SSshuttle.supply_packs[/datum/supply_pack/costumes_toys/christmas]
	remember_pack_flags(pack)
	pack.order_flags |= ORDER_SPECIAL_ENABLED
	var/obj/machinery/trade_hub_core/service/supplier = allocate(/obj/machinery/trade_hub_core/service)
	supplier.hub_id = "wrapped_[REF(src)]"
	output_pad.hub_id = supplier.hub_id
	supplier.ensure_catalog()
	var/price = pack.get_cost()
	cargo_account.account_balance = price * 2
	TEST_ASSERT(supplier.buy("[pack.id]"), "The unlocked wrapped-gift pack could not be purchased.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, price, "The wrapped-gift purchase did not charge exactly once.")
	var/obj/item/delivery/big/parcel = locate(/obj/item/delivery/big) in get_turf(output_pad)
	TEST_ASSERT_NOTNULL(parcel, "Delivery discarded the gift pack's outer parcel.")
	TEST_ASSERT(parcel.giftwrapped, "Delivery lost the pack's gift wrapping.")
	TEST_ASSERT_NOTNULL(locate(/obj/structure/closet/crate/mail) in parcel, "Delivery separated the gift crate from its parcel.")
	TEST_ASSERT_NULL(locate(/obj/structure/closet/crate) in get_turf(output_pad), "Delivery also issued an unwrapped crate beside the parcel.")

/// Reputation follows the operator through a shared sector report, a funded purchase and two crate returns.
/datum/unit_test/trade_hub/private_catalogue/Run()
	var/obj/machinery/trade_hub_core/service/supplier = allocate(/obj/machinery/trade_hub_core/service)
	supplier.hub_id = "donk_[REF(src)]"
	input_pad.hub_id = supplier.hub_id
	output_pad.hub_id = supplier.hub_id
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(supplier)
	var/mob/living/carbon/human/operator = allocate(/mob/living/carbon/human/consistent, get_turf(input_pad))
	operator.mind_initialize()
	operator.mind.set_assigned_role(SSjob.get_job_type(/datum/job/cargo_technician))
	var/obj/item/card/id/advanced/card = allocate(/obj/item/card/id/advanced)
	SSid_access.apply_trim_to_card(card, /datum/id_trim/job/cargo_technician)
	TEST_ASSERT(operator.put_in_inactive_hand(card), "Could not present the station cargo ID.")
	var/datum/tgui/ui = create_session(operator, terminal)
	var/datum/overmap/sector/space/sector = allocate(/datum/overmap/sector/space)
	sector.trade_outpost_names = list("[supplier.z]" = supplier.name)
	TEST_ASSERT(sector.refresh_trade_report(), "Could not collect the sector report.")

	var/pack_id = /datum/supply_pack/costumes_toys/donk_decoys
	var/datum/supply_pack/pack = SSshuttle.trade_hub_supply_packs[pack_id]
	TEST_ASSERT_NOTNULL(pack, "Donk's private offer did not reach the trading registry.")
	TEST_ASSERT_NULL(SSshuttle.supply_packs[pack_id], "Donk's private offer leaked into ordinary supply orders.")
	var/starting_balance = pack.get_cost() * 2
	cargo_account.account_balance = starting_balance
	var/stock_before = supplier.stock[pack_id]
	TEST_ASSERT(stock_before > 0, "Donk's private offer was never stocked.")
	TEST_ASSERT_EQUAL(terminal.ui_data(operator)["reputation"], 30, "Donk did not recognize the station employee.")
	TEST_ASSERT_NULL(find_entry(terminal, pack_id, user = operator), "Ordinary cargo access revealed Donk's private offer.")
	var/list/hub_report = find_row(sector.trade_report_for(operator), REF(supplier))
	TEST_ASSERT_NOTNULL(hub_report, "Donk was absent from the shared sector report.")
	TEST_ASSERT_NULL(find_row(hub_report["offers"], pack_id), "The sector report disclosed the private offer.")
	var/list/random_offer = find_row(hub_report["offers"], /datum/supply_pack/service/randomized/donkpockets)
	TEST_ASSERT(length(random_offer?["description"]), "A randomized crate must retain its supplier's description.")
	TEST_ASSERT_EQUAL(length(random_offer["contents"]), 0, "A random selection pool is not a guaranteed packing list.")
	var/list/lasertag_offer = find_row(hub_report["offers"], /datum/supply_pack/costumes_toys/lasertag)
	var/list/lasertag_contents = lasertag_offer?["contents"]
	var/lasertag_items = 0
	for(var/list/item as anything in lasertag_contents)
		TEST_ASSERT(length(item["name"]), "Manifest entries must name their items.")
		lasertag_items += item["amount"]
	TEST_ASSERT_EQUAL(lasertag_items, 18, "The report must include all six sets of three laser tag items.")
	var/list/order = list("id" = "[pack_id]", "payment" = "cargo")
	terminal.ui_act("buy", order, ui)
	TEST_ASSERT(!terminal.ui_data(operator)["receipt"]["success"], "A direct order bypassed the reputation threshold.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, starting_balance, "The denied order charged cargo.")
	TEST_ASSERT_EQUAL(supplier.stock[pack_id], stock_before, "The denied order consumed stock.")

	var/request_id = /datum/trade_hub_request/crates
	var/list/base_quote = find_entry(terminal, request_id, "requests", operator)
	var/ordinary_payout = round(CARGO_CRATE_VALUE / 5 * 0.90, 1)
	TEST_ASSERT_EQUAL(base_quote?["unit_reward"], ordinary_payout, "The employee did not see the 10% lower buyback quote.")
	var/obj/structure/closet/crate/returned = allocate(/obj/structure/closet/crate, get_turf(input_pad))
	returned.open(force = TRUE, special_effects = FALSE)
	terminal.ui_act("accept", list("id" = "[request_id]", "payment" = "cargo"), ui)
	TEST_ASSERT_EQUAL(cargo_account.account_balance, starting_balance + ordinary_payout, "Cargo did not receive the quoted return.")

	// Give the same operator a real, fixed employer without unrelated equipment or random objectives.
	var/datum/antagonist/traitor/agent = allocate(/datum/antagonist/traitor, FALSE)
	agent.employer = "Donk Corporation"
	agent.give_uplink = FALSE
	agent.silent = TRUE
	operator.mind.add_antag_datum(agent)
	TEST_ASSERT_EQUAL(terminal.ui_data(operator)["reputation"], 80, "An active Syndicate agent did not qualify at the threshold.")
	var/list/offer = find_entry(terminal, pack_id, user = operator)
	var/agent_price = round(pack.get_cost() * 0.85, 1)
	TEST_ASSERT_EQUAL(offer?["price"], agent_price, "The agent did not receive the 15% discount on the private offer.")
	hub_report = find_row(sector.trade_report_for(operator), REF(supplier))
	var/list/report_offer = find_row(hub_report["offers"], pack_id)
	TEST_ASSERT_EQUAL(report_offer?["price"], agent_price, "The same cached report did not disclose the agent's correct price.")
	TEST_ASSERT_EQUAL(report_offer["contents"][1]["amount"], 1, "The authorized agent should see one box of cutouts.")
	terminal.ui_act("buy", order, ui)
	TEST_ASSERT(terminal.ui_data(operator)["receipt"]["success"], "The same funded order failed for the recognized agent.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, starting_balance + ordinary_payout - agent_price, "Cargo did not pay exactly the agent's quoted price.")
	TEST_ASSERT_EQUAL(supplier.stock[pack_id], stock_before - 1, "The authorized order did not consume one pack.")
	TEST_ASSERT_NOTNULL(locate(/obj/structure/closet/crate) in get_turf(output_pad), "The authorized order did not issue its crate.")
	var/agent_payout = round(CARGO_CRATE_VALUE / 5 * 1.15, 1)
	var/list/agent_quote = find_entry(terminal, request_id, "requests", operator)
	TEST_ASSERT_EQUAL(agent_quote?["unit_reward"], agent_payout, "The agent was not quoted the 15% return premium.")
	var/obj/structure/closet/crate/second = allocate(/obj/structure/closet/crate, get_turf(input_pad))
	second.open(force = TRUE, special_effects = FALSE)
	terminal.ui_act("accept", list("id" = "[request_id]", "payment" = "cash"), ui)
	var/obj/item/holochip/proceeds = operator.get_active_held_item()
	TEST_ASSERT(istype(proceeds) && proceeds.credits == agent_payout, "The agent did not receive the quoted cash return.")
	var/mob/living/carbon/human/colleague = allocate(/mob/living/carbon/human/consistent, get_turf(input_pad))
	colleague.mind_initialize()
	colleague.mind.set_assigned_role(SSjob.get_job_type(/datum/job/cargo_technician))
	TEST_ASSERT(operator.dropItemToGround(card) && colleague.put_in_active_hand(card), "Could not pass the same cargo credentials to a colleague.")
	hub_report = find_row(sector.trade_report_for(colleague), REF(supplier))
	TEST_ASSERT_NULL(find_row(hub_report["offers"], pack_id), "Reading the agent's report exposed its private offer to another employee.")
	operator.mind.remove_antag_datum(/datum/antagonist/traitor)

/// Material amounts use the size of each stack and combine identical materials from different stack sizes.
/datum/unit_test/trade_hub/manifest_stacks/Run()
	var/datum/supply_pack/pack = allocate(/datum/supply_pack)
	pack.contains = list(/obj/item/stack/sheet/plastic/fifty = 2, /obj/item/stack/sheet/plastic/five)
	var/list/manifest = pack.trade_manifest()
	TEST_ASSERT_EQUAL(length(manifest), 1, "Different stack sizes of plastic should share a manifest line.")
	TEST_ASSERT_EQUAL(manifest[1]["amount"], 105, "The manifest should count sheets.")

/// The commander's issued account funds compatible ammunition at the security terminal.
/datum/unit_test/trade_hub/patrol_resupply/Run()
	var/obj/machinery/trade_hub_core/security/supplier = allocate(/obj/machinery/trade_hub_core/security)
	supplier.hub_id = "patrol_[REF(src)]"
	output_pad.hub_id = supplier.hub_id
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(supplier)
	var/mob/living/carbon/human/commander = allocate(/mob/living/carbon/human/consistent, get_turf(input_pad))
	var/datum/job/job = SSjob.get_job_type(/datum/job/away_mission/nt_patrol_commander)
	commander.mind_initialize()
	commander.mind.set_assigned_role(job)
	var/previous_target = SSeconomy.station_target
	commander.on_job_equipping(job)
	SSeconomy.station_target = previous_target
	var/obj/item/card/id/card = commander.wear_id
	var/datum/bank_account/account = card?.registered_account
	TEST_ASSERT_EQUAL(account?.account_job, job, "The issued patrol ID must be linked to the commander's payroll.")
	allocated += account
	TEST_ASSERT_EQUAL(account.account_balance, 5000, "The commander must receive the procurement funds on joining.")
	cargo_account.account_balance = max(cargo_account.account_balance, 10000)
	var/cargo_balance = cargo_account.account_balance
	var/datum/bank_account/civilian = SSeconomy.get_dep_account(ACCOUNT_CIV)
	var/civilian_balance = civilian.account_balance
	account.payday(1, skippable = TRUE)
	SSeconomy.station_target = previous_target
	TEST_ASSERT_EQUAL(account.account_balance, 6000, "The next payroll must deliver the full patrol allowance.")
	TEST_ASSERT_EQUAL(civilian.account_balance, civilian_balance, "Station civilians must not fund patrol procurement.")

	var/datum/tgui/ui = create_session(commander, terminal)
	var/list/terminal_data = terminal.ui_data(commander)
	TEST_ASSERT(!terminal_data["cargo_access"] && !terminal_data["balance"], "Patrol field access must not expose the station budget.")
	var/pack_id = /datum/supply_pack/security/armory/ship_ammunition/light
	var/original_stock = supplier.stock[pack_id]
	for(var/list/params as anything in list(list("id" = "[pack_id]", "payment" = "cargo"), list("id" = "[pack_id]")))
		terminal.ui_act("buy", params, ui)
		TEST_ASSERT(!terminal.ui_data(commander)["receipt"]["success"], "The commander's order was accepted against the cargo account.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, cargo_balance, "A denied patrol order debited cargo.")
	TEST_ASSERT_EQUAL(supplier.stock[pack_id], original_stock, "A denied patrol order consumed local stock.")
	TEST_ASSERT_NULL(locate(/obj/structure/closet/crate) in get_turf(output_pad), "A denied patrol order issued a crate.")
	var/list/ammunition = list(
		/datum/supply_pack/security/armory/ship_ammunition/light = /obj/item/stack/overmap_autocannon_shell,
		/datum/supply_pack/security/armory/ship_ammunition/heavy = /obj/item/stack/overmap_autocannon_shell/heavy,
		/datum/supply_pack/security/armory/ship_ammunition/plasma = /obj/item/stack/overmap_autocannon_shell/plasma,
	)
	for(var/pack_type, shell_type in ammunition)
		TEST_ASSERT_NULL(SSshuttle.supply_packs[pack_type], "Local ammunition should not appear in station cargo.")
		var/datum/supply_pack/pack = SSshuttle.trade_hub_supply_packs[pack_type]
		TEST_ASSERT_NOTNULL(pack, "Missing trade hub pack [pack_type].")
		var/list/offer = find_entry(terminal, pack.id, user = commander)
		TEST_ASSERT(offer?["price"] > 0, "The commander did not receive a cash quote for [pack.name].")
		TEST_ASSERT(account.adjust_money(-offer["price"]), "The commander's account cannot cover [pack.name].")
		var/obj/item/holochip/tender = allocate(/obj/item/holochip, get_turf(commander), offer["price"])
		TEST_ASSERT(commander.put_in_active_hand(tender), "Could not hold the withdrawn credits.")
		terminal.ui_act("buy", list("id" = "[pack.id]", "payment" = "cash"), ui)
		TEST_ASSERT(terminal.ui_data(commander)["receipt"]["success"] && QDELETED(tender), "The commander could not buy [pack.name] for the exact quote.")
		TEST_ASSERT_EQUAL(supplier.stock[pack_type], supplier.default_stock - 1, "The purchase must consume one local crate.")
		var/obj/structure/closet/crate/secure/weapon/delivery = locate() in get_turf(output_pad)
		TEST_ASSERT(delivery?.allowed(commander), "Patrol credentials must open the delivered ammunition crate.")
		var/obj/item/stack/overmap_autocannon_shell/shells = locate(shell_type) in delivery
		TEST_ASSERT_EQUAL(shells?.merge_type, shell_type, "The delivered ammunition must fit the corresponding gun.")
		TEST_ASSERT_EQUAL(shells.amount, shells.max_amount, "Each delivery must contain a full cassette.")
		qdel(delivery)
	TEST_ASSERT_EQUAL(cargo_account.account_balance, cargo_balance, "Personal purchases must not draw on cargo's budget.")

/// Each local MODsuit needs private standing and pays out the advertised variant to the patrol.
/datum/unit_test/trade_hub/patrol_modsuits/Run()
	var/obj/machinery/trade_hub_core/corporate/supplier = allocate(/obj/machinery/trade_hub_core/corporate)
	supplier.hub_id = "patrol_modsuits_[REF(src)]"
	output_pad.hub_id = supplier.hub_id
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(supplier)
	var/mob/living/carbon/human/buyer = allocate(/mob/living/carbon/human/consistent, get_turf(input_pad))
	buyer.mind_initialize()
	var/datum/tgui/ui = create_session(buyer, terminal)
	var/obj/item/holochip/wallet = allocate(/obj/item/holochip, get_turf(buyer), 12000)
	TEST_ASSERT(buyer.put_in_active_hand(wallet), "The buyer could not hold their cash.")
	var/list/modsuits = list(
		"/datum/supply_pack/patrol_modsuit/security" = /obj/item/mod/control/pre_equipped/responsory/security,
		"/datum/supply_pack/patrol_modsuit/medic" = /obj/item/mod/control/pre_equipped/responsory/medic,
		"/datum/supply_pack/patrol_modsuit/engineer" = /obj/item/mod/control/pre_equipped/responsory/engineer,
		"/datum/supply_pack/patrol_modsuit/commander" = /obj/item/mod/control/pre_equipped/responsory/commander,
	)
	var/datum/job/station_job = SSjob.get_job_type(/datum/job/cargo_technician)
	var/datum/job/patrol_job = SSjob.get_job_type(/datum/job/away_mission/nt_patrol_commander)
	for(var/pack_id, expected_suit in modsuits)
		var/list/order = list("id" = pack_id, "payment" = "cash")
		buyer.mind.set_assigned_role(station_job)
		supplier.nt_reputation = 79
		var/cash_before = wallet.credits
		TEST_ASSERT_NULL(find_entry(terminal, pack_id, user = buyer), "[pack_id] was shown below 80 standing.")
		terminal.ui_act("buy", order, ui)
		TEST_ASSERT(!terminal.ui_data(buyer)["receipt"]["success"], "A cash purchase bypassed private standing for [pack_id].")
		TEST_ASSERT_EQUAL(wallet.credits, cash_before, "A denied purchase took the buyer's cash.")
		supplier.nt_reputation = 80
		TEST_ASSERT_NOTNULL(find_entry(terminal, pack_id, user = buyer), "[pack_id] was missing at 80 standing.")
		TEST_ASSERT_NULL(SSshuttle.supply_packs[text2path(pack_id)], "[pack_id] leaked into station cargo.")
		buyer.mind.set_assigned_role(patrol_job)
		var/list/offer = find_entry(terminal, pack_id, user = buyer)
		TEST_ASSERT(offer?["cash_allowed"] && offer["price"] > 0, "Patrol could not get a cash quote for [pack_id].")
		terminal.ui_act("buy", order, ui)
		TEST_ASSERT(terminal.ui_data(buyer)["receipt"]["success"], "Patrol could not buy [pack_id] for cash.")
		TEST_ASSERT_EQUAL(wallet.credits, cash_before - offer["price"], "The terminal charged more or less than the quote.")
		var/obj/structure/closet/crate/delivery = locate() in get_turf(output_pad)
		TEST_ASSERT_NOTNULL(delivery, "The hub did not deliver the crate for [pack_id].")
		var/obj/item/mod/control/suit = locate() in delivery
		TEST_ASSERT_EQUAL(suit?.type, expected_suit, "The delivered MODsuit did not match [pack_id].")
		qdel(delivery)

/// A patrol assignment and each issued ID independently restrict spending, even at a shared console.
/datum/unit_test/trade_hub/patrol_budget/Run()
	var/mob/living/carbon/human/operator = allocate(/mob/living/carbon/human/consistent, get_turf(input_pad))
	operator.mind_initialize()
	var/obj/machinery/trade_hub_core/corporate/supplier = allocate(/obj/machinery/trade_hub_core/corporate)
	supplier.hub_id = "nt_budget_[REF(src)]"
	input_pad.hub_id = supplier.hub_id
	output_pad.hub_id = supplier.hub_id
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(supplier)
	var/obj/item/card/id/advanced/card = allocate(/obj/item/card/id/advanced/nt_patrol)
	var/datum/roundstart_away_mission/nt_patrol/mission = allocate(/datum/roundstart_away_mission/nt_patrol)
	for(var/job_type in mission.crew_jobs)
		var/datum/job/job = SSjob.get_job_type(job_type)
		operator.mind.set_assigned_role(job)
		TEST_ASSERT(operator.uses_patrol_budget(), "[job.title] could access station funds without ID.")
		TEST_ASSERT_EQUAL(terminal.ui_data(operator)["reputation"], 90, "NT did not recognize [job.title] without an ID.")
		operator.mind.set_assigned_role(SSjob.get_job_type(/datum/job/cargo_technician))
		var/datum/outfit/job/outfit = job.outfit
		SSid_access.apply_trim_to_card(card, initial(outfit.id_trim))
		TEST_ASSERT(operator.put_in_active_hand(card), "Could not present the patrol credentials.")
		TEST_ASSERT((ACCESS_CARGO in card.access) && (ACCESS_CENT_SPECOPS in card.access) && !(ACCESS_BUDGET in card.access), "[job.title] must retain operational access without budget authority.")
		var/list/data = terminal.ui_data(operator)
		TEST_ASSERT(!data["cargo_access"], "The ID issued to [job.title] authorized a cargo charge when lent to station staff.")
		TEST_ASSERT_EQUAL(data["reputation"], 70, "Borrowing [job.title] credentials conferred patrol reputation on station staff.")
		TEST_ASSERT(operator.dropItemToGround(card), "Could not return the patrol ID.")

	var/obj/item/card/id/advanced/station_id = allocate(/obj/item/card/id/advanced)
	SSid_access.apply_trim_to_card(station_id, /datum/id_trim/job/cargo_technician)
	TEST_ASSERT(operator.put_in_active_hand(station_id), "Could not present the station cargo ID.")
	TEST_ASSERT(terminal.ui_data(operator)["cargo_access"], "A station cargo technician could not select the cargo budget.")
	var/datum/supply_pack/pack = SSshuttle.supply_packs[/datum/supply_pack/engineering/tools]
	var/list/offer = find_entry(terminal, pack.id, user = operator)
	var/station_price = round(pack.get_cost() * 0.90, 1)
	TEST_ASSERT_EQUAL(offer?["price"], station_price, "NT did not quote its employee the 10% discount.")
	cargo_account.account_balance = station_price * 2
	var/datum/tgui/ui = create_session(operator, terminal)
	terminal.ui_act("buy", list("id" = "[pack.id]", "payment" = "cargo"), ui)
	TEST_ASSERT(terminal.ui_data(operator)["receipt"]["success"], "A station cargo technician could not place a funded order.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, station_price, "The station order should debit cargo by the quoted price.")

/// Personal cash buys usable weapons at an external hub only after its standing requirement is met.
/datum/unit_test/trade_hub/external_weapon_cash/Run()
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	var/mob/living/carbon/human/buyer = allocate(/mob/living/carbon/human/consistent, get_turf(input_pad))
	buyer.mind_initialize()
	buyer.mind.set_assigned_role(SSjob.get_job_type(/datum/job/cargo_technician))
	var/datum/tgui/ui = create_session(buyer, terminal)
	var/obj/item/holochip/wallet = allocate(/obj/item/holochip, get_turf(buyer), 50000)
	TEST_ASSERT(buyer.put_in_active_hand(wallet), "The operator could not hold their cash.")
	var/balance = 50000
	cargo_account.account_balance = balance
	var/ammo_id = /datum/supply_pack/security/armory/ship_ammunition/light
	var/list/ammo_order = list("id" = "[ammo_id]", "payment" = "cash")
	var/datum/overmap/sector/space/sector = allocate(/datum/overmap/sector/space)
	sector.trade_outpost_names = list("[core.z]" = core.name)
	TEST_ASSERT(sector.refresh_trade_report(), "Could not collect the sector stock report.")
	core.nt_reputation = 34
	var/list/hub_report = find_row(sector.trade_report_for(buyer), REF(core))
	TEST_ASSERT_NULL(find_row(hub_report["offers"], ammo_id), "The sector report revealed ammunition below the threshold.")
	TEST_ASSERT_NULL(find_entry(terminal, ammo_id, user = buyer), "The external hub quoted ammunition below its standing threshold.")
	var/stock_before = core.stock[ammo_id]
	terminal.ui_act("buy", ammo_order, ui)
	TEST_ASSERT(!terminal.ui_data(buyer)["receipt"]["success"], "A direct cash order bypassed the standing threshold.")
	core.nt_reputation = 35
	hub_report = find_row(sector.trade_report_for(buyer), REF(core))
	terminal.ui_act("buy", list("id" = "[ammo_id]", "payment" = "cargo"), ui)
	TEST_ASSERT(!terminal.ui_data(buyer)["receipt"]["success"], "Standing alone granted access to the station budget.")
	TEST_ASSERT_EQUAL(core.stock[ammo_id], stock_before, "A declined order consumed stock.")
	TEST_ASSERT_EQUAL(wallet.credits, 50000, "A declined order spent personal cash.")
	TEST_ASSERT_NULL(locate(/obj/structure/closet/crate) in get_turf(output_pad), "A declined order issued a crate.")

	var/list/purchases = list(
		/datum/supply_pack/security/armory/laser = /obj/item/gun/energy/laser,
		/datum/supply_pack/security/armory/ship_ammunition/light = /obj/item/stack/overmap_autocannon_shell/full,
	)
	for(var/pack_type, item_type in purchases)
		var/list/offer = find_entry(terminal, pack_type, user = buyer)
		TEST_ASSERT(offer?["cash_allowed"] && offer["price"] > 0, "The external hub did not quote [pack_type] for cash at the threshold.")
		var/list/sector_offer = find_row(hub_report["offers"], pack_type)
		TEST_ASSERT_EQUAL(sector_offer?["price"], offer["price"], "The cached sector report and terminal disagreed on the cash offer.")
		var/cash_before = wallet.credits
		terminal.ui_act("buy", list("id" = "[pack_type]", "payment" = "cash"), ui)
		TEST_ASSERT(terminal.ui_data(buyer)["receipt"]["success"], "The funded cash order for [pack_type] failed without an ID.")
		TEST_ASSERT_EQUAL(wallet.credits, cash_before - offer["price"], "The cash charge differed from the quote.")
		var/obj/structure/closet/crate/delivery = locate() in get_turf(output_pad)
		TEST_ASSERT_NOTNULL(delivery, "The external hub did not issue [pack_type].")
		TEST_ASSERT(delivery.open(buyer, special_effects = FALSE), "The buyer could not open [pack_type] without an ID.")
		TEST_ASSERT_NOTNULL(locate(item_type) in get_turf(output_pad), "Opening the paid crate did not release [item_type].")
		delivery.close(buyer)
		qdel(delivery)
	TEST_ASSERT_EQUAL(cargo_account.account_balance, balance, "Cash sales or declined orders charged cargo.")

	var/obj/item/card/id/advanced/card = allocate(/obj/item/card/id/advanced)
	card.set_access(list(ACCESS_CARGO), FORCE_ADD_ALL)
	TEST_ASSERT(buyer.put_in_inactive_hand(card), "Could not present cargo credentials.")
	var/list/budget_quote = find_entry(terminal, ammo_id, user = buyer)
	terminal.ui_act("buy", list("id" = "[ammo_id]", "payment" = "cargo"), ui)
	TEST_ASSERT(terminal.ui_data(buyer)["receipt"]["success"], "A funded cargo order with credentials failed.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, balance - budget_quote["price"], "A cargo order did not charge its quoted price.")
	var/obj/structure/closet/crate/secured = locate() in get_turf(output_pad)
	TEST_ASSERT(secured?.locked && !secured.allowed(buyer), "Paying from the cargo budget removed the armory lock.")

/// The corporate armory and ordinary external security gear still require credentials for personal cash.
/datum/unit_test/trade_hub/cash_id_restrictions/Run()
	var/mob/living/carbon/human/buyer = allocate(/mob/living/carbon/human/consistent, get_turf(input_pad))
	buyer.mind_initialize()
	buyer.mind.set_assigned_role(SSjob.get_job_type(/datum/job/cargo_technician))
	var/obj/item/holochip/wallet = allocate(/obj/item/holochip, get_turf(buyer), 50000)
	TEST_ASSERT(buyer.put_in_active_hand(wallet), "The operator could not hold their cash.")
	var/list/restricted = list(
		/obj/machinery/trade_hub_core/corporate = /datum/supply_pack/security/armory/laser,
		/obj/machinery/trade_hub_core/security = /datum/supply_pack/security/armor,
	)
	for(var/hub_type, pack_type in restricted)
		var/obj/machinery/trade_hub_core/supplier = allocate(hub_type)
		supplier.hub_id = "[hub_type]_[REF(src)]"
		input_pad.hub_id = supplier.hub_id
		output_pad.hub_id = supplier.hub_id
		var/obj/machinery/computer/trade_hub/terminal = create_terminal(supplier)
		var/datum/tgui/ui = create_session(buyer, terminal)
		TEST_ASSERT_NULL(find_entry(terminal, pack_type, user = buyer), "[supplier.name] advertised [pack_type] for cash without credentials.")
		var/stock_before = supplier.stock[pack_type]
		TEST_ASSERT(stock_before > 0, "[supplier.name] must actually stock [pack_type].")
		terminal.ui_act("buy", list("id" = "[pack_type]", "payment" = "cash"), ui)
		TEST_ASSERT(!terminal.ui_data(buyer)["receipt"]["success"], "[supplier.name] accepted the restricted personal order.")
		TEST_ASSERT_EQUAL(supplier.stock[pack_type], stock_before, "A declined personal order consumed stock.")
		TEST_ASSERT_EQUAL(wallet.credits, 50000, "A declined personal order consumed cash.")
		TEST_ASSERT_NULL(locate(/obj/structure/closet/crate) in get_turf(output_pad), "A declined personal order issued a crate.")

/** A visitor pays with banknotes, receives change and cannot charge cargo or order restricted goods. */
/datum/unit_test/trade_hub/cash_purchase/Run()
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	var/mob/living/carbon/human/consistent/buyer = allocate(/mob/living/carbon/human/consistent, get_turf(input_pad))
	var/datum/tgui/ui = create_session(buyer, terminal)
	var/datum/supply_pack/pack = SSshuttle.supply_packs[/datum/supply_pack/engineering/conveyor]
	var/obj/item/stack/spacecash/c10000/bills = allocate(/obj/item/stack/spacecash/c10000, get_turf(buyer), 2, FALSE)
	TEST_ASSERT(buyer.put_in_active_hand(bills), "Could not equip the banknotes.")
	var/balance = cargo_account.account_balance
	terminal.ui_act("buy", list("id" = "[/datum/supply_pack/engineering/tools]", "payment" = "cash"), ui)
	TEST_ASSERT(!terminal.ui_data(buyer)["receipt"]["success"], "Missing departmental access allowed a private order.")
	terminal.ui_act("buy", list("id" = "[pack.id]", "payment" = "cargo"), ui)
	TEST_ASSERT(!terminal.ui_data(buyer)["receipt"]["success"], "Missing cargo access allowed a budget order.")
	TEST_ASSERT_EQUAL(bills.amount, 2, "A denied purchase consumed banknotes.")
	var/stock = core.stock[pack.id]
	var/list/purchase = list("id" = "[pack.id]", "payment" = "cash")
	terminal.ui_act("buy", purchase, ui)
	TEST_ASSERT(terminal.ui_data(buyer)["receipt"]["success"], "A visitor could not buy a public offer for banknotes.")
	TEST_ASSERT_NOTNULL(locate(/obj/structure/closet/crate) in get_turf(output_pad), "The paid crate was not delivered.")
	TEST_ASSERT_EQUAL(core.stock[pack.id], stock - 1, "The purchase did not consume one shared stock unit.")
	TEST_ASSERT_EQUAL(bills.amount, 1, "The terminal did not preserve the unspent banknote.")
	var/obj/item/holochip/change = locate() in buyer
	TEST_ASSERT_EQUAL(change?.credits, bills.value - pack.get_cost(), "The buyer did not receive exact change.")
	terminal.ui_act("buy", purchase, ui)
	TEST_ASSERT_EQUAL(bills.amount, 1, "The occupied delivery pad consumed another banknote.")
	TEST_ASSERT(buyer.dropItemToGround(change), "Could not free the other hand for a departmental ID.")
	var/obj/item/card/id/advanced/card = allocate(/obj/item/card/id/advanced)
	card.set_access(list(ACCESS_ENGINE_EQUIP, ACCESS_CARGO), FORCE_ADD_ALL)
	TEST_ASSERT(buyer.put_in_inactive_hand(card), "Could not present the ID alongside the cash.")
	var/obj/structure/closet/crate/delivery = locate() in get_turf(output_pad)
	qdel(delivery)
	var/datum/supply_pack/tools = SSshuttle.supply_packs[/datum/supply_pack/engineering/tools]
	terminal.ui_act("buy", list("id" = "[tools.id]", "payment" = "cash"), ui)
	TEST_ASSERT(terminal.ui_data(buyer)["receipt"]["success"], "An operator with the required ID could not privately buy a departmental pack.")
	TEST_ASSERT(QDELETED(bills), "The second cash purchase did not consume the last banknote.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, balance, "A private purchase changed cargo's balance.")

/** An operator selling a shared delivery receives exactly one cash payout, spendable at the same hub. */
/datum/unit_test/trade_hub/cash_sale/Run()
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	var/mob/living/carbon/human/consistent/seller = allocate(/mob/living/carbon/human/consistent, get_turf(input_pad))
	var/datum/tgui/ui = create_session(seller, terminal)
	var/datum/trade_hub_request/request = core.requests[/datum/trade_hub_request/industrial_iron]
	var/balance = cargo_account.account_balance
	allocate(request.item_type, get_turf(input_pad), 3, FALSE)
	var/list/params = list("id" = "[request.type]", "payment" = "cash")
	terminal.ui_act("accept", params, ui)
	TEST_ASSERT(terminal.ui_data(seller)["receipt"]["success"], "A visitor could not sell the shared delivery.")
	var/obj/item/holochip/proceeds = seller.get_active_held_item()
	TEST_ASSERT(istype(proceeds) && proceeds.credits == 3 * request.unit_reward, "The seller did not receive exact proceeds in hand.")
	terminal.ui_act("accept", params, ui)
	TEST_ASSERT(!terminal.ui_data(seller)["receipt"]["success"], "An empty pad paid twice.")
	TEST_ASSERT_EQUAL(request.delivered, 3, "The cash delivery did not advance the shared quota.")
	var/datum/supply_pack/pack = SSshuttle.supply_packs[/datum/supply_pack/engineering/conveyor]
	var/list/purchase = list("id" = "[pack.id]", "payment" = "cash")
	terminal.ui_act("buy", purchase, ui)
	TEST_ASSERT(!terminal.ui_data(seller)["receipt"]["success"], "An underfunded holochip paid for a crate.")
	TEST_ASSERT_EQUAL(proceeds.credits, 3 * request.unit_reward, "The denied purchase debited the holochip.")
	var/obj/item/holochip/top_up = allocate(/obj/item/holochip, get_turf(seller), pack.get_cost() - proceeds.credits)
	proceeds.item_interaction(seller, top_up)
	terminal.ui_act("buy", purchase, ui)
	TEST_ASSERT(terminal.ui_data(seller)["receipt"]["success"] && QDELETED(proceeds), "The exact holochip payment did not issue the crate and consume the chip.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, balance, "Private trading changed cargo's balance.")

/** A stale or altered quote cannot consume a cube, and a confirmed sale pays the existing profit share once. */
/datum/unit_test/trade_hub/reward_market_bounty/Run()
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	var/mob/living/carbon/human/consistent/seller = allocate(/mob/living/carbon/human/consistent, get_turf(input_pad))
	var/datum/tgui/ui = create_session(seller, terminal)
	var/datum/bank_account/holder = allocate(/datum/bank_account, "Bounty holder", null, 1, FALSE)
	var/obj/item/bounty_cube/cube = allocate(/obj/item/bounty_cube, get_turf(input_pad))
	cube.bounty_value = 1000
	cube.AddComponent(/datum/component/pricetag, list(holder), BOUNTY_CUT_STANDARD, FALSE)

	var/list/market = terminal.ui_data(seller)["reward_market"]
	var/list/quotes = market?["quotes"]
	TEST_ASSERT_EQUAL(length(quotes), 2, "Expected independent rates for the two rewards.")
	var/list/quote = quotes[1]
	TEST_ASSERT_EQUAL(quote["id"], "bounty_cube", "Expected a bounty cube quote.")
	TEST_ASSERT(quote["rate"] >= 50 && quote["rate"] <= 150, "Bounty rate must be within 50–150%.")
	var/gross = 12 * quote["rate"]
	TEST_ASSERT_EQUAL(quote["gross"], gross, "The quote lost the base bounty or its active speed bonus.")
	var/list/params = list("id" = "bounty_cube", "payment" = "cash", "cycle" = market["cycle"] - 1, "count" = 1, "gross" = gross)
	terminal.ui_act("sell_reward", params, ui)
	TEST_ASSERT(!QDELETED(cube) && !terminal.ui_data(seller)["receipt"]["success"], "A stale cycle consumed a cube.")
	params["cycle"] = market["cycle"]
	params["gross"] = gross + 1
	terminal.ui_act("sell_reward", params, ui)
	TEST_ASSERT(!QDELETED(cube) && !terminal.ui_data(seller)["receipt"]["success"], "An altered price consumed a cube.")

	var/holder_balance = holder.account_balance
	var/cargo_balance = cargo_account.account_balance
	params["gross"] = gross
	terminal.ui_act("sell_reward", params, ui)
	TEST_ASSERT(QDELETED(cube) && terminal.ui_data(seller)["receipt"]["success"], "A valid cube was not sold.")
	var/cut = round(gross * BOUNTY_CUT_STANDARD)
	TEST_ASSERT_EQUAL(holder.account_balance, holder_balance + cut, "The holder did not receive their share of the scaled price.")
	var/obj/item/holochip/proceeds = seller.get_active_held_item()
	TEST_ASSERT(istype(proceeds) && proceeds.credits == gross - cut, "The seller did not receive the remaining credits.")
	terminal.ui_act("sell_reward", params, ui)
	TEST_ASSERT(!terminal.ui_data(seller)["receipt"]["success"], "The same cube paid twice.")
	TEST_ASSERT_EQUAL(holder.account_balance, holder_balance + cut, "The repeat sale paid a duplicate holder share.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, cargo_balance, "A cash sale changed cargo's balance.")

/** Sell a genuine closed cache with its loot, while rejecting a reopened or synthetic cache. */
/datum/unit_test/trade_hub/reward_market_cache/Run()
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	var/mob/living/carbon/human/consistent/seller = allocate(/mob/living/carbon/human/consistent, get_turf(input_pad))
	var/datum/tgui/ui = create_session(seller, terminal)
	var/obj/item/card/id/advanced/id = allocate(/obj/item/card/id/advanced)
	id.set_access(list(ACCESS_CARGO), FORCE_ADD_ALL)
	TEST_ASSERT(seller.put_in_active_hand(id), "Could not present cargo credentials.")

	var/datum/lazy_template/virtual_domain/ash_drake/domain = GLOB.lazy_templates["ash_drake"]
	TEST_ASSERT(istype(domain), "Expected the registered Ash Drake domain.")
	var/turf/pad_tile = get_turf(input_pad)
	var/obj/structure/closet/crate/secure/bitrunning/decrypted/cache = allocate(/obj/structure/closet/crate/secure/bitrunning/decrypted, pad_tile, domain)
	var/obj/structure/closet/crate/secure/bitrunning/decrypted/opened_cache = allocate(/obj/structure/closet/crate/secure/bitrunning/decrypted, get_turf(output_pad), domain)
	TEST_ASSERT(opened_cache.open(seller, force = TRUE), "Could not open the fixture cache.")
	TEST_ASSERT(opened_cache.close(seller), "Could not reclose the fixture cache.")
	opened_cache.forceMove(pad_tile)
	var/obj/structure/closet/crate/secure/bitrunning/decrypted/empty = allocate(/obj/structure/closet/crate/secure/bitrunning/decrypted, pad_tile)
	var/obj/item/stack/ore/iron/loot = locate() in cache
	TEST_ASSERT_NOTNULL(loot, "The genuine cache must have exportable loot.")

	var/list/market = terminal.ui_data(seller)["reward_market"]
	var/list/quotes = market?["quotes"]
	TEST_ASSERT_EQUAL(length(quotes), 2, "Expected reward market quotes.")
	var/list/quote = quotes[2]
	TEST_ASSERT_EQUAL(quote["id"], "decrypted_cache", "Expected a decrypted cache quote.")
	TEST_ASSERT_EQUAL(quote["count"], 1, "A reopened or synthetic cache was quoted.")
	var/datum/export_report/base_report = export_item_and_contents(cache, apply_elastic = FALSE, dry_run = TRUE)
	var/base_price = 0
	for(var/datum/export/export as anything in base_report.total_value)
		base_price += base_report.total_value[export]
	qdel(base_report)
	TEST_ASSERT(base_price > CARGO_CRATE_VALUE, "Expected the station export estimate to include the contents.")
	var/gross = ROUND_UP(base_price * quote["rate"] / 100)
	TEST_ASSERT_EQUAL(quote["gross"], gross, "Cache quote differs from the ordinary export value scaled by the local rate.")
	var/cargo_balance = cargo_account.account_balance
	terminal.ui_act("sell_reward", list("id" = "decrypted_cache", "payment" = "cargo", "cycle" = market["cycle"], "count" = 1, "gross" = gross), ui)
	TEST_ASSERT(QDELETED(cache) && QDELETED(loot), "The handover must consume the original cache and its contents.")
	TEST_ASSERT(!QDELETED(opened_cache) && !QDELETED(empty), "The sale consumed an ineligible cache.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, cargo_balance + gross, "Cargo did not receive the exact quoted price.")
