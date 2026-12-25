/obj/item/paper/fine_notice
	name = "fine notice"
	desc = "Письмо счастья! Счастье поступит на счёт СБ после оплаты."
	icon = 'modular_bandastation/fines_pro/icons/fine_notice.dmi'
	paper_interface = "FineNotice"
	icon_state = "fine_notice"
	lefthand_file = 'modular_bandastation/fines_pro/icons/fine_notice_lefthand.dmi'
	righthand_file = 'modular_bandastation/fines_pro/icons/fine_notice_righthand.dmi'

/obj/item/paper/fine_notice/ui_static_data(mob/user)
	. = ..()
	if(name == initial(name))
		.[LIST_PAPER_NAME] = capitalize(declent_ru(NOMINATIVE))
	.[LIST_PAPER_COLOR] = COLOR_FINE_NOTICE

/obj/item/paper/fine_notice/proc/fill(mob/user, obj/item/card/id/officer_id, recipient_name, article, details, amount, document_number)
	var/datum/paper_replacement/datetime/station_datetime = GLOB.paper_replacements["datetime"]
	var/issuer_signature = html_encode(trim(officer_id.registered_name || "") || "имя не зарегистрировано")
	if(officer_id.assignment)
		issuer_signature += " ([html_encode(job_title_ru(officer_id.assignment))])"
	var/detail_suffix = details ? " - [replacetext(details, "\n", "<br>")]" : ""
	var/notice = {"<center><h3>УВЕДОМЛЕНИЕ О ШТРАФЕ</h3></center>
		<hr>
		<b>Постановление:</b> № [document_number]<br>
		<b>Получатель:</b> [html_encode(recipient_name)]<br>
		<b>Статья и детали:</b> [article][detail_suffix]<br>
		<b>Сумма:</b> [amount][MONEY_SYMBOL]<br>
		<b>Уполномоченный сотрудник:</b> [issuer_signature]<br>
		<b>Дата и время:</b> [station_datetime.get_replacement(user)]
		<hr>
		<i>Для оплаты воспользуйтесь терминалом оплаты штрафов в отделе службы безопасности.</i>"}
	// PaperSheet expands bracketed form fields even after sanitization. Keep printed brackets literal.
	add_raw_text(replacetext(notice, "\[", "<span>\[</span>"))

/obj/item/modular_computer/proc/print_fine_notice(mob/user, obj/item/card/id/officer_id, recipient_name, article, details, amount)
	if(stored_paper < 1)
		return FALSE
	var/static/round_prefix = rand(10000, 99999)
	var/static/notices_issued = 0
	var/obj/item/paper/fine_notice/notice = new(drop_location())
	notices_issued++
	notice.fill(user, officer_id, recipient_name, article, details, amount, "[round_prefix]-[add_leading(notices_issued, 3, "0")]")
	notice.update_appearance()
	stored_paper--
	if(Adjacent(user) && !user.put_in_active_hand(notice))
		for(var/hand_index in user.get_empty_held_indexes())
			if(user.put_in_hand(notice, hand_index))
				break
	return TRUE
