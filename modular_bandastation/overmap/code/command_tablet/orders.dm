/// Hold a direct purchase for the same maximum interval as a manual offer.
#define COMMAND_TABLET_HUB_RESERVE_TIME (60 MINUTES)

/// One requested item with its own quote, delivery and receipt under a shared order number.
/datum/command_tablet_order
	var/id
	/// Ordered line IDs shared by items in the same request; the first ID is the public order number.
	var/list/line_ids
	var/title
	var/count
	var/purchased = 0
	var/delivered = 0
	var/received = 0
	var/department_id
	/// Personal purchases stay bound to the account that placed the request.
	var/datum/weakref/payer_ref
	/// Registry key (type path or generated ID) and the unit price range shown to the requester.
	var/requested_pack
	var/min_price
	var/max_price
	/// Tablet role responsible for supplying the goods.
	var/supplier_role = ACCOUNT_CAR
	/// Cargo has committed to fulfilling this line with station supplies.
	var/station_stock = FALSE
	var/destination
	var/requester_ref
	var/requester_name
	var/recipient_ref
	var/recipient_name
	var/reason
	var/status = "submitted"
	var/datum/weakref/hub_ref
	/// Current offer by catalogue key. Each product has a separate quantity, remaining stock to buy and price.
	var/list/offer_items
	/// Agreed cost of the packages still to buy under this offer.
	var/offer_total = 0
	/// Charges retained across replacement offers, including for a canceled remainder.
	var/spent = 0
	/// Only the first line holds the limit for the entire request and the person who authorized it.
	var/auto_approve_limit
	/// Recheck spending authority before reserving funds on behalf of this person.
	var/datum/weakref/auto_approver
	var/expires
	var/reserved = 0
	/// Shared by the request via its first line. Retries must not flood the payer with alerts.
	COOLDOWN_DECLARE(funds_notice_cooldown)
	var/expiry_timer
	var/offer_revision = 0
	/// Per-operator counts survive delivery and retain the name used at the terminal.
	var/list/collectors
	/// Undelivered crates grouped by offer, product and operator.
	var/list/pickups = list()
	var/pickup_revision = 0
	/// All lines share the chronological journal. Each remembers its most recent event for per-line decisions.
	var/list/history = list()
	var/last_event_index

/datum/command_tablet_order/Destroy()
	if(expiry_timer)
		deltimer(expiry_timer)
	release_reservation()
	return ..()

/datum/command_tablet_order/proc/funding_account() as /datum/bank_account
	return department_id == COMMAND_TABLET_PERSONAL ? payer_ref?.resolve() : SSeconomy.get_dep_account(department_id)

/datum/command_tablet_order/proc/funding_name()
	return department_id == COMMAND_TABLET_PERSONAL ? "Личный счёт" : SSeconomy.department_accounts[department_id]

/datum/command_tablet_order/proc/release_reservation()
	if(reserved)
		var/datum/bank_account/account = funding_account()
		account?.release_credits(reserved)
		reserved = 0

/datum/command_tablet_order/proc/expire()
	expiry_timer = null
	if(status in list("proposed", "approved"))
		release_reservation()
		status = "offer_expired"
		if(requested_pack)
			hub_ref = null
			offer_items = null
			offer_total = 0
			expires = null
			append_event("Срок резерва истёк", null, "Остаток можно одобрить повторно.")
			if(GLOB.command_tablets.orders[id] == src)
				GLOB.command_tablets.notify_role(ACCOUNT_CAR, "Истёк резерв по заявке [label()]. Одобрите остаток для продолжения закупки.", tablet_alert = TRUE)
			return
		append_event("Срок предложения истёк", null, "Резерв освобождён.")
		if(GLOB.command_tablets.orders[id] == src)
			GLOB.command_tablets.notify_role(ACCOUNT_CAR, "Срок предложения по заявке [label()] истёк. Подготовьте новое предложение.", tablet_alert = TRUE)

/datum/command_tablet_order/proc/group_id()
	return line_ids?[1] || id

/datum/command_tablet_order/proc/label()
	return "№[group_id()] · [title]"

/// Append a shared journal event and refresh the tablets concerned by this request.
/datum/command_tablet_order/proc/append_event(event, actor, detail, whole_order = FALSE)
	history += list(list(
		"time" = round_timestamp("hh:mm"),
		"type" = event,
		"reason" = detail,
		"actor" = actor,
		"reference" = group_id(),
		"to" = line_ids && !whole_order ? title : null,
		"account" = department_id,
	))
	last_event_index = length(history)
	if(GLOB.command_tablets.orders[id] == src)
		GLOB.command_tablets.refresh_tablets(order = src)

/datum/command_tablet_service
	/// Departments with a leadership role that can receive an order.
	var/static/list/order_suppliers = list(
		ACCOUNT_CAR = "Снабжение",
		ACCOUNT_SCI = "Научный отдел",
		ACCOUNT_ENG = "Инженерный отдел",
		ACCOUNT_MED = "Медицинский отдел",
		ACCOUNT_SEC = "Служба безопасности",
		ACCOUNT_SRV = "Сервисный отдел",
		ACCOUNT_EXP = "Экспедиционный отдел",
		COMMAND_TABLET_CAPTAIN = "Командование",
	)

