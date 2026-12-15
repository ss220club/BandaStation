/// The physical item is replaceable; privileges and work live in the shift roster.
/obj/item/command_tablet
	name = "command tablet"
	desc = "Командный планшет Нанотрейзен. Для входа предъявите личную служебную ID."
	icon = 'modular_bandastation/overmap/icons/command_tablet.dmi'
	icon_state = "command_tablet"
	inhand_icon_state = "electronic"
	lefthand_file = 'icons/mob/inhands/items/devices_lefthand.dmi'
	righthand_file = 'icons/mob/inhands/items/devices_righthand.dmi'
	w_class = WEIGHT_CLASS_SMALL
	var/serial
	var/last_owner
	var/frozen = FALSE
	var/datum/command_tablet_session/session
	/// An immediate reply to the owner also covers any changes queued during that action.
	var/refresh_timer

/obj/item/command_tablet/Initialize(mapload)
	. = ..()
	serial = GLOB.command_tablets.new_id()
	GLOB.command_tablets.tablets[serial] = WEAKREF(src)
	session = new
	GLOB.command_tablets.refresh_tablets("access")

/obj/item/command_tablet/Destroy()
	GLOB.command_tablets.tablets -= serial
	GLOB.command_tablets.refresh_tablets("access")
	SStgui.close_uis(src)
	QDEL_NULL(session)
	return ..()

/obj/item/command_tablet/attack_self(mob/user)
	ui_interact(user)
	return TRUE

/obj/item/command_tablet/ui_state(mob/user)
	return GLOB.inventory_state

/obj/item/command_tablet/ui_interact(mob/user, datum/tgui/ui)
	ui ||= SStgui.get_open_ui(user, src)
	if(ui)
		ui = SStgui.try_update_ui(user, src, ui)
		if(ui?.initialized && ui.status >= UI_UPDATE)
			ui.set_autoupdate(FALSE)
		return
	ui = new(user, src, "CommandTablet", "Командный планшет")
	ui.set_autoupdate(FALSE)
	ui.open()

/// A reopened workspace always starts on Finance, even when the owner stays signed in.
/obj/item/command_tablet/ui_close(mob/user)
	. = ..()
	if(session?.user_ref?.resolve() == user)
		session.view_page = "finance"
		session.detail_id = null
		session.catalog_hub_ref = null
		session.catalog_account = null
		session.reset_history()

/// Publish the final state once, even when one purchase changes several accounts and order lines.
/obj/item/command_tablet/proc/queue_refresh()
	if(!refresh_timer && length(open_uis))
		refresh_timer = addtimer(CALLBACK(src, PROC_REF(refresh_ui)), 1 TICKS, TIMER_STOPPABLE)

/obj/item/command_tablet/proc/refresh_ui()
	refresh_timer = null
	// A forced update can miss a loading or disabled window. Retry on TGUI ticks until it receives data.
	for(var/datum/tgui/ui in open_uis)
		ui.set_autoupdate(TRUE)
	SStgui.update_uis(src)

/obj/item/command_tablet/ui_data(mob/user)
	return session.get_data(user, src)

/obj/item/command_tablet/ui_static_data(mob/user)
	var/show_orders = session.view_page == "orders" && session.active_record(user, src)
	return session.order_catalog(user, show_orders)

/obj/item/command_tablet/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || loc != ui.user)
		return
	var/previous_page = session.view_page
	. = session.act(action, params, ui.user, src)
	if(!.)
		return
	if((action in list("select_catalog_hub", "load_order_catalog")) && session.view_page == "orders" && session.user_ref?.resolve() == ui.user)
		// Only the static catalogue changed. Keep any pending live update queued.
		ui.send_full_update(custom_data = list("viewPage" = session.view_page), always_instant = TRUE)
		return FALSE
	if(refresh_timer)
		deltimer(refresh_timer)
		refresh_timer = null
	var/entering_orders = previous_page != "orders" && session.view_page == "orders"
	if(entering_orders || action == "sign_in" || action == "sign_out")
		update_static_data(ui.user, ui, always_instant = TRUE)
		// A full update already includes ui_data for this window.
		return length(open_uis) > 1

/obj/item/command_tablet/proc/set_frozen(state)
	frozen = state
	icon_state = frozen ? "command_tablet_frozen" : "command_tablet"
	session.logout()
	SStgui.update_uis(src)

/// Both crew apps support individual notification settings in the NTOS file manager.
/datum/computer_file/program/command_tasks
	filename = "command_tasks"
	filedesc = "Поручения и награды"
	extended_desc = "Личные поручения, открытые задания за награду и отчёты о выполнении."
	program_open_overlay = "bountyboard"
	program_flags = PROGRAM_REQUIRES_NTNET
	alert_able = TRUE
	program_icon = FA_ICON_CLIPBOARD_LIST
	tgui_id = "CommandTablet"
	can_run_on_flags = PROGRAM_PDA
	size = 0
	var/datum/command_tablet_session/session
	var/pda_page = "tasks"

