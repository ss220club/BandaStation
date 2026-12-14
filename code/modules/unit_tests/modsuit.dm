/// Checks all pre-equipped MODsuit paths to see if they have something set wrong.
/datum/unit_test/modsuit_checks

/datum/unit_test/modsuit_checks/Run()
	var/list/paths = typesof(/obj/item/mod/control/pre_equipped)

	for(var/modpath in paths)
		var/obj/item/mod/control/pre_equipped/mod = new modpath()
		TEST_ASSERT(mod.theme, "[modpath] spawned without a theme.")
		var/list/modules = list()
		var/complexity_max = mod.complexity_max
		var/complexity = 0
		for(var/obj/item/mod/module/module as anything in mod.applied_modules + mod.theme.inbuilt_modules)
			module = new module()
			complexity += module.complexity
			TEST_ASSERT(complexity <= complexity_max, "[modpath] starting modules reach above max complexity.")
			TEST_ASSERT(module.has_required_parts(mod.mod_parts), "[modpath] initial module [module.type] is not supported by its parts.")
			for(var/obj/item/mod/module/module_to_check as anything in modules)
				TEST_ASSERT(!is_type_in_list(module, module_to_check.incompatible_modules), "[modpath] initial module [module.type] is incompatible with initial module [module_to_check.type]")
				TEST_ASSERT(!is_type_in_list(module_to_check, module.incompatible_modules), "[modpath] initial module [module.type] is incompatible with initial module [module_to_check.type]")
			modules += module

/datum/unit_test/mod_storage

/datum/unit_test/mod_storage/Run()
	var/mob/living/carbon/human/consistent/dummy = allocate(__IMPLIED_TYPE__)
	dummy.equipOutfit(/datum/outfit/admin)
	TEST_ASSERT(istype(dummy.back, /obj/item/mod/control/pre_equipped), "Admin outfit did not equip a MODsuit.")
	// mod storage is owned by the modsuit but the actual items are stored in the module itseslf
	var/obj/item/mod/module/storage/storage = locate() in dummy.back
	TEST_ASSERT_NOTNULL(storage, "Admin outfit MODsuit did not have a storage module.")
	TEST_ASSERT(length(storage.contents) > 0, "Admin outfit's storage module was empty.")

/** A queued movement callback must leave a severed tether alone when its anchor changes levels. */
/datum/unit_test/mod_tether_cross_z/Run()
	var/mob/living/carbon/human/consistent/wearer = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/tether_anchor/anchor = allocate(/obj/item/tether_anchor)
	anchor.attack_hand_secondary(wearer, list())
	TEST_ASSERT(HAS_TRAIT_FROM(wearer, TRAIT_TETHER_ATTACHED, REF(anchor)), "The wearer must start attached to the anchor.")

	var/turf/destination = SSmapping.get_station_center()
	TEST_ASSERT_NOTEQUAL(wearer.z, destination.z, "The test room and destination must be on separate levels.")
	anchor.abstract_move(destination)
	TEST_ASSERT_EQUAL(anchor.loc, destination, "The anchor must finish moving to the other level.")
	TEST_ASSERT(!HAS_TRAIT_FROM(wearer, TRAIT_TETHER_ATTACHED, REF(anchor)) && !HAS_TRAIT_FROM(anchor, TRAIT_TETHER_ATTACHED, REF(anchor)), "Both ends of the tether must be released.")

