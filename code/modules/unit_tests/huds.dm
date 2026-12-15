/// Tests huds are applied and removed correctly when relevant traits are added/removed
/datum/unit_test/huds

/datum/unit_test/huds/Run()
	var/datum/atom_hud/testhud = GLOB.huds[GLOB.trait_to_hud[TRAIT_SECURITY_HUD]]
	var/mob/living/carbon/human/consistent/dummy = allocate(__IMPLIED_TYPE__)

	ADD_TRAIT(dummy, TRAIT_SECURITY_HUD, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!!testhud.hud_users_all_z_levels[dummy], "HUD not applied when trait of HUD was added")

	ADD_TRAIT(dummy, TRAIT_BLOCK_SECHUD, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!testhud.hud_users_all_z_levels[dummy], "HUD not removed when trait blocking HUD was added")

	REMOVE_TRAIT(dummy, TRAIT_BLOCK_SECHUD, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!!testhud.hud_users_all_z_levels[dummy], "HUD not reapplied when trait blocking HUD was removed")

	REMOVE_TRAIT(dummy, TRAIT_SECURITY_HUD, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(!testhud.hud_users_all_z_levels[dummy], "HUD not removed when trait of HUD was removed")

/// Turning off sensors while watching a different deck must not leave the AI in that deck's viewer list.
/datum/unit_test/hud_ai_remote_sensors/Run()
	var/mob/dead/observer/ghost = allocate(__IMPLIED_TYPE__)
	var/mob/living/silicon/ai/core = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left, ghost)
	var/datum/atom_hud/hud = GLOB.huds[DATA_HUD_SECURITY_BASIC]
	var/turf/remote = locate(core.x, core.y, SSmapping.levels_by_trait(ZTRAIT_STATION)[1])
	var/turf/home = run_loc_floor_top_right
	var/mob/living/carbon/human/consistent/passenger = allocate(__IMPLIED_TYPE__, home)
	passenger.onShuttleMove(remote, home, list(), NORTH, null, null)
	TEST_ASSERT(passenger in hud.hud_atoms[remote.z], "The passenger was not registered on the watched level.")
	core.eyeobj.setLoc(remote)
	TEST_ASSERT(hud.hud_users[remote.z][core], "The AI's security HUD did not follow its eye.")
	TEST_ASSERT(!hud.hud_users[core.z][core], "The core kept a second subscription on its own level.")

	core.toggle_sensors()
	TEST_ASSERT(!hud.hud_users_all_z_levels[core], "Disabling sensors did not release the security HUD.")
	TEST_ASSERT(!hud.hud_users[remote.z][core], "The remote level still references the AI after its sensors were disabled.")
	core.toggle_sensors()
	TEST_ASSERT(hud.hud_users[remote.z][core], "Reactivating sensors lost the eye's current view.")
	core.view_core()
	TEST_ASSERT(hud.hud_users[core.z][core] && !hud.hud_users[remote.z][core], "Returning to the core did not move the subscription back.")
	qdel(core)

	// The passenger only supplies an icon. Moving it updates the viewers left on the old level.
	TEST_ASSERT(!(core in hud.get_hud_users_for_z_level(remote.z)), "The passenger would notify a deleted AI.")
	passenger.onShuttleMove(home, remote, list(), SOUTH, null, null)
	TEST_ASSERT(passenger in hud.hud_atoms[home.z], "The passenger's HUD target did not move with the shuttle.")
	TEST_ASSERT_EQUAL(passenger.plane, MUTATE_PLANE(GAME_PLANE, home), "The passenger remained on the departure level's plane.")

