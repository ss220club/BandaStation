/datum/unit_test/fines_pro_preinstall/Run()
	var/list/security_pdas = list(
		/obj/item/modular_computer/pda/crew/security,
		/obj/item/modular_computer/pda/crew/detective,
		/obj/item/modular_computer/pda/crew/warden,
		/obj/item/modular_computer/pda/crew/heads/hos,
		/obj/item/modular_computer/pda/veteran_advisor,
	)
	for(var/pda_type in security_pdas)
		var/obj/item/modular_computer/pda/pda = allocate(pda_type)
		TEST_ASSERT(locate(/datum/computer_file/program/fines_pro) in pda.stored_files, "[pda_type] should have FinesPRO+ installed.")

/datum/unit_test/fines_pro
	abstract_type = /datum/unit_test/fines_pro
	var/mob/living/carbon/human/consistent/user
	var/obj/item/card/id/advanced/id
	var/datum/record/crew/target
	var/obj/item/modular_computer/pda/crew/security/pda
	var/datum/computer_file/program/fines_pro/program
	var/datum/tgui/ui

/datum/unit_test/fines_pro/New()
	. = ..()
	user = EASY_ALLOCATE()
	id = EASY_ALLOCATE()
	id.set_access(list(ACCESS_SECURITY), FORCE_ADD_ALL)
	target = allocate(/datum/record/crew)
	// The reserved test level needs a relay and a long-range PDA.
	var/obj/machinery/ntnet_relay/relay = EASY_ALLOCATE()
	relay.set_is_operational(TRUE)

/datum/unit_test/fines_pro/Destroy()
	// Issued citations retain their authors and aren't allocated by the test harness.
	QDEL_LIST(target.citations)
	return ..()

/datum/unit_test/fines_pro/proc/open_pda()
	pda = EASY_ALLOCATE()
	pda.long_ranged = TRUE
	pda.insert_id(id)
	program = locate() in pda.stored_files
	ui = allocate(/datum/tgui, user, pda, program.tgui_id)
	return list(
		"program_uid" = program.uid,
		"submission_number" = program.submission_number,
		"record_ref" = REF(target),
		"article" = "101",
		"details" = "Test",
		"amount" = 1,
	)

/datum/unit_test/fines_pro/access/Run()
	var/list/request = open_pda()
	TEST_ASSERT(pda.get_ntnet_status(), "The access test requires network coverage.")
	var/list/form = program.ui_data(user)
	TEST_ASSERT(form["authorized"], "Security access on a generic ID must be sufficient.")
	pda.remove_id()
	var/paper_count = pda.stored_paper
	program.ui_act("issue_fine", request, ui)
	form = program.ui_data(user)
	TEST_ASSERT(!form["authorized"] && !length(form["records"]), "A PDA without an ID must hide the manifest.")
	TEST_ASSERT_EQUAL(length(target.citations), 0, "Removing the ID after opening the form must block issuance.")
	TEST_ASSERT_EQUAL(pda.stored_paper, paper_count, "Removing the ID must not consume paper.")

	id.set_access(list(ACCESS_HYDROPONICS), FORCE_ADD_ALL)
	pda.insert_id(id)
	form = program.ui_data(user)
	request["submission_number"] = form["submission_number"]
	program.ui_act("issue_fine", request, ui)
	TEST_ASSERT(!form["authorized"], "An inserted ID without security access must still be rejected.")
	TEST_ASSERT_EQUAL(length(target.citations), 0, "Replacing the ID with a civilian one must block issuance.")
	TEST_ASSERT_EQUAL(pda.stored_paper, paper_count, "Replacing the ID must not consume paper.")