/** Check the same stock, personal restrictions and station price at submission and approval. */
/datum/command_tablet_service/proc/hub_order_price(obj/machinery/trade_hub_core/hub, pack_type, personal)
	var/datum/supply_pack/pack = SSshuttle.trade_hub_supply_packs[pack_type]
	if(!hub.has_available_pack(pack_type, pack, hub.nt_reputation) || (personal && !hub.is_public_order_pack(pack)))
		return null
	return hub.purchase_price(pack.get_cost(), hub.nt_reputation)

/// Group offers by registry key. On submission recheck only the products in the request.
/datum/command_tablet_service/proc/catalog_ranges(personal, list/pack_types)
	var/list/ranges = list()
	for(var/obj/machinery/trade_hub_core/hub as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/trade_hub_core))
		if(hub.get_trade_reason())
			continue
		for(var/pack_type in pack_types || hub.stock)
			var/price = hub_order_price(hub, pack_type, personal)
			if(!price)
				continue
			var/list/entry = ranges[pack_type]
			if(entry)
				entry["price"] = min(entry["price"], price)
				entry["maxPrice"] = max(entry["maxPrice"], price)
			else
				var/datum/supply_pack/pack = SSshuttle.trade_hub_supply_packs[pack_type]
				entry = list("id" = "[pack_type]", "name" = pack.name, "price" = price, "maxPrice" = price)
				if(!pack_types)
					describe_order_pack(entry, pack, hub.groups[pack_type])
				ranges[pack_type] = entry
	return ranges

/// Validate the source and supplier before publishing a request or returning its ID to the submitting UI.
/datum/command_tablet_service/proc/create_order(datum/record/crew/member, role, list/params, list/reply)
	var/department = params["department"] || (role == COMMAND_TABLET_CAPTAIN ? ACCOUNT_COM : role)
	var/personal = department == COMMAND_TABLET_PERSONAL
	var/supplier = isnull(params["supplier"]) ? ACCOUNT_CAR : params["supplier"]
	var/destination = command_tablet_text(params["destination"], 120)
	if(!istext(department) || (!personal && !(department in SSeconomy.department_accounts)))
		return "Выберите счёт для заказа."
	var/datum/bank_account/payer = personal ? member_account(member) : null
	if(personal && (!payer || supplier != ACCOUNT_CAR))
		return "Личный заказ доступен владельцу счёта через отдел снабжения."
	if(!istext(supplier) || !(supplier in order_suppliers) || (supplier != ACCOUNT_CAR && supplier == department_role(department)))
		return "Выберите другой отдел для исполнения заявки."
	if(!length(destination))
		return "Укажите место выдачи."
	var/catalog = params["catalog"] == TRUE
	if(!isnull(params["hub"]) || (catalog && supplier != ACCOUNT_CAR) || (personal && !catalog))
		return "Для закупки через снабжение выберите товары из каталога."
	var/limit = command_tablet_number(params["autoApproveLimit"])
	if(!isnull(params["autoApproveLimit"]) && (catalog || supplier != ACCOUNT_CAR || !limit))
		return "Для автосогласования закупки укажите целый положительный лимит в кредитах."
	var/warden_order = !role && can_order_security(member, department, supplier)
	var/needs_review = !personal && !can_manage_order_budget(role, department) && !warden_order
	var/self_request = personal || needs_review || !role
	var/datum/record/crew/recipient = self_request ? member : crew_member(params["recipient"])
	if(!self_request && !isnull(params["recipient"]) && (!recipient || !allows_employee(role, recipient)))
		return "Выбранный получатель недоступен вашему отделу."
	var/list/items = ("items" in params) ? params["items"] : list(params)
	if(!islist(items) || !length(items) || length(items) > 20)
		return "Укажите от 1 до 20 позиций."
	var/list/validated_items = list()
	var/list/selected = list()
	for(var/list/item as anything in items)
		if(!islist(item))
			return "Укажите товар и количество в каждой позиции."
		var/count = command_tablet_number(item["count"])
		if(!count || count > 100)
			return "Укажите товар и количество от 1 до 100 в каждой позиции."
		var/pack_id = item["pack"]
		if(!catalog)
			var/title = command_tablet_text(item["title"], 120)
			if(!length(title) || !isnull(pack_id) || !isnull(item["unitPrice"]) || !isnull(item["minPrice"]) || !isnull(item["maxPrice"]))
				return "Укажите название для каждой позиции или выберите товары из каталога."
			validated_items += list(list("title" = title, "count" = count))
			continue
		if(!istext(pack_id) || !isnull(item["unitPrice"]) || !isnull(item["hub"]))
			return "Выберите товар из каталога для каждой позиции."
		var/pack_type = text2path(pack_id) || pack_id
		if(selected[pack_type])
			return "Объедините одинаковые товары в одну позицию."
		selected[pack_type] = list("count" = count, "pack" = pack_type, "minPrice" = item["minPrice"], "maxPrice" = item["maxPrice"])
	if(catalog)
		var/list/ranges = catalog_ranges(personal, selected)
		for(var/pack_type in selected)
			var/list/entry = ranges[pack_type]
			if(!entry)
				return "Товар недоступен для этой закупки. Обновите каталог."
			var/list/item = selected[pack_type]
			if(item["minPrice"] != entry["price"] || item["maxPrice"] != entry["maxPrice"])
				return "Цены на товар «[entry["name"]]» изменились. Обновите каталог."
			item["title"] = entry["name"]
			validated_items += list(item)

	var/group_id = new_id()
	var/list/line_ids = length(validated_items) > 1 ? list() : null
	var/list/group_history
	var/reason = command_tablet_text(params["reason"], 400)
	for(var/index in 1 to length(validated_items))
		var/list/item = validated_items[index]
		var/datum/command_tablet_order/order = new
		order.id = index == 1 ? group_id : "[group_id].[index]"
		if(line_ids)
			line_ids += order.id
			order.line_ids = line_ids
			group_history ||= order.history
			order.history = group_history
		order.title = item["title"]
		order.count = item["count"]
		order.department_id = department
		if(personal)
			order.payer_ref = WEAKREF(payer)
		if(catalog)
			order.requested_pack = item["pack"]
			order.min_price = item["minPrice"]
			order.max_price = item["maxPrice"]
		order.supplier_role = supplier
		order.destination = destination
		if(recipient)
			order.recipient_ref = REF(recipient)
			order.recipient_name = recipient.name
		order.requester_ref = REF(member)
		order.requester_name = member.name
		order.reason = reason
		if(needs_review)
			order.status = "department_review"
		orders[order.id] = order
	var/datum/command_tablet_order/first = orders[group_id]
	first.auto_approve_limit = limit
	if(limit && !needs_review)
		first.auto_approver = WEAKREF(member)
	if(reply)
		reply["orderId"] = group_id
	if(needs_review)
		first.append_event("Запрошено согласование отдела", member.name, reason, whole_order = TRUE)
		notify_order_reviewers(first, "Заявка №[group_id] на согласование от [member.name]: [first.summary()].", TRUE, exclude = member)
		return null
	first.append_event("Заявка отправлена", member.name, reason, whole_order = TRUE)
	submit_order(first)
	return null

