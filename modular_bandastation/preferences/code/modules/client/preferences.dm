#define BASE_LOADOUT_POINTS 5
#define LOADOUT_POINTS_PER_DONATION_LEVEL 3
#define BASE_SAVE_SLOTS 5
#define SAVE_SLOTS_PER_EXTRA_TIER 2

/datum/preferences
	max_save_slots = BASE_SAVE_SLOTS
	var/loadout_points_spent = 0
	var/is_byond_member = FALSE

/datum/preference/toggle/antag_roll
	category = PREFERENCE_CATEGORY_MANUALLY_RENDERED
	savefile_key = "antag_roll"
	savefile_identifier = PREFERENCE_PLAYER
	default_value = TRUE

/// Set the limit before load_preferences validates the saved slot and job assignments.
/datum/preferences/load_savefile()
	. = ..()
	var/tier = clamp(round(parent.get_donator_level()), BASIC_DONATOR_LEVEL, MAX_DONATOR_LEVEL)
	max_save_slots = BASE_SAVE_SLOTS
	if(tier >= DONATOR_TIER_1)
		max_save_slots += 1 + (tier - DONATOR_TIER_1) * SAVE_SLOTS_PER_EXTRA_TIER

/// Reconnecting clients reuse their preferences and skip the usual slot validation in load_preferences.
/datum/preferences/proc/on_reconnect(client/new_parent)
	parent = new_parent
	load_savefile()
	apply_all_client_preferences()
	tainted_character_profiles = TRUE
	for(var/list/assignments in list(job_assigned_profiles, pref_job_slots))
		for(var/job, slot in assignments)
			if(slot > max_save_slots)
				assignments -= job

	if(default_slot > max_save_slots)
		switch_to_slot(initial(default_slot))

/datum/preferences/refresh_membership()
	. = ..()
	is_byond_member = unlock_content

	if(parent.get_donator_level() >= DONATOR_TIER_2)
		unlock_content = TRUE

/datum/preferences/proc/get_loadout_max_points()
	return BASE_LOADOUT_POINTS + parent.get_donator_level() * LOADOUT_POINTS_PER_DONATION_LEVEL

/datum/preference/choiced/ghost_orbit/create_default_value()
	return GHOST_ORBIT_CIRCLE

#undef BASE_LOADOUT_POINTS
#undef LOADOUT_POINTS_PER_DONATION_LEVEL
#undef BASE_SAVE_SLOTS
#undef SAVE_SLOTS_PER_EXTRA_TIER
