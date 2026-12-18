/// PDA program for issuing a standard security citation and handing over a printed copy.
/datum/computer_file/program/fines_pro
	filename = "finespro"
	filedesc = "ШтрафыPRO+"
	downloader_category = PROGRAM_CATEGORY_SECURITY
	extended_desc = "Удобное приложение для оформления штрафов."
	program_icon = "file-invoice-dollar"
	program_open_overlay = "id"
	tgui_id = "NtosFinesPro"
	size = 4
	can_run_on_flags = PROGRAM_PDA
	program_flags = PROGRAM_ON_NTNET_STORE | PROGRAM_REQUIRES_NTNET | PROGRAM_UNIQUE_COPY
	download_access = list(ACCESS_SECURITY)
	run_access = list(ACCESS_SECURITY)

	/// Latest receipt per viewer. A global counter prevents replay after closing the UI.
	var/list/receipts = list()
	var/submission_number = 0

/// Issuing a citation always requires a physical ID, even on devices that bypass NTOS launch checks.
/datum/computer_file/program/fines_pro/proc/get_authorized_id()
	var/obj/item/card/id/officer_id = computer?.stored_id?.GetID()
	if(officer_id && (ACCESS_SECURITY in officer_id.GetAccess()))
		return officer_id
	return null

/datum/computer_file/program/fines_pro/ui_data(mob/user)
	var/authorized = !isnull(get_authorized_id())
	var/list/receipt = receipts[REF(user)]
	var/list/records = list()
	if(authorized)
		for(var/datum/record/crew/record as anything in GLOB.manifest.general)
			records += list(list("ref" = REF(record), "name" = record.name, "rank" = record.rank))

	return list(
		"authorized" = authorized,
		"records" = records,
		"paper_count" = computer.stored_paper,
		"max_fine" = CONFIG_GET(number/maxfine),
		"program_uid" = uid,
		"submission_number" = submission_number,
		"handled_submission" = authorized ? receipt?["number"] : null,
		"feedback" = authorized ? receipt?["error"] : null,
	)

/datum/computer_file/program/fines_pro/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(. || action != "issue_fine")
		return

	var/request_number = params["submission_number"]
	if(params["program_uid"] != uid || !IS_FINITE(request_number) || request_number < 0 || request_number > submission_number || request_number != round(request_number))
		return TRUE
	var/mob/user = ui.user
	var/viewer_ref = REF(user)
	if(request_number != submission_number)
		var/list/previous = receipts[viewer_ref]
		if(!previous || previous["number"] < request_number)
			receipts[viewer_ref] = list("number" = request_number, "error" = "Другой оператор уже отправил заявку. Подтвердите свой штраф ещё раз.")
		return TRUE
	submission_number++
	var/datum/record/crew/target
	if(istext(params["record_ref"]))
		target = locate(params["record_ref"]) in GLOB.manifest.general
	var/outcome = issue_fine(user, target, params)
	var/datum/crime/citation/citation = outcome
	receipts[viewer_ref] = list("number" = request_number, "error" = istext(outcome) ? outcome : null)
	if(istype(citation))
		var/recipient_name = target.name
		var/issuer_key = user.ckey
		var/issuer_name = user.real_name
		var/citation_ref = REF(citation)
		var/reason = citation.name
		var/details = citation.details
		var/amount = citation.fine
		citation.alert_owner(user, computer, recipient_name, "Вам выписан штраф на [amount][MONEY_SYMBOL]. [reason]. Оплата в отделе службы безопасности.")
		SSblackbox.ReportCitation(citation_ref, issuer_key, issuer_name, recipient_name, reason, details, amount)
	return TRUE

/datum/computer_file/program/fines_pro/ui_close(mob/user)
	receipts -= REF(user)
	return ..()

/// Returns the issued citation or an error for the submitting viewer.
/datum/computer_file/program/fines_pro/proc/issue_fine(mob/user, datum/record/crew/target, list/params)
	var/obj/item/card/id/officer_id = get_authorized_id()
	if(!officer_id)
		return "Вставьте в ПДА карту с доступом в службу безопасности."
	if(!computer.get_ntnet_status())
		return "Нет соединения с NTNet."

	if(!istype(target) || QDELETED(target))
		return "Запись сотрудника не найдена."

	var/amount = params["amount"]
	var/max_fine = CONFIG_GET(number/maxfine)
	if(!IS_FINITE(amount) || amount < 1 || amount > max_fine || amount != round(amount))
		return "Введите целую сумму от 1 до [max_fine]."

	var/article = istext(params["article"]) ? trim(params["article"], MAX_MESSAGE_LEN) : ""
	if(!article)
		return "Укажите номер статьи."
	var/details = istext(params["details"]) ? trim(params["details"], MAX_MESSAGE_LEN) : ""

	// Citation text is also used as HTML in the warrant console's printout.
	article = html_encode(article)
	details = html_encode(details)
	var/reason = "Статья [article]"
	if(!computer.print_fine_notice(user, officer_id, target.name, article, details, amount))
		return "В принтере ПДА закончилась бумага."

	var/datum/crime/citation/citation = new(name = reason, details = details, author = user, fine = amount)
	target.citations += citation
	computer.investigate_log("New Citation: <strong>[reason]</strong> Fine: [amount] | Added to [target.name] by [key_name(user)]", INVESTIGATE_RECORDS)
	var/turf/print_location = get_turf(computer)
	if(print_location)
		playsound(print_location, 'sound/items/taperecorder/taperecorder_print.ogg', 40, FALSE)
		addtimer(CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(playsound), print_location, 'sound/items/poster/poster_ripped.ogg', 30, FALSE), 0.8 SECONDS)
	return citation