/datum/command_tablet_order/proc/summary()
	return line_ids ? "[title] и ещё [length(line_ids) - 1] поз." : "[title], [count] шт."

/// Forward every line after one departmental decision and send the supplier a single notification.
/datum/command_tablet_service/proc/submit_order(datum/command_tablet_order/order)
	var/next_status = order.supplier_role == ACCOUNT_CAR ? "submitted" : "awaiting_supplier"
	for(var/line_id in order.line_ids || list(order.id))
		var/datum/command_tablet_order/line = orders[line_id]
		line.status = next_status
	notify_role(order.supplier_role, "Новая заявка №[order.id]: [order.summary()] · [order.destination].", tablet_alert = TRUE)

/// Notify both the current head of the requesting department and the individual concerned, once each.
/datum/command_tablet_service/proc/notify_order_source(datum/command_tablet_order/order, member_id, message, tablet_alert)
	var/datum/record/crew/member = crew_member(member_id)
	if(order.department_id != COMMAND_TABLET_PERSONAL)
		notify_role(department_role(order.department_id), message, tablet_alert, exclude = member)
	if(member)
		notify_member(member, message, tablet_alert && order.department_id != COMMAND_TABLET_PERSONAL, program_name = "command_orders")

/// Departmental decisions and manual quotes also reach the wardens who can act on them.
/datum/command_tablet_service/proc/notify_order_reviewers(datum/command_tablet_order/order, message, tablet_alert, datum/record/crew/exclude)
	notify_role(department_role(order.department_id), message, tablet_alert, exclude)
	if(order.department_id != ACCOUNT_SEC || order.supplier_role != ACCOUNT_CAR)
		return
	for(var/datum/record/crew/member as anything in GLOB.manifest.general)
		if(member != exclude && istype(record_mind(member)?.assigned_role, /datum/job/warden) && get_role(member) != ACCOUNT_SEC)
			notify_member(member, message, program_name = "command_orders")

/datum/command_tablet_service/proc/manages_cargo(role)
	return role == ACCOUNT_CAR || role == COMMAND_TABLET_CAPTAIN

/datum/command_tablet_service/proc/can_manage_order_budget(role, department_id)
	return can_spend(role, department_id) || (department_id == ACCOUNT_CAR && manages_cargo(role))

/// A warden's PDA may authorize Security purchases through Cargo, without gaining a tablet role.
/datum/command_tablet_service/proc/can_order_security(datum/record/crew/member, department_id, supplier)
	if(department_id != ACCOUNT_SEC || supplier != ACCOUNT_CAR)
		return FALSE
	return (member in GLOB.manifest.general) && istype(record_mind(member)?.assigned_role, /datum/job/warden)

/datum/command_tablet_service/proc/is_order_payer(datum/command_tablet_order/order, datum/record/crew/member)
	if(order.department_id != COMMAND_TABLET_PERSONAL || order.requester_ref != REF(member))
		return FALSE
	var/datum/bank_account/payer = order.funding_account()
	return payer && payer == member_account(member)

/datum/command_tablet_order/proc/can_review(manages_budget)
	return status == "department_review" && manages_budget && id == group_id()

/// Once a crate has been purchased, all remaining deliveries use the existing purchase and receipt accounting.
/datum/command_tablet_order/proc/can_accept()
	if(supplier_role == ACCOUNT_CAR)
		return !requested_pack && !purchased && (status in list("submitted", "offer_expired", "revision_requested"))
	return status == "awaiting_supplier"

/// Cargo can revise a quote for the remaining unpurchased packages.
/datum/command_tablet_order/proc/can_quote()
	return !requested_pack && supplier_role == ACCOUNT_CAR && purchased < count && (status in list("submitted", "proposed", "approved", "offer_expired", "revision_requested"))

/** Cargo can authorize a catalogue request or renew its unpaid remainder. */
/datum/command_tablet_order/proc/can_approve_hub()
	return requested_pack && (status == "submitted" || status == "offer_expired")