/datum/computer_file/program/command_tasks/orders
	filename = "command_orders"
	filedesc = "Заказы и закупки"
	extended_desc = "Каталог товаров, заказы через снабжение и заявки отделам."
	program_open_overlay = "request"
	program_icon = FA_ICON_CART_SHOPPING
	pda_page = "orders"

/datum/computer_file/program/command_tasks/can_run(mob/user, loud, access_to_check, downloading, list/access)
	return GLOB.command_tablets.enabled() && ..()

/datum/computer_file/program/command_tasks/Destroy(force)
	QDEL_NULL(session)
	return ..()

/datum/computer_file/program/command_tasks/kill_program(mob/user)
	session?.logout()
	return ..()

/datum/computer_file/program/command_tasks/ui_data(mob/user)
	. = ..()
	if(!session)
		session = new
		session.pda_page = pda_page
	. ||= list()
	return . + session.get_data(user, null)

/datum/computer_file/program/command_tasks/ui_static_data(mob/user)
	if(pda_page != "orders" || !session)
		return list()
	return session.order_catalog(user, session.active_record(user))

/datum/computer_file/program/command_tasks/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(!computer?.get_ntnet_status() || !session)
		return FALSE
	. = session.act(action, params, ui.user, null)
	if(. && (action in list("load_order_catalog", "sign_in", "sign_out")))
		computer.update_static_data(ui.user, ui, always_instant = TRUE)
		return FALSE

/// Every read and write verifies the user, card, manifest record and current roster assignment.
/datum/command_tablet_session
	var/datum/weakref/user_ref
	var/datum/weakref/card_ref
	var/datum/weakref/record_ref
	var/datum/weakref/catalog_hub_ref
	/// Direct orders aggregate all available sources for the selected type of account.
	var/catalog_account
	var/datum/weakref/tablet_ref
	/// Weak references let logout remove subscriptions without keeping deleted accounts alive.
	var/list/watched_accounts
	var/signed_role
	var/notice
	var/notice_kind
	/// Fixed by the installed PDA program, independent of login and tablet navigation.
	var/pda_page
	/// Selects optional datasets for the open tablet page. Permissions are checked separately.
	var/view_page = "finance"
	/// The most recently opened task or order group on this page. Never grants visibility.
	var/detail_id
	/// Correlates a submitted form with its server response even when other orders arrive simultaneously.
	var/list/order_reply
	/// Reward publication can fail if the budget changed while the form was open.
	var/list/task_reply

/datum/command_tablet_session/proc/logout()
	for(var/datum/weakref/account_ref as anything in watched_accounts)
		var/datum/bank_account/account = account_ref.resolve()
		if(account)
			UnregisterSignal(account, COMSIG_BANK_ACCOUNT_FUNDS_CHANGED)
	watched_accounts = null
	tablet_ref = null
	user_ref = null
	card_ref = null
	record_ref = null
	catalog_hub_ref = null
	catalog_account = null
	signed_role = null
	notice = null
	notice_kind = null
	view_page = "finance"
	detail_id = null
	reset_history()
	order_reply = null
	task_reply = null

/datum/command_tablet_session/proc/active_record(mob/living/carbon/human/user, obj/item/command_tablet/tablet) as /datum/record/crew
	if(!record_ref || user_ref?.resolve() != user)
		return null
	var/datum/record/crew/record = record_ref.resolve()
	var/datum/command_tablet_service/service = GLOB.command_tablets
	var/obj/item/card/id/card = card_ref?.resolve()
	if(!card || !service.identity_card(user, record, card) || (tablet && (tablet.frozen || !find_functional_ntnet_relay() || service.get_role(record) != signed_role)))
		logout()
		return null
	return record

/datum/command_tablet_session/proc/login(mob/living/carbon/human/user, obj/item/command_tablet/tablet, acting_code)
	logout()
	if(!istype(user) || !GLOB.command_tablets.enabled())
		return "Служебное приложение недоступно."
	if(tablet && (tablet.frozen || !find_functional_ntnet_relay()))
		return "Планшет заморожен или связи с NTNet нет."
	var/datum/command_tablet_service/service = GLOB.command_tablets
	var/datum/record/crew/record = service.find_member(user.mind)
	var/obj/item/card/id/card = service.identity_card(user, record)
	if(!card)
		return "Предъявите свою ID, зарегистрированную в манифесте."
	if(!isnull(acting_code))
		if(!tablet)
			return "Для активации кода нужен командный планшет."
		var/error = service.redeem_acting_code(record, acting_code)
		if(error)
			return error
	var/role = tablet ? service.get_role(record) : null
	if(tablet && !role)
		return "Для входа требуется назначение капитана."
	signed_role = role
	user_ref = WEAKREF(user)
	card_ref = WEAKREF(card)
	record_ref = WEAKREF(record)
	if(tablet)
		if(tablet.last_owner != record.name)
			tablet.last_owner = record.name
			service.refresh_tablets("access")
		tablet_ref = WEAKREF(tablet)
		watch_account(card.registered_account)
		for(var/datum/bank_account/department/account as anything in SSeconomy.departmental_accounts)
			if(can_view_budget(account))
				watch_account(account)
	return null

