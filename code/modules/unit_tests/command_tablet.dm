/datum/unit_test/command_tablet_assignments/Run()
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	var/mob/living/carbon/human/consistent/operator_body = allocate(/mob/living/carbon/human/consistent)
	var/datum/mind/operator_mind = allocate(/datum/mind)
	operator_mind.current = operator_body
	operator_mind.assigned_role = SSjob.get_job_type(/datum/job/assistant)
	operator_body.mind = operator_mind
	GLOB.manifest.inject(operator_body)
	var/datum/record/crew/operator = service.find_member(operator_mind)
	TEST_ASSERT_NOTNULL(operator, "The appointee must have a manifest record.")
	allocated += operator
	var/datum/record/locked/operator_identity = locate(operator.lock_ref) in GLOB.manifest.locked
	allocated += operator_identity
	var/datum/record/crew/replacement = allocate(/datum/record/crew)
	var/datum/record/crew/adjutant = allocate(/datum/record/crew)
	var/datum/record/crew/captain = allocate(/datum/record/crew)
	service.captain_record = WEAKREF(captain)

	TEST_ASSERT(!service.set_assignment(operator, ACCOUNT_ENG, operator), "An unassigned crew member must not grant access.")
	TEST_ASSERT(service.set_assignment(captain, ACCOUNT_ENG, operator), "The captain must be able to appoint a manager.")
	TEST_ASSERT(service.can_spend(service.get_role(operator), ACCOUNT_ENG), "The appointment must grant the engineering budget even without a credential trim.")
	TEST_ASSERT(!length(operator_body.get_all_contents_type(/obj/item/command_tablet)), "An appointment must not put a tablet in the appointee's inventory.")
	TEST_ASSERT_NULL(locate(/obj/item/command_tablet) in get_turf(operator_body), "An appointment must not spawn a tablet at the appointee's feet.")
	TEST_ASSERT(!service.can_spend(service.get_role(operator), ACCOUNT_MED), "An appointment must not grant a second department's budget.")
	TEST_ASSERT(service.set_assignment(captain, "adjunct", adjutant), "The captain must be able to appoint an adjutant.")
	TEST_ASSERT(!service.can_spend(service.get_role(adjutant), ACCOUNT_ENG), "Adjutants must remain read-only.")
	TEST_ASSERT(service.set_assignment(captain, ACCOUNT_ENG, replacement), "A vacant or occupied manager slot may be reassigned.")
	TEST_ASSERT_NULL(service.get_role(operator), "Replacing a manager must revoke the old permission.")
	TEST_ASSERT(service.can_spend(service.get_role(replacement), ACCOUNT_ENG), "The replacement must gain the budget.")
	TEST_ASSERT(service.set_assignment(captain, "adjunct", adjutant, revoke = TRUE), "The captain must be able to remove an adjutant.")
	TEST_ASSERT_NULL(service.get_role(adjutant), "A revoked adjutant must lose command access.")

/// A latejoining head can fill a vacancy in the tablet roster without displacing an appointee.
/datum/unit_test/command_tablet_latejoin_head
	var/list/original_overmap
	var/datum/command_tablet_service/original_service

/datum/unit_test/command_tablet_latejoin_head/Destroy()
	if(original_service)
		GLOB.command_tablets = original_service
		SSmapping.current_map.overmap = original_overmap
	return ..()

/datum/unit_test/command_tablet_latejoin_head/Run()
	original_overmap = SSmapping.current_map.overmap
	original_service = GLOB.command_tablets
	SSmapping.current_map.overmap = list("station_id" = "command-tablet-test")
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	GLOB.command_tablets = service
	var/datum/record/crew/captain = allocate(/datum/record/crew)
	var/datum/record/crew/appointee = allocate(/datum/record/crew)
	service.captain_record = WEAKREF(captain)
	TEST_ASSERT(service.set_assignment(captain, ACCOUNT_MED, appointee), "The captain must appoint a medical manager before latejoin.")

	var/datum/record/crew/medical_head = inject_latejoin_head(/datum/job/chief_medical_officer)
	TEST_ASSERT_NOTNULL(medical_head, "The latejoining chief medical officer must join the manifest.")
	TEST_ASSERT_NULL(service.get_role(medical_head), "The latejoining chief medical officer must wait for reassignment.")
	TEST_ASSERT_EQUAL(service.get_role(appointee), ACCOUNT_MED, "The captain's appointee must retain medical access.")

	var/datum/record/crew/engineering_head = inject_latejoin_head(/datum/job/chief_engineer)
	TEST_ASSERT_NOTNULL(engineering_head, "The latejoining chief engineer must join the manifest.")
	TEST_ASSERT_EQUAL(service.get_role(engineering_head), ACCOUNT_ENG, "The latejoining chief engineer must get access to the vacant engineering role.")

/datum/unit_test/command_tablet_latejoin_head/proc/inject_latejoin_head(job_type)
	var/mob/living/carbon/human/consistent/head = allocate(/mob/living/carbon/human/consistent)
	var/datum/mind/mind = allocate(/datum/mind)
	mind.current = head
	head.mind = mind
	mind.assigned_role = SSjob.get_job_type(job_type)
	mind.late_joiner = TRUE
	GLOB.manifest.inject(head, initial_join = TRUE)
	var/datum/record/crew/member = GLOB.command_tablets.find_member(mind)
	if(member)
		allocated += member
		var/datum/record/locked/identity = locate(member.lock_ref) in GLOB.manifest.locked
		allocated += identity
	return member

/// Track addressed notices separately from chat deliveries to a test mob without a client.
/datum/command_tablet_service/notification_test
	var/list/notices = list()
	var/list/deliveries = list()

/datum/command_tablet_service/notification_test/notify_member(datum/record/crew/record, message, tablet_alert = FALSE, program_name)
	notices += list(list("recipient" = REF(record), "message" = message, "program" = program_name))
	return ..()

/datum/command_tablet_service/notification_test/show_notification(mob/living/current, obj/item/device, sender, message)
	deliveries += list(REF(device))
	return ..()

/// A retry must not consume the next box, even when another technician collects it.
/datum/unit_test/trade_hub/command_tablet_purchase_replay
	var/list/original_overmap
	var/datum/command_tablet_service/original_service
	var/datum/record/crew/operator_record
	var/datum/record/locked/operator_identity
	var/datum/record/crew/worker_record
	var/datum/record/locked/worker_identity