/// Cargo can redirect an outstanding catalogue line even if its original hub disappeared.
/datum/command_tablet_order/proc/can_change_hub()
	return requested_pack && status == "approved" && expires > world.time && purchased < count

/// Only outstanding boxes under a live approval are available at the terminal.
/datum/command_tablet_order/proc/has_approved_pickup()
	return supplier_role == ACCOUNT_CAR && status == "approved" && expires > world.time && purchased < count && hub_ref?.resolve()

/// A requesting department can withdraw an internal order until its supplier marks it ready.
/datum/command_tablet_order/proc/can_cancel(is_cargo, manages_budget)
	if(supplier_role == ACCOUNT_CAR)
		if(requested_pack)
			return (manages_budget || is_cargo) && (can_approve_hub() || status == "approved")
		return (manages_budget || is_cargo) && (can_quote() || (station_stock && status == "in_progress"))
	return manages_budget && (status in list("awaiting_supplier", "in_progress"))

/// Apply a request, supplier or payment decision after checking the actor and current line state.
/datum/command_tablet_service/proc/act_order(action, datum/record/crew/member, role, list/params, mob/user)
	var/order_id = params["id"]
	if(!istext(order_id))
		return "Заявка недоступна."
	var/datum/command_tablet_order/order = orders[order_id]
	if(!order)
		return "Заявка недоступна."
	var/manages_budget = can_manage_order_budget(role, order.department_id) || is_order_payer(order, member)
	var/reviewer = manages_budget || (!role && can_order_security(member, order.department_id, order.supplier_role))
	var/cargo_order = order.supplier_role == ACCOUNT_CAR
	var/approves_price = cargo_order && reviewer
	var/is_cargo = cargo_order && manages_cargo(role)
	var/is_supplier = role == order.supplier_role || is_cargo
	var/comment = command_tablet_text(params["comment"], 400)
	var/datum/bank_account/account = order.funding_account()
	switch(action)
		if("review_order")
			var/approve = params["approve"]
			if(!order.can_review(reviewer) || !isnum(approve) || !(approve in list(TRUE, FALSE)))
				return "Рассмотрение заявки недоступно."
			if(!approve && !length(comment))
				return "Укажите причину отказа."
			if(approve && !isnull(params["autoApproveLimit"]))
				if(!order.auto_approve_limit || params["autoApproveLimit"] != order.auto_approve_limit)
					return "Проверьте лимит автосогласования заявки."
				order.auto_approver = WEAKREF(member)
			else
				order.auto_approve_limit = null
			// The same decision covers both the department budget and procurement.
			if(approve && is_cargo && order.requested_pack)
				return approve_hub_order(order, member, params["selections"])
			var/event = approve ? "Отдел согласовал заявку" : "Отдел отклонил заявку"
			order.append_event(event, member.name, comment, whole_order = TRUE)
			if(approve)
				submit_order(order)
			else
				for(var/line_id in order.line_ids || list(order.id))
					var/datum/command_tablet_order/line = orders[line_id]
					line.status = "rejected"
			var/datum/record/crew/requester = crew_member(order.requester_ref)
			if(requester)
				notify_member(requester, approve ? "Заявка №[order.id] направлена в отдел «[order_suppliers[order.supplier_role]]»." : "Заявка №[order.id] отклонена. [comment]", program_name = "command_orders")
		if("accept_order", "decline_order")
			var/accepted = action == "accept_order"
			if(!is_supplier || (accepted ? !order.can_accept() : order.status != "awaiting_supplier"))
				return "Эту заявку может рассмотреть только руководитель отдела-исполнителя."
			if(!accepted && !length(comment))
				return "Укажите причину отказа."
			order.status = accepted ? "in_progress" : "supplier_declined"
			var/event = accepted ? "Заявка принята в работу" : "Отдел отказал в поставке"
			if(is_cargo && accepted)
				order.station_stock = TRUE
				event = "Снабжение выдаст со станции"
				if(order.expiry_timer)
					deltimer(order.expiry_timer)
					order.expiry_timer = null
				order.hub_ref = null
				order.offer_items = null
				order.offer_total = 0
				order.expires = null
			order.append_event(event, member.name, comment)
			notify_order_source(order, order.requester_ref, "Заявка [order.label()] · [event]. [comment]", TRUE)
			if(order.station_stock)
				try_auto_approve(order)
		if("fulfill_order")
			if(!is_supplier || order.status != "in_progress")
				return "Этот заказ недоступен для выдачи."
			order.delivered = order.count
			order.status = "ready"
			order.append_event("Заказ готов к выдаче", member.name, "[order.count] шт. · [order.destination]")
			notify_order_source(order, order.recipient_ref, "Заказ [order.label()] готов к выдаче: [order.count] шт. · [order.destination].", TRUE)
		if("approve_hub_order")
			if(!is_cargo || !order.can_approve_hub())
				return "Закупка по каталогу недоступна."
			return approve_hub_order(order, member, params["selections"])
		if("change_order_hub")
			if(!is_cargo || !order.can_change_hub())
				return "Смена узла для этой позиции недоступна."
			return change_order_hub(order, member, params)
		if("propose_order")
			if(!is_cargo)
				return "Согласование недоступно."
			return propose_order(order, member, params, user)
		if("approve_order")
			if(!approves_price || order.status != "proposed" || params["offerRevision"] != order.offer_revision || order.expires <= world.time || !order.hub_ref?.resolve())
				return "Предложение уже недоступно."
			var/amount = order.offer_total
			if(!account?.reserve_credits(amount))
				return "Недостаточно свободных средств для резерва."
			order.approve(member, comment)
			notify_role(ACCOUNT_CAR, "Заявка [order.label()] согласована. Лимит [amount] кр.", tablet_alert = TRUE)
		if("cancel_order")
			if(!order.can_cancel(is_cargo, manages_budget || (reviewer && order.requester_ref == REF(member))))
				return "Отмена недоступна."
			order.status = "canceled"
			if(cargo_order && !order.station_stock)
				if(order.expiry_timer)
					deltimer(order.expiry_timer)
					order.expiry_timer = null
				order.release_reservation()
				order.append_event("Остаток отменён", member.name, comment)
				try_auto_approve(order)
			else
				order.append_event("Заказ отменён", member.name, comment)
				if(is_supplier)
					notify_order_source(order, order.requester_ref, "Заказ [order.label()] отменён исполнителем. [comment]", TRUE)
				else
					notify_role(order.supplier_role, "Заказ [order.label()] отменён заказчиком. [comment]", tablet_alert = TRUE)
		if("return_order")
			if(!approves_price || order.status != "proposed" || params["offerRevision"] != order.offer_revision || order.expires <= world.time)
				return "Предложение недоступно для пересмотра."
			order.status = "revision_requested"
			deltimer(order.expiry_timer)
			order.expiry_timer = null
			order.expires = null
			order.append_event("Запрошен пересмотр", member.name, comment)
			notify_role(ACCOUNT_CAR, "Заявка [order.label()] возвращена на пересмотр. [comment]", tablet_alert = TRUE)
		if("dispatch_order")
			var/count = command_tablet_number(params["count"])
			if(!is_cargo || !count || count > order.purchased - order.delivered)
				return "Укажите количество закупленного груза."
			var/source = ""
			if(length(order.pickups))
				var/pickup_id = params["pickup"]
				var/list/pickup = istext(pickup_id) ? order.pickups[pickup_id] : null
				if(!pickup || count > pickup["remaining"] || params["expectedRevision"] != pickup["revision"])
					return "Партия изменилась. Уточните узел и количество доставленного груза."
				pickup["remaining"] -= count
				pickup["revision"] = ++order.pickup_revision
				source = " · [pickup["pack"]] · [pickup["hub"]]"
				if(!pickup["remaining"])
					order.pickups -= pickup_id
			var/needs_receipt = order.delivered == order.received
			order.delivered += count
			if(order.delivered == order.count)
				order.status = "ready"
			order.append_event("Доставлен груз", member.name, "[count] шт.[source] · [order.destination]")
			notify_order_source(order, order.recipient_ref, "Груз заявки [order.label()] готов к выдаче: [count] шт. · [order.destination].", needs_receipt)
		if("receive_order")
			var/count = command_tablet_number(params["count"])
			if((!manages_budget && REF(member) != order.recipient_ref) || !count || count > order.delivered - order.received)
				return "Укажите количество доставленного груза."
			if(!isnum(params["expectedReceived"]) || params["expectedReceived"] != order.received)
				return "Часть груза уже получена. Проверьте остаток."
			order.received += count
			if(order.received == order.count)
				order.status = "received"
				if(!cargo_order || order.station_stock)
					notify_role(order.supplier_role, "Заказ [order.label()] получен.", tablet_alert = TRUE)
			order.append_event("Груз получен", member.name, "[count] шт. [comment]")
		else
			return "Неизвестное действие."
	return null

