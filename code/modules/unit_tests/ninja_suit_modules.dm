/// A scanner must copy a crewmember's public identity, then release both the alias and the visual projection on shutdown.
/datum/unit_test/ninja_chameleon/Run()
	var/mob/living/carbon/human/wearer = spawn_space_ninja()
	var/mob/living/carbon/human/model = allocate(/mob/living/carbon/human/consistent)
	model.mind_initialize()
	model.fully_replace_character_name(model.real_name, "Clan Scanner Subject")
	ADD_TRAIT(model, TRAIT_SECURITY_HUD, TRAIT_SOURCE_UNIT_TESTS)
	model.equip_to_slot_or_del(allocate(/obj/item/clothing/under/color/grey), ITEM_SLOT_ICLOTHING)
	var/obj/item/card/id/advanced/gold/captains_spare/model_id = allocate(__IMPLIED_TYPE__)
	model_id.registered_name = model.real_name
	model_id.assignment = "Custom captain"
	model_id.update_label()
	TEST_ASSERT(model.equip_to_slot_if_possible(model_id, ITEM_SLOT_ID), "The subject could not wear the sample ID.")
	TEST_ASSERT(length(model_id.GetAccess()), "The test needs a real credential with access.")
	var/obj/item/mod/control/pre_equipped/ninja/suit = wearer.back
	TEST_ASSERT(istype(suit), "The ninja was not equipped.")
	var/datum/atom_hud/alternate_appearance/basic/marker = wearer.alternate_appearances?["spider_clan"]
	TEST_ASSERT_NOTNULL(marker, "The ninja has no team marker.")
	TEST_ASSERT(!marker.hud_users_all_z_levels[model], "Security received the ninja marker before the disguise.")
	var/obj/item/mod/module/spider_clan/chameleon/scanner = allocate(/obj/item/mod/module/spider_clan/chameleon)
	suit.install(scanner)
	suit.quick_activation()
	var/original_name = wearer.get_visible_name()
	var/original_voice = wearer.get_voice()
	scanner.on_select(wearer)
	TEST_ASSERT(scanner.on_select_use(model), "A visible human could not be scanned.")
	// Consistent test humans finish the scanning interaction instantly.
	var/deadline = world.time + scanner.cooldown_time + 2 SECONDS
	UNTIL(COOLDOWN_FINISHED(scanner, cooldown_timer) || world.time >= deadline)
	TEST_ASSERT(scanner.on_select_use(wearer), "The saved disguise could not be projected.")
	var/mob/living/carbon/human/teammate = spawn_space_ninja()
	TEST_ASSERT(marker.hud_users_all_z_levels[wearer] && marker.hud_users_all_z_levels[teammate], "Ninjas cannot see the disguised operative's marker.")
	TEST_ASSERT(!marker.apply_to_new_mob(model) && !marker.hud_users_all_z_levels[model], "Security can see the disguised ninja's marker.")
	var/mob/dead/observer/ghost = allocate(/mob/dead/observer, teammate)
	TEST_ASSERT(!marker.hud_users_all_z_levels[ghost], "An observer inherited the ninja's team HUD.")
	TEST_ASSERT_EQUAL(length(wearer.mind.antag_hud.antag_hud_images), 0, "The combined antagonist HUD exposed the ninja's marker.")
	teammate.mind.remove_antag_datum(/datum/antagonist/ninja)
	TEST_ASSERT(!marker.hud_users_all_z_levels[teammate], "A former ninja retained the marker.")
	TEST_ASSERT_EQUAL(wearer.get_visible_name(), model.real_name, "The projection must also change the visible name.")
	TEST_ASSERT_EQUAL(wearer.get_voice(), model.real_name, "A sealed ninja helmet must speak with the scanned identity.")
	var/obj/item/card/id/advanced/ninja_projection/alias = wearer.wear_id
	TEST_ASSERT(istype(alias), "No projected ID was equipped.")
	TEST_ASSERT_EQUAL(alias.assignment, model_id.assignment, "The ID did not copy the subject's custom assignment.")
	TEST_ASSERT_EQUAL(alias.get_trim_assignment(), model_id.get_trim_assignment(), "The ID did not copy the public rank.")
	var/image/role_icon = wearer.hud_list[ID_HUD]
	TEST_ASSERT_EQUAL(role_icon.icon_state, model_id.get_trim_sechud_icon_state(), "Security sees the wrong job icon.")
	TEST_ASSERT_EQUAL(length(alias.GetAccess()), 0, "The projection copied actual door access.")
	var/projected_examine = jointext(wearer.examine(model), " ")
	TEST_ASSERT(findtext(projected_examine, scanner.snapshot.clothing[1]), "Examining the hologram did not show the scanned clothing.")
	TEST_ASSERT(!findtext(projected_examine, REF(model_id)), "Examining the hologram exposed a live link to the original ID.")
	scanner.on_select(wearer)
	TEST_ASSERT_NULL(scanner.projection, "The disabled scanner left its hologram active.")
	TEST_ASSERT(QDELETED(alias) && isnull(wearer.wear_id), "The disguise left its projected ID behind.")
	TEST_ASSERT_EQUAL(wearer.get_visible_name(), original_name, "Shutdown must restore the original visible name.")
	TEST_ASSERT_EQUAL(wearer.get_voice(), original_voice, "Shutdown must restore the original voice.")