/datum/command_tablet_session/proc/can_view_budget(datum/bank_account/department/account)
	return signed_role == COMMAND_TABLET_CAPTAIN || signed_role == COMMAND_TABLET_ADJUTANT || GLOB.command_tablets.can_spend(signed_role, account.department_id)

/// Only subscribe to accounts shown to this tablet's signed-in user.
/datum/command_tablet_session/proc/watch_account(datum/bank_account/account)
	LAZYADD(watched_accounts, WEAKREF(account))
	RegisterSignal(account, COMSIG_BANK_ACCOUNT_FUNDS_CHANGED, PROC_REF(on_funds_changed))

/datum/command_tablet_session/proc/on_funds_changed(datum/bank_account/source)
	SIGNAL_HANDLER
	if(view_page == "access")
		return
	if(view_page != "orders" && !IS_DEPARTMENTAL_ACCOUNT(source))
		return
	if(view_page == "tasks")
		var/datum/bank_account/department/account = source
		if(!GLOB.command_tablets.can_spend(signed_role, account.department_id))
			return
	var/obj/item/command_tablet/tablet = tablet_ref?.resolve()
	tablet?.queue_refresh()

/** Route actions according to the current session, device and role. */
/datum/command_tablet_session/proc/act(action, list/params, mob/user, obj/item/command_tablet/tablet)
	if(action == "sign_out")
		if(user_ref?.resolve() != user)
			return FALSE
		logout()
		return TRUE
	if(action == "sign_in")
		notice = login(user, tablet, params["actingCode"])
		notice_kind = notice ? "bad" : null
		return TRUE

	if(!tablet)
		if(pda_page == "orders")
			if(!(action in list("load_order_catalog", "create_order", "review_order", "receive_order", "approve_order", "return_order", "cancel_order")))
				return FALSE
		else if(pda_page != "tasks" || action != "update_task")
			return FALSE

	var/datum/record/crew/member = active_record(user, tablet)
	if(!member)
		notice = "Войдите с действующей служебной ID."
		notice_kind = "bad"
		return TRUE
	var/role = signed_role
	var/datum/command_tablet_service/service = GLOB.command_tablets
	if(action == "set_view")
		var/page = params["page"]
		if(!tablet || !(page in list("finance", "payment", "tasks", "orders", "history", "access")) || (page == "access" && role != COMMAND_TABLET_CAPTAIN))
			return FALSE
		if(view_page == "history" || page == "history")
			reset_history()
		detail_id = null
		if(istext(params["reference"]))
			var/reference = copytext_char(params["reference"], 1, MAX_NAME_LEN + 1)
			if(page == "history")
				history_reference = reference
			else if(page == "tasks")
				detail_id = reference
			else if(page == "orders")
				var/datum/command_tablet_order/order = service.orders[reference]
				detail_id = order?.group_id()
		if(page != "orders")
			catalog_hub_ref = null
			catalog_account = null
		view_page = page
		return TRUE
	if(action == "history_filter")
		var/page = params["page"]
		if(!tablet || view_page != "history" || !isnum(page) || !IS_FINITE(page) || !ISINTEGER(page) || page < 0)
			return FALSE
		// A delayed filter from another order must not replace the current journal.
		if((params["reference"] || null) != (history_reference || null))
			return FALSE
		history_page = page
		history_type = istext(params["type"]) ? copytext_char(params["type"], 1, MAX_MESSAGE_LEN + 1) : null
		history_account = istext(params["account"]) ? copytext_char(params["account"], 1, MAX_NAME_LEN + 1) : null
		history_since = istext(params["since"]) && length(params["since"]) == 5 ? params["since"] : null
		history_query = istext(params["query"]) ? trim(params["query"], MAX_MESSAGE_LEN + 1) : null
		return TRUE
	if(action == "load_order_catalog")
		if((tablet && view_page != "orders") || !(params["account"] in list(COMMAND_TABLET_PERSONAL, "department")))
			return FALSE
		catalog_account = params["account"]
		catalog_hub_ref = null
		return TRUE
	if(action == "select_catalog_hub")
		if(!tablet || view_page != "orders" || !service.manages_cargo(role))
			return FALSE
		catalog_hub_ref = WEAKREF(service.find_trade_hub(params["hub"]))
		catalog_account = null
		return TRUE
	var/error
	if(action == "update_task")
		error = service.update_task(member, role, params)
	else if(action in list("review_order", "receive_order", "approve_order", "return_order", "cancel_order"))
		error = service.act_order(action, member, role, params, user)
	else if(action == "create_order")
		var/request_id = command_tablet_text(params["requestId"], 80)
		if(request_id && order_reply?["requestId"] == request_id && order_reply["orderId"])
			return TRUE
		order_reply = list("requestId" = request_id)
		error = service.create_order(member, role, params, order_reply)
		if(!error && tablet && view_page == "orders")
			detail_id = order_reply["orderId"]
	else if(tablet && role && role != COMMAND_TABLET_ADJUTANT)
		switch(action)
			if("grant", "revoke")
				var/datum/record/crew/target = service.crew_member(params["target"])
				if(!service.set_assignment(member, params["role"], target, revoke = action == "revoke"))
					error = "Назначение недоступно."
			if("freeze", "unfreeze")
				if(!service.change_freeze(member, params["id"], action == "freeze"))
					error = "Устройство недоступно."
			if("create_task")
				if(!isnull(params["reward"]))
					task_reply = list("requestId" = command_tablet_text(params["requestId"], 80))
					error = service.create_task(member, role, params, task_reply)
					if(!error && view_page == "tasks")
						detail_id = task_reply["taskId"]
				else
					error = service.create_task(member, role, params)
			if("transfer", "bonus")
				error = service.transfer(member, role, params, action == "bonus")
			if("approve_hub_order", "change_order_hub", "propose_order", "dispatch_order", "accept_order", "decline_order", "fulfill_order")
				error = service.act_order(action, member, role, params, user)
			else
				error = "Неизвестное действие."
	else
		error = "Действие недоступно в этой роли."
	notice = error || "Действие выполнено."
	notice_kind = error ? "bad" : "good"
	return TRUE