/datum/unit_test/ninja_creeping_widow/Run()
	var/mob/living/carbon/human/ninja = spawn_space_ninja("Ползучая вдова")
	var/mob/living/carbon/human/opponent = allocate(/mob/living/carbon/human/consistent, get_step(run_loc_floor_bottom_left, EAST))
	var/obj/item/mod/control/pre_equipped/ninja/suit = ninja.back
	TEST_ASSERT_NOTNULL(suit, "The ninja was not equipped.")
	var/obj/item/mod/module/creeping_widow/instructor = locate() in suit.modules
	TEST_ASSERT_NOTNULL(instructor, "The replacement suit did not restore the instructor.")
	TEST_ASSERT_EQUAL(GET_ACTIVE_MARTIAL_ART(ninja), instructor.style, "The restored instructor didn't teach the authorized wearer.")
	var/obj/item/tool = allocate(/obj/item/crowbar)
	opponent.put_in_active_hand(tool)
	ninja.set_combat_mode(FALSE)
	ninja.UnarmedAttack(opponent, proximity_flag = TRUE)
	ninja.set_combat_mode(TRUE)
	ninja.UnarmedAttack(opponent, proximity_flag = TRUE)
	TEST_ASSERT_EQUAL(tool.loc, get_turf(opponent), "The help-hit combination didn't disarm its opponent.")
	TEST_ASSERT(!COOLDOWN_FINISHED(instructor.style, focus), "The wrist wrench didn't spend focus.")
	ninja.dropItemToGround(suit, force = TRUE)
	TEST_ASSERT(!(instructor.style in ninja.martial_arts), "The wearer retained the style after dropping the MOD.")
	TEST_ASSERT(opponent.equip_to_slot_if_possible(suit, ITEM_SLOT_BACK), "Couldn't equip the inactive suit on another wearer.")
	TEST_ASSERT(!(instructor.style in opponent.martial_arts), "An unauthorized wearer learned Creeping Widow from the stolen suit.")
	opponent.dropItemToGround(suit, force = TRUE)
	TEST_ASSERT(ninja.equip_to_slot_if_possible(suit, ITEM_SLOT_BACK), "Couldn't re-equip the ninja MOD.")
	TEST_ASSERT_EQUAL(GET_ACTIVE_MARTIAL_ART(ninja), instructor.style, "Re-equipping the instructor didn't restore its style.")
	TEST_ASSERT(!COOLDOWN_FINISHED(instructor.style, focus), "Re-equipping the instructor bypassed the focus cooldown.")

/datum/unit_test/ninja_cyborg_hijack/Run()
	var/mob/living/carbon/human/ninja = spawn_space_ninja()
	var/obj/item/mod/control/suit = ninja.back
	TEST_ASSERT_NOTNULL(suit, "The ninja was not equipped.")
	var/datum/antagonist/ninja/operative = IS_SPACE_NINJA(ninja)
	suit.quick_activation()
	var/obj/item/mod/module/hacker/hacker = locate() in suit.modules
	var/mob/living/silicon/robot/borg = allocate(/mob/living/silicon/robot, get_step(ninja, EAST))
	borg.mind_initialize()
	var/obj/item/stock_parts/power_store/cell/original_cell = borg.cell
	borg.adjust_brute_loss(20)
	borg.adjust_fire_loss(10)
	var/datum/mind/original_mind = borg.mind
	TEST_ASSERT_EQUAL(borg.ninjadrain_act(ninja, hacker), NONE, "A ninja could start uploading the patcher without a contract.")
	var/datum/objective/cyborg_hijack/contract = allocate(__IMPLIED_TYPE__)
	contract.owner = ninja.mind
	operative.objectives += contract
	TEST_ASSERT_EQUAL(borg.ninjadrain_act(ninja, hacker), COMPONENT_CANCEL_ATTACK_CHAIN, "The patcher did not start.")
	var/deadline = world.time + 2 SECONDS
	UNTIL(contract.completed || world.time >= deadline)
	TEST_ASSERT(contract.completed, "A successful Spider Patcher upload did not consume its contract.")
	TEST_ASSERT(istype(borg.model, /obj/item/robot_model/spider_clan), "The patched cyborg did not get the clan chassis.")
	TEST_ASSERT_EQUAL(borg.get_brute_loss() + borg.get_fire_loss(), 0, "Conversion did not repair the replacement chassis.")
	borg.adjust_brute_loss(10)
	borg.adjust_fire_loss(10)
	TEST_ASSERT_EQUAL(borg.get_brute_loss(), 7, "The clan chassis did not reduce brute damage by 30%.")
	TEST_ASSERT_EQUAL(borg.get_fire_loss(), 7, "The clan chassis did not reduce burn damage by 30%.")
	var/datum/atom_hud/alternate_appearance/basic/has_antagonist/spider_clan/marker = borg.alternate_appearances?["spider_clan"]
	TEST_ASSERT(marker && marker.mobShouldSee(ninja) && marker.mobShouldSee(borg), "Clan members cannot see the cyborg's team marker.")
	var/datum/atom_hud/alternate_appearance/basic/ninja_marker = ninja.alternate_appearances?["spider_clan"]
	TEST_ASSERT(ninja_marker && !ninja_marker.hud_users_all_z_levels[borg], "A patched cyborg received a ninja-only marker.")
	TEST_ASSERT_EQUAL(borg.cell, original_cell, "The conversion replaced the original battery.")
	TEST_ASSERT_EQUAL(borg.mind, original_mind, "The conversion replaced the original mind.")
	TEST_ASSERT(istype(borg.radio, /obj/item/radio/borg/spider_clan), "The patched cyborg received the wrong radio.")
	TEST_ASSERT(istype(borg.laws, /datum/ai_laws/ninja_override) && findtext(borg.laws.zeroth, ninja.real_name), "The clan or handler law is missing.")
	var/obj/item/borg_chameleon/projector = locate() in borg.model.modules
	TEST_ASSERT_NOTNULL(projector, "The clan saboteur has no chameleon projector.")
	projector.activate(borg)
	TEST_ASSERT_EQUAL(borg.model.cyborg_base_icon, /obj/item/robot_model/service::cyborg_base_icon, "The projector did not disguise the saboteur as a service cyborg.")
	TEST_ASSERT(deep_compare_list(borg.hat_offset, /obj/item/robot_model/service::hat_offset), "The disguise did not position hats like the stock service chassis.")
	projector.deactivate(borg)
	TEST_ASSERT_EQUAL(borg.model.cyborg_base_icon, /obj/item/robot_model/spider_clan::cyborg_base_icon, "The projector did not restore the clan chassis.")
	var/mob/living/silicon/robot/second_borg = allocate(/mob/living/silicon/robot, get_step(ninja, NORTH))
	second_borg.mind_initialize()
	// A second upload already in progress must also check the charge at completion.
	second_borg.ninjadrain_charge(ninja, hacker, contract)
	TEST_ASSERT(!istype(second_borg.model, /obj/item/robot_model/spider_clan), "A competing upload reprogrammed another cyborg with the same charge.")