/// Exercise the SpiderOS program in a corridor with room for exactly two copies.
/datum/unit_test/ninja_energy_clones/Run()
	var/mob/living/carbon/human/ninja = spawn_space_ninja()
	var/obj/item/mod/control/pre_equipped/ninja/suit = ninja.back
	var/datum/tgui/ui = allocate(/datum/tgui, ninja, suit, "SpiderOS")
	ui.status = UI_INTERACTIVE
	TEST_ASSERT(suit.ui_act("choose_program", list("name" = "Энергетические клоны"), ui), "SpiderOS did not install energy clones.")
	TEST_ASSERT(suit.ui_act("choose_program", list("name" = "Дымовая завеса"), ui), "SpiderOS did not install the optional smoke screen.")
	var/obj/item/mod/module/spider_clan/smoke/smoke = locate() in suit.modules
	var/obj/item/mod/module/spider_clan/clones/module = locate() in suit.modules
	TEST_ASSERT_NOTNULL(module, "The purchased clone module is missing.")
	suit.quick_activation()
	STOP_PROCESSING(SSobj, suit) // Measure the cast without the suit's idle drain.

	var/turf/origin = get_step(get_step(run_loc_floor_bottom_left, NORTHEAST), NORTHEAST)
	ninja.forceMove(origin)
	var/turf/west = get_step(origin, WEST)
	var/list/corridor = list(west, origin, get_step(origin, EAST))
	for(var/turf/tile as anything in RANGE_TURFS(2, origin))
		if(!(tile in corridor))
			allocate(/obj/structure/barricade/wooden, tile)
	var/obj/structure/barricade/blocker = allocate(/obj/structure/barricade/wooden, west)
	var/charge_before = suit.get_charge()
	module.on_select(ninja)
	sleep(2 SECONDS)
	TEST_ASSERT_EQUAL(suit.get_charge(), charge_before, "The blocked cast consumed energy.")
	TEST_ASSERT(COOLDOWN_FINISHED(module, cooldown_timer), "The blocked cast spent the cooldown.")
	TEST_ASSERT(!(locate(/mob/living/basic/illusion/spider_clan) in range(2, origin)), "The blocked cast produced a partial group.")

	qdel(blocker)
	ninja.alpha = 20 // The advanced cloak can be active when the operative casts.
	module.on_select(ninja)
	TEST_ASSERT(!(locate(/mob/living/basic/illusion/spider_clan) in range(2, origin)), "The copies appeared before the phase delay.")
	sleep(2 SECONDS)
	var/list/occupied = list(get_turf(ninja))
	TEST_ASSERT(occupied[1] in corridor, "The operative phased outside the open corridor.")
	var/obj/effect/particle_effect/fluid/smoke/bad/spider_clan/puff = locate() in origin
	TEST_ASSERT_NOTNULL(puff, "The configured smoke screen did not mark the split.")
	TEST_ASSERT(!puff.opacity, "Automatic smoke blocked the view of the copies.")
	for(var/mob/living/basic/illusion/spider_clan/copy in range(2, origin))
		allocated += copy
		var/turf/landing = get_turf(copy)
		TEST_ASSERT((landing in corridor) && !(landing in occupied), "A copy landed on a barrier or another body.")
		TEST_ASSERT(copy in view(2, ninja), "A copy was hidden from the operative after the split.")
		TEST_ASSERT(copy.alpha == 255 && !copy.invisibility && copy.icon == ninja.icon && length(copy.overlays), "A copy lost the operative's visible appearance.")
		occupied += landing
	TEST_ASSERT_EQUAL(length(occupied), 3, "The cast did not produce two independent copies.")
	TEST_ASSERT_EQUAL(suit.get_charge(), charge_before - module.use_energy_cost - smoke.use_energy_cost / 4, "The split and its smoke puff should each be charged once.")
	TEST_ASSERT(!COOLDOWN_FINISHED(module, cooldown_timer), "The successful cast did not start its cooldown.")