/datum/command_tablet_service/proc/change_freeze(datum/record/crew/member, serial, frozen)
	if(get_role(member) != COMMAND_TABLET_CAPTAIN || !istext(serial))
		return FALSE
	var/datum/weakref/entry = tablets[serial]
	var/obj/item/command_tablet/tablet = entry?.resolve()
	if(!tablet || tablet.frozen == frozen)
		return FALSE
	tablet.set_frozen(frozen)
	record_event(frozen ? "Планшет заморожен" : "Планшет разблокирован", "Устройство №[serial]", member.name, tablet.last_owner)
	return TRUE

/// Supply the current overview on every update and load detailed records only on the pages that use them.
/datum/command_tablet_session/proc/get_data(mob/user, obj/item/command_tablet/tablet)
	var/datum/command_tablet_service/service = GLOB.command_tablets
	var/datum/record/crew/member = active_record(user, tablet)
	var/role = member ? signed_role : null
	var/admin = role == COMMAND_TABLET_CAPTAIN
	var/adjunct = role == COMMAND_TABLET_ADJUTANT
	var/can_write = !!role && !adjunct
	var/show_notice = member || !record_ref
	var/list/data = list(
		"deviceId" = tablet?.serial,
		"portable" = !!tablet,
		"pda" = !tablet,
		"viewPage" = tablet ? view_page : pda_page,
		"frozen" = tablet?.frozen || FALSE,
		"authenticated" = !!member,
		"canUseActingCode" = !!(tablet && !member && service.can_use_acting_code()),
		"memberId" = member ? REF(member) : null,
		"role" = role,
		"roleLabel" = admin && service.is_acting_captain(member) ? "ИО капитана" : (service.role_names[role] || "Сотрудник"),
		"canWrite" = can_write,
		"canAdmin" = admin,
		"canCargo" = service.manages_cargo(role),
		"adjunct" = adjunct,
		"notice" = show_notice ? notice : null,
		"noticeKind" = show_notice ? notice_kind : null,
		"budgets" = list(),
		"transferBudgets" = list(),
		"crew" = list(),
		"roles" = list(),
		"devices" = list(),
		"tasks" = list(),
		"orders" = list(),
	)
	var/show_history = member && tablet && view_page == "history"
	if(!show_history)
		data["history"] = list()
	if(!member)
		return data

	var/page = tablet ? view_page : null
	var/show_orders = data["viewPage"] == "orders"
	var/show_tasks = data["viewPage"] == "tasks"
	data["orderReply"] = show_orders ? order_reply : null
	var/list/task_histories = show_history ? list() : null
	var/list/history_sources = show_history ? list() : null
	if(tablet || show_tasks)
		data["tasks"] = service.task_data(member, role, history_sources = task_histories, page = page, detail_id = detail_id)
	if(tablet || show_orders)
		var/cargo_logistics = !tablet && service.allows_employee(ACCOUNT_CAR, member)
		data["cargoLogistics"] = cargo_logistics
		data["orders"] = service.order_data(member, role, history_sources, cargo_logistics, page, detail_id)
	var/list/request_departments = list()
	if(show_orders || page == "finance")
		for(var/department_id in SSeconomy.department_accounts)
			var/list/source = list(
				"id" = department_id,
				"name" = SSeconomy.department_accounts[department_id],
				"supplierRole" = service.department_role(department_id),
				"needsReview" = !service.can_manage_order_budget(role, department_id),
			)
			if(!role && service.can_order_security(member, department_id, ACCOUNT_CAR))
				source["canOrderCargo"] = TRUE
				data["roleLabel"] = "Смотритель"
				data["preferredDepartment"] = department_id
			request_departments += list(source)
		var/datum/bank_account/personal = service.member_account(member)
		if(personal)
			request_departments += list(list("id" = COMMAND_TABLET_PERSONAL, "name" = "Личный счёт"))
			data["personalAvailable"] = personal.account_balance
			data["preferredDepartment"] ||= personal.account_job?.paycheck_department
	data["requestDepartments"] = request_departments
	if(!role)
		return data
	if(show_tasks && can_write)
		data["taskReply"] = task_reply
		data["rewardBudgets"] = list()
		for(var/datum/bank_account/department/account as anything in SSeconomy.departmental_accounts)
			if(service.can_spend(role, account.department_id))
				data["rewardBudgets"] += list(list(
					"id" = account.department_id,
					"name" = account.account_holder,
					"available" = max(0, account.account_balance),
				))
	if(!show_tasks && view_page != "access")
		for(var/datum/bank_account/department/account as anything in SSeconomy.departmental_accounts)
			if(can_write && view_page == "payment")
				data["transferBudgets"] += list(list("id" = account.department_id, "name" = account.account_holder))
			if(!can_view_budget(account))
				continue
			data["budgets"] += list(list(
				"id" = account.department_id,
				"name" = account.account_holder,
				"supplierRole" = service.department_role(account.department_id),
				"balance" = account.total_balance(),
				"reserved" = account.reserved_credits,
				"available" = max(0, account.account_balance),
				"canSpend" = service.can_spend(role, account.department_id),
			))
			if(show_history)
				history_sources += list(account.command_tablet_history)
	if(can_write && (view_page in list("payment", "tasks", "orders", "access")))
		for(var/datum/record/crew/employee as anything in GLOB.manifest.general)
			var/can_task = view_page != "access" && service.allows_employee(role, employee)
			if((show_tasks || show_orders) && !can_task)
				continue
			data["crew"] += list(list(
				"id" = REF(employee),
				"name" = employee.name,
				"rank" = employee.rank,
				"canTask" = can_task,
			))
	if(show_history)
		if(admin || adjunct)
			history_sources += list(service.history)
		history_sources += task_histories
		data += history_data(history_sources)
	if(admin && view_page == "access")
		data["devices"] = service.device_data()
	if(admin && (view_page == "access" || view_page == "tasks"))
		data["roles"] = service.assignment_data()
	return data