/// A HUD can track the same mob as a visible atom and as a viewer with a separate perspective.
/datum/unit_test/hud_remote_viewer_cleanup/Run()
	var/mob/living/carbon/human/consistent/viewer = allocate(__IMPLIED_TYPE__)
	var/datum/atom_hud/data/human/security/basic/hud = allocate(__IMPLIED_TYPE__)
	var/turf/home = get_turf(viewer)
	var/turf/remote = locate(home.x, home.y, SSmapping.levels_by_trait(ZTRAIT_STATION)[1])
	hud.add_atom_to_hud(viewer)
	hud.show_to(viewer)
	hud.show_to(viewer)
	viewer.on_looking_z_level_change(home, remote)
	hud.hide_from(viewer)
	TEST_ASSERT(hud.hud_users[remote.z][viewer], "Removing one source dropped the other source's remote view.")
	TEST_ASSERT(viewer in hud.hud_atoms[home.z], "Changing the view moved the HUD target away from its body.")

	viewer.on_looking_z_level_change(remote, null)
	TEST_ASSERT(!hud.hud_users[remote.z][viewer], "The missing eye left a subscription behind.")
	viewer.on_looking_z_level_change(null, remote)
	TEST_ASSERT(hud.hud_users[remote.z][viewer], "Restoring the eye lost the remaining HUD source.")
	qdel(viewer)
	TEST_ASSERT(!length(hud.hud_users[remote.z]), "Deleting the viewer left a reference on the watched level.")
	TEST_ASSERT(!length(hud.viewer_z_levels), "The HUD retained the deleted viewer's level.")
	TEST_ASSERT(!length(hud.hud_users_all_z_levels), "Deleting the viewer left an active HUD source.")
	TEST_ASSERT(!length(hud.hud_atoms[home.z]), "Deleting a viewer failed to remove its HUD target.")

/// Entered() can delete a target after loc changes but before its HUD receives the level change.
/datum/unit_test/hud_target_deleted_in_transit/Run()
	var/datum/atom_hud/data/human/security/advanced/hud = allocate(__IMPLIED_TYPE__)
	var/turf/home = run_loc_floor_bottom_left
	var/turf/remote = locate(home.x, home.y, SSmapping.levels_by_trait(ZTRAIT_STATION)[1])
	var/obj/item/target = allocate(/obj/item, home)
	hud.add_atom_to_hud(target)
	target.onShuttleMove(remote, home, list(), NORTH, null, null)
	TEST_ASSERT(target in hud.hud_atoms[remote.z], "The shuttle did not move the HUD target to the other level.")

	allocate(/obj/movement_interceptor, home)
	target.forceMove(home)
	TEST_ASSERT(QDELETED(target), "The movement interceptor did not delete the target during Entered().")
	TEST_ASSERT(!length(hud.hud_atoms_all_z_levels), "The deleted target is still registered with the HUD.")
	TEST_ASSERT(!length(hud.hud_atoms[remote.z]), "The deleted target was left on the departure level.")
	TEST_ASSERT(!length(hud.hud_atoms[home.z]), "The deleted target was indexed on the destination level.")

/// Ore boxes skip level notifications for their contents. The next move must clear the original index.
/datum/unit_test/hud_target_after_skipped_move/Run()
	var/datum/atom_hud/data/diagnostic/hud = allocate(__IMPLIED_TYPE__)
	var/turf/home = run_loc_floor_bottom_left
	var/turf/remote = locate(home.x, home.y, SSmapping.levels_by_trait(ZTRAIT_STATION)[1])
	var/obj/structure/ore_box/box = allocate(__IMPLIED_TYPE__, home)
	var/obj/item/stack/ore/iron/target = allocate(__IMPLIED_TYPE__, box)
	hud.add_atom_to_hud(target)
	TEST_ASSERT(target in hud.hud_atoms[home.z], "The HUD did not register the target inside the box.")

	box.onShuttleMove(remote, home, list(), NORTH, null, null)
	TEST_ASSERT_EQUAL(get_turf(target), remote, "The shuttle did not carry the box's contents.")
	target.moveToNullspace()
	TEST_ASSERT(!length(hud.hud_atoms[home.z]), "The HUD kept the target on its original level.")
	TEST_ASSERT(!length(hud.hud_atoms[remote.z]), "The HUD kept the target on the box's level.")
	target.forceMove(home)
	TEST_ASSERT(target in hud.hud_atoms[home.z], "The HUD lost the target when it returned from nullspace.")

///We're gonna give every HUD type to a mob to see if they are missing action intent/health doll.
///This destroys the HUD of the mob we're using (but it doesn't matter cause it's a test)
/datum/unit_test/verify_basic_huds