/datum/unit_test/trade_hub/command_tablet_purchase_replay/Run()
	original_overmap = SSmapping.current_map.overmap
	SSmapping.current_map.overmap = list("station_id" = "command-tablet-test")
	original_service = GLOB.command_tablets
	var/datum/command_tablet_service/notification_test/service = allocate(/datum/command_tablet_service/notification_test)
	GLOB.command_tablets = service

	var/mob/living/carbon/human/consistent/operator = allocate(/mob/living/carbon/human/consistent)
	var/datum/mind/mind = allocate(/datum/mind)
	mind.current = operator
	operator.mind = mind
	var/datum/job/quartermaster/job = SSjob.get_job_type(/datum/job/quartermaster)
	mind.assigned_role = job
	var/datum/bank_account/personal = allocate(/datum/bank_account, operator.real_name, job)
	operator.account_id = personal.account_id
	var/obj/item/card/id/advanced/card = allocate(/obj/item/card/id/advanced)
	card.registered_name = operator.real_name
	card.set_account(personal)
	operator.put_in_active_hand(card)
	GLOB.manifest.inject(operator, initial_join = TRUE)
	operator_record = service.find_member(mind)
	TEST_ASSERT_NOTNULL(operator_record, "The operator must have a real crew record.")
	operator_identity = locate(operator_record.lock_ref) in GLOB.manifest.locked
	service.assignments[REF(operator_record)] = ACCOUNT_CAR

	var/obj/machinery/computer/trade_hub/terminal = create_terminal(core)
	operator.forceMove(get_turf(terminal))
	var/mob/living/carbon/human/consistent/worker = allocate(/mob/living/carbon/human/consistent, get_turf(terminal))
	worker.real_name = "Cargo Worker"
	var/datum/mind/worker_mind = allocate(/datum/mind)
	worker_mind.current = worker
	worker.mind = worker_mind
	var/datum/job/worker_job = SSjob.get_job_type(/datum/job/cargo_technician)
	worker_mind.assigned_role = worker_job
	var/datum/bank_account/worker_account = allocate(/datum/bank_account, worker.real_name, worker_job)
	worker.account_id = worker_account.account_id
	var/obj/item/card/id/advanced/worker_card = allocate(/obj/item/card/id/advanced)
	worker_card.registered_name = worker.real_name
	worker_card.set_account(worker_account)
	worker.put_in_active_hand(worker_card)
	GLOB.manifest.inject(worker, initial_join = TRUE)
	worker_record = service.find_member(worker_mind)
	TEST_ASSERT_NOTNULL(worker_record, "The worker must have a real crew record.")
	worker_identity = locate(worker_record.lock_ref) in GLOB.manifest.locked
	var/pack_type = /datum/supply_pack/engineering/tools
	var/datum/supply_pack/pack = SSshuttle.trade_hub_supply_packs[pack_type]
	TEST_ASSERT_NOTNULL(pack, "The test pack must belong to the live catalogue.")
	var/price = core.purchase_price(pack.get_cost(), core.get_reputation(operator)) + 25
	var/initial_cargo = cargo_account.account_balance
	core.stock[pack_type] = 3
	var/public_type = /datum/supply_pack/misc/artsupply
	var/datum/supply_pack/public_pack = SSshuttle.trade_hub_supply_packs[public_type]
	core.stock[public_type] = 3
	var/hub_price = core.purchase_price(public_pack.get_cost(), core.get_reputation(operator))
	var/limit = price * 3 + hub_price
	var/datum/bank_account/department/engineering = SSeconomy.get_dep_account(ACCOUNT_ENG)
	engineering.account_balance = limit
	var/datum/record/crew/head = allocate(/datum/record/crew)
	service.assignments[REF(head)] = ACCOUNT_ENG
	var/list/reply = list()
	var/list/tools_request = list("title" = "Workshop supplies", "count" = 4, "destination" = "Engineering", "autoApproveLimit" = limit)
	TEST_ASSERT_NULL(service.create_order(head, ACCOUNT_ENG, tools_request, reply), "The budget owner may preauthorize the cost of the whole request.")
	var/datum/command_tablet_order/order = service.orders[reply["orderId"]]
	var/list/tools_item = list("pack" = "[pack_type]", "count" = 3, "unitPrice" = price)
	var/list/art_item = list("pack" = "[public_type]", "count" = 1, "unitPrice" = hub_price)
	var/list/tools_quote = list("id" = order.id, "hub" = REF(core), "items" = list(tools_item, art_item), "minutes" = 10, "offerRevision" = 0)
	TEST_ASSERT_NULL(service.act_order("propose_order", operator_record, ACCOUNT_CAR, tools_quote, operator), "Cargo may offer two products at the exact limit.")
	TEST_ASSERT_EQUAL(engineering.reserved_credits, limit, "All four boxes must be covered by the same automatic reserve.")
	var/list/offers = terminal.ui_data(operator)["department_orders"]
	TEST_ASSERT_EQUAL(length(offers), 2, "The terminal must list both products for the same order.")
	TEST_ASSERT(!core.buy("[public_type]", operator, list(), terminal, order_id = order.id, order_token = offers[1]["token"]), "A token for tools cannot issue another product.")
	TEST_ASSERT(core.buy("[public_type]", operator, list(), terminal, order_id = order.id, order_token = offers[2]["token"]), "The second product can be purchased first.")
	TEST_ASSERT_EQUAL(engineering.reserved_credits, price * 3, "Only the tools must remain reserved.")
	var/obj/structure/closet/crate/shipment = locate() in get_turf(output_pad)
	qdel(shipment)
	var/confirmation = order.purchase_token(pack_type)
	TEST_ASSERT(core.buy("[pack_type]", operator, list(), terminal, order_id = order.id, order_token = confirmation), "The authorized request must issue the first box.")
	shipment = locate() in get_turf(output_pad)
	TEST_ASSERT_NOTNULL(shipment, "The charge must produce a crate.")
	qdel(shipment)
	TEST_ASSERT(!core.buy("[pack_type]", operator, list(), terminal, order_id = order.id, order_token = confirmation), "A replay must not issue a second crate.")
	TEST_ASSERT_EQUAL(engineering.total_balance(), price * 2, "A replay must leave the remaining reserved funds untouched.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, initial_cargo + 25, "Cargo receives only the markup for the issued crate, once.")
	TEST_ASSERT_EQUAL(core.stock[pack_type], 2, "A replay must leave the remaining stock untouched.")
	confirmation = order.purchase_token(pack_type)
	TEST_ASSERT_EQUAL(length(terminal.ui_data(worker)["department_orders"]), 1, "A cargo technician must see the purchase without an assignment.")
	TEST_ASSERT_NULL(service.authenticated_role(worker), "The pickup must not grant a tablet role.")
	worker_card.registered_name = operator.real_name
	TEST_ASSERT(!core.buy("[pack_type]", worker, list(), terminal, order_id = order.id, order_token = confirmation), "A cargo technician must present their own credentials.")
	worker_card.registered_name = worker.real_name
	service.assignments -= REF(operator_record)
	TEST_ASSERT(!length(command_tablet_purchase_data(operator, core)), "A former manager who is not a cargo technician must not see the purchase.")
	TEST_ASSERT(!core.buy("[pack_type]", operator, list(), terminal, order_id = order.id, order_token = confirmation), "Losing cargo authority must invalidate a previously visible purchase.")
	service.assignments[REF(operator_record)] = ACCOUNT_CAR
	TEST_ASSERT_EQUAL(engineering.reserved_credits, price * 2, "Rejected pickups must leave the reserve untouched.")
	TEST_ASSERT(core.buy("[pack_type]", worker, list(), terminal, order_id = order.id, order_token = confirmation), "Any cargo technician may collect the next crate against the same reserve.")
	shipment = locate() in get_turf(output_pad)
	qdel(shipment)
	TEST_ASSERT(!core.buy("[pack_type]", operator, list(), terminal, order_id = order.id, order_token = confirmation), "Another collector cannot reuse the technician's purchase token.")
	TEST_ASSERT(core.buy("[pack_type]", worker, list(), terminal, order_id = order.id, order_token = order.purchase_token(pack_type)), "The technician may collect the last crate with a fresh token.")
	TEST_ASSERT_EQUAL(engineering.account_balance, 0, "Successful issuances must be charged exactly once.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, initial_cargo + 75, "Each shipment must settle its own markup.")
	TEST_ASSERT_EQUAL(length(order.pickups), 3, "Different products and different collectors require distinct pickup batches.")
	var/list/art_pickup = order.pickups[order.pickups[1]]
	var/list/manager_pickup = order.pickups[order.pickups[2]]
	var/list/pickup = order.pickups[order.pickups[3]]
	TEST_ASSERT_EQUAL(manager_pickup["collector"], operator.real_name, "The manager's tools must retain their collector.")
	TEST_ASSERT_EQUAL(pickup["collector"], worker.real_name, "The technician's tools must retain their collector.")
	TEST_ASSERT_EQUAL(pickup["remaining"], 2, "Both crates collected by the technician belong to one batch.")
	TEST_ASSERT_EQUAL(pickup["hub"], core.name, "The pickup must point to the hub that issued the crates.")
	var/list/dispatch = list("id" = order.id, "count" = 1, "pickup" = pickup["id"], "expectedRevision" = pickup["revision"])
	TEST_ASSERT_NOTNULL(service.act_order("dispatch_order", worker_record, null, dispatch, worker), "Pickup authority alone cannot mark a delivery.")
	TEST_ASSERT_NULL(service.act_order("dispatch_order", operator_record, ACCOUNT_CAR, dispatch, operator), "Cargo can record delivery from the issued batch.")
	TEST_ASSERT_NOTNULL(service.act_order("dispatch_order", operator_record, ACCOUNT_CAR, dispatch, operator), "Replaying the delivery must not remove another crate from the pickup list.")
	TEST_ASSERT_EQUAL(pickup["remaining"], 1, "The unshipped crate remains listed at the pickup hub.")
	TEST_ASSERT_EQUAL(art_pickup["remaining"], 1, "Shipping tools must not touch the art supplies.")
	var/list/art_dispatch = list("id" = order.id, "count" = 1, "pickup" = art_pickup["id"], "expectedRevision" = art_pickup["revision"])
	TEST_ASSERT_NULL(service.act_order("dispatch_order", operator_record, ACCOUNT_CAR, art_dispatch, operator), "The other product can be delivered separately.")
	var/list/manager_dispatch = list("id" = order.id, "count" = 1, "pickup" = manager_pickup["id"], "expectedRevision" = manager_pickup["revision"])
	TEST_ASSERT_NULL(service.act_order("dispatch_order", operator_record, ACCOUNT_CAR, manager_dispatch, operator), "The manager's tools can be delivered separately.")
	dispatch["expectedRevision"] = pickup["revision"]
	TEST_ASSERT_NULL(service.act_order("dispatch_order", operator_record, ACCOUNT_CAR, dispatch, operator), "Cargo can deliver the last crate with fresh batch data.")
	TEST_ASSERT(!length(order.pickups) && order.status == "ready", "A fully delivered batch must be removed from pickup and ready for handover.")
	var/list/delivered = find_row(service.order_data(head, ACCOUNT_ENG), order.id)
	var/list/collectors = delivered["collectors"]
	TEST_ASSERT_EQUAL(length(collectors), 2, "The requesting department must still see both collectors after delivery.")
	TEST_ASSERT(collectors[1]["name"] == operator.real_name && collectors[1]["count"] == 2, "The manager collected two different products.")
	TEST_ASSERT(collectors[2]["name"] == worker.real_name && collectors[2]["count"] == 2, "Rejected and replayed actions must not inflate the technician's count.")

	shipment = locate() in get_turf(output_pad)
	qdel(shipment)
	var/list/public_row = find_row(service.catalog_data(core, operator), "[public_type]")
	TEST_ASSERT_EQUAL(public_row?["price"], hub_price, "The quote picker must receive the terminal's price.")
	var/datum/computer_file/program/command_tasks/orders/program = allocate(/datum/computer_file/program/command_tasks/orders)
	program.ui_data(worker)
	var/datum/command_tablet_session/pda = program.session
	TEST_ASSERT_NULL(pda.login(worker, null), "The buyer needs their own PDA session.")
	var/datum/computer_file/program/command_tasks/tasks_app = allocate(/datum/computer_file/program/command_tasks)
	tasks_app.ui_data(worker)
	TEST_ASSERT_NULL(tasks_app.session.login(worker, null), "The same employee can sign in to the task app.")
	TEST_ASSERT_NULL(service.create_task(operator_record, ACCOUNT_CAR, list("title" = "Collect supplies", "target" = REF(worker_record))), "The technician needs an actionable assignment.")
	var/list/task_data = tasks_app.ui_data(worker)
	TEST_ASSERT(task_data["viewPage"] == "tasks" && length(task_data["tasks"]) == 1, "The task app must open the technician's assignment list.")
	var/list/order_data = program.ui_data(worker)
	TEST_ASSERT(order_data["viewPage"] == "orders" && !length(order_data["tasks"]), "The orders app must not include assignments.")
	var/list/report = list("id" = task_data["tasks"][1]["id"], "status" = "working")
	var/datum/command_tablet_task/task = service.tasks[report["id"]]
	pda.act("update_task", report, worker, null)
	TEST_ASSERT_EQUAL(task.status, "new", "The orders app must reject updates to valid assignments.")
	tasks_app.session.act("update_task", report, worker, null)
	TEST_ASSERT_EQUAL(task.status, "working", "The task app must accept the same progress report.")
	// Use both ends of the reputation scale so map hubs cannot change the expected range.
	core.nt_reputation = 0
	core.stock[pack_type] = 2
	core.stock[public_type] = 1
	hub_price = core.purchase_price(public_pack.get_cost(), core.nt_reputation)
	var/obj/machinery/trade_hub_core/alternate = allocate(/obj/machinery/trade_hub_core/industrial/trade_hub_test)
	alternate.hub_id = "other_[REF(src)]"
	alternate.name = "Alternate supplier"
	alternate.nt_reputation = 100
	alternate.catalogue_initialized = TRUE
	alternate.power_change()
	alternate.stock[public_type] = 2
	TEST_ASSERT(pda.act("load_order_catalog", list("account" = "personal"), worker, null), "Employees may open the personal catalogue without choosing a hub.")
	var/list/catalog = program.ui_static_data(worker)
	var/list/selection = find_row(catalog["catalog"], public_type)
	TEST_ASSERT_EQUAL(catalog["catalogAccount"], "personal", "The PDA must receive the catalogue for the selected account.")
	TEST_ASSERT_NULL(find_row(catalog["catalog"], pack_type), "The personal catalogue must exclude ID-restricted goods before reaching the PDA.")
	TEST_ASSERT_EQUAL(selection?["price"], alternate.purchase_price(public_pack.get_cost(), alternate.nt_reputation), "The PDA must show the lowest available price.")
	TEST_ASSERT_EQUAL(selection["maxPrice"], hub_price, "The PDA must also show the highest price of the same product.")
	TEST_ASSERT(length(selection["group"]) && length(selection["contents"]), "The PDA must include the product category and the contents of the crate.")
	worker_account.account_balance = hub_price * 2
	var/list/restricted = find_row(service.request_catalog(), pack_type)
	var/list/line = list("pack" = "[pack_type]", "count" = 2, "minPrice" = restricted["price"], "maxPrice" = restricted["maxPrice"])
	var/list/request = list("department" = "personal", "destination" = "Cargo", "catalog" = TRUE, "items" = list(line))
	TEST_ASSERT_NOTNULL(service.create_order(worker_record, null, request), "A personal request cannot select an ID-restricted pack.")
	line["pack"] = "[public_type]"
	line["minPrice"] = selection["price"]
	line["maxPrice"] = selection["maxPrice"] - 1
	TEST_ASSERT_NOTNULL(service.create_order(worker_record, null, request), "An altered catalogue range cannot authorize a purchase.")
	line["maxPrice"] = selection["maxPrice"]
	var/orders_before = length(service.orders)
	tasks_app.session.act("create_order", request, worker, null)
	TEST_ASSERT_EQUAL(length(service.orders), orders_before, "The task app must reject a valid order submission.")
	TEST_ASSERT(pda.act("create_order", request, worker, null), "An employee may submit a public pack from their personal account.")
	var/datum/command_tablet_order/personal_order = service.orders[pda.order_reply["orderId"]]
	TEST_ASSERT_NOTNULL(personal_order, "The personal request must reach Cargo.")
	TEST_ASSERT(!length(tasks_app.ui_data(worker)["orders"]), "The task app must not return the employee's personal orders.")
	TEST_ASSERT_NULL(personal_order.hub_ref, "The requester must not choose a hub for Cargo.")
	var/quoted = hub_price + 35
	var/list/product = list("pack" = "[public_type]", "count" = 2, "unitPrice" = quoted)
	var/list/quote = list("id" = personal_order.id, "hub" = REF(core), "items" = list(product), "minutes" = 10, "offerRevision" = 0)
	TEST_ASSERT_NOTNULL(service.act_order("propose_order", operator_record, ACCOUNT_CAR, quote, operator), "Cargo cannot replace a catalogue price with a manual quote.")
	var/list/source = list("id" = personal_order.id, "hub" = REF(core), "unitPrice" = hub_price, "offerRevision" = 0)
	var/list/approval = list("id" = personal_order.id, "selections" = list(source))
	pda.act("approve_hub_order", approval, worker, null)
	TEST_ASSERT_EQUAL(worker_account.reserved_credits, 0, "A technician cannot approve their own purchase through the PDA.")
	TEST_ASSERT(!length(command_tablet_purchase_data(worker, core)), "The terminal must wait for Cargo approval.")
	service.captain_record = WEAKREF(operator_record)
	var/captain_role = service.get_role(operator_record)
	var/list/pending = find_row(service.order_data(operator_record, captain_role), personal_order.id)
	TEST_ASSERT(find_row(pending["hubOptions"], REF(alternate)) && find_row(pending["hubOptions"], REF(core)), "Cargo must see both eligible sources for this product.")
	TEST_ASSERT_NULL(find_row(service.order_data(worker_record, null), personal_order.id)?["hubOptions"], "The PDA requester must not choose the source.")
	source["unitPrice"] = selection["price"]
	TEST_ASSERT_NOTNULL(service.act_order("approve_hub_order", operator_record, captain_role, approval, operator), "A price from another eligible hub must be refused.")
	source["unitPrice"] = hub_price
	personal_order.max_price = hub_price - 1
	TEST_ASSERT_NOTNULL(service.act_order("approve_hub_order", operator_record, captain_role, approval, operator), "Even the correct hub price cannot exceed the authorized range.")
	personal_order.max_price = hub_price
	service.notices.Cut()
	TEST_ASSERT(worker_account.adjust_money(-worker_account.account_balance), "The buyer can spend money before approval.")
	TEST_ASSERT_NOTNULL(service.act_order("approve_hub_order", operator_record, captain_role, approval, operator), "An empty account must block approval.")
	TEST_ASSERT(personal_order.status == "submitted" && !personal_order.hub_ref && !worker_account.reserved_credits, "A failed hold must leave the request pending and unassigned.")
	TEST_ASSERT(!length(command_tablet_purchase_data(worker, core)), "The hub cannot issue an unfunded purchase.")
	TEST_ASSERT_EQUAL(length(service.notices), 1, "The buyer must be notified once.")
	TEST_ASSERT_EQUAL(service.notices[1]["recipient"], REF(worker_record), "The notice must reach the account owner.")
	TEST_ASSERT_EQUAL(service.notices[1]["program"], "command_orders", "Order notices must use the dedicated PDA program.")
	TEST_ASSERT(findtext(service.notices[1]["message"], "№[personal_order.id]"), "The notice must identify the pending request.")
	TEST_ASSERT_NOTNULL(service.act_order("approve_hub_order", operator_record, captain_role, approval, operator), "Retrying immediately must still check the balance.")
	TEST_ASSERT_EQUAL(length(service.notices), 1, "Repeated approval attempts must not spam the buyer.")
	TEST_ASSERT(worker_account.adjust_money(hub_price * 2), "The same account can be replenished while the order is pending.")
	TEST_ASSERT_NULL(service.act_order("approve_hub_order", operator_record, captain_role, approval, operator), "The captain can approve the requested catalogue goods on behalf of Cargo.")
	TEST_ASSERT_EQUAL(worker_account.reserved_credits, hub_price * 2, "Approval must reserve the price of Cargo's selected hub within the displayed range.")
	TEST_ASSERT(!worker_account.adjust_money(-1), "Other payments cannot spend credits held for an order.")
	var/list/terminal_order = find_row(terminal.ui_data(worker)["department_orders"], personal_order.id)
	TEST_ASSERT_EQUAL(terminal_order?["agreed_price"], hub_price, "An unassigned technician must see the catalogue price at the hub.")
	TEST_ASSERT(!length(command_tablet_purchase_data(worker, alternate)), "The other stocked hub must not advertise this purchase.")
	TEST_ASSERT_NULL(command_tablet_get_purchase(worker, alternate, public_type, personal_order.id, terminal_order["token"]), "A valid token must not authorize the same product at a different hub.")
	var/cargo_before = cargo_account.account_balance
	var/datum/tgui/ui = create_session(worker, terminal)
	var/list/purchase = list("id" = "[public_type]", "payment" = "department", "order_id" = personal_order.id, "order_token" = terminal_order["token"])
	terminal.ui_act("buy", purchase, ui)
	TEST_ASSERT(terminal.ui_data(worker)["receipt"]["success"], "A technician must be able to collect an approved personal order at the terminal.")
	shipment = locate() in get_turf(output_pad)
	TEST_ASSERT_NOTNULL(shipment, "The personal purchase must reach the output pad.")
	qdel(shipment)
	terminal.ui_act("buy", purchase, ui)
	TEST_ASSERT(!terminal.ui_data(worker)["receipt"]["success"], "A duplicate issuance must not charge the owner's card twice.")
	TEST_ASSERT_EQUAL(worker_account.total_balance(), hub_price, "The buyer pays the hub price for one crate.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, cargo_before, "Direct orders carry no markup.")
	var/list/partial = find_row(service.order_data(operator_record, captain_role), personal_order.id)
	TEST_ASSERT(!partial["canApproveHub"] && find_row(partial["hubOptions"], REF(alternate)), "Cargo must be able to redirect a partial purchase without approving it twice.")
	var/list/change = list("id" = personal_order.id, "hub" = REF(alternate), "unitPrice" = selection["price"], "offerRevision" = partial["offerRevision"], "remaining" = 2)
	TEST_ASSERT_NOTNULL(service.act_order("change_order_hub", operator_record, captain_role, change), "A selection made before the first pickup is stale.")
	change["remaining"] = 1
	TEST_ASSERT_NOTNULL(service.act_order("change_order_hub", worker_record, null, change), "The buyer cannot redirect a purchase through the PDA.")
	var/expiry = personal_order.expires
	var/old_token = personal_order.purchase_token(public_type)
	TEST_ASSERT_NULL(service.act_order("change_order_hub", operator_record, captain_role, change), "Cargo can switch the remaining crate to a stocked hub before expiry.")
	TEST_ASSERT_EQUAL(worker_account.reserved_credits, selection["price"], "Only the new price of the remaining crate stays reserved.")
	TEST_ASSERT_EQUAL(personal_order.expires, expiry, "A new source must not extend the agreed hold.")
	var/list/redirected = find_row(command_tablet_purchase_data(worker, alternate), personal_order.id)
	TEST_ASSERT(!length(command_tablet_purchase_data(worker, core)) && redirected?["remaining"] == 1, "Only the new hub can issue the outstanding crate.")
	TEST_ASSERT_EQUAL(personal_order.pickups[personal_order.pickups[1]]["hub"], core.name, "Changing the source must preserve the original pickup.")
	core.stock[public_type] = 1
	change["hub"] = REF(core)
	change["unitPrice"] = hub_price
	TEST_ASSERT_NOTNULL(service.act_order("change_order_hub", operator_record, captain_role, change), "An older offer revision cannot redirect the order.")
	change["offerRevision"] = personal_order.offer_revision
	TEST_ASSERT(worker_account.adjust_money(-1), "The cheaper hub must release the price difference.")
	TEST_ASSERT_NOTNULL(service.act_order("change_order_hub", operator_record, captain_role, change), "An unfunded price increase must fail.")
	TEST_ASSERT(personal_order.hub_ref.resolve() == alternate && worker_account.reserved_credits == selection["price"], "A failed change must preserve the previous source and reserve.")
	TEST_ASSERT(worker_account.adjust_money(1), "Restore the buyer's funds for the higher price.")
	TEST_ASSERT_NULL(service.act_order("change_order_hub", operator_record, captain_role, change), "Only the price difference must be available to return to the original hub.")
	TEST_ASSERT_NULL(command_tablet_get_purchase(worker, core, public_type, personal_order.id, old_token), "Returning to the first hub must not revive its old terminal token.")
	deltimer(personal_order.expiry_timer)
	personal_order.expire()
	TEST_ASSERT_NOTNULL(service.act_order("approve_hub_order", operator_record, captain_role, approval, operator), "An expired selection cannot be replayed.")
	source["offerRevision"] = personal_order.offer_revision
	source["hub"] = REF(alternate)
	source["unitPrice"] = selection["price"]
	TEST_ASSERT_NULL(service.act_order("approve_hub_order", operator_record, captain_role, approval, operator), "Cargo may redirect the remaining crate after expiry.")
	TEST_ASSERT_EQUAL(worker_account.reserved_credits, selection["price"], "Only the remaining crate is reserved at the new price.")
	TEST_ASSERT_EQUAL(personal_order.pickups[personal_order.pickups[1]]["hub"], core.name, "The original pickup must retain its source.")
	pda.act("cancel_order", list("id" = personal_order.id), worker, null)
	TEST_ASSERT_EQUAL(worker_account.reserved_credits, 0, "Canceling the unpurchased remainder releases its personal reserve.")
	TEST_ASSERT_EQUAL(worker_account.account_balance, hub_price, "Canceling the remainder does not refund the issued crate.")

	core.stock[public_type] = 2
	engineering.account_balance = quoted * 3
	var/list/art_request = list("title" = "Art supplies", "count" = 2, "destination" = "Engineering", "autoApproveLimit" = quoted * 2)
	TEST_ASSERT_NULL(service.create_order(head, ACCOUNT_ENG, art_request, reply), "A free-text request still allows automatic approval.")
	var/datum/command_tablet_order/art_order = service.orders[reply["orderId"]]
	quote["id"] = art_order.id
	TEST_ASSERT_NULL(service.act_order("propose_order", operator_record, captain_role, quote, operator), "The department limit permits automatic approval.")
	TEST_ASSERT(core.buy("[public_type]", operator, list(), terminal, order_id = art_order.id, order_token = art_order.purchase_token(public_type)), "One crate can be issued against an automatic approval.")
	quote["offerRevision"] = art_order.offer_revision
	product["count"] = 1
	product["unitPrice"] = quoted + 1
	TEST_ASSERT_NULL(service.act_order("propose_order", operator_record, captain_role, quote, operator), "Cargo can requote only the remaining crate.")
	TEST_ASSERT_EQUAL(art_order.status, "proposed", "Money already spent counts toward the limit even when the replacement alone would fit.")
	TEST_ASSERT_EQUAL(engineering.reserved_credits, 0, "A new offer over the original limit must release the remaining reserve.")

/datum/unit_test/trade_hub/command_tablet_purchase_replay/Destroy()
	if(original_service)
		GLOB.command_tablets = original_service
		SSmapping.current_map.overmap = original_overmap
		original_service = null
	QDEL_NULL(operator_record)
	QDEL_NULL(operator_identity)
	QDEL_NULL(worker_record)
	QDEL_NULL(worker_identity)
	return ..()

/// A station goal paid by Cargo needs the captain's approval of the quoted purchase.
/datum/unit_test/trade_hub/command_tablet_cargo_approval
	var/list/original_overmap
	var/datum/command_tablet_service/original_service
	var/datum/record/crew/operator_record
	var/datum/record/locked/operator_identity

/datum/unit_test/trade_hub/command_tablet_cargo_approval/Run()
	original_overmap = SSmapping.current_map.overmap
	SSmapping.current_map.overmap = list("station_id" = "command-tablet-test")
	original_service = GLOB.command_tablets
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	GLOB.command_tablets = service

	var/obj/machinery/trade_hub_core/corporate/hub = allocate(/obj/machinery/trade_hub_core/corporate/trade_hub_credit_test)
	hub.hub_id = "cargo_approval_[REF(src)]"
	output_pad.hub_id = hub.hub_id
	hub.power_change()
	TEST_ASSERT(hub.ensure_catalog(), "The corporate hub needs its live catalogue.")
	var/obj/machinery/computer/trade_hub/terminal = create_terminal(hub)
	var/mob/living/carbon/human/consistent/operator = allocate(/mob/living/carbon/human/consistent, get_turf(terminal))
	var/datum/mind/mind = allocate(/datum/mind)
	mind.current = operator
	operator.mind = mind
	var/datum/job/quartermaster/job = SSjob.get_job_type(/datum/job/quartermaster)
	mind.assigned_role = job
	var/datum/bank_account/personal = allocate(/datum/bank_account, operator.real_name, job)
	operator.account_id = personal.account_id
	var/obj/item/card/id/advanced/card = allocate(/obj/item/card/id/advanced)
	card.registered_name = operator.real_name
	card.set_account(personal)
	card.set_access(list(ACCESS_CARGO), FORCE_ADD_ALL)
	TEST_ASSERT(operator.put_in_active_hand(card), "The quartermaster must be able to present their ID.")
	GLOB.manifest.inject(operator, initial_join = TRUE)
	operator_record = service.find_member(mind)
	TEST_ASSERT_NOTNULL(operator_record, "The quartermaster needs a manifest entry for a department order.")
	operator_identity = locate(operator_record.lock_ref) in GLOB.manifest.locked
	service.assignments[REF(operator_record)] = ACCOUNT_CAR
	var/datum/record/crew/captain = allocate(/datum/record/crew)
	service.captain_record = WEAKREF(captain)
	var/captain_role = service.get_role(captain)
	var/datum/tgui/ui = create_session(operator, terminal)

	var/pack_type = /datum/supply_pack/engineering/dna_vault
	var/datum/supply_pack/pack = SSshuttle.trade_hub_supply_packs[pack_type]
	remember_pack_flags(pack)
	pack.order_flags |= ORDER_SPECIAL_ENABLED
	var/stock = hub.stock[pack_type]
	var/reputation = hub.get_reputation(operator)
	var/price = hub.purchase_price(pack.get_cost(), reputation)
	var/balance = price * 3
	cargo_account.account_balance = balance
	TEST_ASSERT(terminal.allowed(operator), "The quartermaster's ID must have Cargo access.")
	TEST_ASSERT(hub.has_available_pack(pack_type, pack, reputation), "The corporate supplier must carry the unlocked station goal.")

	var/list/purchase = list("id" = "[pack_type]", "payment" = "cargo")
	terminal.ui_act("buy", purchase, ui)
	TEST_ASSERT(!terminal.ui_data(operator)["receipt"]["success"], "The terminal must refuse to buy the goal directly from Cargo funds.")
	TEST_ASSERT(!hub.buy("[pack_type]", operator, list(), terminal), "Calling the core without an approved order must also fail.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, balance, "Refused purchases must leave the Cargo balance intact.")
	TEST_ASSERT_EQUAL(hub.stock[pack_type], stock, "Refused purchases must leave hub stock intact.")
	TEST_ASSERT_NULL(locate(/obj/structure/closet/crate) in get_turf(output_pad), "Refused purchases must not issue a crate.")

	var/list/request = list(
		"department" = ACCOUNT_CAR,
		"destination" = "Cargo bay",
		"items" = list(
			list("title" = "Cardboard boxes", "count" = 4),
			list("title" = "Station goal", "count" = 2),
			list("title" = "Backup goal package", "count" = 1),
		),
	)
	TEST_ASSERT_NULL(service.create_order(operator_record, service.get_role(operator_record), request), "Cargo must be able to request station supplies and a purchase together.")
	var/list/lines = service.order_data(operator_record, ACCOUNT_CAR)
	TEST_ASSERT_EQUAL(length(lines), 3, "All three lines must be offered to Cargo.")
	var/list/boxes = lines[1]
	var/datum/command_tablet_order/order = service.orders[lines[2]["id"]]
	TEST_ASSERT(boxes["groupId"] && boxes["groupId"] == lines[2]["groupId"], "Both lines must belong to the same visible order.")
	TEST_ASSERT(boxes["canAccept"] && boxes["canPropose"], "Cargo can choose station supplies or a hub quote for a new line.")
	var/list/handover = list("id" = boxes["id"])
	TEST_ASSERT_NOTNULL(service.act_order("accept_order", captain, ACCOUNT_SCI, handover, null), "A third department cannot choose station stock.")
	TEST_ASSERT_NULL(service.act_order("accept_order", captain, captain_role, handover, null), "The captain may handle station stock on behalf of Cargo.")
	TEST_ASSERT_NOTNULL(service.act_order("fulfill_order", captain, ACCOUNT_SCI, handover, null), "Another department cannot hand out the stock.")
	TEST_ASSERT_NULL(service.act_order("fulfill_order", operator_record, ACCOUNT_CAR, handover, operator), "Cargo can mark the four boxes ready for collection.")
	TEST_ASSERT_NOTNULL(service.act_order("fulfill_order", operator_record, ACCOUNT_CAR, handover, operator), "Cargo cannot hand out the same stock twice.")
	handover["count"] = 4
	handover["expectedReceived"] = 0
	TEST_ASSERT_NULL(service.act_order("receive_order", operator_record, ACCOUNT_CAR, handover, operator), "The requesting department can collect all four boxes.")
	TEST_ASSERT_EQUAL(cargo_account.account_balance, balance, "Handing out station stock must not debit the budget.")
	TEST_ASSERT_EQUAL(cargo_account.reserved_credits, 0, "Handing out station stock must not reserve money.")
	TEST_ASSERT_EQUAL(hub.stock[pack_type], stock, "The hub stock must be unchanged after a local handover.")
	var/list/product = list("pack" = "[pack_type]", "count" = 2, "unitPrice" = price + 1)
	var/list/quote = list("id" = order.id, "hub" = REF(hub), "items" = list(product), "minutes" = 10, "offerRevision" = 0)
	TEST_ASSERT_NULL(service.act_order("propose_order", operator_record, ACCOUNT_CAR, quote, operator), "The quartermaster must be able to quote the goal package.")
	TEST_ASSERT_NULL(service.act_order("return_order", captain, captain_role, list("id" = order.id, "offerRevision" = order.offer_revision, "comment" = "Please lower the price."), null), "The approver can return an offer for revision.")
	var/list/returned = find_row(service.order_data(operator_record, ACCOUNT_CAR), order.id)
	TEST_ASSERT_EQUAL(returned["status"], "revision_requested", "A returned offer must have its own status on the tablet.")
	TEST_ASSERT_NULL(returned["expires"], "The returned offer must no longer show an active deadline.")
	TEST_ASSERT(returned["canPropose"] && returned["canAccept"] && !returned["canApprove"], "A returned offer must allow a new quote or station stock, but cannot be approved.")
	product["unitPrice"] = price
	quote["offerRevision"] = order.offer_revision
	TEST_ASSERT_NULL(service.act_order("propose_order", operator_record, ACCOUNT_CAR, quote, operator), "Cargo can submit a revised price on the same line.")
	var/datum/record/crew/other_manager = allocate(/datum/record/crew)
	quote["offerRevision"] = order.offer_revision
	TEST_ASSERT_NOTNULL(service.act_order("approve_order", other_manager, ACCOUNT_SCI, quote, null), "Another department's head must not approve Cargo spending.")
	TEST_ASSERT_NOTNULL(service.act_order("approve_order", operator_record, "adjunct", quote, operator), "Being the requester must not grant a read-only role spending rights.")
	var/list/cargo_orders = service.order_data(operator_record, ACCOUNT_CAR)
	TEST_ASSERT(find_row(cargo_orders, order.id)?["canApprove"], "The tablet must offer the quartermaster approval of their own Cargo purchase.")
	var/list/captain_orders = service.order_data(captain, captain_role)
	TEST_ASSERT(find_row(captain_orders, order.id)?["canApprove"], "The captain must see the Cargo offer as awaiting their approval.")
	TEST_ASSERT_EQUAL(cargo_account.reserved_credits, 0, "A proposal does not reserve funds before approval.")
	purchase["payment"] = "department"
	purchase["order_id"] = order.id
	purchase["order_token"] = order.purchase_token(pack_type)
	terminal.ui_act("buy", purchase, ui)
	TEST_ASSERT(!terminal.ui_data(operator)["receipt"]["success"], "An unapproved quote cannot be bought using its reference.")
	TEST_ASSERT_NULL(service.act_order("approve_order", operator_record, ACCOUNT_CAR, quote, operator), "The quartermaster must be able to reserve Cargo funds for their own purchase.")
	TEST_ASSERT_EQUAL(cargo_account.reserved_credits, price * 2, "The approval reserves the quoted cost on the Cargo account.")
	TEST_ASSERT(!hub.buy("[pack_type]", operator, list(), terminal, order_id = boxes["id"], order_token = order.purchase_token(pack_type)), "The warehouse line cannot use its sibling's approved purchase token.")
	quote["id"] = lines[3]["id"]
	quote["offerRevision"] = 0
	product["count"] = 1
	TEST_ASSERT_NULL(service.act_order("propose_order", operator_record, ACCOUNT_CAR, quote, operator), "Cargo can quote the same pack for another line.")
	var/datum/command_tablet_order/backup = service.orders[quote["id"]]
	quote["offerRevision"] = backup.offer_revision
	TEST_ASSERT_NULL(service.act_order("approve_order", captain, captain_role, quote, null), "Both lines can have independent reserves for the same pack.")
	TEST_ASSERT(!hub.buy("[pack_type]", operator, list(), terminal, order_id = quote["id"], order_token = order.purchase_token(pack_type)), "Two approved lines for the same pack must not accept each other's tokens.")
	TEST_ASSERT_NULL(service.act_order("cancel_order", operator_record, ACCOUNT_CAR, quote, operator), "Cargo can withdraw just the backup line.")
	TEST_ASSERT_EQUAL(cargo_account.reserved_credits, price * 2, "Withdrawing the backup must leave the original purchase funded.")
	terminal.ui_act("buy", purchase, ui)
	TEST_ASSERT(terminal.ui_data(operator)["receipt"]["success"], "The approved order must issue the goal package.")
	TEST_ASSERT_EQUAL(cargo_account.total_balance(), balance - price, "The approved purchase must debit Cargo once.")
	TEST_ASSERT_EQUAL(cargo_account.reserved_credits, price, "Only the unpurchased package must remain reserved.")
	TEST_ASSERT_EQUAL(hub.stock[pack_type], stock - 1, "One approved purchase consumes one available package.")
	TEST_ASSERT_NOTNULL(locate(/obj/structure/closet/crate) in get_turf(output_pad), "The package must reach the hub output pad.")

	deltimer(order.expiry_timer)
	order.expire()
	var/list/expired = find_row(service.order_data(operator_record, ACCOUNT_CAR), order.id)
	TEST_ASSERT_EQUAL(expired["status"], "offer_expired", "An expired quote must be distinguishable from a newly submitted request.")
	TEST_ASSERT(expired["canPropose"] && expired["canDispatch"] && !expired["canAccept"], "Cargo must be able to requote the remainder and deliver the purchased crate.")
	TEST_ASSERT_EQUAL(cargo_account.reserved_credits, 0, "Expiry must release the unspent reserve.")
	hub.stock[pack_type] = stock
	quote["id"] = order.id
	quote["offerRevision"] = order.offer_revision
	product["unitPrice"] = price + 1
	TEST_ASSERT_NULL(service.act_order("propose_order", operator_record, ACCOUNT_CAR, quote, operator), "Cargo must be able to requote the same line after expiry.")
	TEST_ASSERT_NOTNULL(service.act_order("approve_order", operator_record, ACCOUNT_CAR, quote, operator), "An old confirmation must not authorize the replacement price.")
	quote["offerRevision"] = order.offer_revision
	TEST_ASSERT_NULL(service.act_order("approve_order", operator_record, ACCOUNT_CAR, quote, operator), "The replacement offer must be eligible for a new approval.")
	TEST_ASSERT_EQUAL(cargo_account.reserved_credits, price + 1, "The new price must be reserved for just the one remaining crate.")

	// Change the actual job independently of the ID label, payroll and tablet assignments.
	service.assignments -= REF(operator_record)
	mind.assigned_role = SSjob.get_job_type(/datum/job/warden)
	var/datum/computer_file/program/command_tasks/orders/program = allocate(/datum/computer_file/program/command_tasks/orders)
	program.ui_data(operator)
	var/datum/command_tablet_session/pda = program.session
	TEST_ASSERT_NULL(pda.login(operator, null), "The warden must be able to sign into the orders app.")
	var/list/departments = program.ui_data(operator)["requestDepartments"]
	TEST_ASSERT(find_row(departments, ACCOUNT_SEC)?["canOrderCargo"] && !find_row(departments, ACCOUNT_ENG)?["canOrderCargo"], "The warden's shortcut must apply only to Security.")
	var/list/range_entry = find_row(service.request_catalog(), pack_type)
	var/list/line = list("pack" = "[pack_type]", "count" = 1, "minPrice" = range_entry["price"], "maxPrice" = range_entry["maxPrice"])
	var/list/security_request = list("department" = ACCOUNT_SEC, "supplier" = ACCOUNT_CAR, "destination" = "Brig", "catalog" = TRUE, "items" = list(line))
	pda.act("create_order", security_request, operator, null)
	var/datum/command_tablet_order/direct = service.orders[pda.order_reply["orderId"]]
	TEST_ASSERT_EQUAL(direct?.status, "submitted", "The warden's Security order must go directly to Cargo.")
	var/datum/bank_account/department/security = SSeconomy.get_dep_account(ACCOUNT_SEC)
	security.account_balance = price
	var/list/selection = list("id" = direct.id, "hub" = REF(hub), "unitPrice" = price, "offerRevision" = 0)
	pda.act("approve_hub_order", list("id" = direct.id, "selections" = list(selection)), operator, null)
	TEST_ASSERT(direct.status == "submitted" && !security.reserved_credits, "A warden may not select a hub and authorize procurement.")
	pda.act("transfer", list("account" = ACCOUNT_SEC, "targetType" = "department", "target" = ACCOUNT_CAR, "amount" = 1, "comment" = "Test", "requestId" = "warden"), operator, null)
	TEST_ASSERT_EQUAL(security.account_balance, price, "Security order privileges must not grant payment authority.")

	var/list/reply = list()
	TEST_ASSERT_NULL(service.create_order(other_manager, null, security_request, reply), "A second employee must be able to submit a Security request.")
	var/datum/command_tablet_order/pending = service.orders[reply["orderId"]]
	TEST_ASSERT(find_row(program.ui_data(operator)["orders"], pending.id)?["canReview"], "The warden must see another employee's pending Security request.")
	var/list/review = list("id" = pending.id, "approve" = TRUE)
	mind.assigned_role = job
	card.assignment = JOB_WARDEN
	pda.act("review_order", review, operator, null)
	TEST_ASSERT(pending.status == "department_review" && !find_row(program.ui_data(operator)["orders"], pending.id), "Changing jobs must revoke access immediately even with a warden ID label.")
	mind.assigned_role = SSjob.get_job_type(/datum/job/warden)
	pda.act("review_order", review, operator, null)
	TEST_ASSERT_EQUAL(pending.status, "submitted", "The current warden may send another employee's Security request to Cargo.")
	pda.act("cancel_order", list("id" = pending.id), operator, null)
	TEST_ASSERT_EQUAL(pending.status, "submitted", "Reviewing Security purchases must not grant control over another employee's delivery.")
	pda.act("cancel_order", list("id" = direct.id), operator, null)
	TEST_ASSERT_EQUAL(direct.status, "canceled", "The warden may withdraw their own Security purchase.")
	for(var/list/other as anything in list(list("department" = ACCOUNT_SEC, "supplier" = ACCOUNT_MED), list("department" = ACCOUNT_ENG, "supplier" = ACCOUNT_CAR)))
		other += list("title" = "Supplies", "count" = 1, "destination" = "Brig")
		TEST_ASSERT_NULL(service.create_order(other_manager, null, other, reply), "The unrelated request must be available for its own department to review.")
		var/datum/command_tablet_order/unrelated = service.orders[reply["orderId"]]
		pda.act("review_order", list("id" = unrelated.id, "approve" = TRUE), operator, null)
		TEST_ASSERT_EQUAL(unrelated.status, "department_review", "The warden may only review Security requests addressed to Cargo.")

	// A separate tablet assignment must neither replace nor disable the warden's PDA authority.
	service.assignments[REF(operator_record)] = ACCOUNT_ENG
	pda.act("create_order", list("department" = ACCOUNT_SEC, "title" = "Supplies", "count" = 1, "destination" = "Brig", "autoApproveLimit" = price), operator, null)
	var/datum/command_tablet_order/manual = service.orders[pda.order_reply["orderId"]]
	quote["id"] = manual.id
	quote["offerRevision"] = 0
	product["count"] = 1
	product["unitPrice"] = price
	TEST_ASSERT_NULL(service.act_order("propose_order", captain, captain_role, quote, operator), "Cargo must be able to quote the warden's free-text request.")
	TEST_ASSERT(manual.status == "approved" && security.reserved_credits == price, "A valid PDA limit still applies while the warden holds an unrelated tablet assignment.")

/datum/unit_test/trade_hub/command_tablet_cargo_approval/Destroy()
	if(original_service)
		GLOB.command_tablets = original_service
		SSmapping.current_map.overmap = original_overmap
	QDEL_NULL(operator_record)
	QDEL_NULL(operator_identity)
	return ..()

/datum/unit_test/trade_hub/command_tablet_catalog/Run()
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	var/datum/record/crew/member = allocate(/datum/record/crew)
	var/datum/command_tablet_order/order = allocate(/datum/command_tablet_order)
	order.department_id = ACCOUNT_ENG
	order.count = 1
	var/private_pack = /datum/supply_pack/engineering/tools
	var/public_pack = /datum/supply_pack/engineering/portapump
	var/depleted_pack = /datum/supply_pack/engineering/space_heater
	var/foreign_pack = /datum/supply_pack/engineering/portascrubber
	core.catalogue_initialized = TRUE
	core.stock = list()
	core.stock[private_pack] = 2
	core.stock[public_pack] = 1
	core.stock[depleted_pack] = 0
	core.private_packs = list(private_pack)
	core.nt_reputation = 50
	var/mob/living/carbon/human/consistent/operator = allocate(/mob/living/carbon/human/consistent)
	var/datum/mind/mind = allocate(/datum/mind)
	mind.current = operator
	operator.mind = mind
	mind.assigned_role = SSjob.get_job_type(/datum/job/quartermaster)

	var/list/catalog = service.catalog_data(core, operator)
	TEST_ASSERT_EQUAL(length(catalog), 1, "Only in-stock local offers visible to the operator belong in the catalogue.")
	TEST_ASSERT_EQUAL(catalog[1]["id"], "[public_pack]", "A department can request a public pack that requires personal ID access for cash purchases.")
	var/list/product = list("pack" = "[private_pack]", "count" = 1, "unitPrice" = 1000)
	var/list/params = list("hub" = REF(core), "items" = list(product), "minutes" = 10, "offerRevision" = 0)
	TEST_ASSERT_NOTNULL(service.propose_order(order, member, params, operator), "A quote must be refused below the hub's reputation threshold.")
	product["pack"] = "[depleted_pack]"
	TEST_ASSERT_NOTNULL(service.propose_order(order, member, params, operator), "A quote must be refused once the hub runs out of stock.")
	product["pack"] = "[foreign_pack]"
	TEST_ASSERT_NOTNULL(service.propose_order(order, member, params, operator), "A quote must be refused for a pack absent from the hub.")
	TEST_ASSERT_EQUAL(order.status, "submitted", "Rejected offers must leave the request untouched.")

	core.nt_reputation = 80
	catalog = service.catalog_data(core, operator)
	TEST_ASSERT_EQUAL(length(catalog), 2, "Meeting the reputation threshold must reveal the private pack.")
	product["pack"] = "[private_pack]"
	TEST_ASSERT_NULL(service.propose_order(order, member, params, operator), "The newly unlocked offer must be eligible for a quote.")
	TEST_ASSERT(order.offer_items[private_pack], "The quote must use the chosen pack.")
	deltimer(order.expiry_timer)
	order.expire()
	TEST_ASSERT_EQUAL(order.status, "offer_expired", "An unapproved quote must also show that it expired.")
	TEST_ASSERT(order.can_accept() && order.can_quote(), "With nothing purchased, Cargo can still supply local stock or prepare a new quote.")

	var/obj/machinery/trade_hub_core/alternate = allocate(/obj/machinery/trade_hub_core/industrial/trade_hub_test)
	alternate.hub_id = "other_[REF(src)]"
	alternate.nt_reputation = 50
	alternate.catalogue_initialized = TRUE
	alternate.power_change()
	alternate.stock[public_pack] = 1
	var/list/ranges = service.request_catalog()
	var/list/tool_range = find_row(ranges, private_pack)
	var/list/pump_range = find_row(ranges, public_pack)
	var/list/tools = list("pack" = "[private_pack]", "count" = 2, "minPrice" = tool_range["price"], "maxPrice" = tool_range["maxPrice"])
	var/list/pump = list("pack" = "[public_pack]", "count" = 1, "minPrice" = pump_range["price"], "maxPrice" = pump_range["maxPrice"])
	var/list/request = list("department" = ACCOUNT_ENG, "destination" = "Engineering", "catalog" = TRUE, "items" = list(tools, pump))
	var/list/reply = list()
	TEST_ASSERT_NULL(service.create_order(member, null, request, reply), "An employee can request two specific products without picking suppliers.")
	var/datum/command_tablet_order/first = service.orders[reply["orderId"]]
	var/datum/command_tablet_order/second = service.orders[first.line_ids[2]]
	var/datum/record/crew/head = allocate(/datum/record/crew)
	var/datum/record/crew/cargo = allocate(/datum/record/crew)
	var/datum/bank_account/department/account = SSeconomy.get_dep_account(ACCOUNT_ENG)
	var/tool_price = find_row(catalog, private_pack)["price"]
	var/pump_price = find_row(service.catalog_data(alternate, operator), public_pack)["price"]
	var/total = 2 * tool_price + pump_price
	account.account_balance = total
	var/list/tool_source = list("id" = first.id, "hub" = REF(core), "unitPrice" = tool_price, "offerRevision" = 0)
	var/list/pump_source = list("id" = second.id, "hub" = REF(alternate), "unitPrice" = pump_price, "offerRevision" = 0)
	var/list/approval = list("id" = first.id, "selections" = list(tool_source, pump_source))
	TEST_ASSERT_NOTNULL(service.act_order("approve_hub_order", cargo, ACCOUNT_CAR, approval, operator), "Cargo cannot skip departmental review.")
	TEST_ASSERT_NULL(service.act_order("review_order", head, ACCOUNT_ENG, list("id" = first.id, "approve" = TRUE)), "The budget owner may approve the selection.")
	TEST_ASSERT_NOTNULL(service.act_order("approve_hub_order", head, ACCOUNT_ENG, approval), "The budget owner cannot act for Cargo.")
	approval["selections"] = list(tool_source, tool_source)
	TEST_ASSERT_NOTNULL(service.act_order("approve_hub_order", cargo, ACCOUNT_CAR, approval, operator), "The same selection cannot substitute for a different product.")
	approval["selections"] = list(tool_source, pump_source)
	alternate.panel_open = TRUE
	TEST_ASSERT_NOTNULL(service.act_order("approve_hub_order", cargo, ACCOUNT_CAR, approval, operator), "Cargo cannot reserve a purchase at an offline hub.")
	alternate.panel_open = FALSE
	alternate.stock[public_pack] = 0
	TEST_ASSERT_NOTNULL(service.act_order("approve_hub_order", cargo, ACCOUNT_CAR, approval, operator), "Cargo must not silently switch to a different hub if its chosen one runs out.")
	TEST_ASSERT(!first.hub_ref && !account.reserved_credits, "A failed second selection must leave the first line unassigned and unfunded.")
	alternate.stock[public_pack] = 1
	account.account_balance = total - 1
	TEST_ASSERT_NOTNULL(service.act_order("approve_hub_order", cargo, ACCOUNT_CAR, approval, operator), "Cargo must reject an underfunded order as a whole.")
	TEST_ASSERT_EQUAL(account.reserved_credits, 0, "A failed approval must not reserve even the affordable first line.")
	account.account_balance = total * 2
	TEST_ASSERT_NULL(service.act_order("approve_hub_order", cargo, ACCOUNT_CAR, approval, operator), "One Cargo approval must cover both products.")
	TEST_ASSERT(first.status == "approved" && second.status == "approved", "Neither product should wait for another price confirmation.")
	TEST_ASSERT(first.hub_ref?.resolve() == core && second.hub_ref?.resolve() == alternate, "Each line must be issued at the hub selected by Cargo.")
	TEST_ASSERT_NOTNULL(service.act_order("approve_hub_order", cargo, ACCOUNT_CAR, approval, operator), "Replaying an approval must fail even with enough funds.")
	TEST_ASSERT_EQUAL(account.reserved_credits, total, "Only one reserve for the two catalogue prices may survive.")
	var/list/pump_line = find_row(service.order_data(cargo, ACCOUNT_CAR), second.id)
	var/list/replacement = find_row(pump_line["hubOptions"], REF(core))
	TEST_ASSERT_NOTNULL(replacement, "The other stocked hub must remain selectable for the approved line.")
	var/list/switch_pump = list("id" = second.id, "hub" = REF(core), "unitPrice" = replacement["price"], "offerRevision" = second.offer_revision, "remaining" = 1)
	TEST_ASSERT_NULL(service.act_order("change_order_hub", cargo, ACCOUNT_CAR, switch_pump), "Cargo may change a single catalogue line in a group.")
	TEST_ASSERT_EQUAL(account.reserved_credits, 2 * tool_price + replacement["price"], "Changing one line must retain the other line's reserve.")
	TEST_ASSERT(first.offer_revision == 1 && first.hub_ref.resolve() == core && second.hub_ref.resolve() == core, "Changing the second line must not reissue the first one.")

	request["department"] = ACCOUNT_CAR
	cargo_account.account_balance = total
	TEST_ASSERT_NULL(service.create_order(member, null, request, reply), "An employee may also request the same goods from Cargo's budget.")
	var/datum/command_tablet_order/cargo_order = service.orders[reply["orderId"]]
	tool_source["id"] = cargo_order.id
	pump_source["id"] = cargo_order.line_ids[2]
	var/list/review = list("id" = cargo_order.id, "approve" = TRUE, "selections" = list(tool_source, pump_source))
	TEST_ASSERT_NULL(service.act_order("review_order", cargo, ACCOUNT_CAR, review), "Cargo may authorize its own budget and procurement in a single decision.")
	TEST_ASSERT_EQUAL(cargo_account.reserved_credits, total, "The combined decision must cover both products without a second approval.")

/// A proposed limit on someone else's budget only applies by explicit consent and covers all request lines together.
/datum/unit_test/trade_hub/command_tablet_limit/Run()
	var/datum/command_tablet_service/notification_test/service = allocate(/datum/command_tablet_service/notification_test)
	var/datum/record/crew/member = allocate(/datum/record/crew)
	var/datum/record/crew/head = allocate(/datum/record/crew)
	service.assignments[REF(head)] = ACCOUNT_ENG
	var/datum/record/crew/cargo = allocate(/datum/record/crew)
	var/mob/living/carbon/human/consistent/operator = allocate(/mob/living/carbon/human/consistent)
	var/datum/bank_account/department/account = SSeconomy.get_dep_account(ACCOUNT_ENG)
	account.account_balance = 3000
	var/pack_type = /datum/supply_pack/engineering/tools
	core.catalogue_initialized = TRUE
	core.stock[pack_type] = 2
	var/list/request = list(
		"department" = ACCOUNT_ENG,
		"destination" = "Engineering",
		"items" = list(list("title" = "Tools", "count" = 1), list("title" = "Spares", "count" = 1)),
		"autoApproveLimit" = 2000,
	)
	var/list/reply = list()
	TEST_ASSERT_NULL(service.create_order(member, null, request, reply), "An employee may request a limit.")
	var/datum/command_tablet_order/first = service.orders[reply["orderId"]]
	var/list/review = list("id" = first.id, "approve" = TRUE, "autoApproveLimit" = 2001)
	TEST_ASSERT_NOTNULL(service.act_order("review_order", head, ACCOUNT_ENG, review), "A different limit must not be silently applied.")
	review["autoApproveLimit"] = 2000
	TEST_ASSERT_NULL(service.act_order("review_order", head, ACCOUNT_ENG, review), "The head can authorize the requested limit.")
	var/list/product = list("pack" = "[pack_type]", "count" = 1, "unitPrice" = 1000)
	var/list/quote = list("id" = first.id, "hub" = REF(core), "items" = list(product), "minutes" = 10, "offerRevision" = 0)
	TEST_ASSERT_NULL(service.act_order("propose_order", cargo, ACCOUNT_CAR, quote, operator), "Cargo can quote the first line.")
	TEST_ASSERT_EQUAL(account.reserved_credits, 0, "A partial quote must wait for the other line.")
	quote["id"] = first.line_ids[2]
	product["unitPrice"] = 1001
	TEST_ASSERT_NULL(service.act_order("propose_order", cargo, ACCOUNT_CAR, quote, operator), "An expensive quote remains available for manual approval.")
	TEST_ASSERT_EQUAL(account.reserved_credits, 0, "Two individually affordable lines must not exceed the combined limit.")
	var/datum/command_tablet_order/second = service.orders[quote["id"]]
	TEST_ASSERT_EQUAL(second.status, "proposed", "The head must still be able to review the over-limit price.")
	quote["offerRevision"] = second.offer_revision
	product["unitPrice"] = 1000
	account.account_balance = 1999
	TEST_ASSERT_NULL(service.act_order("propose_order", cargo, ACCOUNT_CAR, quote, operator), "An underfunded proposal can be reviewed manually.")
	TEST_ASSERT_EQUAL(account.reserved_credits, 0, "Insufficient funds must not leave a partial reserve.")
	quote["offerRevision"] = second.offer_revision
	account.account_balance = 2000
	TEST_ASSERT_NULL(service.act_order("propose_order", cargo, ACCOUNT_CAR, quote, operator), "The full order fits at the exact limit.")
	TEST_ASSERT(first.status == "approved" && second.status == "approved", "Both proposals must now be approved.")
	quote["offerRevision"] = second.offer_revision
	product["count"] = 2
	TEST_ASSERT_NOTNULL(service.act_order("propose_order", cargo, ACCOUNT_CAR, quote, operator), "A replacement cannot increase the requested quantity.")
	TEST_ASSERT_EQUAL(account.reserved_credits, 2000, "An invalid revision must preserve both reservations.")

	service.assignments[REF(cargo)] = ACCOUNT_CAR
	cargo_account.account_balance = 1000
	var/list/cargo_request = list("title" = "Tools", "count" = 1, "destination" = "Cargo", "autoApproveLimit" = 1000)
	TEST_ASSERT_NULL(service.create_order(cargo, ACCOUNT_CAR, cargo_request, reply), "Cargo may order from its own budget.")
	service.notices.Cut()
	quote["id"] = reply["orderId"]
	quote["offerRevision"] = 0
	product["count"] = 1
	TEST_ASSERT_NULL(service.act_order("propose_order", cargo, ACCOUNT_CAR, quote, operator), "The new quote should fit Cargo's limit.")
	TEST_ASSERT_EQUAL(cargo_account.reserved_credits, 1000, "The Cargo order must be approved automatically.")
	TEST_ASSERT_EQUAL(length(service.notices), 1, "The requester, budget holder and supplier are the same person.")
	TEST_ASSERT_EQUAL(service.notices[1]["program"], "command_orders", "The single notice must still mark the requester's app.")

/datum/unit_test/command_tablet_employee_order/Run()
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	var/mob/living/carbon/human/consistent/employee = allocate(/mob/living/carbon/human/consistent)
	var/datum/mind/mind = allocate(/datum/mind)
	mind.current = employee
	employee.mind = mind
	var/datum/job/job = SSjob.get_job_type(/datum/job/doctor)
	mind.assigned_role = job
	var/datum/bank_account/personal = allocate(/datum/bank_account, employee.real_name, job)
	employee.account_id = personal.account_id
	GLOB.manifest.inject(employee, initial_join = TRUE)
	var/datum/record/crew/member = service.find_member(mind)
	TEST_ASSERT_NOTNULL(member, "The employee needs a manifest record.")
	allocated += member
	var/datum/record/locked/identity = locate(member.lock_ref) in GLOB.manifest.locked
	allocated += identity
	var/datum/record/crew/head = allocate(/datum/record/crew)
	var/datum/record/crew/cargo = allocate(/datum/record/crew)
	service.assignments[REF(head)] = ACCOUNT_ENG
	service.assignments[REF(cargo)] = ACCOUNT_CAR
	var/datum/bank_account/department/account = SSeconomy.get_dep_account(ACCOUNT_ENG)
	var/initial_reserve = account.reserved_credits
	var/list/spares = list("title" = "Spare parts", "count" = 1)
	var/list/params = list(
		"department" = "missing-budget",
		"destination" = "Engineering storage",
		"items" = list(list("title" = "Tools", "count" = 2), spares),
	)
	TEST_ASSERT_NOTNULL(service.create_order(member, null, params), "The source must be a real station budget.")
	params["department"] = ACCOUNT_ENG
	spares["count"] = 0
	TEST_ASSERT_NOTNULL(service.create_order(member, null, params), "One invalid line must reject the entire order.")
	TEST_ASSERT_EQUAL(length(service.orders), 0, "A valid first line must not survive validation of a bad second line.")
	spares["count"] = 1
	params["recipient"] = REF(cargo)
	params["autoApproveLimit"] = 5000
	var/list/reply = list()
	TEST_ASSERT_NULL(service.create_order(member, null, params, reply), "A doctor may request supplies from the Engineering budget.")
	var/datum/command_tablet_order/order = service.orders[reply["orderId"]]
	TEST_ASSERT_NOTNULL(order, "The PDA must receive the order reference it can use for review.")
	TEST_ASSERT_EQUAL(order.status, "department_review", "Employee orders must await their head's decision.")
	TEST_ASSERT_EQUAL(order.recipient_ref, REF(member), "An employee cannot nominate another recipient.")
	TEST_ASSERT_EQUAL(length(service.order_data(cargo, ACCOUNT_CAR)), 0, "Cargo must not see an Engineering request before it has been approved.")
	TEST_ASSERT_EQUAL(length(service.order_data(cargo, null, cargo_logistics = TRUE)), 0, "Cargo's logistics view must also hide pending requests.")
	var/list/decision = list("id" = order.id, "approve" = TRUE)
	TEST_ASSERT_NOTNULL(service.act_order("review_order", cargo, service.get_role(cargo), decision, null), "Cargo must not approve requests on an Engineering account.")
	TEST_ASSERT_NOTNULL(service.act_order("review_order", cargo, "captain", decision, null), "The captain's procurement rights must not authorize Engineering spending.")
	TEST_ASSERT_NOTNULL(service.act_order("propose_order", cargo, service.get_role(cargo), decision, null), "A direct quote action cannot skip departmental review.")
	TEST_ASSERT_NULL(service.act_order("review_order", head, service.get_role(head), decision, null), "The department's appointed head can forward the request to Cargo.")
	TEST_ASSERT_EQUAL(order.status, "submitted", "Departmental approval must send the order to the quote stage.")
	TEST_ASSERT_NULL(order.auto_approve_limit, "Approving the request alone must not authorize the employee's proposed limit.")
	TEST_ASSERT_EQUAL(account.reserved_credits, initial_reserve, "The initial approval must leave the budget unreserved until there is an agreed quote.")
	var/list/forwarded = service.order_data(cargo, ACCOUNT_CAR)
	TEST_ASSERT_EQUAL(length(forwarded), 2, "One departmental approval must forward both lines.")
	TEST_ASSERT_EQUAL(forwarded[2]["groupId"], reply["orderId"], "The second line must share the original PDA order number.")
	TEST_ASSERT_EQUAL(forwarded[2]["status"], "submitted", "The second line must reach procurement without another review.")
	TEST_ASSERT_EQUAL(length(service.order_data(cargo, null, cargo_logistics = TRUE)), 2, "Cargo staff can see both lines of the approved request.")

	TEST_ASSERT_NULL(service.create_order(member, null, params, reply), "A second valid request must await a separate review.")
	var/datum/command_tablet_order/rejected = service.orders[reply["orderId"]]
	decision = list("id" = rejected.id, "approve" = FALSE, "comment" = "Already in stock")
	TEST_ASSERT_NULL(service.act_order("review_order", head, service.get_role(head), decision, null), "The head can reject a request with an explanation.")
	TEST_ASSERT_EQUAL(rejected.status, "rejected", "A rejected request must never enter procurement.")
	var/list/head_orders = service.order_data(head, ACCOUNT_ENG)
	TEST_ASSERT_EQUAL(head_orders[4]["status"], "rejected", "A rejection must close every line in its order.")
	TEST_ASSERT_EQUAL(length(service.order_data(cargo, ACCOUNT_CAR)), 2, "Cargo must not see rejected requests from other departments.")

/// A request for station-made parts goes from the ordering head to its supplier and back for receipt.
/datum/unit_test/command_tablet_department_order/Run()
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	var/datum/record/crew/quartermaster = allocate(/datum/record/crew)
	var/datum/record/crew/director = allocate(/datum/record/crew)
	var/datum/record/crew/outsider = allocate(/datum/record/crew)
	service.assignments[REF(quartermaster)] = ACCOUNT_CAR
	service.assignments[REF(director)] = ACCOUNT_SCI
	var/requester_role = service.get_role(quartermaster)
	var/supplier_role = service.get_role(director)
	var/datum/bank_account/department/account = SSeconomy.get_dep_account(ACCOUNT_CAR)
	var/initial_balance = account.account_balance
	var/initial_reserve = account.reserved_credits

	var/list/request = list(
		"department" = ACCOUNT_CAR,
		"supplier" = ACCOUNT_SCI,
		"destination" = "Cargo bay",
		"items" = list(list("title" = "Capacitors", "count" = 2), list("title" = "Lasers", "count" = 1)),
	)
	TEST_ASSERT_NULL(service.create_order(quartermaster, requester_role, request), "The quartermaster can order parts from Science.")
	var/list/inbox = service.order_data(director, supplier_role)
	TEST_ASSERT_EQUAL(length(inbox), 2, "Both items must reach the science head's inbox.")
	TEST_ASSERT(inbox[1]["canAccept"], "Science must be able to take the order.")
	TEST_ASSERT_EQUAL(length(service.order_data(outsider, null, cargo_logistics = TRUE)), 0, "Cargo's logistics feed must not expose an internal order.")
	var/datum/command_tablet_order/order = service.orders[inbox[1]["id"]]
	var/list/action = list("id" = order.id)
	var/list/refusal = list("id" = inbox[2]["id"], "comment" = "No laser parts")
	TEST_ASSERT_NULL(service.act_order("decline_order", director, supplier_role, refusal, null), "The supplier can decline just the second line.")
	TEST_ASSERT_NOTNULL(service.act_order("accept_order", quartermaster, requester_role, action, null), "The requesting head cannot take the supplier's action.")
	TEST_ASSERT_NOTNULL(service.act_order("fulfill_order", director, supplier_role, action, null), "A supplier must accept the request before marking it ready.")
	TEST_ASSERT_NULL(service.act_order("accept_order", director, supplier_role, action, null), "Science can start preparing the parts.")
	var/list/reviewed = service.order_data(quartermaster, requester_role)
	TEST_ASSERT_EQUAL(reviewed[2]["rejectionComment"], refusal["comment"], "A later event on another line must not overwrite the reason for a refusal.")
	var/list/sources = list()
	service.order_data(quartermaster, requester_role, sources)
	TEST_ASSERT_EQUAL(length(sources), 1, "The order journal must include a grouped order only once.")
	var/list/history = sources[1]
	TEST_ASSERT_EQUAL(length(history), 3, "The shared history should contain one submission, one refusal and one acceptance.")
	TEST_ASSERT_EQUAL(history[2]["to"], "Lasers", "The earlier decision on the second line must come first in the journal.")
	TEST_ASSERT_EQUAL(history[3]["to"], "Capacitors", "The later decision on the first line must follow it in the journal.")
	TEST_ASSERT_NULL(service.act_order("fulfill_order", director, supplier_role, action, null), "Science can mark the requested parts ready.")
	TEST_ASSERT_NOTNULL(service.act_order("fulfill_order", director, supplier_role, action, null), "A second handover cannot deliver the parts again.")
	TEST_ASSERT_EQUAL(order.delivered, 2, "Exactly the requested number of parts should await collection.")

	action["count"] = 1
	action["expectedReceived"] = 0
	TEST_ASSERT_NOTNULL(service.act_order("receive_order", director, supplier_role, action, null), "The supplier cannot confirm receipt on the requesting department's behalf.")
	TEST_ASSERT_NULL(service.act_order("receive_order", quartermaster, requester_role, action, null), "Cargo can collect the first part.")
	TEST_ASSERT_NOTNULL(service.act_order("receive_order", quartermaster, requester_role, action, null), "Repeating the same confirmation cannot collect a different part.")
	TEST_ASSERT_EQUAL(order.received, 1, "The second part must still await collection.")
	action["expectedReceived"] = 1
	TEST_ASSERT_NULL(service.act_order("receive_order", quartermaster, requester_role, action, null), "Cargo can collect the remaining part with a fresh confirmation.")
	TEST_ASSERT_EQUAL(order.status, "received", "Receipt by the requesting head closes the order.")
	TEST_ASSERT_EQUAL(account.account_balance, initial_balance, "Station-made parts must not charge the ordering department.")
	TEST_ASSERT_EQUAL(account.reserved_credits, initial_reserve, "Station-made parts must not reserve trade hub funds.")

/datum/unit_test/command_tablet_acting_access
	var/list/original_overmap
	var/datum/command_tablet_service/original_service
	var/original_assigned_captain

/datum/unit_test/command_tablet_acting_access/Destroy()
	if(original_service)
		GLOB.command_tablets = original_service
		SSmapping.current_map.overmap = original_overmap
		SSjob.assigned_captain = original_assigned_captain
	return ..()

/datum/unit_test/command_tablet_acting_access/Run()
	original_overmap = SSmapping.current_map.overmap
	original_service = GLOB.command_tablets
	original_assigned_captain = SSjob.assigned_captain
	SSmapping.current_map.overmap = list("station_id" = "command-tablet-test")
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	GLOB.command_tablets = service
	var/mob/living/carbon/human/consistent/employee = allocate(/mob/living/carbon/human/consistent)
	var/datum/mind/mind = allocate(/datum/mind)
	mind.current = employee
	employee.mind = mind
	var/datum/job/job = SSjob.get_job_type(/datum/job/assistant)
	mind.assigned_role = job
	var/datum/bank_account/personal = allocate(/datum/bank_account, employee.real_name, job)
	employee.account_id = personal.account_id
	var/obj/item/card/id/advanced/card = allocate(/obj/item/card/id/advanced)
	card.registered_name = employee.real_name
	card.set_account(personal)
	employee.put_in_active_hand(card)
	GLOB.manifest.inject(employee, initial_join = TRUE)
	var/datum/record/crew/member = service.find_member(mind)
	TEST_ASSERT_NOTNULL(member, "The operator needs a manifest record.")
	allocated += member
	var/datum/record/locked/identity = locate(member.lock_ref) in GLOB.manifest.locked
	allocated += identity

	SSjob.promote_to_captain(employee, acting_captain = TRUE)
	TEST_ASSERT_NULL(service.get_role(member), "The legacy acting captain appointment must not grant tablet permissions.")

	var/list/station_levels = SSmapping.levels_by_trait(ZTRAIT_STATION)
	TEST_ASSERT(length(station_levels), "Recovery codes require the station's spare ID safe.")
	var/obj/structure/secure_safe/caps_spare/safe = allocate(/obj/structure/secure_safe/caps_spare, locate(16, 16, station_levels[1]))
	safe.PopulateContents()
	TEST_ASSERT(locate(/obj/item/card/id/advanced/gold/captains_spare) in safe.contents, "The safe must still contain the spare ID.")
	var/obj/item/paper/command_tablet_acting_code/note = locate() in safe.contents
	TEST_ASSERT_NOTNULL(note, "The safe must contain the tablet code separately from the lock combination.")
	TEST_ASSERT(service.can_use_acting_code(), "The safe must issue a valid code while no regular captain has arrived.")
	var/code = service.acting_code
	TEST_ASSERT(findtext(note.get_raw_text(), code), "The paper must show the exact code accepted by the tablet.")
	var/obj/machinery/ntnet_relay/relay = allocate(/obj/machinery/ntnet_relay)
	relay.set_is_operational(TRUE)
	var/obj/item/command_tablet/tablet = allocate(/obj/item/command_tablet)
	var/datum/command_tablet_session/session = tablet.session
	TEST_ASSERT_NOTNULL(session.login(employee, null, code), "A PDA must not accept the acting captain code.")
	card.set_account(null)
	TEST_ASSERT_NOTNULL(session.login(employee, tablet, code), "A correct code is insufficient without matching personal credentials.")
	card.set_account(personal)
	TEST_ASSERT_NOTNULL(session.login(employee, tablet, "invalid-code"), "An invalid code must be refused.")
	TEST_ASSERT_NOTNULL(session.login(employee, tablet, code), "The cooldown must survive another login attempt.")
	TEST_ASSERT(service.can_use_acting_code(), "Failed attempts must leave the one-time code available.")
	service.acting_code_retry.Cut()
	TEST_ASSERT_NULL(session.login(employee, tablet, uppertext(code)), "A verified employee can redeem the code from the safe.")
	TEST_ASSERT_EQUAL(service.get_role(member), "captain", "The acting account must receive captain-level tablet permissions.")
	var/list/acting_data = session.get_data(employee, tablet)
	TEST_ASSERT_EQUAL(acting_data["roleLabel"], "ИО капитана", "The tablet must distinguish the acting officer from the regular captain.")
	var/datum/bank_account/other_account = allocate(/datum/bank_account, employee.real_name, job)
	employee.account_id = other_account.account_id
	card.set_account(other_account)
	TEST_ASSERT_NULL(service.get_role(member), "A replacement account must not inherit the temporary permissions.")
	employee.account_id = personal.account_id
	card.set_account(personal)
	TEST_ASSERT(!service.can_use_acting_code(), "The code must become unavailable after redemption.")
	var/obj/item/command_tablet/other_tablet = allocate(/obj/item/command_tablet)
	TEST_ASSERT_NOTNULL(other_tablet.session.login(employee, other_tablet, code), "An old code cannot be redeemed on another tablet.")
	TEST_ASSERT_NULL(other_tablet.session.login(employee, other_tablet), "The same personal account can reopen its acting role without another code.")
	other_tablet.ui_close(employee)
	var/mob/living/carbon/human/consistent/captain = allocate(/mob/living/carbon/human/consistent)
	TEST_ASSERT(!other_tablet.ui_data(captain)["authenticated"], "Another user must not inherit the owner's session after closing the tablet.")
	TEST_ASSERT(other_tablet.ui_data(employee)["authenticated"], "Reopening the tablet with the same ID must preserve the owner's session.")
	other_tablet.session.act("sign_out", list(), employee, other_tablet)
	TEST_ASSERT(!other_tablet.ui_data(employee)["authenticated"], "Signing out explicitly must end the session.")
	TEST_ASSERT_NULL(other_tablet.session.login(employee, other_tablet), "The owner must be able to sign back in.")
	var/obj/item/storage/backpack/bag = allocate(/obj/item/storage/backpack)
	TEST_ASSERT(employee.equip_to_slot_if_possible(bag, ITEM_SLOT_BACK), "The employee must be wearing the backpack.")
	var/obj/item/modular_computer/pda/pda = allocate(/obj/item/modular_computer/pda)
	TEST_ASSERT(pda.insert_id(card, employee), "The PDA must contain the same personal ID.")
	TEST_ASSERT(bag.atom_storage.attempt_insert(pda, messages = FALSE), "The PDA must fit into the worn backpack.")
	TEST_ASSERT_EQUAL(other_tablet.session.active_record(employee, other_tablet), member, "Putting the same ID into a carried PDA must keep the session valid.")
	TEST_ASSERT(employee.put_in_hands(other_tablet), "The employee must be holding the tablet.")
	TEST_ASSERT(employee.dropItemToGround(other_tablet), "The tablet must actually leave the employee's hands.")
	TEST_ASSERT(!other_tablet.ui_data(captain)["authenticated"], "Picking up another user's tablet must not grant access.")
	TEST_ASSERT(employee.put_in_hands(other_tablet), "The owner must be able to pick the tablet back up.")
	TEST_ASSERT(other_tablet.ui_data(employee)["authenticated"], "Dropping the tablet must preserve the session for the same owner and ID.")
	TEST_ASSERT_NULL(other_tablet.session.login(employee, other_tablet), "The tablet must accept a personal ID inside the carried PDA.")
	TEST_ASSERT_EQUAL(service.authenticated_role(employee), "captain", "The same card must authorize a budget at external consoles.")
	card.set_account(other_account)
	TEST_ASSERT_NOTNULL(other_tablet.session.login(employee, other_tablet), "An ID in a carried PDA must still match the employee's personal account.")
	card.set_account(personal)
	TEST_ASSERT_NULL(other_tablet.session.login(employee, other_tablet), "Restoring the correct account must allow login again.")
	pda.forceMove(get_turf(employee))
	TEST_ASSERT_NULL(other_tablet.session.active_record(employee, other_tablet), "Dropping the PDA must revoke the open session.")
	TEST_ASSERT_NOTNULL(other_tablet.session.login(employee, other_tablet), "A PDA on the floor cannot be used to log in.")
	TEST_ASSERT(bag.atom_storage.attempt_insert(pda, messages = FALSE), "The PDA must fit into the backpack again.")
	TEST_ASSERT_NULL(other_tablet.session.login(employee, other_tablet), "Picking up the PDA must allow the verified user to log in again.")

	var/datum/mind/captain_mind = allocate(/datum/mind)
	captain_mind.current = captain
	captain.mind = captain_mind
	captain_mind.assigned_role = SSjob.get_job_type(/datum/job/captain)
	service.register_captain(captain)
	GLOB.manifest.inject(captain, initial_join = TRUE)
	var/datum/record/crew/captain_member = service.find_member(captain_mind)
	TEST_ASSERT_NOTNULL(captain_member, "The regular captain must join the manifest.")
	allocated += captain_member
	var/datum/record/locked/captain_identity = locate(captain_member.lock_ref) in GLOB.manifest.locked
	allocated += captain_identity
	TEST_ASSERT_EQUAL(service.get_role(captain_member), "captain", "The regular captain takes over even when entered in the manifest after registration.")
	TEST_ASSERT_NULL(other_tablet.session.active_record(employee, other_tablet), "The acting captain's open session must lose access on captain arrival.")

/// Observe the sound handed to the client without needing a connected player.
/mob/living/carbon/human/consistent/command_tablet_alert_listener
	var/order_alerts = 0

/mob/living/carbon/human/consistent/command_tablet_alert_listener/playsound_local(turf/turf_source, soundin, vol as num, vary, frequency, falloff_exponent = SOUND_FALLOFF_EXPONENT, channel = 0, pressure_affected = TRUE, sound/sound_to_use, max_distance, falloff_distance = SOUND_DEFAULT_FALLOFF_DISTANCE, distance_multiplier = 1, use_reverb = TRUE, wait = FALSE, datum/preference/numeric/volume/volume_preference = null, min_volume = 5, audible_description)
	. = ..()
	if(soundin == 'sound/machines/beep/twobeep_high.ogg')
		order_alerts++

/// Record what the PDA would broadcast, including on maps without the command apps installed by default.
/obj/item/modular_computer/pda/command_tablet_test
	flags_1 = parent_type::flags_1 | NO_NEW_GAGS_PREVIEW_1
	has_pda_programs = FALSE
	long_ranged = TRUE
	starting_programs = list(/datum/computer_file/program/messenger, /datum/computer_file/program/command_tasks, /datum/computer_file/program/command_tasks/orders)
	/// Public ringtone text, separate from the private message to the crew member.
	var/list/rings = list()
	/// Simulate loss of coverage without disabling the map's relays.
	var/offline = FALSE

/obj/item/modular_computer/pda/command_tablet_test/get_ntnet_status()
	return offline ? NTNET_NO_SIGNAL : ..()

/obj/item/modular_computer/pda/command_tablet_test/ring(ringtone, list/balloon_alertees)
	rings += ringtone

/datum/unit_test/command_tablet_order_alert/Run()
	var/datum/command_tablet_service/notification_test/service = allocate(/datum/command_tablet_service/notification_test)
	var/mob/living/carbon/human/consistent/command_tablet_alert_listener/cargo = allocate(/mob/living/carbon/human/consistent/command_tablet_alert_listener)
	var/datum/mind/mind = allocate(/datum/mind)
	mind.current = cargo
	cargo.mind = mind
	mind.assigned_role = SSjob.get_job_type(/datum/job/quartermaster)
	GLOB.manifest.inject(cargo, initial_join = TRUE)
	var/datum/record/crew/member = service.find_member(mind)
	TEST_ASSERT_NOTNULL(member, "The notified quartermaster must be in the crew manifest.")
	allocated += member
	var/datum/record/locked/identity = locate(member.lock_ref) in GLOB.manifest.locked
	allocated += identity
	service.assignments[REF(member)] = ACCOUNT_CAR

	var/obj/machinery/ntnet_relay/relay = allocate(/obj/machinery/ntnet_relay)
	relay.set_is_operational(TRUE)
	service.notify_role(ACCOUNT_CAR, "An incoming order", tablet_alert = TRUE)
	service.notify_member(member, "An assignment", program_name = "command_tasks")
	service.notify_member(member, "A transfer")
	TEST_ASSERT_EQUAL(length(service.deliveries), 0, "Neither alerts nor silent notices can reach a recipient without a device.")

	var/obj/item/storage/backpack/bag = allocate(/obj/item/storage/backpack)
	TEST_ASSERT(cargo.equip_to_slot_if_possible(bag, ITEM_SLOT_BACK), "The quartermaster must be wearing the backpack.")
	var/obj/item/command_tablet/tablet = allocate(/obj/item/command_tablet)
	var/obj/item/command_tablet/other_tablet = allocate(/obj/item/command_tablet)
	TEST_ASSERT(bag.atom_storage.attempt_insert(tablet, messages = FALSE), "The first tablet must be in the backpack.")
	TEST_ASSERT(bag.atom_storage.attempt_insert(other_tablet, messages = FALSE), "The second tablet must be in the backpack.")
	var/datum/record/crew/head = allocate(/datum/record/crew)
	var/list/request = list("items" = list(list("title" = "Repair parts", "count" = 1), list("title" = "Boxes", "count" = 4)), "destination" = "Engineering")
	TEST_ASSERT_NULL(service.create_order(head, ACCOUNT_ENG, request), "An Engineering order should reach Cargo for a quote.")
	TEST_ASSERT_EQUAL(cargo.order_alerts, 1, "One order should play one local sound even with two lines, two tablets and no active session.")
	service.notify_role(ACCOUNT_CAR, "The applicant has been informed.")
	TEST_ASSERT_EQUAL(cargo.order_alerts, 1, "An informational notice must not play the order alert.")
	TEST_ASSERT_EQUAL(length(service.deliveries), 2, "Both the order and the silent notice must reach chat exactly once.")
	service.deliveries.Cut()
	service.assignments -= REF(member)
	service.notify_member(member, "An assignment", program_name = "command_tasks")
	TEST_ASSERT_EQUAL(length(service.deliveries), 0, "Carrying a command tablet without access must not enable chat notifications.")
	service.assignments[REF(member)] = "adjunct"
	service.notify_member(member, "An assignment", program_name = "command_tasks")
	TEST_ASSERT_EQUAL(length(service.deliveries), 1, "An adjutant can read a personal assignment on a command tablet.")
	service.deliveries.Cut()
	service.assignments[REF(member)] = ACCOUNT_CAR
	tablet.set_frozen(TRUE)
	other_tablet.set_frozen(TRUE)
	request = list("title" = "Repair parts", "count" = 1, "destination" = "Engineering")
	TEST_ASSERT_NULL(service.create_order(head, ACCOUNT_ENG, request), "Cargo should still receive requests when the devices are frozen.")
	TEST_ASSERT_EQUAL(cargo.order_alerts, 1, "Frozen tablets must not play an order alert.")
	TEST_ASSERT_EQUAL(length(service.deliveries), 0, "Frozen tablets cannot deliver order text.")

	var/obj/item/modular_computer/pda/command_tablet_test/pda = allocate(/obj/item/modular_computer/pda/command_tablet_test, cargo)
	var/datum/computer_file/program/command_tasks/orders/orders = pda.find_file_by_name("command_orders")
	var/datum/computer_file/program/command_tasks/tasks = pda.find_file_by_name("command_tasks")
	pda.update_ringtone("Chirp")
	pda.offline = TRUE
	service.notify_member(member, "Offline assignment", program_name = "command_tasks")
	pda.offline = FALSE
	pda.update_integrity(pda.integrity_failure * pda.max_integrity)
	service.notify_member(member, "Damaged PDA", program_name = "command_tasks")
	pda.update_integrity(pda.max_integrity)
	pda.internal_cell.change(-pda.internal_cell.charge)
	service.notify_member(member, "Unpowered assignment", program_name = "command_tasks")
	TEST_ASSERT(!length(service.deliveries) && !tasks.alert_pending, "An offline, broken or depleted PDA cannot receive text or mark the app.")
	pda.give_power(pda.internal_cell.max_charge())
	service.notify_member(member, "A transfer")
	TEST_ASSERT_EQUAL(length(service.deliveries), 1, "Silent notices must reach a working PDA.")
	TEST_ASSERT_EQUAL(length(pda.rings), 0, "An informational notice should not ring the PDA.")
	service.deliveries.Cut()

	var/list/reply = list()
	request = list("title" = "Capacitors", "count" = 1, "supplier" = ACCOUNT_SCI, "destination" = "Cargo")
	TEST_ASSERT_NULL(service.create_order(member, ACCOUNT_CAR, request, reply), "Cargo can request parts from Science.")
	var/list/selection = list("id" = reply["orderId"])
	TEST_ASSERT_NULL(service.act_order("accept_order", head, ACCOUNT_SCI, selection), "Science should be able to accept the order.")
	TEST_ASSERT(orders.alert_pending && !tasks.alert_pending, "A tablet alert must also mark the requester's orders app.")
	TEST_ASSERT_EQUAL(length(pda.rings), 1, "The requester should hear the PDA even when the tablets are frozen.")
	TEST_ASSERT_EQUAL(pda.rings[1], "Chirp", "Only the configured ringtone may be broadcast.")

	service.captain_record = WEAKREF(head)
	var/captain_role = service.get_role(head)
	tasks.alert_silenced = TRUE
	TEST_ASSERT_NULL(service.create_task(head, captain_role, list("title" = "Inventory", "target" = REF(member))), "The captain may assign a personal task.")
	TEST_ASSERT(tasks.alert_pending, "Muted assignments must still mark the tasks app.")
	TEST_ASSERT_EQUAL(length(pda.rings), 1, "A muted task must not ring.")
	TEST_ASSERT_EQUAL(length(service.deliveries), 2, "Both the order and the muted assignment must reach chat.")
	TEST_ASSERT_EQUAL(service.deliveries[2], REF(pda), "A muted PDA still displays the message.")
	tasks.alert_silenced = FALSE
	var/datum/computer_file/program/messenger/messenger = locate() in pda.stored_files
	messenger.alert_silenced = TRUE
	TEST_ASSERT_NULL(service.create_task(head, captain_role, list("title" = "Review budget", "role" = ACCOUNT_CAR)), "The captain may assign a task to the Cargo role.")
	TEST_ASSERT_EQUAL(length(pda.rings), 1, "Command alerts must respect the PDA's silent ringtone setting.")
	TEST_ASSERT_EQUAL(length(service.deliveries), 3, "The silent ringtone must not suppress a role notification.")
	service.deliveries.Cut()
	messenger.alert_silenced = FALSE
	tablet.set_frozen(FALSE)
	var/obj/item/modular_computer/pda/command_tablet_test/spare = allocate(/obj/item/modular_computer/pda/command_tablet_test, cargo)
	TEST_ASSERT_NULL(service.create_task(head, captain_role, list("title" = "Check stores", "target" = REF(member))), "The next assignment should reach both PDAs.")
	TEST_ASSERT_EQUAL(length(pda.rings) + length(spare.rings), 2, "Two PDAs must only ring once per assignment.")
	TEST_ASSERT_NULL(service.create_order(head, ACCOUNT_ENG, list("title" = "Cable", "count" = 1, "destination" = "Engineering")), "A new order should reach the supplier.")
	TEST_ASSERT_EQUAL(length(pda.rings) + length(spare.rings), 3, "The supplier should get one PDA ring for the incoming order.")
	TEST_ASSERT_EQUAL(cargo.order_alerts, 1, "The command tablet must not echo the PDA ring.")
	TEST_ASSERT_EQUAL(length(service.deliveries), 2, "Multiple devices must not duplicate either message in chat.")

/datum/unit_test/command_tablet_task_assignees/Run()
	var/datum/command_tablet_service/service = allocate(/datum/command_tablet_service)
	var/datum/record/crew/captain = allocate(/datum/record/crew)
	var/datum/record/crew/engineer = allocate(/datum/record/crew)
	var/datum/record/crew/doctor = allocate(/datum/record/crew)
	var/datum/record/crew/scientist = allocate(/datum/record/crew)
	var/datum/record/crew/outsider = allocate(/datum/record/crew)
	engineer.name = "Engineer"
	doctor.name = "Doctor"
	scientist.name = "Scientist"
	service.captain_record = WEAKREF(captain)
	service.assignments[REF(engineer)] = ACCOUNT_ENG
	service.assignments[REF(doctor)] = ACCOUNT_MED
	service.assignments[REF(scientist)] = ACCOUNT_SCI
	var/captain_role = service.get_role(captain)
	var/list/params = list("title" = "Inspect the station", "targets" = list(REF(engineer), REF(outsider)))
	TEST_ASSERT_NOTNULL(service.create_task(captain, captain_role, params), "An ineligible member must invalidate the entire selection.")
	TEST_ASSERT_EQUAL(length(service.tasks), 0, "An invalid selection must not create even a partial task.")
	params["targets"] = list(REF(engineer), REF(doctor), REF(engineer))
	TEST_ASSERT_NULL(service.create_task(captain, captain_role, params), "One task must accept two eligible assignees.")
	var/datum/command_tablet_task/task = service.tasks[service.tasks[1]]
	TEST_ASSERT_EQUAL(length(task.assignees), 2, "Duplicate identifiers must not create additional assignments.")
	var/list/engineer_tasks = service.task_data(engineer, null)
	var/list/doctor_tasks = service.task_data(doctor, null)
	TEST_ASSERT_EQUAL(length(engineer_tasks), 1, "The first assignee can see the task in their PDA.")
	TEST_ASSERT_EQUAL(length(doctor_tasks), 1, "The second assignee can see the task in their PDA.")
	TEST_ASSERT_EQUAL(engineer_tasks[1]["id"], doctor_tasks[1]["id"], "Both assignees must see the same shared task.")
	TEST_ASSERT_EQUAL(length(service.task_data(outsider, null)), 0, "An unrelated crew member must not see the task.")

	var/list/report = list("id" = task.id, "status" = "working")
	TEST_ASSERT_NOTNULL(service.update_task(outsider, null, report), "An unrelated crew member must not change progress.")
	TEST_ASSERT_NULL(service.update_task(engineer, null, report), "The first assignee can start the shared task.")
	report["status"] = "review"
	TEST_ASSERT_NULL(service.update_task(doctor, null, report), "The second assignee can report the shared result.")
	var/list/last_report = task.history[length(task.history)]
	TEST_ASSERT_EQUAL(last_report["actor"], doctor.name, "The shared history must identify which assignee reported.")

	var/list/reassign = list("id" = task.id, "targets" = list(REF(doctor), REF(outsider)))
	TEST_ASSERT_NOTNULL(service.update_task(captain, captain_role, reassign), "An invalid group change must fail before editing the task.")
	TEST_ASSERT(task.is_assignee(engineer, null), "An invalid group change must leave the existing assignments intact.")
	reassign["targets"] = list(REF(doctor), REF(scientist))
	TEST_ASSERT_NOTNULL(service.update_task(doctor, ACCOUNT_MED, reassign), "An assignee cannot change the rest of the group.")
	TEST_ASSERT_NULL(service.update_task(captain, captain_role, reassign), "The manager can update the group on the same task.")
	TEST_ASSERT_EQUAL(task.status, "review", "Retaining an assignee must preserve the team's shared progress.")
	TEST_ASSERT_EQUAL(length(service.task_data(engineer, null)), 0, "A removed assignee loses access to the task.")
	TEST_ASSERT_EQUAL(length(service.task_data(scientist, null)), 1, "The added assignee sees the original task.")
	TEST_ASSERT_NOTNULL(service.update_task(captain, captain_role, reassign), "A repeated group update must not append another history entry.")

	params = list("title" = "Legacy task", "target" = REF(engineer))
	TEST_ASSERT_NULL(service.create_task(captain, captain_role, params), "A legacy request with one named assignee must still work.")
	TEST_ASSERT_EQUAL(length(service.task_data(engineer, null)), 1, "A single named assignee must still see their task.")
	params = list("title" = "Role task", "role" = ACCOUNT_ENG)
	TEST_ASSERT_NULL(service.create_task(captain, captain_role, params), "A captain can still create a task tied to a leadership role.")
	TEST_ASSERT_EQUAL(length(service.task_data(engineer, ACCOUNT_ENG)), 2, "The role holder can see the role-bound task as before.")

/// A reward stays reserved across changes of volunteer and is paid only for an accepted report.
/datum/unit_test/trade_hub/command_tablet_reward
	/// Restore the map's original tablet availability after PDA authentication.
	var/list/original_overmap
	/// PDA sessions use the global service, so keep the live board separate from this test.
	var/datum/command_tablet_service/original_service
	/// Reward board shared by the test's tablet and PDA users.
	var/datum/command_tablet_service/notification_test/service
	/// Department funding the test postings.
	var/datum/bank_account/department/budget
	/// Publisher with spending rights over the Engineering account.
	var/datum/record/crew/head
	/// Volunteer from the issuing department.
	var/datum/record/crew/engineer
	/// Volunteer from a different department.
	var/datum/record/crew/doctor

/datum/unit_test/trade_hub/command_tablet_reward/Destroy()
	if(original_service)
		GLOB.command_tablets = original_service
		SSmapping.current_map.overmap = original_overmap
	return ..()

/// Give each participant a real manifest identity and a separate account.
/datum/unit_test/trade_hub/command_tablet_reward/proc/setup_rewards()
	original_overmap = SSmapping.current_map.overmap
	original_service = GLOB.command_tablets
	SSmapping.current_map.overmap = list("station_id" = "command-tablet-test")
	service = allocate(/datum/command_tablet_service/notification_test)
	GLOB.command_tablets = service
	var/list/members = list()
	for(var/job_type in list(/datum/job/chief_engineer, /datum/job/station_engineer, /datum/job/doctor))
		var/mob/living/carbon/human/consistent/employee = allocate(/mob/living/carbon/human/consistent)
		var/datum/mind/mind = allocate(/datum/mind)
		mind.current = employee
		employee.mind = mind
		mind.assigned_role = SSjob.get_job_type(job_type)
		employee.real_name = mind.assigned_role.title
		var/datum/bank_account/personal = allocate(/datum/bank_account, employee.real_name, mind.assigned_role)
		employee.account_id = personal.account_id
		GLOB.manifest.inject(employee, initial_join = TRUE)
		var/datum/record/crew/member = service.find_member(mind)
		TEST_ASSERT_NOTNULL(member, "Each participant needs a manifest entry.")
		allocated += member
		var/datum/record/locked/identity = locate(member.lock_ref) in GLOB.manifest.locked
		allocated += identity
		members[job_type] = member
	head = members[/datum/job/chief_engineer]
	engineer = members[/datum/job/station_engineer]
	doctor = members[/datum/job/doctor]
	service.assignments[REF(head)] = ACCOUNT_ENG
	budget = SSeconomy.get_dep_account(ACCOUNT_ENG)
	budget.account_balance = 300
	// PDA notifications need coverage even on maps without a built-in NTNet relay.
	var/obj/machinery/ntnet_relay/relay = allocate(/obj/machinery/ntnet_relay)
	relay.set_is_operational(TRUE)
	return TRUE

/datum/unit_test/trade_hub/command_tablet_reward/Run()
	if(!setup_rewards())
		return
	cargo_account.account_balance = 300
	var/list/request = list("title" = "Inspect the workshop", "account" = ACCOUNT_CAR, "reward" = 100, "requestId" = "inspect")
	TEST_ASSERT_NOTNULL(service.create_task(head, ACCOUNT_ENG, request), "Engineering cannot reserve Cargo funds.")
	request["account"] = ACCOUNT_ENG
	var/list/reply = list()
	TEST_ASSERT_NULL(service.create_task(head, ACCOUNT_ENG, request, reply), "The head can publish a funded task.")
	TEST_ASSERT_NOTNULL(service.create_task(head, ACCOUNT_ENG, request), "The same publication ID cannot be reused.")
	TEST_ASSERT_NOTNULL(service.create_task(head, ACCOUNT_ENG, list("title" = "Check storage", "account" = ACCOUNT_ENG, "reward" = 201, "requestId" = "storage")), "Reserved credits cannot back another reward.")
	TEST_ASSERT_EQUAL(length(service.tasks), 1, "A retried publication cannot create a second task.")
	TEST_ASSERT(budget.reserved_credits == 100 && budget.total_balance() == 300 && !cargo_account.reserved_credits, "Publication must hold exactly one reward on the authorized account.")
	var/datum/command_tablet_task/task = service.tasks[reply["taskId"]]
	TEST_ASSERT_NOTNULL(task, "The publication receipt must identify the new task.")
	var/list/open_task = find_row(service.task_data(doctor, null), task.id)
	TEST_ASSERT(open_task?["canClaim"] && task.status == "open" && task.reward == 100, "An employee outside Engineering must see the open reward.")
	var/list/posting = find_row(service.task_data(head, null), task.id)
	TEST_ASSERT(posting?["ownPosting"] && !posting["canClaim"] && !posting["canClose"], "The author's PDA must show their own posting without claim or management rights.")
	var/obj/item/modular_computer/pda/command_tablet_test/author_pda = allocate(/obj/item/modular_computer/pda/command_tablet_test, service.record_mind(head).current)
	var/datum/computer_file/program/command_tasks/author_app = author_pda.find_file_by_name("command_tasks")
	var/list/claim = list("id" = task.id, "status" = "claim", "revision" = length(task.history))
	TEST_ASSERT_NOTNULL(service.update_task(head, null, claim), "The author cannot claim their own reward by PDA.")
	TEST_ASSERT_NULL(service.update_task(engineer, null, claim), "The first volunteer can claim the task.")
	TEST_ASSERT(length(service.notices) == 1 && service.notices[1]["recipient"] == REF(head) && service.notices[1]["program"] == "command_tasks", "Only the successful claim must notify the author's tasks app.")
	TEST_ASSERT(author_app.alert_pending && length(author_pda.rings) == 1 && length(service.deliveries) == 1 && service.deliveries[1] == REF(author_pda), "The author must receive one PDA ring, message and app indicator.")
	TEST_ASSERT(findtext(service.notices[1]["message"], engineer.name) && findtext(service.notices[1]["message"], task.title), "The claim notice must identify the worker and posting.")
	posting = find_row(service.task_data(head, null), task.id)
	TEST_ASSERT(posting?["ownPosting"] && posting["status"] == "working" && posting["target"] == engineer.name, "The author must see who took the posting and that work has started.")
	TEST_ASSERT(!posting["canClaim"] && !posting["canReport"] && !posting["canRelease"] && !posting["canClose"], "Following a posting by PDA must be read-only.")
	TEST_ASSERT_NULL(find_row(service.task_data(doctor, null), task.id), "An unrelated volunteer must not see a claimed posting.")
	TEST_ASSERT_NOTNULL(service.update_task(doctor, null, list("id" = task.id, "status" = "claim", "revision" = length(task.history))), "A second volunteer cannot take over an active task.")
	author_app.alert_pending = FALSE
	var/list/release = list("id" = task.id, "status" = "release", "revision" = length(task.history), "comment" = "Unavailable")
	TEST_ASSERT_NULL(service.update_task(engineer, null, release), "A volunteer may release the task.")
	TEST_ASSERT_NOTNULL(service.update_task(engineer, null, release), "The same release cannot be replayed.")
	TEST_ASSERT_NOTNULL(service.update_task(doctor, null, claim), "A stale claim cannot be replayed after release.")
	TEST_ASSERT_EQUAL(length(service.notices), 2, "Only the successful claim and voluntary release must notify the author.")
	var/list/release_notice = service.notices[2]
	TEST_ASSERT(release_notice["recipient"] == REF(head) && release_notice["program"] == "command_tasks" && author_app.alert_pending, "The release must mark the author's tasks app.")
	TEST_ASSERT(length(author_pda.rings) == 2 && length(service.deliveries) == 2 && service.deliveries[2] == REF(author_pda), "Reopening must ring and deliver to the author's PDA exactly once.")
	TEST_ASSERT(findtext(release_notice["message"], "Прежний исполнитель — [engineer.name]") && findtext(release_notice["message"], task.title), "The release must identify the former worker and posting.")
	TEST_ASSERT(findtext(release_notice["message"], "снова свободно") && findtext(release_notice["message"], "Причина отказа — «[release["comment"]]»"), "The author's reopening notice must include the volunteer's reason.")
	TEST_ASSERT(task.status == "open" && budget.reserved_credits == 100, "Release must reopen the funded task.")
	posting = find_row(service.task_data(head, null), task.id)
	TEST_ASSERT(posting?["status"] == "open" && !length(posting["target"]) && !length(posting["history"]), "Release must clear the previous volunteer from the author's card.")

	var/datum/mind/doctor_mind = service.record_mind(doctor)
	var/mob/living/carbon/human/volunteer = doctor_mind.current
	var/datum/bank_account/payee = service.member_account(doctor)
	var/obj/item/card/id/advanced/card = allocate(/obj/item/card/id/advanced)
	card.registered_name = volunteer.real_name
	card.set_account(payee)
	TEST_ASSERT(volunteer.put_in_active_hand(card), "The volunteer needs their own ID.")
	var/datum/computer_file/program/command_tasks/program = allocate(/datum/computer_file/program/command_tasks)
	program.ui_data(volunteer)
	TEST_ASSERT_NULL(program.session.login(volunteer, null), "The volunteer must be able to use the task app.")
	open_task = find_row(program.ui_data(volunteer)["tasks"], task.id)
	TEST_ASSERT(open_task?["canClaim"] && !length(open_task["history"]), "A new volunteer must not see the previous worker's history.")
	claim["revision"] = open_task["revision"]
	program.session.act("update_task", claim, volunteer, null)
	TEST_ASSERT_EQUAL(task.status, "working", "A fresh claim on the PDA must start the task.")
	var/list/sources = list()
	service.task_data(doctor, ACCOUNT_MED, history_sources = sources, page = "history")
	TEST_ASSERT(length(sources) == 1 && length(sources[1]) == 1 && sources[1][1]["actor"] == doctor.name, "A volunteer's tablet journal must also hide earlier claims.")
	TEST_ASSERT_NOTNULL(service.update_task(head, ACCOUNT_ENG, list("id" = task.id, "targets" = list(REF(engineer)), "revision" = length(task.history))), "Ordinary reassignment must not redirect a reward.")
	TEST_ASSERT_NOTNULL(service.update_task(head, ACCOUNT_ENG, list("id" = task.id, "status" = "closed", "revision" = length(task.history))), "Payment requires a report.")
	var/list/report = list("id" = task.id, "status" = "review", "revision" = length(task.history), "comment" = "Inspected")
	author_app.alert_pending = FALSE
	service.notices.Cut()
	service.deliveries.Cut()
	author_pda.rings.Cut()
	program.session.act("update_task", report, volunteer, null)
	TEST_ASSERT_EQUAL(task.status, "review", "The volunteer can submit their report by PDA.")
	TEST_ASSERT(length(service.notices) == 1 && service.notices[1]["recipient"] == REF(head) && author_app.alert_pending, "The author who still heads the department must receive exactly one review notice in the tasks app.")
	TEST_ASSERT(length(author_pda.rings) == 1 && length(service.deliveries) == 1 && service.deliveries[1] == REF(author_pda), "The department alert must not duplicate the author's review message or ring.")
	TEST_ASSERT(findtext(service.notices[1]["message"], doctor.name) && !findtext(service.notices[1]["message"], report["comment"]), "The review notice must identify the new volunteer without including private report text.")
	posting = find_row(service.task_data(head, null), task.id)
	TEST_ASSERT(posting?["status"] == "review" && posting["target"] == doctor.name, "The author must see the new volunteer and the pending review.")
	TEST_ASSERT(!posting["comment"] && !posting["history"] && !posting["assignees"], "PDA progress must not include report text, private history or manifest references.")
	var/list/payment = list("id" = task.id, "status" = "closed", "revision" = length(task.history))
	TEST_ASSERT_NOTNULL(service.update_task(head, null, payment), "The author's PDA cannot approve a payment.")
	TEST_ASSERT_NOTNULL(service.update_task(doctor, null, payment), "A volunteer cannot accept their own report.")
	TEST_ASSERT_NOTNULL(service.update_task(doctor, ACCOUNT_ENG, payment), "Even promotion to head must not allow the volunteer to approve their own reward.")
	TEST_ASSERT_NULL(service.update_task(head, ACCOUNT_ENG, list("id" = task.id, "status" = "working", "revision" = length(task.history), "comment" = "Check storage too")), "The head can request more work.")
	posting = find_row(service.task_data(head, null), task.id)
	TEST_ASSERT(posting?["status"] == "rework" && posting["target"] == doctor.name && task.status == "working", "A return for revision must be distinct from an initial claim without changing the worker's actions.")
	report["revision"] = length(task.history)
	report["comment"] = "Storage checked"
	TEST_ASSERT_NULL(service.update_task(doctor, null, report), "The same volunteer can submit a revised report.")
	TEST_ASSERT_NOTNULL(service.update_task(head, ACCOUNT_ENG, payment), "Accepting the first report must not approve its replacement.")
	TEST_ASSERT(!payee.account_balance && budget.reserved_credits == 100, "Review must not pay out or release the hold.")
	payment["revision"] = length(task.history)
	TEST_ASSERT_NULL(service.update_task(head, ACCOUNT_ENG, payment), "The head can accept the current report.")
	TEST_ASSERT_NOTNULL(service.update_task(head, ACCOUNT_ENG, payment), "Payment cannot be repeated.")
	TEST_ASSERT(task.status == "closed" && budget.account_balance == 200 && !budget.reserved_credits, "Closing must settle the reserved reward once.")
	posting = find_row(service.task_data(head, null), task.id)
	TEST_ASSERT(posting?["status"] == "closed" && posting["target"] == doctor.name, "The author must still see the paid volunteer after completion.")
	var/datum/bank_account/first_volunteer = service.member_account(engineer)
	TEST_ASSERT(payee.account_balance == 100 && !first_volunteer.account_balance, "Only the volunteer who completed the work should be paid.")

	request["requestId"] = "cancel"
	TEST_ASSERT_NULL(service.create_task(head, ACCOUNT_ENG, request, reply), "Another task can be published with a new request ID.")
	var/datum/command_tablet_task/canceled = service.tasks[reply["taskId"]]
	TEST_ASSERT_NULL(service.update_task(engineer, null, list("id" = canceled.id, "status" = "claim", "revision" = length(canceled.history))), "A volunteer may take the second posting.")
	service.notices.Cut()
	TEST_ASSERT_NULL(service.update_task(engineer, null, list("id" = canceled.id, "status" = "release", "revision" = length(canceled.history), "comment" = "   ")), "A volunteer may leave the reason blank.")
	TEST_ASSERT(length(service.notices) == 1 && findtext(service.notices[1]["message"], "снова свободно") && !findtext(service.notices[1]["message"], "Причина отказа"), "An empty reason must not leave a placeholder in the author's notice.")
	TEST_ASSERT_NULL(service.update_task(engineer, null, list("id" = canceled.id, "status" = "claim", "revision" = length(canceled.history))), "A posting released without a reason must be available again.")
	service.notices.Cut()
	TEST_ASSERT_NULL(service.update_task(head, ACCOUNT_ENG, list("id" = canceled.id, "status" = "release", "revision" = length(canceled.history), "comment" = "Reassign")), "A head can return a posting to the board.")
	TEST_ASSERT(length(service.notices) == 1 && service.notices[1]["recipient"] == REF(engineer), "A forced return must notify the worker without reporting a voluntary withdrawal to the author.")
	TEST_ASSERT_NOTNULL(service.update_task(head, ACCOUNT_ENG, list("id" = canceled.id, "status" = "canceled", "revision" = length(canceled.history))), "Cancellation needs a reason.")
	TEST_ASSERT_NULL(service.update_task(head, ACCOUNT_ENG, list("id" = canceled.id, "status" = "canceled", "revision" = length(canceled.history), "comment" = "No longer needed")), "The head may cancel a funded task.")
	TEST_ASSERT(canceled.status == "canceled" && budget.account_balance == 200 && !budget.reserved_credits, "Cancellation must release the hold without charging the department.")
	posting = find_row(service.task_data(head, null), canceled.id)
	TEST_ASSERT(posting?["status"] == "canceled" && !length(posting["target"]), "A canceled posting without a worker must remain identifiable.")

/// Capture live data instead of sending it to a browser. Status-only updates have no task data.
/datum/tgui/command_tablet_test
	var/list/received

/datum/tgui/command_tablet_test/send_update(custom_data, force)
	if(initialized && !closing && (force || status >= UI_UPDATE))
		received = src_object.ui_data(user)

/datum/tgui/command_tablet_test/get_payload(custom_data, with_data, with_static_data)
	return list()

/// A report submitted from another device should reach the head without reopening the tablet.
/datum/unit_test/trade_hub/command_tablet_reward_refresh
	parent_type = /datum/unit_test/trade_hub/command_tablet_reward

/datum/unit_test/trade_hub/command_tablet_reward_refresh/Run()
	if(!setup_rewards())
		return
	var/mob/living/carbon/human/manager = service.record_mind(head).current
	ADD_TRAIT(manager, TRAIT_PRESERVE_UI_WITHOUT_CLIENT, TRAIT_SOURCE_UNIT_TESTS)
	var/obj/item/card/id/advanced/card = allocate(/obj/item/card/id/advanced)
	card.registered_name = manager.real_name
	card.set_account(service.member_account(head))
	TEST_ASSERT(manager.put_in_active_hand(card), "The head needs a personal ID.")
	var/obj/item/command_tablet/tablet = allocate(/obj/item/command_tablet, manager)
	TEST_ASSERT_NULL(tablet.session.login(manager, tablet), "The head must be signed in to the tablet.")
	var/list/reply = list()
	TEST_ASSERT_NULL(service.create_task(head, ACCOUNT_ENG, list("title" = "Inspection", "account" = ACCOUNT_ENG, "reward" = 100, "requestId" = "refresh"), reply), "The head must publish a task.")
	var/datum/command_tablet_task/task = service.tasks[reply["taskId"]]
	TEST_ASSERT_NULL(service.update_task(engineer, null, list("id" = task.id, "status" = "claim", "revision" = length(task.history))), "The volunteer must claim the reward.")
	tablet.session.act("set_view", list("page" = "tasks", "reference" = task.id), manager, tablet)
	var/datum/tgui/command_tablet_test/ui = allocate(__IMPLIED_TYPE__, manager, tablet, "CommandTablet")
	ui.window = allocate(/datum/tgui_window/spacepod_unit_test)
	ui.window.acquire_lock(ui)
	ui.opened_at = world.time
	ui.initialized = TRUE
	ui.set_autoupdate(FALSE)
	SStgui.on_open(ui)
	tablet.ui_interact(manager, ui)
	TEST_ASSERT_EQUAL(ui.received["tasks"][1]["status"], "working", "The head should initially see the active worker.")

	for(var/scenario in list("ready", "disabled", "opening"))
		ui.initialized = scenario != "opening"
		ui.status = scenario == "disabled" ? UI_DISABLED : UI_INTERACTIVE
		TEST_ASSERT_NULL(service.update_task(engineer, null, list("id" = task.id, "status" = "review", "revision" = length(task.history), "comment" = scenario)), "Report submission must succeed.")
		TEST_ASSERT_EQUAL(task.status, "review", "The server must commit the report before refreshing the head.")
		TEST_ASSERT_EQUAL(service.task_data(head, ACCOUNT_ENG, page = "tasks")[1]["status"], "review", "The list must agree with the detail view.")
		TEST_ASSERT(tablet.refresh_timer, "A report on a different device must queue the head's tablet.")
		deltimer(tablet.refresh_timer)
		tablet.refresh_ui()
		if(!ui.initialized)
			ui.on_message("ping/reply", list(), list())
		ui.process(1)
		var/list/row = ui.received["tasks"][1]
		TEST_ASSERT(row["status"] == "review" && row["canClose"] && row["comment"] == scenario, "The [scenario] window must show the current report after the next TGUI tick.")
		TEST_ASSERT(!ui.autoupdate, "The tablet must stop polling after delivery.")
		if(scenario != "opening")
			TEST_ASSERT_NULL(service.update_task(head, ACCOUNT_ENG, list("id" = task.id, "status" = "working", "revision" = length(task.history), "comment" = "Check once more")), "The head must be able to request another report.")
			deltimer(tablet.refresh_timer)
			tablet.refresh_ui()
			TEST_ASSERT_EQUAL(ui.received["tasks"][1]["status"], "working", "The tablet must show the return to work.")
	ui.close(can_be_suspended = FALSE)

/// Several workers can share a quota without sharing reports or spending another task's reserve.
/datum/unit_test/trade_hub/command_tablet_bulk_reward
	parent_type = /datum/unit_test/trade_hub/command_tablet_reward

/datum/unit_test/trade_hub/command_tablet_bulk_reward/Run()
	if(!setup_rewards())
		return
	var/list/request = list("title" = "Collect samples", "account" = ACCOUNT_ENG, "reward" = 3000000, "unitLimit" = 4, "requestId" = "samples")
	budget.account_balance = 12000000
	TEST_ASSERT_NOTNULL(service.create_task(head, ACCOUNT_ENG, request), "The ten-million limit applies to the whole posting even when fully funded.")
	budget.account_balance = 300
	request["reward"] = 25
	var/list/reply = list()
	TEST_ASSERT_NULL(service.create_task(head, ACCOUNT_ENG, request, reply), "The head can publish a per-unit reward.")
	var/id = reply["taskId"]
	TEST_ASSERT_EQUAL(budget.reserved_credits, 100, "The whole quota must be funded before publication.")
	var/datum/bank_account/engineer_account = service.member_account(engineer)
	var/datum/bank_account/doctor_account = service.member_account(doctor)
	var/list/first = list("id" = id, "status" = "review", "count" = 3, "revision" = service.task_data(engineer, null)[1]["revision"], "comment" = "Workshop")
	var/list/second = list("id" = id, "status" = "review", "count" = 2, "revision" = service.task_data(doctor, null)[1]["revision"])
	// A successor needs the review alert, while the original author still follows their posting.
	service.assignments -= REF(head)
	service.assignments[REF(doctor)] = ACCOUNT_ENG
	TEST_ASSERT_NULL(service.update_task(engineer, null, first), "An employee can report multiple units without taking the entire task.")
	TEST_ASSERT_EQUAL(length(service.notices), 2, "The new department head and the author each need one delivery notice.")
	var/list/by_recipient = list()
	for(var/list/notice as anything in service.notices)
		by_recipient[notice["recipient"]] = notice
	var/list/author_notice = by_recipient[REF(head)]
	TEST_ASSERT(author_notice?["program"] == "command_tasks" && findtext(author_notice["message"], engineer.name) && findtext(author_notice["message"], "3 шт."), "The original author must receive the worker and quantity in the PDA app.")
	TEST_ASSERT(!findtext(author_notice["message"], "Прежний исполнитель"), "A contributor is not a former worker just because the quota is still open.")
	TEST_ASSERT_NOTNULL(by_recipient[REF(doctor)], "The current head must still receive the review alert.")
	service.assignments -= REF(doctor)
	service.assignments[REF(head)] = ACCOUNT_ENG
	var/list/posting = find_row(service.task_data(head, null), id)
	var/list/progress = posting["contributors"]
	TEST_ASSERT(posting["status"] == "review" && length(progress) == 1 && progress[1]["name"] == engineer.name && progress[1]["pending"] == 3, "The author must see a pending contributor even before the quota fills.")
	TEST_ASSERT(!progress[1]["comment"] && !progress[1]["workerId"] && !progress[1]["id"], "Contributor progress must exclude private notes, manifest and report IDs.")
	var/list/own = service.task_data(engineer, null)[1]
	TEST_ASSERT_NULL(own["contributors"], "Workers must not receive the author's contributor list.")
	TEST_ASSERT_NOTNULL(service.update_task(engineer, null, list("id" = id, "status" = "review", "count" = 1, "revision" = own["revision"])), "A second pending report by the same worker is not allowed.")
	TEST_ASSERT_NOTNULL(service.update_task(doctor, null, second), "Pending units must count against the quota.")
	TEST_ASSERT_EQUAL(length(service.notices), 2, "Rejected and duplicate submissions must not trigger review notices.")
	second["count"] = 1
	TEST_ASSERT_NULL(service.update_task(doctor, null, second), "Another worker can still submit the last unit from their open PDA.")
	var/list/private_reports = service.task_data(doctor, null)[1]["reports"]
	TEST_ASSERT(length(private_reports) == 1 && private_reports[1]["workerId"] == REF(doctor), "A worker must see only their own report.")
	posting = find_row(service.task_data(head, null), id)
	TEST_ASSERT(posting?["ownPosting"] && posting["status"] == "review" && !posting["canReport"] && !length(posting["reports"]), "The author's PDA must show a fully pending quota without exposing submissions.")
	var/list/board = service.task_data(head, ACCOUNT_ENG)[1]
	TEST_ASSERT_EQUAL(length(board["reports"]), 2, "Both reports must be visible to the budget holder.")
	var/list/payment = list("id" = id, "status" = "accept", "revision" = board["revision"], "reportId" = own["reports"][1]["id"], "count" = 2)
	TEST_ASSERT_NOTNULL(service.update_task(engineer, null, payment), "A contributor cannot pay their own report.")
	TEST_ASSERT_NULL(service.update_task(head, ACCOUNT_ENG, payment), "The head may accept fewer units than reported.")
	progress = find_row(service.task_data(head, null), id)["contributors"]
	TEST_ASSERT(length(progress) == 2 && progress[1]["paid"] == 2 && !progress[1]["pending"] && progress[2]["name"] == doctor.name && progress[2]["pending"] == 1, "The author's view must track partial payments and pending units separately per worker.")
	TEST_ASSERT_NOTNULL(service.update_task(head, ACCOUNT_ENG, payment), "A partial payment settles its report exactly once.")
	payment["reportId"] = private_reports[1]["id"]
	TEST_ASSERT_NOTNULL(service.update_task(head, ACCOUNT_ENG, payment), "The head cannot accept more units than this worker reported.")
	payment["count"] = 1
	TEST_ASSERT_NULL(service.update_task(head, ACCOUNT_ENG, payment), "A decision on another report must not invalidate this report ID.")
	TEST_ASSERT(engineer_account.account_balance == 50 && doctor_account.account_balance == 25 && budget.reserved_credits == 25, "Only accepted units are paid, with one unit still funded.")

	TEST_ASSERT_NOTNULL(service.update_task(doctor, null, second), "Replaying an old submission cannot consume the remaining quota.")
	second["revision"] = service.task_data(doctor, null)[1]["revision"]
	TEST_ASSERT_NULL(service.update_task(doctor, null, second), "A paid worker can submit another batch.")
	board = service.task_data(head, ACCOUNT_ENG)[1]
	var/list/rejection = list("id" = id, "status" = "reject", "revision" = board["revision"], "reportId" = board["reports"][1]["id"], "comment" = "Damaged")
	TEST_ASSERT_NULL(service.update_task(head, ACCOUNT_ENG, rejection), "The head can return an unsuitable batch without paying.")
	progress = find_row(service.task_data(head, null), id)["contributors"]
	TEST_ASSERT(progress[2]["rejected"] && progress[2]["paid"] == 1 && !progress[2]["pending"], "A rejected repeat delivery must leave earlier credit visible.")
	second["revision"] = service.task_data(doctor, null)[1]["revision"]
	TEST_ASSERT_NULL(service.update_task(doctor, null, second), "A rejected unit must be available again.")
	TEST_ASSERT_NOTNULL(service.update_task(head, ACCOUNT_ENG, rejection), "An earlier decision must not affect a replacement report.")

	request["requestId"] = "other"
	request["unitLimit"] = 2
	TEST_ASSERT_NULL(service.create_task(head, ACCOUNT_ENG, request, reply), "A second posting can hold funds in the same budget.")
	board = find_row(service.task_data(head, ACCOUNT_ENG), id)
	TEST_ASSERT_NULL(service.update_task(head, ACCOUNT_ENG, list("id" = id, "status" = "canceled", "revision" = board["revision"], "comment" = "Enough samples")), "The head can cancel the outstanding unit.")
	TEST_ASSERT(budget.reserved_credits == 50 && budget.total_balance() == 225, "Cancellation must preserve prior payments and the other posting's hold.")
	var/datum/command_tablet_task/other = service.tasks[reply["taskId"]]
	own = find_row(service.task_data(engineer, null), other.id)
	TEST_ASSERT_NULL(service.update_task(engineer, null, list("id" = other.id, "status" = "review", "count" = 2, "revision" = own["revision"])), "The other posting must remain usable.")
	var/list/waiting = find_row(service.task_data(doctor, null), other.id)
	TEST_ASSERT(waiting["status"] == "review" && !waiting["canReport"] && !length(waiting["reports"]) && !length(waiting["history"]), "When all units are pending, other workers see a pause without private details.")
	board = find_row(service.task_data(head, ACCOUNT_ENG), other.id)
	TEST_ASSERT_NULL(service.update_task(head, ACCOUNT_ENG, list("id" = other.id, "status" = "accept", "count" = 2, "revision" = board["revision"], "reportId" = board["reports"][1]["id"])), "The last batch can be paid in full.")
	TEST_ASSERT(other.status == "closed" && !budget.reserved_credits && budget.account_balance == 175 && engineer_account.account_balance == 100, "Exhaustion must close the posting and settle the final units once.")
	progress = find_row(service.task_data(head, null), other.id)["contributors"]
	TEST_ASSERT(progress[1]["name"] == engineer.name && progress[1]["paid"] == 2 && !progress[1]["pending"], "The paid contributor must remain visible after the last report is cleared.")

/// A journal page must stop exposing rows as soon as its visible ledger changes.
/datum/unit_test/command_tablet_history_visibility/Run()
	var/datum/command_tablet_session/session = allocate(/datum/command_tablet_session)
	var/datum/command_tablet_service/previous = allocate(/datum/command_tablet_service)
	var/datum/command_tablet_service/current = allocate(/datum/command_tablet_service)
	previous.record_event("order", "Первичное согласование", "Previous")
	current.record_event("order", "Первичное согласование", "Current")
	for(var/index in 1 to 50)
		previous.record_event("order", "Update [index]", "Previous")
		current.record_event("order", "Update [index]", "Current")

	var/list/data = session.history_data(list(previous.history))
	TEST_ASSERT_EQUAL(length(data["history"]), 50, "Only the first 50 operations should be sent.")
	session.history_page = 1
	data = session.history_data(list(previous.history))
	TEST_ASSERT_EQUAL(length(data["history"]), 1, "The remaining operation must be available on the second page.")
	TEST_ASSERT_EQUAL(data["history"][1]["actor"], "Previous", "The page must initially belong to the previous ledger.")

	data = session.history_data(list(current.history))
	TEST_ASSERT_EQUAL(data["history"][1]["actor"], "Current", "Replacing a visible ledger of the same size must drop the previous page.")
	session.history_page = 0
	session.history_query = "пЕРВИЧНОЕ"
	data = session.history_data(list(current.history))
	TEST_ASSERT_EQUAL(length(data["history"]), 1, "A search must find the oldest operation outside the unfiltered first page.")
	TEST_ASSERT_EQUAL(data["history"][1]["actor"], "Current", "Search must return only the currently visible operation.")