/// A price change must never expand the range authorized by the requester and budget owner.
/datum/command_tablet_service/proc/available_order_price(datum/command_tablet_order/line, obj/machinery/trade_hub_core/hub)
	if(!hub || hub.get_trade_reason())
		return null
	var/price = hub_order_price(hub, line.requested_pack, line.department_id == COMMAND_TABLET_PERSONAL)
	if(price && price >= line.min_price && price <= line.max_price)
		return price
	return null

/// Bind only unpurchased packages to the new quote. Existing pickups retain their original revision.
/datum/command_tablet_order/proc/set_catalog_hub(obj/machinery/trade_hub_core/hub, price)
	var/remaining = count - purchased
	hub_ref = WEAKREF(hub)
	offer_items = list()
	offer_items[requested_pack] = list("id" = "[requested_pack]", "pack" = title, "count" = remaining, "remaining" = remaining, "unitPrice" = price)
	offer_total = remaining * price
	offer_revision++
	reserved = offer_total

/// Keep the current deadline and adjust only this line's share of the existing hold.
/datum/command_tablet_service/proc/change_order_hub(datum/command_tablet_order/order, datum/record/crew/member, list/params)
	var/remaining = order.count - order.purchased
	if(params["offerRevision"] != order.offer_revision || params["remaining"] != remaining)
		return "Узел или остаток заявки изменился. Проверьте позицию."
	var/obj/machinery/trade_hub_core/hub = find_trade_hub(params["hub"])
	var/obj/machinery/trade_hub_core/previous = order.hub_ref?.resolve()
	if(hub && hub == previous)
		return "Выберите другой торговый узел."
	var/price = available_order_price(order, hub)
	if(!price || price != params["unitPrice"])
		return "Цена или наличие товара изменились. Проверьте узел."
	var/datum/bank_account/account = order.funding_account()
	if(!account)
		return "Счёт заказчика недоступен."
	var/difference = remaining * price - order.reserved
	if(difference > 0 && !account.reserve_credits(difference))
		return "Недостаточно средств. Для смены узла нужно дополнительно зарезервировать [difference] кр."
	if(difference < 0 && !account.release_credits(-difference))
		return "Не удалось уменьшить резерв заявки."
	order.set_catalog_hub(hub, price)
	order.append_event("Изменён узел закупки", member.name, "[previous?.name || "Прежний узел недоступен"] → [hub.name] · [remaining] × [price] кр. · резерв [order.reserved] кр.")
	return null

