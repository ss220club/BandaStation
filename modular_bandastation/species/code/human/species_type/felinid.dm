/datum/emote/living/cat/run_emote(mob/user, params, type_override, intentional = FALSE, message_override = null)
	. = ..()
	// The parent returns FALSE on audio cooldown and null on successful delivery.
	if(!isnull(.) || !intentional || !HAS_TRAIT(user, TRAIT_FELINID_SOCIAL_DISCOMFORT) || (key != "meow" && key != "purr"))
		return

	var/mob/living/felinid = user
	felinid.add_mood_event("felinid_public_vocalisation", /datum/mood_event/felinid_public_vocalisation)

/datum/mood_event/felinid_public_vocalisation
	description = "Как неловко издавать такие звуки при посторонних…"
	mood_change = -2
	timeout = 1 MINUTES

/datum/mood_event/felinid_public_vocalisation/can_effect_mob(datum/mood/home, mob/living/who, ...)
	if(!..())
		return FALSE
	for(var/mob/living/carbon/human/witness in oview(DEFAULT_MESSAGE_RANGE, who))
		if(!isfelinid(witness) && !IS_UNCONSCIOUS(witness))
			return TRUE
	return FALSE

/datum/mood_event/conditional/head_patted
	abstract_type = /datum/mood_event/conditional/head_patted

/datum/mood_event/conditional/head_patted/felinid
	description = "Меня погладили по голове, словно домашнего питомца."
	mood_change = -5
	timeout = 2 MINUTES

/datum/mood_event/conditional/head_patted/felinid/condition_fulfilled(mob/living/who, mob/living/carbon/petter)
	return petter && HAS_TRAIT(who, TRAIT_FELINID_SOCIAL_DISCOMFORT) && !isfelinid(petter)

/datum/mood_event/conditional/tail_pulled
	abstract_type = /datum/mood_event/conditional/tail_pulled

/datum/mood_event/conditional/tail_pulled/default/condition_fulfilled(mob/living/who, mob/living/carbon/puller)
	return !puller || !HAS_TRAIT(who, TRAIT_BADTOUCH)

/datum/mood_event/conditional/tail_pulled/felinid
	description = "Меня дёрнули за хвост! Какое неуважение!"
	mood_change = -8
	timeout = 3 MINUTES
	priority = 1

/datum/mood_event/conditional/tail_pulled/felinid/condition_fulfilled(mob/living/who, mob/living/carbon/puller)
	return puller && HAS_TRAIT(who, TRAIT_FELINID_SOCIAL_DISCOMFORT) && !isfelinid(puller)
