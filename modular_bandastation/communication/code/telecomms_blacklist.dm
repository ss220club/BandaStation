#define MSG_MON_SCREEN_TELECOMMS_BLACKLIST 4

GLOBAL_LIST_EMPTY(telecomms_blacklist)

/datum/telecomms_blacklist_entry
	/// Character name as entered by the operator.
	var/character_name
	/// Stoppable timer used both to expire this entry and show its remaining time. Null means permanent.
	var/expiration_timer_id

/proc/telecomms_blacklist_expire(name_key, datum/telecomms_blacklist_entry/entry)
	if(GLOB.telecomms_blacklist[name_key] != entry)
		return
	GLOB.telecomms_blacklist -= name_key
	entry.expiration_timer_id = null
	qdel(entry)

/proc/telecomms_blacklist_remove(name_key)
	var/datum/telecomms_blacklist_entry/entry = GLOB.telecomms_blacklist[name_key]
	if(!entry)
		return FALSE
	GLOB.telecomms_blacklist -= name_key
	if(entry.expiration_timer_id)
		deltimer(entry.expiration_timer_id)
	qdel(entry)
	return TRUE

/proc/telecomms_blacklist_add(character_name, duration_seconds)
	if(!istext(character_name) || !isnum(duration_seconds))
		return FALSE
	var/clean_name = reject_bad_name(trim(character_name), allow_numbers = TRUE, strict = TRUE, cap_after_symbols = FALSE)
	if(!length(clean_name))
		return FALSE
	duration_seconds = round(duration_seconds)
	if(duration_seconds == 0 || duration_seconds < -1)
		return FALSE
	var/name_key = LOWER_TEXT(clean_name)
	telecomms_blacklist_remove(name_key)
	var/datum/telecomms_blacklist_entry/entry = new
	entry.character_name = clean_name
	if(duration_seconds > 0)
		entry.expiration_timer_id = addtimer(CALLBACK(GLOBAL_PROC, GLOBAL_PROC_REF(telecomms_blacklist_expire), name_key, entry), duration_seconds SECONDS, TIMER_STOPPABLE)
	GLOB.telecomms_blacklist[name_key] = entry
	return TRUE

/proc/telecomms_blacklist_blocks_speech(datum/signal/subspace/vocal/signal)
	var/is_station_channel = FALSE
	for(var/channel_name in GLOB.default_radio_channels)
		if(GLOB.default_radio_channels[channel_name] != signal.frequency)
			continue
		is_station_channel = TRUE
		break
	if(!is_station_channel)
		return FALSE
	if("[signal.frequency]" in GLOB.reserved_radio_frequencies)
		return FALSE
	var/speaker_name = signal.data["name"]
	if(!length(speaker_name))
		return FALSE
	var/name_key = LOWER_TEXT(trim(speaker_name))
	var/datum/telecomms_blacklist_entry/entry = GLOB.telecomms_blacklist[name_key]
	if(!entry)
		return FALSE
	if(entry.expiration_timer_id)
		var/time_left = timeleft(entry.expiration_timer_id)
		if(isnull(time_left) || time_left <= 0)
			telecomms_blacklist_expire(name_key, entry)
			return FALSE
	return TRUE

/obj/machinery/computer/message_monitor/ui_data(mob/user)
	. = ..()
	if(screen != MSG_MON_SCREEN_TELECOMMS_BLACKLIST)
		return
	var/list/blacklist_data = list()
	var/list/name_keys = GLOB.telecomms_blacklist.Copy()
	for(var/name_key as anything in name_keys)
		var/datum/telecomms_blacklist_entry/entry = GLOB.telecomms_blacklist[name_key]
		var/time_left_seconds = -1
		if(entry.expiration_timer_id)
			var/time_left = timeleft(entry.expiration_timer_id)
			if(isnull(time_left) || time_left <= 0)
				telecomms_blacklist_expire(name_key, entry)
				continue
			time_left_seconds = round(time_left / 10)
		blacklist_data += list(list("key" = name_key, "name" = entry.character_name, "time_left" = time_left_seconds))
	.["telecomms_blacklist"] = blacklist_data

/obj/machinery/computer/message_monitor/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	if(action in list("view_telecomms_blacklist", "add_telecomms_blacklist", "remove_telecomms_blacklist"))
		if(!is_on_station())
			error_message = "Чёрный список связи доступен только на станции."
			return TRUE
	if(action == "view_telecomms_blacklist")
		error_message = ""
		success_message = ""
		notice_message = ""
		if(!is_server_responsive())
			return TRUE
		screen = MSG_MON_SCREEN_TELECOMMS_BLACKLIST
		return TRUE
	if(action == "add_telecomms_blacklist")
		error_message = ""
		success_message = ""
		notice_message = ""
		if(!is_server_responsive())
			return TRUE
		var/character_name = params["name"]
		var/duration_seconds = params["duration"]
		if(istext(duration_seconds))
			duration_seconds = text2num(duration_seconds)
		if(!telecomms_blacklist_add(character_name, duration_seconds))
			error_message = "Введите корректное имя и время в секундах (положительное число или -1)."
			return TRUE
		success_message = "Имя добавлено в чёрный список."
		return TRUE
	if(action == "remove_telecomms_blacklist")
		error_message = ""
		success_message = ""
		notice_message = ""
		if(!is_server_responsive())
			return TRUE
		if(telecomms_blacklist_remove(params["key"]))
			success_message = "Имя удалено из чёрного списка."
		return TRUE
	return ..()

#undef MSG_MON_SCREEN_TELECOMMS_BLACKLIST