/** Match selections in request order and check all sources before placing a single hold. */
/datum/command_tablet_service/proc/approve_hub_order(datum/command_tablet_order/order, datum/record/crew/member, list/selections)
	if(!islist(selections))
		return "Выберите узел для каждой позиции."
	var/list/hubs = SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/trade_hub_core)
	var/list/pending = list()
	var/total = 0
	for(var/line_id in order.line_ids || list(order.id))
		var/datum/command_tablet_order/line = orders[line_id]
		if(line.status != order.status)
			continue
		if(length(selections) <= length(pending))
			return "Выберите узел для каждой позиции."
		var/list/selection = selections[length(pending) + 1]
		if(!islist(selection) || selection["id"] != line.id || !istext(selection["hub"]))
			return "Проверьте выбранные узлы и состав заявки."
		if(!isnum(selection["offerRevision"]) || selection["offerRevision"] != line.offer_revision)
			return "Заявка изменилась. Проверьте выбранные узлы."
		var/obj/machinery/trade_hub_core/hub = locate(selection["hub"]) in hubs
		var/price = available_order_price(line, hub)
		if(!price || price != selection["unitPrice"])
			return "Цена или наличие товара «[line.title]» изменились. Проверьте узел."
		pending[line] = list("hub" = hub, "price" = price)
		total += (line.count - line.purchased) * price
	if(length(pending) != length(selections))
		return "Проверьте состав заявки."
	var/datum/bank_account/account = order.funding_account()
	if(!account)
		return "Счёт заказчика недоступен."
	if(!account.reserve_credits(total))
		var/datum/command_tablet_order/first = orders[order.group_id()]
		if(COOLDOWN_FINISHED(first, funds_notice_cooldown))
			COOLDOWN_START(first, funds_notice_cooldown, 30 SECONDS)
			notify_order_source(order, order.requester_ref, "Заявка №[first.id] ждёт одобрения. На счёте «[order.funding_name()]» не хватает средств для закупки на [total] кр. После пополнения сообщите снабжению.", FALSE)
		return "Заявка №[first.id] ждёт одобрения. Недостаточно средств для резерва [total] кр. Выберите узел дешевле или повторите после пополнения."
	var/list/sources = list()
	for(var/datum/command_tablet_order/line as anything in pending)
		var/obj/machinery/trade_hub_core/hub = pending[line]["hub"]
		var/price = pending[line]["price"]
		var/remaining = line.count - line.purchased
		line.set_catalog_hub(hub, price)
		line.status = "approved"
		line.expires = world.time + COMMAND_TABLET_HUB_RESERVE_TIME
		line.expiry_timer = addtimer(CALLBACK(line, TYPE_PROC_REF(/datum/command_tablet_order, expire)), COMMAND_TABLET_HUB_RESERVE_TIME, TIMER_STOPPABLE)
		sources += "[line.title] · [hub.name] · [remaining] × [price] кр."
	order.append_event("Закупка одобрена", member.name, "Зарезервировано [total] кр. [jointext(sources, ", ")]", whole_order = TRUE)
	notify_order_source(order, order.requester_ref, "Закупка по заявке №[order.group_id()] одобрена. Зарезервировано [total] кр.", FALSE)
	return null

/// Apply this line's share of a successful reservation.
/datum/command_tablet_order/proc/approve(datum/record/crew/member, comment, automatic = FALSE)
	reserved = offer_total
	status = "approved"
	append_event(automatic ? "Цена согласована автоматически" : "Лимит согласован", member.name, "[reserved] кр. [comment]")

/// Wait for the full price, then reserve all outstanding proposals together or leave them for manual review.
/datum/command_tablet_service/proc/try_auto_approve(datum/command_tablet_order/order)
	var/datum/command_tablet_order/first = orders[order.group_id()]
	if(!first?.auto_approve_limit)
		return FALSE
	var/datum/record/crew/approver = first.auto_approver?.resolve()
	// Recheck both the current tablet assignment and the independent PDA authority.
	if(!approver || first.supplier_role != ACCOUNT_CAR)
		return FALSE
	if(!can_manage_order_budget(get_role(approver), first.department_id) && !can_order_security(approver, first.department_id, first.supplier_role))
		return FALSE
	var/list/pending = list()
	var/total = 0
	var/to_reserve = 0
	for(var/line_id in first.line_ids || list(first.id))
		var/datum/command_tablet_order/line = orders[line_id]
		total += line.spent + line.reserved
		if(line.station_stock || line.status == "canceled" || line.purchased == line.count)
			continue
		if(!(line.status in list("proposed", "approved")) || line.expires <= world.time || !line.hub_ref?.resolve())
			return FALSE
		if(line.status == "proposed")
			pending += line
			to_reserve += line.offer_total
	if(!to_reserve || total + to_reserve > first.auto_approve_limit)
		return FALSE
	var/datum/bank_account/account = first.funding_account()
	if(!account?.reserve_credits(to_reserve))
		return FALSE
	for(var/datum/command_tablet_order/line as anything in pending)
		line.approve(approver, automatic = TRUE)
	var/message = "Заявка №[first.id] согласована автоматически. Зарезервировано [to_reserve] кр."
	// Cargo can be the supplier, the paying department and the requester on the same order.
	var/datum/record/crew/requester = crew_member(first.requester_ref)
	notify_role(ACCOUNT_CAR, message, tablet_alert = TRUE, exclude = requester)
	if(first.department_id != ACCOUNT_CAR)
		notify_role(department_role(first.department_id), message, exclude = requester)
	if(requester)
		notify_member(requester, message, tablet_alert = get_role(requester) == ACCOUNT_CAR, program_name = "command_orders")
	return TRUE

