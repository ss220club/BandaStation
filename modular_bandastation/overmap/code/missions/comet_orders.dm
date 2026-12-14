/// Six decimal digits stay exact in BYOND's default number formatting.
#define COMET_MAX_FARE 999999

/** One booking. Only the public fields in display are sent to the PDA. */
/datum/comet_order
	/// Trip and fare shown to the customer and taxi crew.
	var/list/display
	/// Retained across re-quotes so an old confirmation cannot approve a different fare.
	var/quote_revision = 0
	/// The operator who sent this quote, checked again before reserving credits.
	var/datum/weakref/quoted_by
	/// Original personal account holding the fare until completion or cancellation.
	var/datum/bank_account/payer

/datum/comet_order/Destroy()
	if(!QDELETED(payer))
		// Unlocking existing money is not income and must not trigger debt collection.
		payer.reserved_credits -= display["fare"]
		payer.account_balance += display["fare"]
	payer = null
	quoted_by = null
	return ..()

/// Identify passengers and operators by their personal accounts, independent of the editable PDA name.
/mob/living/carbon/human/proc/comet_account() as /datum/bank_account
	if(!account_id)
		return null
	var/area/location = get_area(src)
	if(!location || is_area_virtual(location))
		return null
	var/datum/bank_account/account = SSeconomy.bank_accounts_by_id["[account_id]"]
	if(QDELETED(account) || IS_DEPARTMENTAL_ACCOUNT(account))
		return null
	return account

/// The caller can present their own card either in the PDA or in the ID slot.
/datum/computer_file/program/comet_taxi/proc/payment_account(mob/living/carbon/human/user) as /datum/bank_account
	if(!istype(user))
		return null
	var/datum/bank_account/account = user.comet_account()
	if(!account)
		return null
	var/obj/item/card/id/worn_id = user.get_idcard(hand_first = FALSE)
	if(computer.stored_id?.registered_account == account || worn_id?.registered_account == account)
		return account
	return null

/** The two Comet operators share a single queue, independent of which PDA they use. */
/datum/roundstart_away_mission/comet
	/// Active requests keyed by the customer's mind, never by a PDA name or client-supplied identity.
	var/list/orders = list()
	/// Monotonic IDs keep old UI actions from modifying a replacement order.
	var/next_order_id = 0

/** Only staffed seats on the actual taxi can receive or handle calls. */
/datum/roundstart_away_mission/comet/proc/operators()
	var/list/available = list()
	for(var/obj/docking_port/mobile/overmap_ship/ship as anything in get_loaded_ships())
		for(var/datum/weakref/seat as anything in ship.away_crew)
			var/datum/mind/member = seat.resolve()
			var/mob/living/operator = member?.current
			if(!istype(member?.assigned_role, /datum/job/away_mission/comet) || !operator || !GET_CLIENT(operator) || operator.stat != STABLE)
				continue
			available += member
	return available

/** Relay a short status notification without reading the customer's private route aloud. */
/datum/roundstart_away_mission/comet/proc/notify(datum/mind/recipient, message)
	var/mob/living/person = recipient?.current
	if(!person || !GET_CLIENT(person))
		return
	for(var/obj/item/modular_computer/pda/device in person.contents)
		var/datum/computer_file/program/comet_taxi/app = device.find_file_by_name("comet_taxi")
		if(!istype(app))
			continue
		app.alert_pending = device.active_program != app
		if(!app.alert_silenced && device.use_energy(PROGRAM_BASIC_CELL_USE, check_programs = FALSE))
			device.alert_call(app, message)
		return

/** Keep the queue bounded to one active order per character, including across PDA swaps. */
/datum/roundstart_away_mission/comet/proc/request_ride(datum/mind/customer, customer_name, list/params, list/crew)
	if(!length(crew) || orders[customer] || !customer_name)
		return FALSE
	var/pickup = params["pickup"]
	var/destination = params["destination"]
	var/details = params["details"]
	if(!istext(pickup) || !istext(destination) || (!isnull(details) && !istext(details)))
		return FALSE
	pickup = trim(STRIP_HTML_SIMPLE(pickup, 65))
	destination = trim(STRIP_HTML_SIMPLE(destination, 65))
	if(!length(pickup) || !length(destination))
		return FALSE
	var/id = ++next_order_id
	var/datum/comet_order/order = new
	orders[customer] = order
	order.display = list(
		"id" = id,
		"customer" = customer_name,
		"pickup" = pickup,
		"destination" = destination,
		"details" = istext(details) ? trim(STRIP_HTML_SIMPLE(details, 161)) : "",
		"accepted_by" = null,
		"fare" = null,
		"quote_id" = null,
		"confirmed" = FALSE,
		"arrived" = FALSE,
	)
	RegisterSignal(customer, COMSIG_QDELETING, PROC_REF(remove_order))
	for(var/datum/mind/member as anything in crew)
		notify(member, "Новый заказ №[id].")
	return TRUE