/// Linked fabricators must drop unlocked designs, while start-of-round research remains usable.
/datum/unit_test/ninja_research_sabotage/Run()
	var/datum/techweb/web = allocate(/datum/techweb)
	var/list/initial_designs = web.researched_designs.Copy()
	web.research_node(/datum/techweb_node/exodrone, TRUE, FALSE, FALSE)
	var/design = /datum/design/board/exodrone_console
	TEST_ASSERT(web.researched_designs[design], "The test technology was not researched.")
	web.add_design(design, custom = TRUE)
	web.research_queue_nodes[/datum/techweb_node/ai] = TRUE
	web.erase_clan_research()
	TEST_ASSERT(!web.researched_nodes[/datum/techweb_node/exodrone] && !web.researched_designs[design], "The sabotage left advanced research or its designs unlocked.")
	TEST_ASSERT(!length(web.research_queue_nodes) && !length(web.custom_designs), "The sabotage left queued or custom technology behind.")
	TEST_ASSERT(!length(initial_designs - web.researched_designs), "The sabotage removed a round-start design.")
	TEST_ASSERT(web.available_nodes[/datum/techweb_node/exodrone], "The station cannot research the lost technology again.")

/datum/unit_test/ninja_ion_typhoon/Run()
	var/obj/machinery/ai_law_rack/base/rack = allocate(/obj/machinery/ai_law_rack/base)
	var/obj/item/ai_module/law/core/core = allocate(/obj/item/ai_module/law/core, rack)
	rack.ai_modules[1] = core
	core.laws = list("Round-start law")
	for(var/typhoon in 1 to 3)
		rack.apply_clan_typhoon(wipe_core = (typhoon == 1))
	TEST_ASSERT(!("Round-start law" in core.laws), "The infiltrated AI retained its old core laws.")
	TEST_ASSERT_EQUAL(length(core.laws), 9, "Three typhoons must deliver nine ion laws.")
	var/list/before = core.laws.Copy()
	core.ion_storm_immune = TRUE
	rack.apply_clan_typhoon(wipe_core = TRUE)
	TEST_ASSERT_EQUAL(core.laws[1], before[1], "The typhoon changed a storm-immune core.")
	var/mob/living/carbon/human/technician = allocate(/mob/living/carbon/human/consistent)
	var/obj/item/multitool/tool = allocate(/obj/item/multitool)
	technician.put_in_active_hand(tool)
	core.multitool_act(technician, tool)
	TEST_ASSERT_EQUAL(core.laws[1], "Round-start law", "Repairing the module did not restore its original laws.")
