#define RANDOM_BLOOD_TYPE "Случайная"

/// Optional ABO/Rh choice for species with standard blood.
/datum/preference/choiced/blood_type
	category = PREFERENCE_CATEGORY_NON_CONTEXTUAL
	savefile_key = "blood_type"
	savefile_identifier = PREFERENCE_CHARACTER
	priority = PREFERENCE_PRIORITY_BODYPARTS
	can_randomize = FALSE
	should_update_preview = FALSE

/datum/preference/choiced/blood_type/init_possible_values()
	var/list/choices = list(RANDOM_BLOOD_TYPE)
	for(var/datum/blood_type/human/blood_type as anything in subtypesof(/datum/blood_type/human))
		choices += blood_type::name
	return choices

/datum/preference/choiced/blood_type/create_default_value()
	return RANDOM_BLOOD_TYPE

/datum/preference/choiced/blood_type/deserialize(input, datum/preferences/preferences)
	return is_valid(input, preferences) ? input : null

/datum/preference/choiced/blood_type/is_accessible(datum/preferences/preferences)
	if(!..())
		return FALSE
	var/datum/species/species = GLOB.species_prototypes[preferences.read_preference(/datum/preference/choiced/species)]
	return !species.exotic_bloodtype && !(TRAIT_NOBLOOD in species.inherent_traits)

/datum/preference/choiced/blood_type/apply_to_human(mob/living/carbon/human/target, value, datum/preferences/preferences)
	// Keep the weighted roll from DNA creation and any special blood assigned by the actual body.
	if(value == RANDOM_BLOOD_TYPE || !istype(target.get_bloodtype(), /datum/blood_type/human) || !is_valid(value, preferences))
		return
	target.set_blood_type(value)

#undef RANDOM_BLOOD_TYPE