/datum/unit_test/fines_pro/issuance/Run()
	var/regex/number_format = regex(@"(\d{5})-(\d{3,})")
	var/first_prefix
	var/first_sequence
	var/list/first_request
	for(var/document in 1 to 2)
		id.registered_name = document == 1 ? "Card Owner" : null
		id.assignment = document == 1 ? JOB_WARDEN : null
		var/list/request = open_pda()

		if(document == 1)
			TEST_ASSERT(user.put_in_active_hand(pda), "Expected the first PDA in the active hand.")
		else
			TEST_ASSERT(user.put_in_inactive_hand(pda), "Expected the second PDA in the inactive hand.")
			program.ui_act("issue_fine", first_request, ui)
			TEST_ASSERT_EQUAL(length(target.citations), 1, "A past request cannot be replayed on a fresh installation.")
			pda.stored_paper = 0
			program.ui_act("issue_fine", request, ui)
			TEST_ASSERT_EQUAL(length(target.citations), 1, "Failed printing must leave the record intact.")
			TEST_ASSERT_NULL(user.get_active_held_item(), "An empty printer produced a notice.")
			request["submission_number"] = program.submission_number

		pda.stored_paper = 2
		program.ui_act("issue_fine", request, ui)
		program.ui_act("issue_fine", request, ui)
		TEST_ASSERT_EQUAL(length(target.citations), document, "A repeated request must issue exactly one citation.")
		TEST_ASSERT_EQUAL(pda.stored_paper, 1, "A repeated request must print exactly one notice.")
		var/datum/crime/citation/citation = target.citations[document]
		TEST_ASSERT_EQUAL(citation.author, user, "The security record must retain the actual operator as author.")
		TEST_ASSERT_EQUAL(citation.fine, 1, "The citation must retain the entered amount.")
		TEST_ASSERT_EQUAL(citation.details, "Test", "The citation must retain the entered details.")
		TEST_ASSERT_EQUAL(target.wanted_status, WANTED_NONE, "A fine must preserve the wanted status.")
		var/obj/item/paper/fine_notice/notice = document == 1 ? user.get_inactive_held_item() : user.get_active_held_item()
		TEST_ASSERT(istype(notice), "The recipient should receive the printed notice.")
		var/printed_text = notice.get_raw_text()
		var/expected_signer = document == 1 ? "Card Owner ([JOB_WARDEN_RU])" : "имя не зарегистрировано"
		TEST_ASSERT(findtext(printed_text, "[expected_signer]<br>"), "The notice should show the name and job from the inserted card.")
		TEST_ASSERT(number_format.Find(printed_text), "A printed ruling must contain its round prefix and serial number.")
		if(document == 1)
			first_request = request
			first_prefix = number_format.group[1]
			first_sequence = text2num(number_format.group[2])
		else
			TEST_ASSERT_EQUAL(number_format.group[1], first_prefix, "All PDAs must print the same round prefix.")
			TEST_ASSERT_EQUAL(text2num(number_format.group[2]), first_sequence + 1, "Separate PDAs must share the sequence; failed printing must not consume a number.")
		user.dropItemToGround(notice)
		user.dropItemToGround(pda)
		pda.remove_id()

/datum/unit_test/fines_pro/delivery/Run()
	open_pda()
	var/turf/printer_turf = get_step(get_turf(user), EAST)
	pda.forceMove(printer_turf)
	var/obj/item/pen/first = EASY_ALLOCATE()
	var/obj/item/pen/second = EASY_ALLOCATE()
	TEST_ASSERT(user.put_in_active_hand(first) && user.put_in_inactive_hand(second), "Both hands must be occupied.")
	pda.print_fine_notice(user, id, target.name, "101", "", 1)
	TEST_ASSERT(locate(/obj/item/paper/fine_notice) in printer_turf, "When both hands are full, the notice must stay at the adjacent PDA.")

	user.dropItemToGround(second)
	pda.print_fine_notice(user, id, target.name, "101", "", 1)
	TEST_ASSERT(istype(user.get_inactive_held_item(), /obj/item/paper/fine_notice), "An adjacent operator must receive the notice in their free hand.")

	user.dropItemToGround(first)
	var/turf/distant_turf = get_step(printer_turf, EAST)
	pda.forceMove(distant_turf)
	pda.print_fine_notice(user, id, target.name, "101", "", 1)
	TEST_ASSERT(locate(/obj/item/paper/fine_notice) in distant_turf, "A distant operator's notice must stay at the PDA.")

/datum/unit_test/fines_pro/receipts/Run()
	var/list/request = open_pda()
	var/mob/living/carbon/human/consistent/second_user = EASY_ALLOCATE()
	var/datum/tgui/second_ui = allocate(/datum/tgui, second_user, pda, program.tgui_id)
	request["details"] = ""
	var/first_number = request["submission_number"]
	program.ui_act("issue_fine", request, ui)
	program.ui_act("issue_fine", request, second_ui)
	var/list/conflict = program.ui_data(second_user)
	TEST_ASSERT(conflict["feedback"] && conflict["handled_submission"] == first_number, "A competing submission must receive a retryable error.")
	request["submission_number"] = program.submission_number
	program.ui_act("issue_fine", request, second_ui)
	var/list/first_data = program.ui_data(user)
	var/list/second_data = program.ui_data(second_user)
	TEST_ASSERT_EQUAL(first_data["handled_submission"], first_number, "Another viewer must not replace the first receipt.")
	TEST_ASSERT_EQUAL(second_data["handled_submission"], request["submission_number"], "The second viewer must see their own receipt.")
	TEST_ASSERT_EQUAL(length(target.citations), 2, "Both viewers may issue a fine without details.")
	program.ui_close(user)
	request["submission_number"] = first_number
	program.ui_act("issue_fine", request, ui)
	TEST_ASSERT_EQUAL(length(target.citations), 2, "Closing the UI must not allow replay.")
