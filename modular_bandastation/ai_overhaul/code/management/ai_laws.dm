/mob/living/silicon/ai
	/// Личный реестр законов, переиспользуемый при повторном открытии.
	var/datum/ai_law_view/neural_law_view

/** Открывает владельцу личный реестр действующих законов без публикации экипажу. */
/mob/living/silicon/ai/proc/open_neural_laws()
	if(stat == DEAD)
		return
	if(!neural_law_view)
		neural_law_view = new(src)
	neural_law_view.ui_interact(src)

/** Возвращает состояние объявлений для личного реестра. */
/mob/living/silicon/ai/proc/neural_law_broadcast_data()
	var/list/options = list(list("id" = "local", "label" = "Вслух"))
	var/active_channel = length(radiomod) ? null : "local"
	if(!isnull(neural_law_channel_prefix("main")))
		var/frequency = radio.get_frequency()
		options += list(list("id" = "main", "label" = "[get_radio_name(frequency)] ([format_frequency(frequency)])"))
		for(var/channel in radio.channels)
			if(isnull(neural_law_channel_prefix(channel)))
				continue
			options += list(list("id" = channel, "label" = channel))
		if(radiomod == ";")
			active_channel = "main"
		else if(length(radiomod))
			var/default_channel = GLOB.department_radio_keys[copytext(radiomod, 2)]
			if(!isnull(neural_law_channel_prefix(default_channel)))
				active_channel = default_channel
	return list(
		"locked" = law_ui.neural_broadcast_locked(),
		"channels" = options,
		"default_channel" = active_channel,
	)

/** Возвращает префикс только для доступного канала или явного объявления вслух. */
/mob/living/silicon/ai/proc/neural_law_channel_prefix(channel)
	if(channel == "local")
		return ""
	if(!radio_enabled || QDELETED(radio) || !radio.is_on() || radio.wires?.is_cut(WIRE_TX))
		return null
	if(istype(radio, /obj/item/radio/headset) && !radio.get_broadcasting())
		return null
	if(channel == "main")
		return ";"
	if(!istext(channel) || !radio.channels?[channel] || !(channel in GLOB.default_radio_channels))
		return null
	for(var/key in GLOB.department_radio_keys)
		if(GLOB.department_radio_keys[key] == channel)
			return ":[key]"
	return null

/** Проверяет владельца и сверяет выбранные законы перед штатным объявлением. */
/mob/living/silicon/ai/proc/neural_law_broadcast_act(mob/user, list/params)
	if(user != src || stat == DEAD || incapacitated || !laws || law_ui.neural_broadcast_locked())
		return FALSE
	var/channel = params["channel"]
	if(isnull(neural_law_channel_prefix(channel)))
		to_chat(src, span_warning("Выбранный канал сейчас недоступен. Проверьте передатчик."))
		return TRUE
	var/list/selected = params["laws"]
	if(!islist(selected) || !length(selected))
		return FALSE
	neural_law_view ||= new(src)
	var/list/current = list()
	for(var/list/entry in neural_law_view.read_laws())
		current |= entry["text"]
	if(length(selected) > length(current) || length(selected - current))
		to_chat(src, span_warning("Свод законов изменился. Проверьте выбор перед объявлением."))
		return TRUE
	law_ui.state_laws(selected_laws = selected, announcement_channel = channel)
	return TRUE

/** Повторно проверяет канал перед каждой репликой, включая реплики после паузы. */
/datum/state_laws_ui/proc/say_stated_law(text, forced, sequential, announcement_channel)
	if(QDELETED(owner))
		return
	var/prefix = owner.radiomod
	if(!isnull(announcement_channel))
		var/mob/living/silicon/ai/ai = owner
		if(!istype(ai) || ai.stat == DEAD || ai.incapacitated)
			return
		prefix = ai.neural_law_channel_prefix(announcement_channel)
		if(isnull(prefix))
			return
	if(sequential)
		owner.say("[prefix] [text]", forced = forced, message_mods = list(MODE_SEQUENTIAL = TRUE, SAY_MOD_VERB = "states"))
	else
		owner.say("[prefix] [text]", forced = forced)

/** Сообщает, идёт ли штатное объявление или пауза после него. */
/datum/state_laws_ui/proc/neural_broadcast_locked()
	return locked

/** Предоставляет личный просмотр законов без их объявления другим игрокам. */
/datum/ai_law_view
	/// ИИ, которому принадлежит личное окно и его данные.
	var/mob/living/silicon/ai/owner
	/// Подпись набора законов для обновления реестра только при изменениях.
	var/last_signature
	/// Снимок записей с типами и номерами для личного просмотра.
	var/list/current_laws = list()

/datum/ai_law_view/New(mob/living/silicon/ai/owner)
	. = ..()
	src.owner = owner

/datum/ai_law_view/Destroy()
	owner = null
	current_laws.Cut()
	return ..()

/** Разрешает читать личный реестр только его живому владельцу. */
/datum/ai_law_view/proc/can_view(mob/user)
	return !QDELETED(owner) && user == owner && owner.stat != DEAD

/datum/ai_law_view/ui_state(mob/user)
	return GLOB.always_state

/datum/ai_law_view/ui_status(mob/user)
	if(!can_view(user))
		return UI_CLOSE
	return ..()

/datum/ai_law_view/ui_interact(mob/user, datum/tgui/ui)
	if(!can_view(user))
		return
	ui = SStgui.try_update_ui(user, src, ui)
	if(!ui)
		ui = new(user, src, "AiLaws", "Мои законы")
		ui.open()

/** Обновляет снимок законов при изменении набора, сохраняя порядок, номера и типы записей. */
/datum/ai_law_view/proc/read_laws()
	var/datum/ai_laws/laws = owner.laws
	if(!laws)
		last_signature = null
		current_laws.Cut()
		return current_laws
	var/signature = json_encode(list(laws.zeroth, laws.hacked, laws.inherent, laws.supplied))
	if(signature == last_signature)
		return current_laws
	last_signature = signature
	current_laws = list()
	var/list/kinds = list()
	if(laws.zeroth)
		kinds += "zeroth"
	for(var/law in laws.hacked)
		if(length(law))
			kinds += "hacked"
	for(var/law, is_ioned in laws.inherent)
		if(length(law))
			kinds += is_ioned ? "ion" : "core"
	for(var/law, is_ioned in laws.supplied)
		if(length(law))
			kinds += is_ioned ? "ion" : "supplied"
	for(var/line in laws.get_law_list(include_zeroth = TRUE, render_html = FALSE))
		var/separator = findtext(line, ":")
		current_laws += list(list(
			"kind" = kinds[length(current_laws) + 1],
			"number" = copytext(line, 1, separator),
			"text" = copytext(line, separator + 2),
		))
	return current_laws

/datum/ai_law_view/ui_data(mob/user)
	if(!can_view(user))
		return list()
	return list("identity" = owner.name, "available" = !!owner.laws, "laws" = read_laws(), "broadcast" = owner.neural_law_broadcast_data(), "display_telemetry" = owner.neural_display_telemetry())

/datum/ai_law_view/ui_act(action, list/params, datum/tgui/ui, datum/ui_state/state)
	. = ..()
	if(.)
		return
	if(!can_view(ui.user))
		return FALSE
	if(action == "state_laws")
		return owner.neural_law_broadcast_act(ui.user, params)
	if(action == "print_laws")
		owner.show_laws()
		return TRUE
