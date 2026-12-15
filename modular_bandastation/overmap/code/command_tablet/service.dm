#define COMMAND_TABLET_CAPTAIN "captain"
#define COMMAND_TABLET_PERSONAL "personal"
#define COMMAND_TABLET_ADJUTANT "adjunct"
#define COMMAND_TABLET_JUSTICE "justice"
#define COMMAND_TABLET_REPRESENTATIVE "representative"

GLOBAL_DATUM_INIT(command_tablets, /datum/command_tablet_service, new)

/// Round-owned permissions and work. A physical tablet only holds a session.
/datum/command_tablet_service
	var/list/assignments = list()
	var/datum/weakref/captain_record
	var/datum/weakref/captain_mind
	var/list/tablets = list()
	var/list/tablet_recipients = list()
	var/list/tasks = list()
	var/list/orders = list()
	var/list/processed_payments = list()
	var/list/history = list()
	var/next_id = 0
	var/seeded = FALSE

	var/static/list/role_names = list(
		COMMAND_TABLET_CAPTAIN = "Капитан",
		ACCOUNT_ENG = "Старший инженер",
		ACCOUNT_MED = "Главный врач",
		ACCOUNT_SCI = "Научный руководитель",
		ACCOUNT_SEC = "Глава службы безопасности",
		ACCOUNT_SRV = "Глава персонала",
		ACCOUNT_CAR = "Квартирмейстер",
		ACCOUNT_EXP = "Руководитель экспедиции",
		COMMAND_TABLET_JUSTICE = "Магистрат",
		COMMAND_TABLET_REPRESENTATIVE = "Представитель Нанотрейзен",
		COMMAND_TABLET_ADJUTANT = "Адъютант",
	)
	var/static/list/starting_roles = list(
		/datum/job/chief_engineer = ACCOUNT_ENG,
		/datum/job/chief_medical_officer = ACCOUNT_MED,
		/datum/job/research_director = ACCOUNT_SCI,
		/datum/job/head_of_security = ACCOUNT_SEC,
		/datum/job/head_of_personnel = ACCOUNT_SRV,
		/datum/job/quartermaster = ACCOUNT_CAR,
		/datum/job/explorer/leader = ACCOUNT_EXP,
		/datum/job/magistrate = COMMAND_TABLET_JUSTICE,
		/datum/job/nanotrasen_representative = COMMAND_TABLET_REPRESENTATIVE,
		/datum/job/bridge_assistant = COMMAND_TABLET_ADJUTANT,
	)
	var/static/list/staff_departments = list(
		ACCOUNT_ENG = /datum/job_department/engineering,
		ACCOUNT_MED = /datum/job_department/medical,
		ACCOUNT_SCI = /datum/job_department/science,
		ACCOUNT_SEC = /datum/job_department/security,
		ACCOUNT_SRV = /datum/job_department/service,
		ACCOUNT_CAR = /datum/job_department/cargo,
		ACCOUNT_EXP = /datum/job_department/expedition,
		COMMAND_TABLET_JUSTICE = /datum/job_department/justice,
		COMMAND_TABLET_REPRESENTATIVE = /datum/job_department/nanotrasen_representation,
	)

/datum/command_tablet_service/Destroy()
	QDEL_LIST_ASSOC_VAL(tasks)
	QDEL_LIST_ASSOC_VAL(orders)
	return ..()

/datum/command_tablet_service/proc/enabled()
	return !!SSmapping.current_map?.overmap

/// This immutable record links a manifest entry to the character, including after a rename.
/datum/command_tablet_service/proc/record_mind(datum/record/crew/record) as /datum/mind
	if(!record?.lock_ref)
		return null
	var/datum/record/locked/identity = locate(record.lock_ref) in GLOB.manifest.locked
	return identity?.mind_ref?.resolve()

