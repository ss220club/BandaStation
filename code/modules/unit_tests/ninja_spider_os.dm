/datum/unit_test/proc/spawn_space_ninja(fifth_program)
	var/mob/living/carbon/human/operative = allocate(/mob/living/carbon/human/consistent)
	operative.mind_initialize()
	var/datum/antagonist/ninja/contract = allocate(__IMPLIED_TYPE__)
	contract.give_objectives = FALSE
	contract.spider_programs[5] = fifth_program
	operative.mind.add_antag_datum(contract)
	var/equip_deadline = world.time + 30 SECONDS
	UNTIL(operative.back || world.time >= equip_deadline)
	return operative

/// Exercise the same entry points that issue an operative's suit and accept SpiderOS purchases.
/datum/unit_test/ninja_spider_os/Run()
	var/mob/living/carbon/human/operative = spawn_space_ninja()
	var/obj/item/mod/control/pre_equipped/ninja/suit = operative.back
	TEST_ASSERT(istype(suit), "The clan did not issue SpiderOS.")
	var/datum/antagonist/ninja/contract = IS_SPACE_NINJA(operative)
	TEST_ASSERT(locate(/obj/item/energy_katana/spider_clan) in operative.get_all_contents(), "The starting outfit lost its katana.")
	var/datum/tgui/ui = allocate(/datum/tgui, operative, suit, "SpiderOS")
	ui.status = UI_INTERACTIVE
	var/mob/living/carbon/human/other = allocate(/mob/living/carbon/human/consistent)
	var/datum/tgui/other_ui = allocate(/datum/tgui, other, suit, "SpiderOS")
	other_ui.status = UI_INTERACTIVE
	TEST_ASSERT(!suit.ui_act("choose_program", list("name" = "Дымовая завеса"), other_ui), "A bystander could spend an operative's program choice.")
	TEST_ASSERT(!suit.ui_act("set_skin", list("skin" = "ninja_classic_blue_new_f"), other_ui), "A bystander could change the operative's suit appearance.")
	TEST_ASSERT(!suit.ui_act("choose_program", list("name" = "unknown"), ui), "SpiderOS accepted an unknown program.")
	TEST_ASSERT(suit.ui_act("choose_program", list("name" = "Дымовая завеса"), ui), "The operative could not select smoke in the issued suit.")
	TEST_ASSERT(!suit.ui_act("choose_program", list("name" = "Сюрикены"), ui), "The same row could be spent twice.")
	TEST_ASSERT(locate(/obj/item/mod/module/spider_clan/smoke) in suit.modules, "The selected program did not install.")
	TEST_ASSERT(!(locate(/obj/item/mod/module/spider_clan/shuriken) in suit.modules), "A rejected program was installed.")
	TEST_ASSERT(suit.ui_act("set_skin", list("skin" = "ninja_classic_blue_new_f"), ui), "Could not apply a valid suit appearance.")
	TEST_ASSERT(suit.ui_act("set_skin", list("skin" = "ninja_classic_purple_new_f"), ui), "Could not switch the suit to purple.")
	TEST_ASSERT_EQUAL(operative.wear_mask.icon_state, "ninja_mask_classic_purple", "The mask did not follow the suit color.")
	var/mutable_appearance/sheath = operative.overlays_standing[BELT_LAYER]
	TEST_ASSERT_EQUAL(sheath?.icon_state, "ninja_sheath-energy_katana_purple", "The sheathed katana did not change color on the wearer.")
	TEST_ASSERT(icon_exists(sheath.icon, sheath.icon_state), "The recolored sheath has no worn sprite.")
	TEST_ASSERT(suit.ui_act("choose_program", list("name" = "Клонирование"), ui), "The dojo could not register an operative for cloning.")
	TEST_ASSERT_NOTNULL(contract.clone_record, "The purchased cloning program did not record the operative.")
	TEST_ASSERT(length(contract.clone_record.dna.mutation_index) && !(null in contract.clone_record.dna.mutation_index), "An uninitialized genetic profile was recorded.")
	TEST_ASSERT(contract.clone_record.dna.mutation_index != operative.dna.mutation_index && contract.clone_record.dna.default_mutation_genes != operative.dna.default_mutation_genes, "The imprint still shares mutable genetic data with the original body.")
	TEST_ASSERT(suit.ui_act("choose_program", list("name" = "Автоинъектор"), ui), "Could not install a second-row program after registration.")
	TEST_ASSERT(suit.ui_act("choose_program", list("name" = "ЭМИ"), ui), "Could not install a third-row program after registration.")
	TEST_ASSERT(suit.ui_act("choose_program", list("name" = "Хамелеон"), ui), "Could not install a fourth-row program after registration.")
	suit.quick_activation()
	TEST_ASSERT(suit.active, "The configured suit would not activate.")
	TEST_ASSERT(!suit.ui_act("choose_program", list("name" = "Невидимость"), ui), "The suit accepted an upgrade while sealed.")
	var/obj/item/radio/headset/spider_clan/headset = operative.get_item_by_slot(ITEM_SLOT_EAR_RIGHT)
	TEST_ASSERT(istype(headset), "The operative did not receive a clan headset.")
	TEST_ASSERT(headset.can_receive(FREQ_SPIDER_CLAN, RADIO_NO_Z_LEVEL_RESTRICTION), "The clan key cannot receive its own frequency.")
	var/obj/item/radio/headset/headset_sec/sample = allocate(__IMPLIED_TYPE__)
	sample.set_frequency(FREQ_SPIDER_CLAN)
	TEST_ASSERT(!sample.can_receive(FREQ_SPIDER_CLAN, RADIO_NO_Z_LEVEL_RESTRICTION), "A crew headset intercepted the clan channel.")
	operative.put_in_hands(sample)
	headset.item_interaction(operative, sample)
	TEST_ASSERT(headset.channels[RADIO_CHANNEL_SECURITY], "Scanning a crew headset did not grant its channel.")
	var/obj/item/mod/control/pre_equipped/ninja/replacement = allocate(__IMPLIED_TYPE__)
	replacement.restore_programs(contract)
	TEST_ASSERT(locate(/obj/item/mod/module/spider_clan/smoke) in replacement.modules, "The replacement suit lost the chosen program.")
	TEST_ASSERT_EQUAL(replacement.skin, suit.skin, "The replacement suit lost the chosen appearance.")
	var/previous_count = length(replacement.modules)
	replacement.restore_programs(contract)
	TEST_ASSERT_EQUAL(length(replacement.modules), previous_count, "Restoring a loadout installed duplicate modules.")
	other.set_species(/datum/species/plasmaman)
	other.equip_species_outfit(/datum/outfit/ninja)
	TEST_ASSERT(other.is_atmos_sealed(additional_flags = PLASMAMAN_PREVENT_IGNITION, check_hands = TRUE), "A plasmaman cannot safely configure the unsealed suit.")

	var/datum/mind/operative_mind = operative.mind
	var/obj/machinery/ninja_clonepod/pod = contract.clonepod_ref.resolve()
	operative.death()
	TEST_ASSERT_NOTNULL(contract.reconstruction_timer, "Death did not start the Purchased imprint.")
	sleep(16 SECONDS)
	TEST_ASSERT_EQUAL(operative_mind.current, operative, "Cloning took an offline player's mind.")
	TEST_ASSERT_NOTNULL(contract.clone_record, "The first unavailable attempt consumed the imprint.")
	var/mob/dead/observer/returning = allocate(/mob/dead/observer, operative)
	returning.can_reenter_corpse = TRUE
	var/imprinted_skin = suit.skin
	var/imprinted_identity = operative.dna.unique_identity
	qdel(operative)
	TEST_ASSERT_NULL(operative_mind.current, "Deleting the original body did not detach the mind.")
	// Logging in puts the observer in the same list that mind.get_ghost() uses for connected players.
	returning.add_to_player_list()
	var/reconnect_deadline = world.time + 18 SECONDS
	UNTIL(operative_mind.current || world.time >= reconnect_deadline)
	returning.remove_from_player_list()
	var/mob/living/carbon/human/clone = operative_mind.current
	TEST_ASSERT(!isnull(clone) && clone != operative, "The next attempt did not reconstruct the returning player.")
	allocated += clone
	TEST_ASSERT(!(clone in GLOB.current_living_antags), "A cloned body without a connected player was counted as a living antagonist.")
	TEST_ASSERT_EQUAL(get_turf(clone), get_turf(pod), "The cloned operative did not emerge at the pod.")
	TEST_ASSERT_EQUAL(clone.dna.unique_identity, imprinted_identity, "The deleted body's genetic appearance was lost.")
	TEST_ASSERT_EQUAL(IS_SPACE_NINJA(clone), contract, "Reconstruction lost the operative's original contracts.")
	TEST_ASSERT_NULL(contract.reconstruction_timer, "The pod continued attempting to clone after success.")
	TEST_ASSERT_NULL(contract.clone_record, "Reconstruction did not consume the imprint.")
	var/obj/item/mod/control/pre_equipped/ninja/clone_suit = clone.back
	TEST_ASSERT(istype(clone_suit) && clone_suit != suit, "No new clan suit was issued to the clone.")
	TEST_ASSERT_EQUAL(clone_suit.skin, imprinted_skin, "The cloned operative lost the selected appearance.")
	for(var/row in 1 to 4)
		var/list/programs = clone_suit.program_rows[row]
		var/program_type = programs[contract.spider_programs[row]]
		TEST_ASSERT(locate(program_type) in clone_suit.modules, "The clone lost its program from row [row].")
	TEST_ASSERT(!clone_suit.choose_program(contract, "Клонирование"), "The clone could purchase another backup body.")