/datum/command_tablet_service/proc/assignment_data()
	var/list/result = list()
	for(var/role in role_names)
		if(role == COMMAND_TABLET_CAPTAIN)
			continue
		var/list/row = list("id" = role, "name" = role_names[role], "members" = list())
		for(var/record_ref in assignments)
			if(assignments[record_ref] != role)
				continue
			var/datum/record/crew/record = crew_member(record_ref)
			if(!record)
				continue
			row["holder"] = record_ref
			row["holderName"] = record.name
			row["members"] += list(list("id" = record_ref, "name" = record.name))
		result += list(row)
	return result

/datum/command_tablet_service/proc/device_data()
	var/list/result = list()
	for(var/serial in tablets)
		var/datum/weakref/entry = tablets[serial]
		var/obj/item/command_tablet/tablet = entry.resolve()
		if(tablet)
			result += list(list("id" = serial, "name" = "Планшет №[serial]", "owner" = tablet.last_owner, "frozen" = tablet.frozen))
	return result

/// Outside the task list only the navigation decisions and journal links are needed.
/datum/command_tablet_service/proc/task_data(datum/record/crew/member, role, include_history = TRUE, list/history_sources, page, detail_id)
	var/list/result = list()
	var/show_tasks = isnull(history_sources) && (!page || page == "tasks")
	var/oversees_tasks = (role in list(COMMAND_TABLET_CAPTAIN, COMMAND_TABLET_ADJUTANT))
	var/volunteer = show_tasks && length(tasks) && reward_claim_account(member, role)
	var/budget_role = volunteer ? get_role(member) : null
	for(var/task_id in tasks)
		var/datum/command_tablet_task/task = tasks[task_id]
		var/manages_task = task.can_manage(member, role)
		var/is_assignee = task.is_assignee(member, role)
		var/can_claim = volunteer && task.reward && can_claim_reward(task, member, budget_role)
		// Authors can follow their own postings on a PDA even after a volunteer takes them.
		var/own_posting = show_tasks && !role && task.reward && task.author_ref == REF(member)
		if(!manages_task && !is_assignee && !oversees_tasks && !can_claim && !own_posting)
			continue
		var/is_open = !(task.status in list("closed", "canceled"))
		var/can_report = is_open && is_assignee && role != COMMAND_TABLET_ADJUTANT
		var/can_close = is_open && manages_task
		var/status = task.status
		var/full_access = manages_task || oversees_tasks
		var/list/visible_history = task.history
		var/datum/command_tablet_contributor/participant
		if(task.reward)
			can_report = can_report && task.status == "working"
			can_close = can_close && can_spend(role, task.reward_account)
			if(own_posting && task.status == "working" && length(task.comment))
				status = "rework"
			if(!full_access)
				visible_history = task.worker_history
		if(task.unit_limit)
			participant = task.contributors[REF(member)]
			if(!full_access)
				visible_history = participant?.history
			// A head sees the review queue while other employees can still submit their own deliveries.
			var/available = task.available_units()
			if(task.units_pending && (full_access || own_posting || participant?.report || !available))
				status = "review"
			can_claim = can_claim && !participant?.report
			can_report = can_claim && available > 0
		if(!isnull(history_sources))
			history_sources += list(visible_history)
		if(!show_tasks && !(can_report && status == "new") && !(can_close && status == "review"))
			if(!isnull(history_sources))
				result += list(list("id" = task_id))
			continue
		var/list/row = list(
			"id" = task_id,
			"status" = status,
			"canReport" = can_report,
			"canClose" = can_close,
		)
		result += list(row)
		if(!show_tasks)
			if(page == "finance")
				row["title"] = task.title
			continue
		row += list(
			"title" = task.title,
			"author" = task.author_name,
			"target" = task.target_role ? role_names[task.target_role] : task.assignee_names(),
			"priority" = task.priority,
			"deadline" = task.deadline,
		)
		if(task.reward)
			row["reward"] = task.reward
			row["rewardAccount"] = SSeconomy.department_accounts[task.reward_account]
			row["revision"] = task.unit_limit ? length(visible_history) : length(task.history)
			row["ownPosting"] = own_posting
			row["canClaim"] = !!can_claim
			row["canRelease"] = task.status == "working" && (can_report || can_close)
			if(!own_posting && !length(task.assignees))
				row["target"] = "Любой сотрудник"
		if(task.unit_limit)
			row["unitLimit"] = task.unit_limit
			row["unitsPaid"] = task.units_paid
			row["unitsPending"] = task.units_pending
		if(page && task_id != detail_id)
			row["summary"] = TRUE
			continue
		row["description"] = task.description
		// The author's PDA shows progress only. Reports and review actions stay on the command tablet.
		if(own_posting)
			if(task.unit_limit)
				var/list/contributors = list()
				for(var/worker_id in task.contributors)
					var/datum/command_tablet_contributor/contributor = task.contributors[worker_id]
					contributors += list(list(
						"name" = contributor.name,
						"paid" = contributor.units_paid,
						"pending" = contributor.report?["count"] || 0,
						"rejected" = contributor.history[length(contributor.history)]["type"] == "rejected",
					))
				row["contributors"] = contributors
			continue
		if(task.unit_limit)
			var/list/reports = list()
			if(full_access && task.units_pending)
				for(var/worker_id in task.contributors)
					var/datum/command_tablet_contributor/contributor = task.contributors[worker_id]
					if(contributor.report)
						reports += list(contributor.report)
			else if(participant?.report)
				reports += list(participant.report)
			row["reports"] = reports
		var/list/assignee_data = list()
		for(var/assignee_id in task.assignees)
			assignee_data += list(list("id" = assignee_id, "name" = task.assignees[assignee_id]))
		row += list(
			"assignees" = assignee_data,
			"comment" = task.comment,
			"history" = include_history ? visible_history : null,
		)
	return result

