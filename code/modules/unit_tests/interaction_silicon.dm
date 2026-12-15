/// Tests the ability to unlock and crowbar open a silicon
/datum/unit_test/silicon_interacting

/datum/unit_test/silicon_interacting/Run()
	var/mob/living/carbon/human/consistent/attacker = EASY_ALLOCATE()
	var/mob/living/silicon/robot/borgo = EASY_ALLOCATE()
	var/obj/item/card/id/advanced/gold/captains_spare/id = EASY_ALLOCATE()
	var/obj/item/crowbar/crowbar = EASY_ALLOCATE()
	// unlock
	attacker.put_in_active_hand(id, forced = TRUE)
	click_wrapper(attacker, borgo)
	TEST_ASSERT(!borgo.locked, "Robot was not unlocked when swiped with ID")
	// open
	id.forceMove(attacker.drop_location())
	attacker.put_in_active_hand(crowbar, forced = TRUE)
	click_wrapper(attacker, borgo)
	TEST_ASSERT(borgo.opened, "Robot was not opened when crowbarred")
	// close
	attacker.put_in_active_hand(crowbar, forced = TRUE)
	click_wrapper(attacker, borgo)
	TEST_ASSERT(!borgo.opened, "Robot was not closed when crowbarred")
	// lock
	crowbar.forceMove(attacker.drop_location())
	attacker.put_in_active_hand(id, forced = TRUE)
	click_wrapper(attacker, borgo)
	TEST_ASSERT(borgo.locked, "Robot was not re-locked when swiped with ID")

/// Tests unarmed clicking a cyborg doesn't cause damage
/datum/unit_test/silicon_punch

/datum/unit_test/silicon_punch/Run()
	var/mob/living/carbon/human/consistent/attacker = EASY_ALLOCATE()
	var/mob/living/silicon/robot/borgo = EASY_ALLOCATE()
	borgo.forceMove(locate(attacker.x + 1, attacker.y, attacker.z))
	attacker.set_combat_mode(TRUE)
	click_wrapper(attacker, borgo)
	TEST_ASSERT_EQUAL(borgo.get_brute_loss(), 0, "Cyborg took damage from an unarmed punched - \
		their unarmed damage threshold should be too high for this to happen.")

/// A projected pAI can be carried without moving its card or bypassing the leash.
/datum/unit_test/pai_hologram_pickup/Run()
	var/mob/living/carbon/human/consistent/carrier = EASY_ALLOCATE()
	var/mob/living/carbon/human/consistent/bystander = EASY_ALLOCATE()
	var/mob/living/silicon/pai/pai = EASY_ALLOCATE()
	var/obj/item/pai_card/card = pai.card

	for(var/chassis in pai.possible_chassis)
		TEST_ASSERT(icon_exists(pai.held_lh, chassis) && icon_exists(pai.held_rh, chassis), "Missing in-hand sprites for [chassis].")
		if(chassis != "fox")
			TEST_ASSERT(icon_exists(pai.head_icon, chassis), "Missing head sprite for [chassis].")

	pai.set_holochassis("fox")
	SEND_SIGNAL(pai, COMSIG_MOUSEDROP_ONTO, carrier, carrier)
	TEST_ASSERT_EQUAL(pai.loc, card, "A folded pAI was picked up as a hologram.")
	pai.set_dna(carrier)
	TEST_ASSERT(pai.fold_out(), "Could not project the pAI.")
	pai.set_resting(TRUE, instant = TRUE)
	TEST_ASSERT_EQUAL(pai.icon_state, "fox_rest", "The fox did not lie down.")

	bystander.forceMove(run_loc_floor_top_right)
	SEND_SIGNAL(pai, COMSIG_MOUSEDROP_ONTO, bystander, bystander)
	TEST_ASSERT_EQUAL(pai.loc, run_loc_floor_bottom_left, "The hologram was picked up from a distance.")
	bystander.forceMove(run_loc_floor_bottom_left)
	SEND_SIGNAL(pai, COMSIG_MOUSEDROP_ONTO, carrier, bystander)
	TEST_ASSERT_EQUAL(pai.loc, run_loc_floor_bottom_left, "A bystander forced the hologram into someone else's hands.")
	SEND_SIGNAL(pai, COMSIG_MOUSEDROP_ONTO, carrier, carrier)
	var/obj/item/mob_holder/holder = carrier.get_active_held_item()
	TEST_ASSERT(istype(holder) && holder.held_mob == pai, "Dragging the fox onto the carrier did not pick it up.")
	TEST_ASSERT(!pai.resting, "The carried fox remained prone.")
	SEND_SIGNAL(pai, COMSIG_MOUSEDROP_ONTO, bystander, bystander)
	TEST_ASSERT_EQUAL(pai.loc, holder, "A second pickup stole an already held pAI.")
	TEST_ASSERT_EQUAL(holder.inhand_icon_state, "fox", "The shoulder sprite replaced the in-hand fox.")
	TEST_ASSERT_EQUAL(holder.get_worn_icon_state(ITEM_SLOT_HEAD), "pai-fox", "The fox did not use the shoulder pose.")
	TEST_ASSERT(icon_exists(holder.worn_icon, "pai-fox"), "Missing shoulder sprite for the fox.")
	TEST_ASSERT_EQUAL(holder.worn_y_offset, 0, "The fox was lifted above the shoulders.")
	TEST_ASSERT(holder.equip_to_best_slot(carrier), "Could not wear the pAI.")
	TEST_ASSERT(!carrier.is_holding_items(), "The worn pAI still occupied a hand.")
	TEST_ASSERT_EQUAL(carrier.head, holder, "The pAI was not on the carrier's head.")
	pai.fold_in()
	TEST_ASSERT_NULL(carrier.head, "Folding the pAI left the head slot occupied.")
	TEST_ASSERT_EQUAL(pai.loc, card, "The worn pAI did not return to its card.")

	pai.holochassis_ready = TRUE
	TEST_ASSERT(pai.fold_out(), "Could not project the pAI again.")
	pai.leash.set_distance(HOLOFORM_MIN_RANGE)
	SEND_SIGNAL(pai, COMSIG_MOUSEDROP_ONTO, carrier, carrier)
	TEST_ASSERT(ispickedupmob(pai.loc) && carrier.get_active_held_item() == pai.loc, "Could not pick up the pAI again.")
	carrier.forceMove(run_loc_floor_top_right)
	TEST_ASSERT_EQUAL(card.loc, run_loc_floor_bottom_left, "Moving the carrier displaced the card.")
	TEST_ASSERT_EQUAL(pai.loc, card, "The carrier walked out of range with the hologram.")
	TEST_ASSERT(!carrier.is_holding_items(), "The out-of-range pAI left a holder in the carrier's hands.")
