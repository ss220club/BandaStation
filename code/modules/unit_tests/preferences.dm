/// Requires all preferences to implement required methods.
/datum/unit_test/preferences_implement_everything

/datum/unit_test/preferences_implement_everything/Run()
	var/datum/preferences/preferences = new(new /datum/client_interface)
	var/mob/living/carbon/human/human = allocate(/mob/living/carbon/human/consistent)

	for (var/preference_type in GLOB.preference_entries)
		var/datum/preference/preference = GLOB.preference_entries[preference_type]
		if (preference.savefile_identifier == PREFERENCE_CHARACTER)
			preference.apply_to_human(human, preference.create_informed_default_value(preferences), preferences)

		if (istype(preference, /datum/preference/choiced))
			var/datum/preference/choiced/choiced_preference = preference
			choiced_preference.init_possible_values()

		// Smoke-test is_valid
		preference.is_valid(TRUE)
		preference.is_valid("string")
		preference.is_valid(100)
		preference.is_valid(list(1, 2, 3))

/// Separately owned preferences and their mock client must release their cycle on disposal.
/datum/unit_test/preferences_mock_client_cleanup/Run()
	var/datum/client_interface/mock_client = allocate(/datum/client_interface)
	var/datum/preferences/preferences = allocate(/datum/preferences, mock_client)
	mock_client.prefs = preferences
	qdel(mock_client)
	TEST_ASSERT_NULL(mock_client.prefs, "A disposed mock client must release its preferences")
	TEST_ASSERT_NULL(preferences.parent, "The preferences must release their disposed mock client")
	TEST_ASSERT(!QDELETED(preferences), "The mock client must leave separately owned preferences for their owner to dispose")

/// The saved choice belongs to the character slot and cannot override species-specific blood.
/datum/unit_test/character_blood_type
	parent_type = /datum/unit_test/sierra_background_fixture

/datum/unit_test/character_blood_type/Run()
	var/datum/preferences/preferences = make_preferences()
	var/datum/preference/choiced/species/species = GLOB.preference_entries[/datum/preference/choiced/species]
	var/datum/preference/choiced/blood_type/blood_type = GLOB.preference_entries[/datum/preference/choiced/blood_type]
	TEST_ASSERT(preferences.update_preference(species, SPECIES_HUMAN), "Could not select a human.")
	TEST_ASSERT(preferences.update_preference(blood_type, "AB+"), "A human could not choose AB+.")
	TEST_ASSERT(!preferences.update_preference(blood_type, /datum/blood_type/universal::name), "Accepted universal blood from the UI.")
	TEST_ASSERT(preferences.save_character(), "Could not save the selected blood type.")
	preferences.switch_to_slot(2)
	TEST_ASSERT_EQUAL(preferences.read_preference(blood_type.type), blood_type.create_default_value(), "A new slot inherited the previous blood type.")
	preferences.switch_to_slot(1)

	var/mob/living/carbon/human/character = allocate(/mob/living/carbon/human/consistent)
	preferences.safe_transfer_prefs_to(character)
	TEST_ASSERT_EQUAL(character.get_bloodtype(), get_blood_type(/datum/blood_type/human/ab_plus), "The saved character did not receive AB+.")

	TEST_ASSERT(preferences.update_preference(species, SPECIES_LIZARD), "Could not select a lizard.")
	TEST_ASSERT(!preferences.update_preference(blood_type, "B-"), "A lizard could change its blood type.")
	preferences.safe_transfer_prefs_to(character)
	TEST_ASSERT_EQUAL(character.get_bloodtype(), get_blood_type(/datum/blood_type/lizard), "The saved choice replaced lizard blood.")

	TEST_ASSERT(preferences.update_preference(species, SPECIES_PLASMAMAN), "Could not select a plasmaman.")
	TEST_ASSERT(!blood_type.is_accessible(preferences), "A bloodless species was offered a blood type.")
	TEST_ASSERT(preferences.update_preference(species, SPECIES_FELINE), "Could not select a felinid.")
	TEST_ASSERT(blood_type.is_accessible(preferences), "A compatible non-human species could not choose a blood type.")
	TEST_ASSERT_EQUAL(preferences.read_preference(blood_type.type), "AB+", "Changing species lost the saved choice.")

/// Requires all preferences to have a valid, unique savefile_identifier.
/datum/unit_test/preferences_valid_savefile_key

/datum/unit_test/preferences_valid_savefile_key/Run()
	var/list/known_savefile_keys = list()

	for (var/preference_type in GLOB.preference_entries)
		var/datum/preference/preference = GLOB.preference_entries[preference_type]
		if (!istext(preference.savefile_key))
			TEST_FAIL("[preference_type] has an invalid savefile_key.")

		if (preference.savefile_key in known_savefile_keys)
			TEST_FAIL("[preference_type] has a non-unique savefile_key `[preference.savefile_key]`!")

		known_savefile_keys += preference.savefile_key