/// Expose order decisions and prices according to this viewer's role in each request.
/datum/command_tablet_service/proc/order_data(datum/record/crew/member, role, list/history_sources, cargo_logistics = FALSE, page, detail_id)
	var/list/result = list()
	var/show_orders = isnull(history_sources) && (!page || page == "orders")
	var/show_titles = page == "finance" && role != COMMAND_TABLET_ADJUTANT
	var/list/decision_groups = show_titles ? list() : null
	var/member_id = REF(member)
	var/cargo_manager = manages_cargo(role)
	var/security_reviewer = !role && can_order_security(member, ACCOUNT_SEC, ACCOUNT_CAR)
	var/list/hubs
	var/oversees_orders = (role in list(COMMAND_TABLET_CAPTAIN, COMMAND_TABLET_ADJUTANT))
	for(var/order_id in orders)
		var/datum/command_tablet_order/order = orders[order_id]
		var/manages_budget = can_manage_order_budget(role, order.department_id) || is_order_payer(order, member)
		var/cargo_order = order.supplier_role == ACCOUNT_CAR
		var/reviewer = manages_budget || (security_reviewer && cargo_order && order.department_id == ACCOUNT_SEC)
		var/sent_to_supplier = !(order.status in list("department_review", "rejected"))
		var/is_cargo = cargo_manager && cargo_order
		var/is_supplier = (role == order.supplier_role || is_cargo) && sent_to_supplier
		var/is_recipient = order.recipient_ref == member_id
		var/is_requester = order.requester_ref == member_id
		var/participant = reviewer || is_recipient || is_requester || is_supplier || oversees_orders
		var/cargo_queue = cargo_order && cargo_logistics && sent_to_supplier
		if(!participant && !cargo_queue)
			continue
		var/group_id = order.group_id()
		if(!isnull(history_sources) && role && order_id == group_id)
			history_sources += list(order.history)
		var/list/row = list()
		if(order.can_review(reviewer))
			row["canReview"] = TRUE
		if(is_cargo && order.can_approve_hub())
			row["canApproveHub"] = TRUE
		if(is_cargo && order.can_quote())
			row["canPropose"] = TRUE
		if(is_supplier && order.can_accept())
			row["canAccept"] = TRUE
		if(is_supplier && order.status == "in_progress")
			row["canFulfill"] = TRUE
		if(cargo_order && reviewer && order.status == "proposed" && order.expires > world.time)
			row["canApprove"] = TRUE
		if(is_cargo && order.delivered < order.purchased)
			row["canDispatch"] = TRUE
		if((manages_budget || is_recipient) && order.received < order.delivered)
			row["canReceive"] = TRUE
		// Finance builds the group title from the first two lines, even if a later line needs action.
		if(show_titles && length(row))
			decision_groups[group_id] = TRUE
		if(!show_orders && !length(row))
			if(history_sources && order_id == group_id)
				result += list(list("id" = group_id))
			if(!show_titles || !order.line_ids)
				continue
		row["id"] = order_id
		row["groupId"] = group_id
		row["status"] = order.status
		result += list(row)
		if(!show_orders)
			continue
		row += list(
			"title" = order.title,
			"count" = order.count,
			"purchased" = order.purchased,
			"delivered" = order.delivered,
			"department" = cargo_order ? order.funding_name() : order_suppliers[department_role(order.department_id)],
			"departmentId" = order.department_id,
			"supplier" = order.supplier_role,
			"supplierName" = order_suppliers[order.supplier_role],
			"isRequester" = is_requester,
		)
		var/summary = page && group_id != detail_id
		if(summary)
			row["summary"] = TRUE
		// Cargo's queue also shows where to buy, collect and deliver each outstanding batch.
		if(!summary || is_cargo)
			row["stationStock"] = order.station_stock
			row["destination"] = order.destination
			row["recipientName"] = order.recipient_name
		if((is_cargo || cargo_queue) && length(order.pickups))
			var/list/pickups = list()
			for(var/pickup_id in order.pickups)
				pickups += list(order.pickups[pickup_id])
			row["pickups"] = pickups
		if(summary && !(is_cargo && order.status == "approved"))
			continue
		var/obj/machinery/trade_hub_core/hub = order.hub_ref?.resolve()
		var/list/offer_items = list()
		for(var/pack_type in order.offer_items)
			var/list/item = order.offer_items[pack_type]
			if(!participant)
				item = item.Copy()
				item -= "unitPrice"
			offer_items += list(item)
		row["hub"] = hub?.name
		row["offerItems"] = offer_items
		if(summary)
			continue
		if(length(order.collectors))
			row["collectors"] = assoc_to_values(order.collectors)
		if(order.requested_pack)
			row["requestedPack"] = "[order.requested_pack]"
			if(participant)
				row["minPrice"] = order.min_price
				row["maxPrice"] = order.max_price
			if(is_cargo && (order.can_approve_hub() || order.can_change_hub() || (order.status == "department_review" && manages_budget)))
				hubs ||= SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/trade_hub_core)
				var/list/options = list()
				for(var/obj/machinery/trade_hub_core/source as anything in hubs)
					if(source == hub)
						continue
					var/price = available_order_price(order, source)
					if(price)
						options += list(list("id" = REF(source), "name" = source.name, "price" = price, "stock" = source.stock[order.requested_pack]))
				row["hubOptions"] = options
		var/list/rejection
		if(participant && (order.status in list("rejected", "supplier_declined")))
			var/datum/command_tablet_order/rejected = order.status == "rejected" ? orders[group_id] : order
			if(length(rejected.history))
				rejection = rejected.history[rejected.last_event_index || length(rejected.history)]
		row += list(
			"canDecline" = is_supplier && order.status == "awaiting_supplier",
			"canCancel" = order.can_cancel(is_cargo, manages_budget || (reviewer && is_requester)),
			"received" = order.received,
			"recipient" = order.recipient_ref,
			"requesterName" = order.requester_name,
			"offerRevision" = order.offer_revision,
			"reason" = participant ? order.reason : null,
			"rejectionComment" = rejection?["reason"],
			"autoApproveLimit" = (reviewer || is_requester) ? order.auto_approve_limit : null,
			"total" = participant && length(offer_items) ? order.offer_total : null,
			"expires" = order.expires ? round_timestamp("hh:mm", order.expires - SSticker.round_start_time) : null,
		)
	if(show_titles)
		var/list/decisions = list()
		for(var/list/row as anything in result)
			if(decision_groups[row["groupId"]])
				var/datum/command_tablet_order/order = orders[row["id"]]
				row["title"] = order.title
				decisions += list(row)
		return decisions
	return result