/// Validate the entire replacement before releasing money or invalidating the existing offer.
/datum/command_tablet_service/proc/propose_order(datum/command_tablet_order/order, datum/record/crew/member, list/params, mob/user)
	if(!order.can_quote())
		return "Для этого заказа предложение цены недоступно."
	var/hub_id = params["hub"]
	var/minutes = command_tablet_number(params["minutes"])
	if(!istext(hub_id) || !minutes || minutes > 60)
		return "Укажите узел и срок до 60 минут."
	var/list/items = params["items"]
	if(!islist(items) || !length(items) || length(items) > 20 || !isnum(params["offerRevision"]) || params["offerRevision"] != order.offer_revision)
		return "Проверьте состав и версию предложения."
	var/obj/machinery/trade_hub_core/hub = find_trade_hub(hub_id)
	if(!hub?.ensure_catalog())
		return "Этот узел недоступен."
	var/reputation = hub.get_reputation(user)
	var/list/offer_items = list()
	var/list/descriptions = list()
	var/total = 0
	var/remaining = order.count - order.purchased
	for(var/list/item as anything in items)
		if(!islist(item) || !istext(item["pack"]))
			return "Выберите товар для каждой позиции."
		var/count = command_tablet_number(item["count"])
		var/unit_price = command_tablet_number(item["unitPrice"])
		if(!count || count > remaining || !unit_price)
			return "Проверьте количество и цену каждой позиции."
		var/pack_id = item["pack"]
		var/pack_type = text2path(pack_id) || pack_id
		var/datum/supply_pack/pack = SSshuttle.trade_hub_supply_packs[pack_type]
		if(!hub.has_available_pack(pack_type, pack, reputation))
			return "Этот товар сейчас недоступен в выбранном узле."
		if(offer_items[pack_type])
			return "Объедините одинаковые товары в одну позицию."
		offer_items[pack_type] = list("id" = "[pack_type]", "pack" = pack.name, "count" = count, "remaining" = count, "unitPrice" = unit_price)
		remaining -= count
		total += count * unit_price
		descriptions += "[pack.name] × [count] по [unit_price] кр."
	if(remaining)
		return "Количество товаров должно совпадать с остатком по заявке."
	var/needs_approval = order.status != "proposed" || order.expires <= world.time
	order.release_reservation()
	if(order.expiry_timer)
		deltimer(order.expiry_timer)
	order.status = "proposed"
	order.offer_revision++
	order.offer_items = offer_items
	order.offer_total = total
	order.hub_ref = WEAKREF(hub)
	order.expires = world.time + (minutes MINUTES)
	order.expiry_timer = addtimer(CALLBACK(order, TYPE_PROC_REF(/datum/command_tablet_order, expire)), minutes MINUTES, TIMER_STOPPABLE)
	order.append_event("Выставлено предложение", member.name, "[hub.name] · [jointext(descriptions, ", ")] · итого [total] кр.")
	if(try_auto_approve(order))
		return null
	var/message = "Для заявки [order.label()] выставлено предложение."
	notify_order_reviewers(order, message, needs_approval)
	if(order.department_id == ACCOUNT_CAR)
		notify_role(COMMAND_TABLET_CAPTAIN, message, tablet_alert = needs_approval)
	return null

/datum/command_tablet_service/proc/department_role(department_id)
	if(department_id == ACCOUNT_COM)
		return COMMAND_TABLET_CAPTAIN
	if(department_id == ACCOUNT_CIV)
		return ACCOUNT_SRV
	return department_id

/** Cargo managers and payroll cargo technicians may collect any approved purchase. */
/datum/command_tablet_service/proc/can_collect_order(datum/record/crew/member)
	if(!member)
		return FALSE
	if(manages_cargo(get_role(member)))
		return TRUE
	var/datum/bank_account/account = member_account(member)
	return istype(account?.account_job, /datum/job/cargo_technician)

/// Resolve the approved product at the issuing hub for the current operator.
/proc/command_tablet_get_purchase(mob/user, obj/machinery/trade_hub_core/core, pack_type, order_id, token) as /datum/command_tablet_order
	if(!istext(order_id) || !istext(token))
		return null
	var/datum/command_tablet_service/service = GLOB.command_tablets
	var/datum/command_tablet_order/order = service.orders[order_id]
	if(order?.status == "approved" && order.hub_ref?.resolve() == core && order.offer_items?[pack_type] && order.purchase_token(pack_type) == token && service.can_collect_order(service.authenticated_member(user)))
		return order
	return null

