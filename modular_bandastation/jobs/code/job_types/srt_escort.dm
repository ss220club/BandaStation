#define SRT_ESCORT_REQUEST "запрашиваю офицера срт на станцию, для собственной защиты"

/// A personal remote issued in the junior officer's briefcase.
/obj/item/srt_escort_remote
	name = "пульт вызова СРТ"
	desc = "Личный пульт младшего офицера ЦК. Для вызова охраны нужна гарнитура с доступом к каналу ЦК."
	icon = 'icons/obj/devices/remote.dmi'
	icon_state = "remote"
	inhand_icon_state = "electronic"
	lefthand_file = 'icons/mob/inhands/items/devices_lefthand.dmi'
	righthand_file = 'icons/mob/inhands/items/devices_righthand.dmi'
	w_class = WEIGHT_CLASS_TINY
	/// Bound on issue so another holder cannot use the remote.
	var/datum/weakref/officer_ref

/obj/item/srt_escort_remote/attack_self(mob/user, modifiers)
	if(..() || !ishuman(user))
		return
	var/client/requester = GET_CLIENT(user)
	if(!can_request(user, requester))
		return
	var/choice = tgui_alert(user, "Вы скажете в канал ЦК «[SRT_ESCORT_REQUEST]». Вызвать оперативника для личной охраны?", "Вызов СРТ", list("Вызвать", "Отмена"), timeout = 30 SECONDS)
	if(choice == "Вызвать")
		request_escort(user, requester)

/// Confirming a stale dialog must never transmit or reserve another escort.
/obj/item/srt_escort_remote/proc/request_escort(mob/living/carbon/human/officer, client/requester)
	if(!can_request(officer, requester) || !find_arrival_turf(officer))
		return FALSE
	var/datum/job/donor/navy_junior_officer/officer_job = officer.mind.assigned_role
	officer_job.srt_polling = TRUE
	var/spoken = officer.say(SRT_ESCORT_REQUEST, message_mods = list(
		RADIO_EXTENSION = RADIO_CHANNEL_CENTCOM,
		LITERAL_SPEECH_CHECK = CALLBACK(src, PROC_REF(can_transmit_request), officer, requester),
	))
	if(!spoken || !can_dispatch(officer, requester))
		officer_job.srt_polling = FALSE
		return FALSE

	var/success = recruit_escort(officer, requester)
	officer_job.srt_polling = FALSE
	if(success)
		officer_job.srt_dispatched = TRUE
	else
		COOLDOWN_START(officer_job, srt_retry, 1 MINUTES)
	return success

#undef SRT_ESCORT_REQUEST

/// The remote must be in hand until the officer sends the request.
/obj/item/srt_escort_remote/proc/can_request(mob/living/carbon/human/officer, client/requester)
	if(!can_dispatch(officer, requester) || !officer.is_holding(src))
		return FALSE
	var/datum/job/donor/navy_junior_officer/officer_job = officer.mind.assigned_role
	if(officer_job.srt_polling)
		balloon_alert(officer, "запрос уже отправлен")
		return FALSE
	if(!COOLDOWN_FINISHED(officer_job, srt_retry))
		to_chat(officer, span_warning("Повторить запрос можно через [DisplayTimeText(COOLDOWN_TIMELEFT(officer_job, srt_retry))]."))
		return FALSE
	return TRUE

/// The speech filter may yield. Recheck the transmitter before the line can be spoken locally.
/obj/item/srt_escort_remote/proc/can_transmit_request(mob/living/carbon/human/officer, client/requester)
	if(!can_dispatch(officer, requester) || !officer.is_holding(src))
		return FALSE
	var/obj/item/radio/headset/headset = officer.get_headset_for_channel(RADIO_CHANNEL_CENTCOM)
	if(!headset || is_within_radio_jammer_range(headset, FREQ_CENTCOM))
		to_chat(officer, span_warning("Не удалось связаться с ЦК. Проверьте гарнитуру, микрофон и канал ЦК."))
		return FALSE
	if(HAS_TRAIT(officer, TRAIT_SIGN_LANG) && !HAS_TRAIT(officer, TRAIT_CAN_SIGN_ON_COMMS))
		to_chat(officer, span_warning("Вы не можете передать запрос по рации на языке жестов."))
		return FALSE
	return TRUE

