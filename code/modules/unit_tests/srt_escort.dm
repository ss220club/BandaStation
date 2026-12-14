/// Only the original officer may transmit, and failed transmissions must leave the slot available.
/datum/unit_test/srt_escort_request
	normal_floor_required = TRUE
	/// Requests received by a second CentCom headset.
	var/list/received = list()

/datum/unit_test/srt_escort_request/Destroy()
	// The temporary job can reach the garbage collector before the minds that reference it.
	for(var/datum/mind/officer_mind in allocated)
		officer_mind.set_assigned_role(SSjob.get_job_type(/datum/job/unassigned))
	return ..()

/datum/unit_test/srt_escort_request/Run()
	var/datum/job/donor/navy_junior_officer/job = allocate(__IMPLIED_TYPE__)
	var/mob/living/carbon/human/officer = allocate(/mob/living/carbon/human/consistent)
	officer.mind_initialize()
	allocated += officer.mind
	officer.mind.set_assigned_role(job)
	officer.equipOutfit(job.outfit)
	job.after_spawn(officer)
	var/obj/item/storage/briefcase/briefcase = officer.is_holding_item_of_type(/obj/item/storage/briefcase)
	TEST_ASSERT_NOTNULL(briefcase, "The junior officer did not receive a briefcase.")
	var/obj/item/srt_escort_remote/remote = locate() in briefcase
	TEST_ASSERT_NOTNULL(remote, "The officer's briefcase did not contain a personal remote.")
	var/datum/client_interface/requester = allocate(__IMPLIED_TYPE__)
	officer.mock_client = requester
	requester.mob = officer
	TEST_ASSERT(!remote.can_request(officer, requester), "Putting the remote away did not invalidate a pending confirmation.")

	var/mob/living/carbon/human/replacement = allocate(/mob/living/carbon/human/consistent)
	replacement.mind_initialize()
	allocated += replacement.mind
	replacement.mind.set_assigned_role(job)
	var/datum/client_interface/other_client = allocate(__IMPLIED_TYPE__)
	replacement.mock_client = other_client
	other_client.mob = replacement
	briefcase.atom_storage.attempt_remove(remote, get_turf(officer))
	TEST_ASSERT(replacement.put_in_hands(remote), "Could not give the remote to the replacement.")
	TEST_ASSERT(!remote.can_request(replacement, other_client), "A different officer could activate the original officer's remote.")
	replacement.dropItemToGround(remote)
	TEST_ASSERT(officer.put_in_hands(remote), "Could not hold the remote.")
	TEST_ASSERT(remote.can_request(officer, requester), "The officer cannot call an escort.")
	job.srt_polling = TRUE
	TEST_ASSERT(!remote.can_request(officer, requester), "An overlapping escort request was accepted.")
	job.srt_polling = FALSE

	if(!length(GLOB.player_list))
		restore_atmos()
		var/obj/item/radio/headset/transmitter = officer.get_headset_for_channel(RADIO_CHANNEL_CENTCOM)
		TEST_ASSERT_NOTNULL(transmitter, "The officer lacks a working CentCom headset.")
		var/obj/item/radio/headset/receiver = allocate(/obj/item/radio/headset/headset_cent/alt)
		TEST_ASSERT(replacement.equip_to_slot_if_possible(receiver, ITEM_SLOT_EAR_LEFT), "Could not equip the receiving headset.")
		RegisterSignal(receiver, COMSIG_RADIO_RECEIVE_MESSAGE, PROC_REF(on_receive))

		transmitter.set_broadcasting(FALSE)
		remote.request_escort(officer, requester)
		transmitter.set_broadcasting(TRUE)
		TEST_ASSERT(remote.can_request(officer, requester), "A disabled microphone consumed the escort request.")
		ADD_TRAIT(officer, TRAIT_MUTE, TRAIT_SOURCE_UNIT_TESTS)
		remote.request_escort(officer, requester)
		REMOVE_TRAIT(officer, TRAIT_MUTE, TRAIT_SOURCE_UNIT_TESTS)
		TEST_ASSERT(remote.can_request(officer, requester), "A failed speech check consumed the escort request.")
		TEST_ASSERT_EQUAL(length(received), 0, "A blocked request went out over the radio.")

		TEST_ASSERT(!remote.request_escort(officer, requester), "The call succeeded without a volunteer.")
		TEST_ASSERT_EQUAL(length(received), 1, "The second headset should receive the request exactly once.")
		var/list/transmission = received[1]
		TEST_ASSERT_EQUAL(transmission["name"], officer.get_voice(), "The request was not spoken by the officer.")
		TEST_ASSERT_EQUAL(transmission["mods"][RADIO_EXTENSION], RADIO_CHANNEL_CENTCOM, "The request went to the wrong channel.")
		TEST_ASSERT_EQUAL(LOWER_TEXT(transmission["message"]), "запрашиваю офицера срт на станцию, для собственной защиты", "The escort request was altered.")
		TEST_ASSERT(!job.srt_polling && !job.srt_dispatched && !remote.can_request(officer, requester), "An empty poll must leave the slot free and start the cooldown.")
		COOLDOWN_RESET(job, srt_retry)
		TEST_ASSERT(remote.can_request(officer, requester), "An empty poll permanently consumed the escort.")

	officer.mind.set_assigned_role(SSjob.get_job_type(/datum/job/assistant))
	TEST_ASSERT(!remote.can_request(officer, requester), "The former officer kept permission to call an escort.")
	job.srt_dispatched = TRUE
	var/obj/item/storage/briefcase/second_briefcase = allocate(__IMPLIED_TYPE__)
	replacement.put_in_hands(second_briefcase)
	job.after_spawn(replacement)
	TEST_ASSERT(!(locate(/obj/item/srt_escort_remote) in second_briefcase), "A replacement officer received a second escort.")

/datum/unit_test/srt_escort_request/proc/on_receive(datum/source, list/data)
	SIGNAL_HANDLER
	received += list(data)

/// A ghost must not be able to claim the spawner directly or receive the regular SpecOps command ID.
/datum/unit_test/srt_escort_equipment/Run()
	var/obj/effect/mob_spawn/ghost_role/human/srt_escort/spawner = allocate(__IMPLIED_TYPE__)
	var/mob/dead/observer/ghost = allocate(__IMPLIED_TYPE__)
	TEST_ASSERT(!spawner.allow_spawn(ghost), "A ghost can bypass the officer's poll.")
	var/datum/job/escort_job = SSjob.get_job_type(spawner.spawner_job_path)
	TEST_ASSERT(escort_job && !(escort_job in SSjob.joinable_occupations), "SRT must be a ghost-only job.")
	var/mob/living/carbon/human/escort = allocate(/mob/living/carbon/human/consistent)
	spawner.equip(escort)
	var/obj/item/card/id/advanced/card = escort.get_idcard(FALSE)
	TEST_ASSERT_EQUAL(card?.assignment, escort_job.title, "The guard's ID should identify the escort role.")
	var/list/access = card.GetAccess()
	TEST_ASSERT(ACCESS_COMMAND in access, "The escort cannot follow the junior officer to the bridge.")
	TEST_ASSERT(!(ACCESS_CENT_SPECOPS in access) && !(ACCESS_CHANGE_IDS in access), "The escort received elevated credentials.")