/datum/unit_test/verify_basic_huds/Run()
	for(var/mob/living/basic/mobs as anything in subtypesof(/mob/living/basic))
		if(mobs::abstract_type == mobs)
			continue
		var/mob/living/basic/dummy = allocate(mobs)
		var/mob_hud_type = mobs::hud_type
		var/datum/hud/initialized_hud = new mob_hud_type(dummy)
		//mobs that don't use combat mode don't need it.
		var/atom/movable/screen/action_intent = initialized_hud.screen_objects[HUD_MOB_INTENTS]
		if(!HAS_TRAIT(dummy, TRAIT_COMBAT_MODE_LOCK) && isnull(action_intent))
			TEST_FAIL("[dummy] using [initialized_hud.type] does not have an Action Intent.")
		//Mobs that need a health indicator should have at least a healthdoll or healths.
		var/atom/movable/screen/healthdoll/healthdoll = initialized_hud.screen_objects[HUD_MOB_HEALTHDOLL]
		var/atom/movable/screen/healths/healths = initialized_hud.screen_objects[HUD_MOB_HEALTH]
		if(initialized_hud.needs_health_indicator && isnull(healthdoll) && isnull(healths))
			TEST_FAIL("[dummy] using [initialized_hud.type] does not have a Health Doll or Health HUD.")
		//Because we're not setting hud_used, the HUD doesn't delete with the mob, let's clear it here.
		qdel(initialized_hud)

/// Check the diagnostic images an observer sees when a NiKO changes pose, size, or skin.
/datum/unit_test/niko_diagnostic_hud/Run()
	var/mob/living/silicon/robot/borg = allocate(__IMPLIED_TYPE__, run_loc_floor_bottom_left)
	var/datum/client_interface/pilot = allocate(/datum/client_interface)
	borg.mock_client = pilot
	borg.model.transform_to(/obj/item/robot_model/medical, forced = TRUE, transform = FALSE)
	pilot.donator_level = DONATOR_TIER_3
	TEST_ASSERT(equip_test_niko(borg, "medical_m"), "The medical NiKO was unavailable on [borg.model.type].")
	var/image/status = borg.hud_list[DIAG_STAT_HUD]
	var/image/health = borg.hud_list[DIAG_HUD]
	var/image/battery = borg.hud_list[DIAG_BATT_HUD]
	TEST_ASSERT_EQUAL(status.icon_state, "hudstat", "Expected the green diagnostic face on the medical borg.")
	TEST_ASSERT_EQUAL(status.pixel_z, 15, "The diagnostic face should clear the medical antenna.")
	TEST_ASSERT_EQUAL(health.pixel_z, status.pixel_z, "The diagnostic health bar separated from the status face.")
	TEST_ASSERT_EQUAL(battery.pixel_z, status.pixel_z, "The battery bar separated from the health bar.")
	var/image/unrelated = borg.hud_list[ANTAG_HUD]
	borg.adjust_hud_position(unrelated)
	TEST_ASSERT_EQUAL(unrelated.pixel_z, 32, "NiKO moved an unrelated HUD image.")

	borg.update_transform(1.25) // The borg expander uses this scale.
	sleep(UPDATE_TRANSFORM_ANIMATION_TIME + world.tick_lag)
	TEST_ASSERT_EQUAL(status.pixel_z, 19, "Resizing the chassis left the diagnostic face at standing scale.")
	TEST_ASSERT(borg.set_niko_standby(TRUE), "Could not lower the medical NiKO.")
	var/deadline = world.time + 5 SECONDS
	while(borg.niko_standby_step < 10 && world.time < deadline)
		sleep(world.tick_lag)
	TEST_ASSERT_EQUAL(borg.niko_standby_step, 10, "The medical NiKO did not reach its knees.")
	TEST_ASSERT_EQUAL(status.pixel_z, 6, "The expanded, kneeling medical borg kept an overhead gap.")
	borg.diag_hud_set_health()
	TEST_ASSERT_EQUAL(health.pixel_z, status.pixel_z, "Refreshing health on the kneeling borg changed its HUD height.")

	borg.update_transform(0.8)
	borg.model.transform_to(/obj/item/robot_model/service, forced = TRUE, transform = FALSE)
	TEST_ASSERT(equip_test_niko(borg, "service_m"), "The service NiKO was unavailable.")
	borg.setDir(SOUTH)
	TEST_ASSERT_EQUAL(status.pixel_z, 17, "The service borg's tall front silhouette needs its own HUD height.")
	borg.setDir(EAST)
	TEST_ASSERT_EQUAL(status.pixel_z, 16, "Turning the service borg should follow its shorter side silhouette immediately.")
	TEST_ASSERT(borg.model.apply_skin("Butler"), "The stock service skin was unavailable.")
	borg.icon = borg.model.cyborg_icon
	borg.update_icons()
	TEST_ASSERT_EQUAL(status.pixel_z, borg.get_cached_height() - ICON_SIZE_Y, "The stock service borg retained the NiKO HUD height.")