/datum/command_tablet_service/proc/find_member(datum/mind/mind) as /datum/record/crew
	if(!mind)
		return null
	for(var/datum/record/crew/record as anything in GLOB.manifest.general)
		if(record_mind(record) == mind)
			return record
	return null

/datum/command_tablet_service/proc/crew_member(record_ref) as /datum/record/crew
	if(istext(record_ref))
		return locate(record_ref) in GLOB.manifest.general
	return null

/// The role never derives from the user-editable fields or access list of an ID card.
/datum/command_tablet_service/proc/can_identify(mob/living/carbon/human/user, obj/item/card/id/card, datum/record/crew/record)
	return istype(user) && istype(card) && (record in GLOB.manifest.general) && record_mind(record) == user.mind && card.registered_name == user.real_name && card.registered_account && card.registered_account == SSeconomy.bank_accounts_by_id["[user.account_id]"]

/// A session checks its original card directly, including when it moves into a carried PDA.
/datum/command_tablet_service/proc/identity_card(mob/living/carbon/human/user, datum/record/crew/record, obj/item/card/id/expected_card) as /obj/item/card/id
	if(!istype(user) || !record)
		return null
	var/obj/item/card/id/card = user.get_idcard(TRUE)
	if((!expected_card || expected_card == card) && can_identify(user, card, record))
		return card
	if(expected_card)
		var/obj/item/modular_computer/pda/slotted_pda = expected_card.loc
		if(istype(slotted_pda) && slotted_pda.GetID() == expected_card && user.contains(slotted_pda) && can_identify(user, expected_card, record))
			return expected_card
		return null
	for(var/obj/item/modular_computer/pda/pda as anything in user.get_all_contents_type(/obj/item/modular_computer/pda))
		card = pda.GetID()
		if(card?.loc == pda && can_identify(user, card, record))
			return card
	return null

/// Identify a crew member by their own ID outside a tablet session.
/datum/command_tablet_service/proc/authenticated_member(mob/living/carbon/human/user) as /datum/record/crew
	if(!enabled() || !istype(user))
		return null
	var/datum/record/crew/record = find_member(user.mind)
	if(identity_card(user, record))
		return record
	return null

/// Verify personal credentials and the current roster for purchases outside the tablet.
/datum/command_tablet_service/proc/authenticated_role(mob/living/carbon/human/user)
	return get_role(authenticated_member(user))

/datum/command_tablet_service/proc/member_account(datum/record/crew/member) as /datum/bank_account
	var/datum/mind/mind = record_mind(member)
	var/mob/living/carbon/human/employee = mind?.current
	if(istype(employee))
		return SSeconomy.bank_accounts_by_id["[employee.account_id]"]
	return null

/datum/command_tablet_service/proc/get_role(datum/record/crew/record)
	if(!(record in GLOB.manifest.general))
		return null
	var/datum/mind/regular_captain = captain_mind?.resolve()
	if(captain_record?.resolve() == record || (regular_captain && regular_captain == record_mind(record)) || is_acting_captain(record))
		return COMMAND_TABLET_CAPTAIN
	return assignments[REF(record)]

/datum/command_tablet_service/proc/can_spend(role, account_id)
	if(role == COMMAND_TABLET_CAPTAIN)
		return account_id == ACCOUNT_COM
	if(!role || role == COMMAND_TABLET_ADJUTANT || !(role in role_names))
		return FALSE
	return role == account_id || (role == ACCOUNT_SRV && account_id == ACCOUNT_CIV)

/// A regular captain takes precedence over a temporary holder of tablet permissions.
/datum/command_tablet_service/proc/register_captain(mob/living/carbon/human/captain)
	if(!enabled() || !istype(captain) || !is_captain_job(captain.mind?.assigned_role))
		return
	captain_mind = WEAKREF(captain.mind)
	captain_record = WEAKREF(find_member(captain.mind))
	acting_record = null
	acting_account = null
	issue_tablet(captain)
	refresh_tablets()

