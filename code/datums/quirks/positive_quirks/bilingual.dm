/datum/quirk/bilingual
	name = "Bilingual"
	desc = "За эти годы вы освоили еще один язык!"
	icon = FA_ICON_GLOBE
	value = 4
	gain_text = span_notice("Некоторые из слов ваших собеседников точно не являются обычными. Хорошо, что вы научились их понимать.")
	lose_text = span_notice("Кажется, вы забыли свой второй язык.")
	medical_record_text = "Пациент говорит на нескольких языках."
	mail_goodies = list(/obj/item/taperecorder, /obj/item/clothing/head/beret/frenchberet, /obj/item/clothing/mask/fakemoustache/italian)
	/// The resolved choice follows the quirk, including a random roll or fallback.
	VAR_PRIVATE/datum/language/learned_language
	/// Null until first assignment. NONE means partial comprehension only.
	VAR_PRIVATE/language_flags
	VAR_PRIVATE/partial_proficiency

/datum/quirk_constant_data/bilingual
	associated_typepath = /datum/quirk/bilingual
	customization_options = list(
		/datum/preference/choiced/language,
		/datum/preference/toggle/language_speakable,
		/datum/preference/choiced/language_skill,
	)

/datum/quirk/bilingual/add(client/client_source)
	if(isnull(language_flags))
		learned_language = resolve_language(client_source)
		var/speakable = client_source?.prefs?.read_preference(/datum/preference/toggle/language_speakable)
		if(isnull(speakable) || speakable)
			language_flags = SPOKEN_LANGUAGE|UNDERSTOOD_LANGUAGE
		else
			partial_proficiency = text2num(client_source.prefs.read_preference(/datum/preference/choiced/language_skill)) || 100
			language_flags = partial_proficiency == 100 ? UNDERSTOOD_LANGUAGE : NONE

	if(!learned_language)
		return
	if(language_flags)
		quirk_holder.grant_language(learned_language, language_flags, source = type)
	else
		quirk_holder.grant_partial_language(learned_language, partial_proficiency, source = type)

/// Resolve duplicate languages only once, before the quirk can be transferred.
/datum/quirk/bilingual/proc/resolve_language(client/client_source)
	var/wanted_language = client_source?.prefs?.read_preference(/datum/preference/choiced/language)
	var/datum/language/language_type
	if(wanted_language == "Random")
		language_type = pick(GLOB.uncommon_roundstart_languages)
	else if(wanted_language)
		language_type = GLOB.language_types_by_name[wanted_language]
	if(!language_type || quirk_holder.has_language(language_type))
		language_type = /datum/language/uncommon
		if(quirk_holder.has_language(language_type))
			to_chat(quirk_holder, span_boldnotice("Вы уже знакомы с данной чертой в своих предпочтениях, поэтому не стали изучать ее."))
			return
		to_chat(quirk_holder, span_boldnotice("Вы уже знакомы с данной чертой в своих предпочтениях, поэтому вместо нее вы выучили старогалактический."))
	return language_type

/datum/quirk/bilingual/remove()
	if(QDELING(quirk_holder) || !learned_language)
		return
	if(language_flags)
		quirk_holder.remove_language(learned_language, language_flags, source = type)
	else
		quirk_holder.remove_partial_language(learned_language, source = type)