/// Deleting a booking also releases any hold still outstanding on the customer's account.
/datum/roundstart_away_mission/comet/proc/remove_order(datum/mind/customer)
	SIGNAL_HANDLER
	UnregisterSignal(customer, COMSIG_QDELETING)
	var/datum/comet_order/order = orders[customer]
	orders -= customer
	qdel(order)

/// An outstanding quote is immutable until the customer explicitly declines it.
/datum/comet_order/proc/quote(datum/mind/operator, fare)
	if(display["fare"] || !IS_FINITE(fare) || fare < 1 || fare > COMET_MAX_FARE || !ISINTEGER(fare))
		return FALSE
	var/mob/living/carbon/human/driver = operator.current
	if(!istype(driver))
		return FALSE
	var/datum/bank_account/account = driver.comet_account()
	if(!account)
		driver.balloon_alert(driver, "нет личного счёта")
		return FALSE
	quoted_by = WEAKREF(operator)
	display["accepted_by"] = account.account_holder
	display["quote_id"] = ++quote_revision
	display["fare"] = fare
	return TRUE

/// Only the owner of the order can answer the exact quote shown on the PDA.
/datum/roundstart_away_mission/comet/proc/review_quote(datum/mind/customer, datum/comet_order/order, action, quote_id, list/crew, datum/bank_account/account)
	var/list/trip = order.display
	if(trip["confirmed"] || !trip["fare"] || !isnum(quote_id) || quote_id != trip["quote_id"])
		return FALSE
	var/id = trip["id"]
	var/fare = trip["fare"]
	if(action == "decline")
		trip["accepted_by"] = null
		trip["quote_id"] = null
		trip["fare"] = null
		order.quoted_by = null
		for(var/datum/mind/member as anything in crew)
			notify(member, "Заказ №[id]. Клиент просит другую цену.")
		return TRUE
	if(!(order.quoted_by?.resolve() in crew))
		to_chat(customer.current, span_warning("Таксист недоступен. Запросите другую цену."))
		return FALSE
	if(QDELETED(account) || IS_DEPARTMENTAL_ACCOUNT(account))
		to_chat(customer.current, span_warning("Проверьте личную ID-карту и доступный баланс."))
		return FALSE
	if(!order.crew_accounts(crew, account))
		to_chat(customer.current, span_warning("Не удалось проверить счета экипажа. Повторите позже."))
		return FALSE
	// Keep account_balance spendable for machines that check it directly.
	if(!account.adjust_money(-fare))
		to_chat(customer.current, span_warning("Недостаточно денег на личном счёте."))
		return FALSE
	account.reserved_credits += fare
	order.payer = account
	trip["confirmed"] = TRUE
	for(var/datum/mind/member as anything in crew)
		notify(member, "Заказ №[id]. Клиент подтвердил цену. Можно вылетать.")
	return TRUE

/// Validate the entire roster before charging. A missing account must never redirect a partner's share.
/datum/comet_order/proc/crew_accounts(list/crew, datum/bank_account/customer)
	var/list/accounts = list()
	for(var/datum/mind/member as anything in crew)
		var/mob/living/carbon/human/operator = member.current
		if(!istype(operator))
			return null
		var/datum/bank_account/account = operator.comet_account()
		if(!account || account == customer || (account in accounts))
			return null
		accounts += account
	return length(accounts) ? accounts : null

/// Charge once, then split the exact fare across the active crew at completion.
/datum/comet_order/proc/settle(list/crew)
	var/fare = display["fare"]
	if(QDELETED(payer) || payer.reserved_credits < fare)
		return FALSE
	var/list/accounts = crew_accounts(crew, payer)
	if(!accounts)
		return FALSE

	var/datum/bank_account/source = payer
	var/reason = "Такси «Комета» №[display["id"]]"
	source.reserved_credits -= fare
	source.add_log_to_history(-fare, reason)
	payer = null

	var/share = fare / length(accounts)
	for(var/datum/bank_account/recipient as anything in accounts)
		recipient.adjust_money(share, "[reason]. От [source.account_holder]", "transfer")
		log_econ("[reason]: [share][MONEY_SYMBOL] from [source.account_holder] to [recipient.account_holder]")
	SSblackbox.record_feedback("amount", "credits_transferred", fare)
	return TRUE

