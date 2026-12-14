/// This channel ends inside the standard say pipeline, before radio and world speech.
/datum/saymode/tanya_network
	key = "f"
	mode = "tanya_network"

/datum/saymode/tanya_network/russian
	key = "а"

/datum/saymode/tanya_network/can_be_used_by(mob/living/user)
	// Consume the message even if the relay is unreachable so it cannot fall through to local speech.
	return istype(user, /mob/living/basic/tanya_operator) || istype(user, /mob/living/basic/tanya_droid)

/datum/saymode/tanya_network/handle_message(mob/living/user, message, list/spans = list(), datum/language/language, list/message_mods = list())
	if(!can_be_used_by(user))
		return SAYMODE_MESSAGE_HANDLED
	var/obj/machinery/tanya_relay/relay
	var/label = user.real_name
	var/command_voice = TRUE
	if(istype(user, /mob/living/basic/tanya_droid))
		var/mob/living/basic/tanya_droid/unit = user
		relay = unit.tanya_ref?.resolve()
		if(!relay?.reaches(unit))
			to_chat(user, span_warning("Реле недоступно."))
			return SAYMODE_MESSAGE_HANDLED
		label = unit.network_name()
		command_voice = istype(unit, /mob/living/basic/tanya_droid/commander)
	else
		var/mob/living/basic/tanya_operator/operator = user
		relay = operator.tanya_ref?.resolve()
		if(!relay?.can_operate(operator))
			to_chat(user, span_warning("Реле недоступно."))
			return SAYMODE_MESSAGE_HANDLED
	var/speech_class = command_voice ? "changeling [SPAN_COMMAND]" : "changeling"
	var/text = "<span class='[speech_class]' style='color: #ff69d9'><b>Сеть · [label]:</b> [capitalize_word(trim(message))]</span>"
	var/list/mob/recipients = relay.network_recipients()
	for(var/mob/recipient as anything in recipients)
		to_chat(recipient, "[isobserver(recipient) ? "[FOLLOW_LINK(recipient, user)] " : ""][text]", type = MESSAGE_TYPE_RADIO, avoid_highlighting = recipient == user)
	if(SStts220.is_enabled && !message_mods?["music_no_tts"])
		var/list/mob/audio_recipients = list()
		for(var/mob/recipient as anything in recipients)
			if(recipient == relay.operator || (istype(recipient, /mob/living/basic/tanya_droid) && relay.reaches(recipient)))
				audio_recipients += recipient
		user.cast_tts(audio_recipients, message, is_local = FALSE, channel_override = CHANNEL_TTS_TELEPATHY)
	user.log_talk(message, LOG_SAY, tag = "relay [REF(relay)] / [label]")
	return SAYMODE_MESSAGE_HANDLED

/// No global camera or station AI is a participant in a squad's private channel.
/obj/machinery/tanya_relay/proc/network_recipients()
	var/list/mob/recipients = list()
	if(operator?.client)
		recipients |= operator
	for(var/mob/living/basic/tanya_droid/unit as anything in droids)
		if(unit.client && reaches(unit))
			recipients |= unit
	for(var/mob/dead/observer/ghost as anything in GLOB.dead_mob_list)
		if(ghost.client)
			recipients |= ghost
	return recipients

/mob/living/basic/tanya_operator/radio(message, list/message_mods = list(), list/spans, language)
	. = ..()
	if(.)
		return
	if(message_mods[MODE_HEADSET])
		internal_radio.talk_into(src, message, , spans, language, message_mods)
		return NOPASS
	if(message_mods[RADIO_EXTENSION] == RADIO_CHANNEL_CENTCOM || message_mods[RADIO_EXTENSION] == MODE_DEPARTMENT)
		internal_radio.talk_into(src, message, RADIO_CHANNEL_CENTCOM, spans, language, message_mods)
		return NOPASS

/mob/living/basic/tanya_droid/radio(message, list/message_mods = list(), list/spans, language)
	. = ..()
	if(.)
		return
	if(message_mods[MODE_HEADSET])
		internal_radio.talk_into(src, message, , spans, language, message_mods)
		return NOPASS
	if(message_mods[RADIO_EXTENSION] == RADIO_CHANNEL_CENTCOM || message_mods[RADIO_EXTENSION] == MODE_DEPARTMENT)
		internal_radio.talk_into(src, message, RADIO_CHANNEL_CENTCOM, spans, language, message_mods)
		return NOPASS

/// The HUD uses cached coverage; spoken output rechecks the live camera and the captured selection.
/obj/machinery/tanya_relay/proc/can_speak_through_units(mob/living/actor, list/mob/living/basic/tanya_droid/units, live_visibility = TRUE)
	if(!can_operate(actor) || !camera_eye || !length(units) || length(units) != length(selected_units) || length(units ^ selected_units))
		return FALSE
	if(actor.client?.prefs.muted & MUTE_IC)
		return FALSE
	var/list/turf/covered = live_visibility ? null : camera_view()
	for(var/mob/living/basic/tanya_droid/unit as anything in units)
		if(!reaches(unit) || !unit.can_receive_relay_order())
			return FALSE
		if(live_visibility ? !camera_sees(unit) : (!covered[get_turf(unit)] || unit.invisibility > actor.see_invisible))
			return FALSE
	return TRUE

/// Capture the chosen bodies before opening the input so a new selection cannot inherit its message.
/obj/machinery/tanya_relay/proc/prompt_droid_speech(mob/living/actor)
	var/list/mob/living/basic/tanya_droid/units = selected_units.Copy()
	if(!can_speak_through_units(actor, units))
		return
	var/message = tgui_input_text(actor, "Выбранные дроны произнесут эту реплику вслух.", "Речь дронов · [length(units)]", max_length = MAX_MESSAGE_LEN)
	if(!istext(message) || !length(trim(message)))
		return
	if(!speak_through_units(actor, units, message))
		to_chat(actor, span_warning("Речь недоступна. Проверьте выбор дронов и связь с ними."))

/// Use each body's ordinary local speech, including its own name, language and TTS voice.
/obj/machinery/tanya_relay/proc/speak_through_units(mob/living/actor, list/mob/living/basic/tanya_droid/units, message)
	if(!istext(message) || !length(trim(message)) || !can_speak_through_units(actor, units) || !actor.try_speak(message))
		return FALSE
	var/spoken = FALSE
	for(var/mob/living/basic/tanya_droid/unit as anything in units)
		spoken |= unit.say(message, message_mods = list(LITERAL_SPEECH_CHECK = CALLBACK(src, PROC_REF(can_speak_through_units), actor, units)))
	if(spoken)
		actor.log_talk(message, LOG_SAY, tag = "tanya relay [REF(src)] / droid speech")
	return spoken

/datum/action/innate/tanya_droid_speech
	name = "Речь дронов"
	desc = "Ввести реплику, которую произнесут выбранные в камере дроны."
	button_icon = 'modular_bandastation/overmap/icons/tanya_droid_speech.dmi'
	button_icon_state = "tanya_droid_speech"

/datum/action/innate/tanya_droid_speech/IsAvailable(feedback = FALSE)
	if(!..())
		return FALSE
	var/mob/living/basic/tanya_operator/operator = owner
	var/obj/machinery/tanya_relay/relay = operator.tanya_ref?.resolve()
	return relay?.can_speak_through_units(operator, relay.selected_units, live_visibility = FALSE) || FALSE

/datum/action/innate/tanya_droid_speech/Activate()
	var/mob/living/basic/tanya_operator/operator = owner
	var/obj/machinery/tanya_relay/relay = operator.tanya_ref?.resolve()
	relay?.prompt_droid_speech(operator)