/// The officer may put the remote away once the request is on the air.
/obj/item/srt_escort_remote/proc/can_dispatch(mob/living/carbon/human/officer, client/requester)
	if(QDELETED(src) || QDELETED(officer) || !ishuman(officer) || !requester || GET_CLIENT(officer) != requester)
		return FALSE
	var/datum/job/donor/navy_junior_officer/officer_job = officer.mind?.assigned_role
	if(!istype(officer_job) || officer.mind != officer_ref?.resolve())
		balloon_alert(officer, "доступ запрещён")
		return FALSE
	if(officer_job.srt_dispatched)
		balloon_alert(officer, "охрана уже прибыла")
		return FALSE
	if(IS_UNCONSCIOUS_OR_CRIT(officer) || officer.incapacitated || !isopenturf(officer.loc))
		return FALSE
	if(!SSticker.IsRoundInProgress() || !(GLOB.ghost_role_flags & GHOSTROLE_SPAWNER) || !(GLOB.ghost_role_flags & GHOSTROLE_STATION_SENTIENCE))
		to_chat(officer, span_warning("Сейчас ЦК не принимает запросы на сопровождение."))
		return FALSE
	return TRUE

/// Choose a clear, breathable tile beside the officer at the time of arrival.
/obj/item/srt_escort_remote/proc/find_arrival_turf(mob/living/officer)
	for(var/turf/tile as anything in get_adjacent_open_turfs(officer))
		if(is_safe_turf(tile, extended_safety_checks = TRUE, no_teleport = TRUE) && officer.Adjacent(tile))
			return tile
	to_chat(officer, span_warning("Рядом нет безопасного места для прибытия оперативника. Выйдите на свободный участок и повторите вызов."))
	return null

/// Apply the live Blueshield requirements without reserving that job or requiring a donor tier.
/obj/item/srt_escort_remote/proc/can_volunteer(mob/dead/observer/ghost, datum/job/blueshield/requirements)
	if(!istype(ghost) || QDELETED(ghost) || !ghost.client || !ghost.ckey)
		return FALSE
	var/client/volunteer = ghost.client
	if(!requirements.player_old_enough(volunteer) || requirements.required_playtime_remaining(volunteer))
		return FALSE
	if(is_banned_from(ghost.ckey, list(ROLE_LAVALAND, JOB_BLUESHIELD)))
		return FALSE
	return !QDELETED(ghost) && volunteer && ghost.client == volunteer && volunteer.mob == ghost

/// Only eligible observers receive the poll. Recheck volunteers before committing the slot.
/obj/item/srt_escort_remote/proc/recruit_escort(mob/living/carbon/human/officer, client/requester)
	var/datum/job/blueshield/requirements = SSjob.get_job_type(/datum/job/blueshield)
	if(!requirements)
		to_chat(officer, span_warning("ЦК не может проверить допуск оперативников к службе."))
		return FALSE
	var/list/candidates = list()
	for(var/mob/dead/observer/ghost in GLOB.player_list)
		if(can_volunteer(ghost, requirements))
			candidates[ghost] = ghost.ckey
	list_clear_nulls(candidates)
	if(!can_dispatch(officer, requester))
		return FALSE

	to_chat(officer, span_notice("ЦК получил ваш запрос на сопровождение. Идёт поиск оперативника СРТ."))
	var/list/volunteers = SSpolling.poll_candidates(
		group = candidates,
		question = "Хотите стать оперативником СРТ и охранять младшего офицера ЦК [officer.real_name]? Вернуться в прежнее тело будет нельзя.",
		poll_time = 20 SECONDS,
		alert_pic = /obj/item/card/id/advanced/nanotrasen_official,
		jump_target = officer,
		role_name_text = /datum/job/srt_operative::title,
	)
	while(length(volunteers))
		var/mob/dead/observer/chosen = pick_n_take(volunteers)
		if(QDELETED(chosen) || chosen.ckey != candidates[chosen] || !can_volunteer(chosen, requirements))
			continue
		if(!can_dispatch(officer, requester))
			return FALSE
		var/turf/destination = find_arrival_turf(officer)
		if(!destination)
			return FALSE
		var/obj/effect/mob_spawn/ghost_role/human/srt_escort/spawner = new(destination)
		spawner.flavour_text = "Ваш подопечный — [officer.real_name], младший офицер ЦК. Сопровождайте офицера и обеспечьте его безопасность."
		var/mob/living/carbon/human/escort = spawner.create_from_ghost(chosen, apply_prefs = FALSE)
		if(!escort)
			return FALSE
		escort.job = /datum/job/srt_operative::title
		escort.log_message("прибыл по запросу младшего офицера ЦК [key_name(officer)].", LOG_GAME)
		to_chat(officer, span_notice("Вашу охрану принял оперативник СРТ [escort.real_name]."))
		return TRUE
	if(can_dispatch(officer, requester))
		to_chat(officer, span_warning("Свободных оперативников СРТ нет. Повторите вызов через минуту."))
	return FALSE

