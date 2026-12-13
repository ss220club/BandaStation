/datum/preference/numeric/age
	category = PREFERENCE_CATEGORY_NON_CONTEXTUAL
	savefile_key = "age"
	savefile_identifier = PREFERENCE_CHARACTER

	minimum = AGE_MIN
	maximum = AGE_MAX

/datum/preference/numeric/age/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	target.age = value

/datum/preference/numeric/age/create_informed_default_value(datum/preferences/preferences)
	return create_random_value(preferences)

/// Keep the usual random age range unless the job requires an older character.
/datum/preference/numeric/age/create_random_value(datum/preferences/preferences, datum/job/spawn_job)
	var/lower_bound = max(minimum, 21, spawn_job?.get_required_character_age() || 0)
	return rand(lower_bound, max(lower_bound, min(maximum, 50)))
