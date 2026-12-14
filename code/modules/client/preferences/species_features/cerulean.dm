/// Color used by fish tails and fish DNA infusions.
/datum/preference/color/fish_tail_color
	savefile_key = "feature_fish_tail_color"
	relevant_organ = /obj/item/organ/tail/fish/cerulean
	savefile_identifier = PREFERENCE_CHARACTER
	category = PREFERENCE_CATEGORY_SECONDARY_FEATURES

/datum/preference/color/fish_tail_color/apply_to_human(mob/living/carbon/human/target, value)
	target.dna.features[FEATURE_TAIL_FISH_COLOR] = value

/datum/preference/color/fish_tail_color/create_default_value()
	return pick(GLOB.carp_colors - COLOR_CARP_SILVER)

/datum/preference/color/fish_tail_color/is_valid(value)
	if (!..(value))
		return FALSE

	if (is_color_dark(value, 15))
		return FALSE

	return TRUE
