/datum/species/human/felinid/create_pref_traits_perks()
	var/list/perks = ..()
	if(TRAIT_FELINID_SOCIAL_DISCOMFORT in inherent_traits)
		perks += list(list(
			SPECIES_PERK_TYPE = SPECIES_NEGATIVE_PERK,
			SPECIES_PERK_ICON = FA_ICON_HAND,
			SPECIES_PERK_NAME = "Неприязнь к чужакам",
			SPECIES_PERK_DESC = "Феленидам неловко мяукать и мурлыкать при чужаках. Им также неприятно, когда представители других рас гладят их по голове или дёргают за хвост.",
		))
	return perks

/datum/emote/living/cat/run_emote(mob/user, params, type_override, intentional = FALSE, message_override = null)
	. = ..()
	// The parent returns FALSE on audio cooldown and null on successful delivery.
	if(!isnull(.) || !intentional || !HAS_TRAIT(user, TRAIT_FELINID_SOCIAL_DISCOMFORT) || (key != "meow" && key != "purr"))
		return

	var/mob/living/felinid = user
	felinid.add_mood_event("felinid_public_vocalisation", /datum/mood_event/felinid_public_vocalisation)

/datum/mood_event/felinid_public_vocalisation
	description = "Как неловко мяукать или мурлыкать при посторонних."
	mood_change = -2
	/// Current stage of embarrassment, from 1 to 3.
	var/stage = 1
	/// Stoppable timer for the next step of decay.
	var/decay_timer

/datum/mood_event/felinid_public_vocalisation/can_effect_mob(datum/mood/home, mob/living/who, ...)
	if(!..())
		return FALSE
	for(var/mob/living/carbon/human/witness in oview(DEFAULT_MESSAGE_RANGE, who))
		if(!isfelinid(witness) && !IS_UNCONSCIOUS(witness))
			return TRUE
	return FALSE

/datum/mood_event/felinid_public_vocalisation/add_effects(...)
	restart_decay_timer()

/datum/mood_event/felinid_public_vocalisation/remove_effects()
	if(decay_timer)
		deltimer(decay_timer)

/datum/mood_event/felinid_public_vocalisation/be_refreshed(datum/mood/home, ...)
	set_stage(min(stage + 1, 3))
	restart_decay_timer()
	return ..()

/// Updates the text and penalty for the current stage.
/datum/mood_event/felinid_public_vocalisation/proc/set_stage(new_stage)
	stage = new_stage
	switch(stage)
		if(1)
			description = initial(description)
			mood_change = initial(mood_change)
		if(2)
			description = "Кажется, я привлекаю слишком много внимания своими кошачьими повадками."
			mood_change = -5
		if(3)
			description = "Хочется провалиться сквозь землю. Зачем я продолжаю это делать при всех?"
			mood_change = -8

/// Gives the current stage a full minute before it decays.
/datum/mood_event/felinid_public_vocalisation/proc/restart_decay_timer()
	if(decay_timer)
		deltimer(decay_timer)
	decay_timer = addtimer(CALLBACK(src, PROC_REF(decay)), 1 MINUTES, TIMER_STOPPABLE)

/// Drops one stage or removes the event once the last stage has passed.
/datum/mood_event/felinid_public_vocalisation/proc/decay()
	decay_timer = null
	var/datum/mood/home = owner.mob_mood
	if(stage == 1)
		home.clear_mood_event(category)
		return

	set_stage(stage - 1)
	home.update_mood()
	restart_decay_timer()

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