/// Give the terminal one purchase action per outstanding product.
/proc/command_tablet_purchase_data(mob/user, obj/machinery/trade_hub_core/core)
	var/list/available_orders = list()
	var/datum/command_tablet_service/service = GLOB.command_tablets
	if(!service.can_collect_order(service.authenticated_member(user)))
		return available_orders
	for(var/order_id in service.orders)
		var/datum/command_tablet_order/order = service.orders[order_id]
		if(!order.has_approved_pickup() || order.hub_ref?.resolve() != core)
			continue
		for(var/pack_type in order.offer_items)
			var/list/item = order.offer_items[pack_type]
			if(!item["remaining"])
				continue
			available_orders += list(list(
				"id" = order.id,
				"groupId" = order.group_id(),
				"title" = order.title,
				"pack" = item["id"],
				"token" = order.purchase_token(pack_type),
				"agreed_price" = item["unitPrice"],
				"direct" = !!order.requested_pack,
				"remaining" = item["remaining"],
				"department" = order.funding_name(),
				"destination" = order.destination,
				"recipientName" = order.recipient_name,
			))
	return available_orders

/// Bind a purchase to a specific product, revision and remaining quantity.
/datum/command_tablet_order/proc/purchase_token(pack_type)
	return "[id]:[offer_revision]:[pack_type]:[offer_items[pack_type]["remaining"]]"

/// Check the live terms before generation and again at settlement.
/datum/command_tablet_order/proc/validate_purchase(mob/user, obj/machinery/trade_hub_core/core, requested_pack_type, price, token)
	var/datum/command_tablet_service/service = GLOB.command_tablets
	var/list/item = offer_items?[requested_pack_type]
	if(status != "approved" || hub_ref?.resolve() != core || !item || !service.can_collect_order(service.authenticated_member(user)))
		return "Нет действующего согласования для этой покупки."
	if(department_id == COMMAND_TABLET_PERSONAL && !core.is_public_order_pack(SSshuttle.trade_hub_supply_packs[requested_pack_type]))
		return "Товар недоступен для личной закупки."
	if(token != purchase_token(requested_pack_type))
		return "Заявка обновилась после предыдущей покупки или согласования."
	if(world.time >= expires || purchased >= count || !item["remaining"])
		return "Срок или количество по заявке исчерпаны."
	var/unit_price = item["unitPrice"]
	if(requested_pack && (requested_pack != requested_pack_type || price != unit_price))
		return "Товар или цена узла изменились. Оформите новую заявку."
	if(price <= 0 || price > unit_price || reserved < unit_price)
		return "Цена выше согласованной или резерв исчерпан."
	return null

/** Settle one crate and record who collected it before notifying Cargo. */
/datum/command_tablet_order/proc/commit_purchase(mob/user, obj/machinery/trade_hub_core/core, requested_pack_type, price, atom/movable/shipment, token)
	if(QDELETED(shipment) || validate_purchase(user, core, requested_pack_type, price, token))
		return FALSE
	var/datum/bank_account/account = funding_account()
	var/datum/bank_account/department/cargo = SSeconomy.get_dep_account(ACCOUNT_CAR)
	var/list/item = offer_items[requested_pack_type]
	var/unit_price = item["unitPrice"]
	var/pack_name = item["pack"]
	var/markup = unit_price - price
	if(markup && !cargo)
		return FALSE
	// Cargo keeps its own markup in place when it also pays for the purchase.
	var/charge_amount = account == cargo ? price : unit_price
	if(!account?.adjust_money(-charge_amount, "Закупка по заявке [label()]: [pack_name]", "purchase", source = account.account_holder, from_reserved = TRUE))
		return FALSE
	var/datum/bank_account/department/department = astype(account)
	if(department)
		var/list/charge = department.command_tablet_history[length(department.command_tablet_history)]
		charge["reference"] = group_id()
		charge["actor"] = user.real_name
		charge["to"] = core.name
	if(markup)
		if(account == cargo)
			account.release_credits(markup)
		else
			cargo.adjust_money(markup, "Наценка по заявке [label()]", "income", user.real_name, account.account_holder, cargo.account_holder)
			var/list/income = cargo.command_tablet_history[length(cargo.command_tablet_history)]
			income["reference"] = group_id()
	reserved -= unit_price
	offer_total -= unit_price
	spent += charge_amount
	item["remaining"]--
	var/needs_dispatch = purchased == delivered
	purchased++
	var/collector_key = "[REF(user.mind)]:[user.real_name]"
	var/list/collector = collectors?[collector_key]
	if(!collector)
		collector = list("name" = user.real_name, "count" = 0)
		LAZYSET(collectors, collector_key, collector)
	collector["count"]++
	// Only the index goes to the UI, keeping the operator's mind reference private.
	var/pickup_id = "[offer_revision]:[requested_pack_type]:[collectors.Find(collector_key)]"
	var/list/pickup = pickups[pickup_id]
	if(!pickup)
		pickup = list("id" = pickup_id, "hub" = core.name, "pack" = pack_name, "collector" = user.real_name, "remaining" = 0)
		pickups[pickup_id] = pickup
	pickup["remaining"]++
	pickup["revision"] = ++pickup_revision
	if(purchased == count)
		status = "purchased"
		deltimer(expiry_timer)
		expiry_timer = null
	shipment.name = "[shipment.name] (заявка [label()])"
	append_event("Закуплен ящик", user.real_name, "[pack_name] · [core.name] · узлу [price] кр., наценка снабжения [markup] кр.")
	if(needs_dispatch)
		GLOB.command_tablets.notify_role(ACCOUNT_CAR, "[user.real_name] забирает груз по заявке [label()] в узле «[core.name]». Отметьте доставку по прибытии.", tablet_alert = TRUE)
	return TRUE

#undef COMMAND_TABLET_HUB_RESERVE_TIME