/** Operators share a queue. Only the customer can commit their own funds. */
/datum/roundstart_away_mission/comet/proc/update_ride(datum/mind/actor, action, list/params, list/crew, datum/bank_account/account)
	var/id = params["id"]
	if(!isnum(id))
		return FALSE
	var/is_operator = (actor in crew)
	for(var/datum/mind/customer as anything in orders)
		var/datum/comet_order/order = orders[customer]
		var/list/trip = order.display
		if(trip["id"] != id)
			continue
		if(customer == actor)
			if(action == "confirm" || action == "decline")
				return review_quote(customer, order, action, params["quote_id"], crew, account)
			if(action != "cancel")
				return FALSE
			remove_order(customer)
			for(var/datum/mind/member as anything in crew)
				notify(member, "Заказ №[id] отменён клиентом.")
			return TRUE
		if(!is_operator)
			return FALSE
		if(action == "quote")
			if(!order.quote(actor, params["fare"]))
				return FALSE
			notify(customer, "Заказ №[id]. В КПК поступило предложение цены.")
			return TRUE
		if(!trip["fare"])
			return FALSE
		if(action == "cancel")
			remove_order(customer)
			notify(customer, "Экипаж отменил заказ №[id]. Оплата не взимается.")
			return TRUE
		if(!trip["confirmed"])
			return FALSE
		switch(action)
			if("arrive")
				if(trip["arrived"])
					return FALSE
				trip["arrived"] = TRUE
				notify(customer, "Заказ №[id]. Такси на месте!")
			if("complete")
				if(!order.settle(crew))
					to_chat(actor.current, span_warning("Платёж не прошёл. Проверьте счета или отмените заказ, чтобы снять резерв."))
					return FALSE
				remove_order(customer)
				notify(customer, "Заказ №[id] выполнен и оплачен.")
				for(var/datum/mind/member as anything in crew)
					notify(member, "Получена оплата за заказ №[id].")
			else
				return FALSE
		return TRUE
	return FALSE

/** Overmap dispatch must also work in flight, outside the station's short-range NTNet. */
/datum/computer_file/program/comet_taxi
	filename = "comet_taxi"
	filedesc = "Такси «Комета»"
	extended_desc = "Вызов такси для перевозки пассажиров и грузов."
	program_flags = NONE
	program_icon = "taxi"
	tgui_id = "NtosCometTaxi"
	can_run_on_flags = PROGRAM_PDA
	alert_able = TRUE
	size = 0
	/// Prevent repeated cancel and rebook cycles from flooding the crew's PDAs.
	COOLDOWN_DECLARE(next_request)

/datum/computer_file/program/comet_taxi/can_run(mob/user, loud, access_to_check, downloading, list/access)
	return SSmapping.current_map?.overmap && ..()

/datum/computer_file/program/comet_taxi/ui_data(mob/user)
	var/datum/roundstart_away_mission/comet/taxi = locate() in roundstart_away_missions()
	var/list/crew = taxi.operators()
	var/is_operator = (user.mind in crew)
	var/list/visible_orders = list()
	var/datum/bank_account/account
	if(is_operator)
		for(var/datum/mind/customer as anything in taxi.orders)
			var/datum/comet_order/order = taxi.orders[customer]
			visible_orders += list(order.display)
	else
		var/datum/comet_order/mine = taxi.orders[user.mind]
		if(mine)
			visible_orders += list(mine.display)
			if(mine.display["fare"] && !mine.display["confirmed"])
				account = payment_account(user)
	return list(
		"name" = computer.saved_identification,
		"crew" = is_operator,
		"crew_count" = length(crew),
		"online" = !!length(crew),
		"orders" = visible_orders,
		"balance" = account?.account_balance,
		"max_fare" = COMET_MAX_FARE,
	)

/datum/computer_file/program/comet_taxi/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	var/mob/living/user = ui.user
	if(!SSmapping.current_map?.overmap || !isliving(user) || !user.mind || user.stat != STABLE || computer?.active_program != src)
		return FALSE
	var/datum/roundstart_away_mission/comet/taxi = locate() in roundstart_away_missions()
	var/list/crew = taxi.operators()
	if(action == "request")
		if(user.mind in crew)
			return FALSE
		if(!COOLDOWN_FINISHED(src, next_request))
			computer.balloon_alert(user, "повторите через несколько секунд")
			return FALSE
		if(!taxi.request_ride(user.mind, computer.saved_identification, params, crew))
			return FALSE
		COOLDOWN_START(src, next_request, 10 SECONDS)
		return TRUE
	var/datum/bank_account/account = action == "confirm" ? payment_account(user) : null
	return taxi.update_ride(user.mind, action, params, crew, account)

#undef COMET_MAX_FARE