/// Only available through the officer's ghost poll.
/datum/job/srt_operative
	title = "Оперативник СРТ"
	tgui_icon = FA_ICON_SHIELD
	job_flags = JOB_ANTAG_BLACKLISTED
	outfit = /datum/outfit/job/srt_operative

/// Created and consumed synchronously once the volunteer and the landing tile are confirmed.
/obj/effect/mob_spawn/ghost_role/human/srt_escort
	name = /datum/job/srt_operative::title
	prompt_name = "оперативником СРТ"
	spawner_job_path = /datum/job/srt_operative
	outfit = /datum/job/srt_operative::outfit
	you_are_text = "Вы — оперативник СРТ."
	flavour_text = "Сопровождайте младшего офицера ЦК и обеспечьте его безопасность."

/obj/effect/mob_spawn/ghost_role/human/srt_escort/allow_spawn(mob/user, silent = FALSE)
	return FALSE

/// Station escort kit with a shared CentCom radio channel.
/datum/outfit/job/srt_operative
	name = /datum/job/srt_operative::title
	jobtype = /datum/job/srt_operative
	id = /obj/item/card/id/advanced/nanotrasen_official
	id_trim = /datum/id_trim/job/srt_operative
	uniform = /obj/item/clothing/under/rank/centcom/military
	head = /obj/item/clothing/head/beret/ert
	suit = /obj/item/clothing/suit/armor/vest/marine/pmc
	shoes = /obj/item/clothing/shoes/combat/swat
	gloves = /obj/item/clothing/gloves/combat
	glasses = /obj/item/clothing/glasses/hud/security/sunglasses
	ear_right = /obj/item/radio/headset/headset_cent/alt
	belt = /obj/item/storage/belt/security/full
	l_pocket = /obj/item/modular_computer/pda/crew
	pda_slot = ITEM_SLOT_LPOCKET
	box = /obj/item/storage/box/survival/centcom
	implants = list(/obj/item/implant/mindshield)

/// Department entrances for escort duty, without captain or special operations privileges.
/datum/id_trim/job/srt_operative
	assignment = /datum/job/srt_operative::title
	job = /datum/job/srt_operative
	trim_state = "trim_centcom"
	department_color = COLOR_CENTCOM_BLUE
	subdepartment_color = COLOR_SECURITY_RED
	sechud_icon_state = SECHUD_SECURITY_RESPONSE_OFFICER
	minimal_access = list(
		ACCESS_CENT_GENERAL,
		ACCESS_CENT_LIVING,
		ACCESS_COMMAND,
		ACCESS_SECURITY,
		ACCESS_BRIG_ENTRANCE,
		ACCESS_MAINT_TUNNELS,
		ACCESS_MEDICAL,
		ACCESS_ENGINEERING,
		ACCESS_SCIENCE,
		ACCESS_CARGO,
		ACCESS_EVA,
	)