/// Requires all main features have a main_feature_name
/datum/unit_test/preferences_valid_main_feature_name

/datum/unit_test/preferences_valid_main_feature_name/Run()
	for (var/preference_type in GLOB.preference_entries)
		var/datum/preference/choiced/preference = GLOB.preference_entries[preference_type]
		if (!istype(preference))
			continue

		if (preference.category != PREFERENCE_CATEGORY_FEATURES && preference.category != PREFERENCE_CATEGORY_CLOTHING)
			continue

		TEST_ASSERT(!isnull(preference.main_feature_name), "Preference [preference_type] does not have a main_feature_name set!")

/// Validates that every choiced preference with should_generate_icons implements icon_for,
/// and that every one that doesn't, doesn't.
/datum/unit_test/preferences_should_generate_icons_sanity

/datum/unit_test/preferences_should_generate_icons_sanity/Run()
	for (var/preference_type in GLOB.preference_entries)
		var/datum/preference/choiced/choiced_preference = GLOB.preference_entries[preference_type]
		if (!istype(choiced_preference) || choiced_preference.abstract_type == preference_type)
			continue

		var/list/values = choiced_preference.get_choices()

		if (choiced_preference.should_generate_icons)
			for (var/value in values)
				var/icon = choiced_preference.icon_for(value)
				TEST_ASSERT(istype(icon, /datum/universal_icon) || ispath(icon), "[preference_type] gave [icon] as an icon for [value], which is not a valid value")
		else
			var/errored = FALSE

			try
				choiced_preference.icon_for(values[1])
			catch
				errored = TRUE

			TEST_ASSERT(errored, "[preference_type] implemented icon_for, but does not have should_generate_icons = TRUE")

/// Reload the same save across logins, including a reconnect with a lower subscription tier.
/datum/unit_test/subscription_character_slots
	var/test_save_path

/datum/unit_test/subscription_character_slots/Destroy()
	. = ..()
	if(test_save_path)
		fdel(test_save_path)
		fdel(PREFS_BACKUP_PATH(test_save_path))

/datum/unit_test/subscription_character_slots/Run()
	var/datum/client_interface/player = allocate(/datum/client_interface)
	player.donator_level = DONATOR_TIER_5
	var/datum/preferences/preferences = allocate(/datum/preferences/alt_job_titles_test, player)
	test_save_path = preferences.path
	preferences.switch_to_slot(14)
	var/datum/preference_middleware/jobs/jobs = locate() in preferences.middleware
	TEST_ASSERT(jobs.set_job_to_profile(list("job" = JOB_ASSISTANT, "profile" = 14)), "Couldn't assign the last T5 slot.")
	TEST_ASSERT(preferences.save_character() && preferences.save_preferences(), "Couldn't save the selected profile.")

	var/datum/preferences/reloaded = allocate(/datum/preferences/alt_job_titles_test, player)
	TEST_ASSERT_EQUAL(reloaded.default_slot, 14, "Login reset the selected subscriber slot.")
	TEST_ASSERT_EQUAL(reloaded.job_assigned_profiles[JOB_ASSISTANT], 14, "Login dropped the job assignment.")
	var/character_name = reloaded.read_preference(/datum/preference/name/real_name)

	// An obsolete fallback must not cause switch_to_slot to regenerate the locked character.
	reloaded.savefile.set_entry("character1", list("version" = 0))
	reloaded.savefile.save()
	var/datum/client_interface/returning_player = allocate(/datum/client_interface)
	returning_player.donator_level = DONATOR_TIER_2
	reloaded.on_reconnect(returning_player)
	TEST_ASSERT_EQUAL(length(reloaded.create_character_profiles()), 8, "The slot list did not shrink to the T2 limit.")
	TEST_ASSERT_EQUAL(reloaded.default_slot, 1, "The active character must be accessible after a downgrade.")
	TEST_ASSERT_NULL(reloaded.job_assigned_profiles[JOB_ASSISTANT], "A locked character is still assigned to the job.")
	jobs = locate(/datum/preference_middleware/jobs) in reloaded.middleware
	TEST_ASSERT(!jobs.set_job_to_profile(list("job" = JOB_ASSISTANT, "profile" = 14)), "Assigned a locked slot.")
	TEST_ASSERT(reloaded.save_character() && reloaded.save_preferences(), "Couldn't save after a downgrade.")

	returning_player.donator_level = DONATOR_TIER_5
	reloaded.on_reconnect(returning_player)
	TEST_ASSERT_EQUAL(reloaded.create_character_profiles()[14], character_name, "The hidden character did not survive renewal.")