/// The request form and Cargo's manual quote editor share a static catalogue slot.
/datum/command_tablet_session/proc/order_catalog(mob/user, show_orders)
	var/datum/command_tablet_service/service = GLOB.command_tablets
	var/obj/machinery/trade_hub_core/hub = show_orders ? catalog_hub_ref?.resolve() : null
	var/account = show_orders ? catalog_account : null
	return list(
		"catalog" = account ? service.request_catalog(account == COMMAND_TABLET_PERSONAL) : (hub ? service.catalog_data(hub, user) : list()),
		"catalogHub" = hub ? REF(hub) : null,
		"catalogAccount" = account,
		"hubs" = show_orders && service.manages_cargo(signed_role) ? service.hub_data() : list(),
		"suppliers" = show_orders ? service.supplier_data() : list(),
	)

/// Static catalog shared by the tablet and the employee PDA program.
/datum/command_tablet_service/proc/supplier_data()
	var/list/result = list()
	for(var/role in order_suppliers)
		result += list(list("id" = role, "name" = order_suppliers[role]))
	return result

/datum/command_tablet_service/proc/hub_data()
	var/list/result = list()
	for(var/obj/machinery/trade_hub_core/hub as anything in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/trade_hub_core))
		result += list(list("id" = REF(hub), "name" = hub.name))
	return result