/// Populate the default tablet roster from the roundstart crew.
/datum/command_tablet_service/proc/seed_roundstart()
	if(seeded || !enabled())
		return
	seeded = TRUE
	for(var/datum/record/crew/record as anything in GLOB.manifest.general)
		var/datum/mind/mind = record_mind(record)
		var/datum/job/job = mind?.assigned_role
		if(!job || !ishuman(mind.current))
			continue
		var/role = starting_roles[job.type]
		if(role)
			assignments[REF(record)] = role
		if(is_captain_job(job))
			register_captain(mind.current)

/// Give a newly arrived department head the default role if the roster has a vacancy.
/datum/command_tablet_service/proc/assign_latejoin_head(datum/record/crew/record, datum/job/job)
	if(!enabled())
		return
	var/role = starting_roles[job.type]
	if(!(role in staff_departments))
		return
	for(var/record_ref in assignments)
		if(assignments[record_ref] == role && crew_member(record_ref))
			return
	assignments[REF(record)] = role
	refresh_tablets()

/// A job outfit supplies gear independently of who holds the corresponding tablet role.
/datum/command_tablet_service/proc/equip_outfit_tablet(mob/living/carbon/human/user, job_type)
	if(job_type && enabled() && (job_type == /datum/job/captain || starting_roles[job_type]))
		issue_tablet(user)

/datum/command_tablet_service/proc/issue_tablet(mob/living/carbon/human/user)
	if(!istype(user))
		return
	var/recipient_ref = REF(user.mind || user)
	if(tablet_recipients[recipient_ref])
		return
	tablet_recipients[recipient_ref] = TRUE
	var/obj/item/command_tablet/tablet = new(get_turf(user))
	tablet.last_owner = user.real_name
	user.equip_in_one_of_slots(tablet, list(LOCATION_BACKPACK, LOCATION_LPOCKET, LOCATION_RPOCKET, LOCATION_HANDS), indirect_action = TRUE, qdel_on_fail = FALSE)

/datum/command_tablet_service/proc/set_assignment(datum/record/crew/actor, role, datum/record/crew/target, revoke = FALSE)
	if(get_role(actor) != COMMAND_TABLET_CAPTAIN || !(target in GLOB.manifest.general) || get_role(target) == COMMAND_TABLET_CAPTAIN)
		return FALSE
	if(!istext(role) || role == COMMAND_TABLET_CAPTAIN || !(role in role_names))
		return FALSE
	var/target_ref = REF(target)
	if(revoke)
		if(assignments[target_ref] != role)
			return FALSE
		assignments -= target_ref
	else
		if(role != COMMAND_TABLET_ADJUTANT)
			for(var/record_ref in assignments.Copy())
				if(assignments[record_ref] == role)
					assignments -= record_ref
		assignments[target_ref] = role
	record_event(revoke ? "Доступ отозван" : "Роль назначена", role_names[role], actor.name, target.name)
	return TRUE

/datum/command_tablet_service/proc/record_event(event, reason, actor, target, reference)
	history += list(list(
		"time" = round_timestamp("hh:mm"),
		"type" = event,
		"reason" = reason,
		"actor" = actor,
		"to" = target,
		"reference" = reference,
	))
	refresh_tablets()

/// Notify potential viewers on any page with counters. The session rechecks visibility when building the update.
/datum/command_tablet_service/proc/refresh_tablets(page, datum/command_tablet_order/order, datum/command_tablet_task/task)
	for(var/serial in tablets)
		var/datum/weakref/entry = tablets[serial]
		var/obj/item/command_tablet/tablet = entry.resolve()
		if(!length(tablet?.open_uis) || tablet.refresh_timer)
			continue
		var/datum/command_tablet_session/session = tablet.session
		if(page && session.view_page != page)
			continue
		var/role = session.signed_role
		if((order || task) && role != COMMAND_TABLET_CAPTAIN && role != COMMAND_TABLET_ADJUTANT)
			var/datum/record/crew/member = session.record_ref?.resolve()
			if(!member)
				continue
			if(task && !task.can_manage(member, role) && !task.is_assignee(member, role))
				continue
			// A review event can precede forwarding the order to its supplier within the same tick.
			if(order && role != order.supplier_role && !can_manage_order_budget(role, order.department_id))
				var/member_id = REF(member)
				if(member_id != order.requester_ref && member_id != order.recipient_ref)
					continue
		tablet.queue_refresh()

/// Mark every relevant app, but ring only one device and keep the message private to the recipient.
/datum/command_tablet_service/proc/notify_member(datum/record/crew/record, message, tablet_alert = FALSE, program_name)
	var/datum/mind/mind = record_mind(record)
	var/mob/living/current = mind?.current
	if(!current || current.stat == DEAD)
		return
	var/sender = "командного планшета"
	var/obj/item/device
	var/rang = FALSE
	for(var/obj/item/modular_computer/pda/pda in current.contents)
		if(!pda.get_ntnet_status() || pda.get_integrity() <= pda.integrity_failure * pda.max_integrity)
			continue
		if(!pda.check_power_override(PROGRAM_BASIC_CELL_USE) && pda.internal_cell?.charge < PROGRAM_BASIC_CELL_USE)
			continue
		// Role-only work is visible on the command tablet, not in the personal apps.
		var/datum/computer_file/program/command_tasks/program
		if(program_name)
			program = pda.find_file_by_name(program_name)
			if(!istype(program))
				continue
			sender = "«[program.filedesc]»"
			program.alert_pending = program != pda.active_program
		device ||= pda
		if(!program_name && !tablet_alert)
			break
		if(rang || (program && (!program.alert_able || program.alert_silenced)))
			continue
		var/datum/computer_file/program/messenger/messenger = locate() in pda.stored_files
		if(!messenger?.alert_able || messenger.alert_silenced || !pda.use_energy(PROGRAM_BASIC_CELL_USE, check_programs = FALSE))
			continue
		device = pda
		rang = TRUE
		pda.ring(messenger.ringtone, list(current))
	if(!device || (tablet_alert && !rang))
		var/role = get_role(record)
		var/obj/item/command_tablet/tablet = notification_tablet(role, current)
		if(tablet)
			device ||= tablet
			if(tablet_alert && role != COMMAND_TABLET_ADJUTANT)
				current.playsound_local(get_turf(tablet), 'sound/machines/beep/twobeep_high.ogg', 50, FALSE, pressure_affected = FALSE)
	if(device)
		show_notification(current, device, sender, message)

/// Render one private chat message with the receiving device's icon, independently of its ringtone.
/datum/command_tablet_service/proc/show_notification(mob/living/current, obj/item/device, sender, message)
	to_chat(current, span_infoplain("[icon2html(device, current)] <b>Сообщение от [sender]</b> — [message]"))

/// Command staff can receive notifications on a working tablet even when it is in a bag.
/datum/command_tablet_service/proc/notification_tablet(role, mob/living/current)
	if(!role || !find_functional_ntnet_relay())
		return null
	for(var/obj/item/command_tablet/tablet as anything in current.get_all_contents_type(/obj/item/command_tablet))
		if(!tablet.frozen)
			return tablet
	return null

/datum/command_tablet_service/proc/new_id()
	next_id++
	return "[next_id]"

/proc/command_tablet_text(value, limit)
	if(istext(value))
		return trim(sanitize(value, apply_ic_filter = TRUE), limit)
	return ""

/proc/command_tablet_number(value)
	if(!isnum(value) && !istext(value))
		return null
	var/amount = isnum(value) ? value : text2num(value)
	if(!amount || !IS_FINITE(amount) || amount <= 0 || amount != round(amount) || amount > 1e7)
		return null
	return amount