/datum/command_tablet_service/proc/find_trade_hub(hub_id) as /obj/machinery/trade_hub_core
	if(istext(hub_id))
		return locate(hub_id) in SSmachines.get_machines_by_type_and_subtypes(/obj/machinery/trade_hub_core)
	return null

/// Direct orders use station prices regardless of which employee will collect them.
/datum/command_tablet_service/proc/request_catalog(personal = FALSE)
	return assoc_to_values(catalog_ranges(personal))

/// Only static catalogues need the item preview and the contents of a single package.
/datum/command_tablet_service/proc/describe_order_pack(list/entry, datum/supply_pack/pack, group)
	var/atom/movable/first_item = length(pack.contains) ? pack.contains[1] : null
	entry["group"] = group || pack.group || "Прочее"
	entry["description"] = pack.desc
	entry["contents"] = pack.trade_manifest()
	entry["icon"] = first_item?.icon
	entry["iconState"] = first_item?.icon_state

/// Manual quotes still use the selected hub and the operator's standing.
/datum/command_tablet_service/proc/catalog_data(obj/machinery/trade_hub_core/hub, mob/user)
	var/list/result = list()
	if(!hub.ensure_catalog())
		return result
	var/reputation = hub.get_reputation(user)
	for(var/pack_id in hub.stock)
		var/datum/supply_pack/pack = SSshuttle.trade_hub_supply_packs[pack_id]
		if(!hub.has_available_pack(pack_id, pack, reputation))
			continue
		var/list/entry = list("id" = "[pack_id]", "name" = pack.name, "price" = hub.purchase_price(pack.get_cost(), reputation))
		describe_order_pack(entry, pack, hub.groups[pack_id])
		result += list(entry)
	return result

#undef COMMAND_TABLET_CAPTAIN
#undef COMMAND_TABLET_PERSONAL
#undef COMMAND_TABLET_ADJUTANT
#undef COMMAND_TABLET_JUSTICE
#undef COMMAND_TABLET_REPRESENTATIVE
