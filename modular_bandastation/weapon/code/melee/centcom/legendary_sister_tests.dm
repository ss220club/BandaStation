// The fork's role defines are loaded after the base unit-test includes.
#define SISTER_TEST_OFFICER_ROLE "centcom_role_officer"

/datum/unit_test/legendary_sword_sister_registry/Run()
	var/obj/item/dualsaber/legendary_saber/sister/sword = EASY_ALLOCATE()
	var/list/bond_by_icon = list("sister_dome" = 0, "sister_sting" = 50, "sister_dawn" = 100, "sister_petals" = 100)
	TEST_ASSERT_EQUAL(sword.reach, 5, "Light Sister lost its ordinary dash reach.")
	TEST_ASSERT_EQUAL(sword.get_legendary_bond(22.5 SECONDS - 1), 49, "Sting unlocked early.")
	TEST_ASSERT_EQUAL(sword.get_legendary_bond(22.5 SECONDS), 50, "Sting did not unlock halfway through meditation.")
	TEST_ASSERT_EQUAL(sword.get_legendary_bond(45 SECONDS), 100, "Light Sister did not reach full bond in one meditation.")
	TEST_ASSERT_EQUAL(sword.attack_spin_chance, 0, "Light Sister should not spin its wielder on melee attacks.")
	TEST_ASSERT_EQUAL(length(sword.actions), length(bond_by_icon), "Light Sister granted the wrong number of actions.")
	for(var/datum/action/cooldown/legendary_sword/ability in sword.actions)
		var/state = ability.button_icon_state
		TEST_ASSERT(state in bond_by_icon, "Unexpected or duplicate Light Sister action: [state].")
		TEST_ASSERT_EQUAL(ability.required_bond, bond_by_icon[state], "Wrong bond requirement for [state].")
		TEST_ASSERT(state in icon_states(ability.button_icon), "Missing Light Sister icon for [state].")
		bond_by_icon -= state
	TEST_ASSERT_EQUAL(length(bond_by_icon), 0, "Light Sister did not grant every registered ability.")

/datum/unit_test/legendary_sword_malice_meditation/sister/Run()
	var/turf/start = run_loc_floor_bottom_left
	var/mob/living/carbon/human/wielder = allocate(/mob/living/carbon/human, start)
	var/obj/item/dualsaber/legendary_saber/sister/sword = allocate(/obj/item/dualsaber/legendary_saber/sister, get_step(start, EAST))
	wielder.mind_initialize()
	wielder.mind.centcom_role = SISTER_TEST_OFFICER_ROLE
	RegisterSignal(wielder, COMSIG_MOB_SAY, TYPE_PROC_REF(/datum/unit_test/legendary_sword_malice_meditation, record_whisper))

	wielder.ClickOn(sword, "left=1;alt=1")
	var/deadline = world.time + 5 SECONDS
	UNTIL(length(whispered_lines) || world.time >= deadline)
	TEST_ASSERT_EQUAL(length(whispered_lines), 1, "Starting meditation did not produce the first Light Sister verse.")
	TEST_ASSERT_EQUAL(whispered_lines[1], "Встаньте рядом, братья и сёстры. Кто ещё может держать клинок — плечом к плечу со мной. Кто больше не может — за мою спину.", "The first Light Sister verse changed.")
	wielder.forceMove(get_step(start, NORTH))
	deadline = world.time + 5 SECONDS
	UNTIL(!sword.meditating || world.time >= deadline)
	TEST_ASSERT(!sword.meditating, "Moving did not interrupt the prayer.")

	// Advance only the time already earned, then cross the ten-second threshold in a real session.
	wielder.forceMove(start)
	sword.bond_meditation_time = 8 SECONDS
	UNTIL(world.time > wielder.next_click)
	var/resumed_at = world.time
	wielder.ClickOn(sword, "left=1;alt=1")
	deadline = world.time + 5 SECONDS
	UNTIL(length(whispered_lines) >= 2 || world.time >= deadline)
	TEST_ASSERT_EQUAL(length(whispered_lines), 2, "Resuming did not produce exactly one further verse.")
	TEST_ASSERT(world.time >= resumed_at + 2 SECONDS, "The second verse was spoken before ten seconds of meditation.")
	TEST_ASSERT_EQUAL(whispered_lines[2], "Светлая Сестра, дай мне верную руку и тихое сердце. Пусть в самый тёмный час твой свет укажет дорогу тому, кто всё ещё ищет наш круг.", "The second Light Sister verse changed.")

	wielder.apply_damage(1, BRUTE, BODY_ZONE_CHEST, wound_bonus = CANT_WOUND)
	deadline = world.time + 5 SECONDS
	UNTIL(!sword.meditating || world.time >= deadline)
	TEST_ASSERT(!sword.meditating, "Damage did not interrupt meditation after the second verse.")
	sword.bond_meditation_time = 45 SECONDS - world.tick_lag
	sword.meditate(wielder)
	TEST_ASSERT_EQUAL(sword.get_legendary_bond(), 100, "The resumed meditation did not reach full bond.")
	TEST_ASSERT_EQUAL(length(whispered_lines), 2, "Finishing meditation repeated a verse or added another prayer.")

/datum/unit_test/legendary_sword_sister
	var/mob/living/carbon/human/consistent/malice_audio_listener/listener

/datum/unit_test/legendary_sword_sister/Destroy()
	listener?.clear_important_client_contents()
	listener = null
	return ..()

/// Register a real nearby listener for the spatial sound dispatcher.
/datum/unit_test/legendary_sword_sister/proc/listen_from(turf/where, sound_to_record, second_sound)
	listener = allocate(/mob/living/carbon/human/consistent/malice_audio_listener, where)
	listener.impact_sound = sound_to_record
	listener.ordinary_hit_sound = second_sound
	listener.enable_client_mobs_in_contents()
	return listener

/datum/unit_test/legendary_sword_sister/Run()
	var/turf/center = get_step(get_ranged_target_turf(run_loc_floor_bottom_left, NORTH, 2), EAST)
	var/turf/edge = get_ranged_target_turf(center, EAST, 2)
	var/turf/outside = get_step(edge, EAST)
	var/turf/other_edge = get_step(edge, NORTH)
	var/mob/living/carbon/human/consistent/wielder = listen_from(center, 'modular_bandastation/weapon/sound/melee/sister_dome_open.ogg', 'modular_bandastation/weapon/sound/melee/sister_dome_break.ogg')
	var/mob/living/carbon/human/consistent/patient = allocate(/mob/living/carbon/human/consistent, edge)
	var/mob/living/carbon/human/consistent/attacker = allocate(/mob/living/carbon/human/consistent, get_step(outside, NORTH))
	var/obj/item/dualsaber/legendary_saber/sister/sword = EASY_ALLOCATE()
	wielder.mind_initialize()
	wielder.mind.centcom_role = SISTER_TEST_OFFICER_ROLE
	TEST_ASSERT(wielder.put_in_active_hand(sword), "Could not equip Light Sister.")
	sword.attack_self(wielder)
	var/datum/action/cooldown/legendary_sword/sister_dome/ability = locate() in sword.actions
	var/expected_loss = 10
	wielder.adjust_stamina_loss(expected_loss)
	TEST_ASSERT(ability?.Trigger(wielder), "Could not raise the dome at zero bond.")
	TEST_ASSERT_EQUAL(length(listener.impact_origins), 1, "Raising the dome did not play its opening sound once.")
	TEST_ASSERT_EQUAL(listener.impact_origins[1], center, "The dome opening was heard from the wrong tile.")
	var/obj/effect/sister_light_dome/dome = ability.active_dome
	TEST_ASSERT_EQUAL(dome?.loc, center, "The dome was not centered on its wielder.")
	TEST_ASSERT(HAS_TRAIT(wielder, TRAIT_IMMOBILIZED), "The wielder could walk while holding the dome.")
	var/obj/structure/sister_dome_barrier/barrier = locate() in other_edge
	TEST_ASSERT_NOTNULL(barrier, "The dome left a hole in its eastern perimeter.")
	TEST_ASSERT(!attacker.Move(other_edge, WEST), "An outsider walked through the perimeter.")
	var/turf/inside = get_step(edge, WEST)
	TEST_ASSERT(!do_teleport(attacker, inside, no_effects = TRUE), "An outsider teleported through the dome.")
	TEST_ASSERT(patient.Move(outside, EAST), "Someone inside the dome could not leave.")
	TEST_ASSERT(patient.Move(edge, WEST), "Someone admitted when the dome was raised could not return.")
	TEST_ASSERT(attacker.Move(outside, SOUTH), "The dome blocked movement entirely outside its perimeter.")
	TEST_ASSERT_EQUAL(wielder.get_stamina_loss(), expected_loss, "Raising the dome or blocking passage spent the wielder's stamina.")

	var/obj/item/storage/toolbox/weapon = EASY_ALLOCATE()
	weapon.force = 24
	TEST_ASSERT(attacker.put_in_active_hand(weapon), "Could not equip the melee attacker.")
	attacker.set_combat_mode(TRUE)
	weapon.melee_attack_chain(attacker, patient)
	TEST_ASSERT_EQUAL(patient.get_brute_loss(), 0, "The attacker hit a protected occupant across the perimeter.")
	expected_loss += 2
	TEST_ASSERT_EQUAL(round(wielder.get_stamina_loss(), DAMAGE_PRECISION), expected_loss, "A 24 damage melee blow did not cost two wielder stamina.")
	TEST_ASSERT_EQUAL(patient.get_stamina_loss(), 0, "The dome charged a protected occupant for the wielder's block.")

	var/obj/projectile/bullet/c9mm/shot = allocate(/obj/projectile/bullet/c9mm, outside)
	shot.firer = attacker
	shot.damage = 48
	shot.aim_projectile(wielder, attacker)
	expected_loss += 4
	shot.fire(get_angle(outside, center))
	if(!QDELETED(shot))
		shot.process_movement(2 * ICON_SIZE_X)
	TEST_ASSERT(QDELETED(shot) || shot.deletion_queued, "An incoming projectile crossed the dome.")
	TEST_ASSERT_EQUAL(patient.get_brute_loss(), 0, "An incoming shot hit an occupant on the perimeter.")
	TEST_ASSERT_EQUAL(round(wielder.get_stamina_loss(), DAMAGE_PRECISION), expected_loss, "A 48 damage projectile did not cost four stamina exactly once.")

	// Point-blank fire resolves the hit before moving onto the target's tile.
	var/obj/projectile/bullet/c9mm/point_blank = allocate(/obj/projectile/bullet/c9mm, outside)
	point_blank.firer = attacker
	point_blank.damage = 72
	point_blank.aim_projectile(patient, attacker)
	expected_loss += 6
	point_blank.fire(get_angle(attacker, patient), patient)
	TEST_ASSERT_EQUAL(patient.get_brute_loss(), 0, "Point-blank fire bypassed the dome.")
	TEST_ASSERT_EQUAL(round(wielder.get_stamina_loss(), DAMAGE_PRECISION), expected_loss, "A 72 damage point-blank shot did not cost six stamina exactly once.")

	TEST_ASSERT(attacker.Move(get_step(outside, NORTH), NORTH), "Could not place the attacker outside the dome's second segment.")
	TEST_ASSERT(patient.Move(get_step(other_edge, WEST), NORTHWEST), "An occupant could not move within the dome.")
	var/obj/projectile/beam/laser/return_shot = allocate(/obj/projectile/beam/laser, get_turf(patient))
	return_shot.firer = patient
	return_shot.wound_bonus = CANT_WOUND // The attacker must remain able to walk after this hit.
	return_shot.aim_projectile(attacker, patient)
	return_shot.fire(get_angle(patient, attacker))
	for(var/step_number in 1 to 3)
		if(QDELETED(return_shot) || return_shot.deletion_queued)
			break
		return_shot.process_movement(ICON_SIZE_X)
	var/turf/shot_tile = get_turf(return_shot)
	TEST_ASSERT(attacker.get_fire_loss() > 0, "An occupant's shot could not pass outward. Shot at ([shot_tile?.x], [shot_tile?.y]), target at ([attacker.x], [attacker.y]).")
	TEST_ASSERT_EQUAL(round(wielder.get_stamina_loss(), DAMAGE_PRECISION), expected_loss, "Outgoing fire spent the wielder's stamina.")

	wielder.adjust_stamina_loss(-5)
	var/exhaustion = wielder.maxHealth - wielder.crit_threshold
	barrier.take_damage(960, BRUTE, MELEE)
	TEST_ASSERT_EQUAL(round(wielder.get_stamina_loss(), DAMAGE_PRECISION), 97, "Hits to different segments did not draw on the same stamina pool after recovery.")
	TEST_ASSERT(!QDELETED(dome), "The dome broke with stamina remaining.")
	var/obj/projectile/beam/pulse/heavy/breaking_shot = allocate(/obj/projectile/beam/pulse/heavy, get_turf(attacker))
	breaking_shot.firer = attacker
	breaking_shot.damage = 36
	breaking_shot.aim_projectile(barrier, attacker)
	breaking_shot.fire(get_angle(attacker, barrier), barrier)
	TEST_ASSERT(QDELETED(breaking_shot), "The piercing shot that broke the dome continued into the protected area.")
	TEST_ASSERT(wielder.get_stamina_loss() >= exhaustion, "The breaking shot did not exhaust the wielder.")
	TEST_ASSERT(QDELETED(dome) && QDELETED(barrier), "The dome survived the wielder's exhaustion.")
	TEST_ASSERT_EQUAL(listener.ordinary_impacts, 1, "Shattering the dome did not play its breaking sound once.")
	TEST_ASSERT(!HAS_TRAIT_FROM(wielder, TRAIT_IMMOBILIZED, REF(dome)), "The broken dome left its immobilization on the wielder.")
	wielder.set_stamina_loss(0)
	wielder.get_up(instant = TRUE)
	TEST_ASSERT(wielder.put_in_active_hand(sword), "Could not pick up the sword dropped by stamina exhaustion.")
	sword.attack_self(wielder)
	TEST_ASSERT(!ability.Trigger(wielder), "The wielder could immediately replace a broken dome.")
	TEST_ASSERT(attacker.Move(other_edge, WEST), "The broken dome still blocked movement.")
	TEST_ASSERT(do_teleport(attacker, inside, no_effects = TRUE), "The broken dome still blocked teleportation.")

	ability.ResetCooldown()
	TEST_ASSERT(ability.Trigger(wielder), "Could not raise the dome again after it broke.")
	dome = ability.active_dome
	// Isolate stamina depletion from the knockdown that ordinary stamcrit would cause.
	ADD_TRAIT(wielder, TRAIT_STUNIMMUNE, TRAIT_SOURCE_UNIT_TESTS)
	wielder.adjust_stamina_loss(exhaustion)
	TEST_ASSERT(QDELETED(dome), "External stamina depletion left the dome up.")
	TEST_ASSERT_EQUAL(listener.ordinary_impacts, 2, "External exhaustion did not shatter the dome exactly once.")
	ability.ResetCooldown()
	TEST_ASSERT(!ability.Trigger(wielder), "An exhausted wielder could raise a new dome.")
	TEST_ASSERT_EQUAL(length(listener.impact_origins), 2, "The rejected activation played an opening sound.")
	REMOVE_TRAIT(wielder, TRAIT_STUNIMMUNE, TRAIT_SOURCE_UNIT_TESTS)
	wielder.set_stamina_loss(0)
	TEST_ASSERT(ability.Trigger(wielder), "Stamina recovery did not let the wielder channel again.")
	dome = ability.active_dome
	TEST_ASSERT(ability.Trigger(wielder) && QDELETED(dome), "The wielder could not lower an active dome.")
	ability.ResetCooldown()
	TEST_ASSERT(ability.Trigger(wielder), "Could not raise the dome again after lowering it.")
	dome = ability.active_dome
	wielder.dropItemToGround(sword)
	TEST_ASSERT(QDELETED(dome), "Disarming the wielder left the dome active.")
	TEST_ASSERT_EQUAL(listener.ordinary_impacts, 2, "Lowering a dome played the shatter sound.")

/datum/unit_test/legendary_sword_sister/dome_capacity/Run()
	var/turf/center = run_loc_floor_bottom_left
	var/turf/edge = get_ranged_target_turf(center, EAST, 2)
	var/mob/living/carbon/human/consistent/wielder = allocate(/mob/living/carbon/human/consistent, center)
	wielder.mind_initialize()
	wielder.mind.centcom_role = SISTER_TEST_OFFICER_ROLE
	var/obj/item/dualsaber/legendary_saber/sister/sword = EASY_ALLOCATE()
	TEST_ASSERT(wielder.put_in_active_hand(sword), "Could not equip Light Sister for the dome capacity test.")
	sword.attack_self(wielder)
	var/datum/action/cooldown/legendary_sword/sister_dome/ability = locate() in sword.actions
	// Keep the sword wielded between trials. The base test exercises the actual fall and disarm.
	ADD_TRAIT(wielder, TRAIT_STUNIMMUNE, TRAIT_SOURCE_UNIT_TESTS)
	var/list/cases = list(
		list("starting_loss" = 0, "unit_hits" = 1199, "finisher" = 1),
		list("starting_loss" = 0, "unit_hits" = 0, "finisher" = 1200),
		list("starting_loss" = 50, "unit_hits" = 599, "finisher" = 1),
	)
	for(var/list/trial as anything in cases)
		var/starting_loss = trial["starting_loss"]
		var/hits_before_finisher = trial["unit_hits"]
		var/final_damage = trial["finisher"]
		wielder.set_stamina_loss(starting_loss)
		ability.ResetCooldown()
		TEST_ASSERT(ability.Trigger(wielder), "Could not raise the dome with [starting_loss] stamina loss.")
		var/obj/effect/sister_light_dome/dome = ability.active_dome
		var/obj/structure/sister_dome_barrier/barrier = locate() in edge
		TEST_ASSERT_NOTNULL(barrier, "The dome's eastern barrier is missing.")
		for(var/hit in 1 to hits_before_finisher)
			barrier.take_damage(1, BRUTE, MELEE, sound_effect = FALSE)
		TEST_ASSERT(!QDELETED(dome), "The dome broke early after [hits_before_finisher] unit hits with [starting_loss] initial stamina loss.")
		barrier.take_damage(final_damage, BRUTE, MELEE, sound_effect = FALSE)
		TEST_ASSERT(QDELETED(dome), "The dome survived [hits_before_finisher + final_damage] total damage with [starting_loss] initial stamina loss.")
		TEST_ASSERT(wielder.get_stamina_loss() >= 100, "Reaching dome capacity did not exhaust the wielder.")
	REMOVE_TRAIT(wielder, TRAIT_STUNIMMUNE, TRAIT_SOURCE_UNIT_TESTS)

/datum/unit_test/legendary_sword_sister/dawn
	/// The same list that animate_attack() reads after all attack-animation handlers have run.
	var/list/swing_images

/datum/unit_test/legendary_sword_sister/dawn/Run()
	var/turf/center = get_step(run_loc_floor_bottom_left, EAST)
	var/mob/living/carbon/human/consistent/wielder = listen_from(center, 'modular_bandastation/weapon/sound/melee/sister_dawn.ogg', 'modular_bandastation/weapon/sound/melee/sister_dawn_hit.ogg')
	var/mob/living/carbon/human/consistent/patient = allocate(/mob/living/carbon/human/consistent, run_loc_floor_bottom_left)
	var/obj/item/dualsaber/legendary_saber/sister/sword = EASY_ALLOCATE()
	wielder.mind_initialize()
	wielder.mind.centcom_role = SISTER_TEST_OFFICER_ROLE
	TEST_ASSERT(wielder.put_in_active_hand(sword), "Could not equip Light Sister for Dawn.")
	sword.attack_self(wielder)
	var/datum/action/cooldown/legendary_sword/sister_dawn/dawn = locate() in sword.actions
	TEST_ASSERT_NOTNULL(dawn, "Light Sister did not grant Dawn.")
	var/full_bond = 45 SECONDS
	sword.bond_meditation_time = full_bond - 1
	TEST_ASSERT(!dawn.Trigger(wielder), "Dawn activated below 100% bond.")
	sword.bond_meditation_time = full_bond
	wielder.set_combat_mode(TRUE)
	sword.wound_bonus = CANT_WOUND
	RegisterSignal(sword, COMSIG_ITEM_ATTACK_ANIMATION, PROC_REF(record_swing_images))
	check_dawn_strike(wielder, sword, patient, 35, 0.7 SECONDS)

	var/other_filter_name = "dawn_test_existing_outline"
	wielder.add_filter(other_filter_name, 1, outline_filter(size = 1, color = COLOR_RED))
	TEST_ASSERT_NULL(get_blade_aura_state(wielder.overlays_standing[HANDS_LAYER]), "The held blade glowed before Dawn.")
	TEST_ASSERT(dawn.Trigger(wielder), "Dawn did not activate with a full bond.")
	TEST_ASSERT_EQUAL(length(listener.impact_origins), 1, "Dawn did not play its activation sound exactly once.")
	TEST_ASSERT_EQUAL(listener.impact_origins[1], center, "The Dawn sound was heard from the wrong tile.")
	TEST_ASSERT_EQUAL(get_blade_aura_state(wielder.overlays_standing[HANDS_LAYER]), "blade_left", "Dawn did not light the left-hand blade.")
	var/obj/item/clothing/gloves/combat/normandy/gauntlets = EASY_ALLOCATE()
	TEST_ASSERT(wielder.equip_to_slot_if_possible(gauntlets, ITEM_SLOT_GLOVES), "Could not equip the Normandy gauntlets during Dawn.")
	TEST_ASSERT_EQUAL(get_blade_aura_state(wielder.overlays_standing[HANDS_LAYER]), "gauntlet_left", "The blade aura did not follow the left gauntlet grip.")
	var/datum/status_effect/sister_dawn/effect = wielder.has_status_effect(/datum/status_effect/sister_dawn)
	TEST_ASSERT_NOTNULL(effect, "The wielder did not receive the Dawn status.")
	TEST_ASSERT_EQUAL(effect.duration, 8 SECONDS, "Dawn started with the wrong duration.")
	TEST_ASSERT_EQUAL(dawn.next_use_time, world.time + 90 SECONDS, "The recovery did not start on activation.")
	var/obj/effect/dummy/lighting_obj/moblight/sister_dawn/aura = effect.aura
	TEST_ASSERT(aura && aura.loc == wielder && (aura in wielder.vis_contents) && aura.light_range > 0, "The wielder has no visible Dawn light.")
	var/outline_name = aura.outline_filter_name
	TEST_ASSERT_NOTNULL(wielder.get_filter(outline_name), "The wielder did not receive the Dawn outline.")
	TEST_ASSERT(!dawn.Trigger(wielder), "Dawn could be stacked before recovery.")
	TEST_ASSERT_EQUAL(length(listener.impact_origins), 1, "A rejected Dawn replayed its activation sound.")
	check_dawn_strike(wielder, sword, patient, 49, 0.5 SECONDS, expected_swing_aura = "swing")
	var/turf/new_turf = get_step(center, NORTH)
	TEST_ASSERT(wielder.Move(new_turf, NORTH), "The Dawn wielder could not walk.")
	TEST_ASSERT(get_turf(aura) == new_turf && wielder.get_filter(outline_name), "The light and outline did not follow the moving wielder.")

	effect.process(7)
	TEST_ASSERT(!QDELETED(effect) && !QDELETED(aura), "Dawn expired before the eighth second.")
	effect.process(1)
	TEST_ASSERT_NULL(wielder.has_status_effect(/datum/status_effect/sister_dawn), "Dawn remained active after eight seconds.")
	TEST_ASSERT(QDELETED(aura) && !(aura in wielder.vis_contents), "The Dawn light remained after expiry.")
	TEST_ASSERT(!wielder.get_filter(outline_name) && wielder.get_filter(other_filter_name), "Expiry did not remove exactly the Dawn outline.")
	TEST_ASSERT_NULL(get_blade_aura_state(wielder.overlays_standing[HANDS_LAYER]), "The blade still glowed when Dawn expired.")
	check_dawn_strike(wielder, sword, patient, 35, 0.7 SECONDS)
	TEST_ASSERT(!dawn.Trigger(wielder), "Expiry skipped the remaining Dawn cooldown.")

	dawn.ResetCooldown()
	TEST_ASSERT(wielder.dropItemToGround(sword) && wielder.swap_hand(2) && wielder.put_in_active_hand(sword), "Could not switch Light Sister to the right hand.")
	sword.attack_self(wielder)
	TEST_ASSERT(dawn.Trigger(wielder), "Dawn could not activate again after recovery.")
	TEST_ASSERT_EQUAL(get_blade_aura_state(wielder.overlays_standing[HANDS_LAYER]), "gauntlet_right", "The blade aura did not match the right gauntlet grip.")
	TEST_ASSERT(wielder.dropItemToGround(gauntlets), "Could not remove the Normandy gauntlets during Dawn.")
	TEST_ASSERT_EQUAL(get_blade_aura_state(wielder.overlays_standing[HANDS_LAYER]), "blade_right", "The blade aura did not follow the bare right-hand grip.")
	effect = wielder.has_status_effect(/datum/status_effect/sister_dawn)
	TEST_ASSERT_NOTNULL(effect?.aura, "Recasting Dawn did not restore its light.")
	aura = effect.aura
	outline_name = aura.outline_filter_name
	TEST_ASSERT_NOTNULL(wielder.get_filter(outline_name), "Recasting Dawn did not restore its outline.")
	wielder.dropItemToGround(sword)
	TEST_ASSERT_NULL(wielder.has_status_effect(/datum/status_effect/sister_dawn), "Disarming the wielder left Dawn active.")
	TEST_ASSERT(QDELETED(aura) && !(aura in wielder.vis_contents), "Disarming the wielder left the Dawn light visible.")
	TEST_ASSERT(!wielder.get_filter(outline_name) && wielder.get_filter(other_filter_name), "Disarming did not remove exactly the Dawn outline.")
	TEST_ASSERT(wielder.put_in_active_hand(sword), "Could not pick Light Sister up after disarming Dawn.")
	sword.attack_self(wielder)
	TEST_ASSERT_NULL(get_blade_aura_state(wielder.overlays_standing[HANDS_LAYER]), "The blade aura returned after disarming and re-wielding.")
	check_dawn_strike(wielder, sword, patient, 35, 0.7 SECONDS)

	var/obj/item/dualsaber/standard_saber = EASY_ALLOCATE()
	TEST_ASSERT(wielder.dropItemToGround(sword) && wielder.put_in_active_hand(standard_saber), "Could not equip the standard dualsaber.")
	standard_saber.attack_self(wielder)
	TEST_ASSERT_EQUAL(standard_saber.attack_spin_chance, 50, "Standard dualsabers lost their usual spin chance.")
	standard_saber.attack_spin_chance = 100
	var/facing_before_spin = wielder.dir
	standard_saber.melee_attack_chain(wielder, patient)
	TEST_ASSERT(wielder.dir != facing_before_spin, "A guaranteed melee spin did not turn the standard dualsaber wielder.")

/datum/unit_test/legendary_sword_sister/dawn/proc/record_swing_images(datum/source, atom/movable/attacker, atom/target, animation_type, list/image_override)
	SIGNAL_HANDLER
	swing_images = image_override

/// Inspect the actual equipped hand cache or swing images, without forcing a redraw.
/datum/unit_test/legendary_sword_sister/dawn/proc/get_blade_aura_state(list/blades)
	for(var/image/blade as anything in blades)
		for(var/mutable_appearance/child as anything in blade.overlays)
			if(child.icon == 'modular_bandastation/weapon/icons/melee/sister_dawn_blade.dmi')
				return child.icon_state
	return null

/datum/unit_test/legendary_sword_sister/dawn/proc/check_dawn_strike(mob/living/carbon/human/wielder, obj/item/dualsaber/legendary_saber/sister/sword, mob/living/carbon/human/victim, expected_damage, expected_delay, expected_swing_aura = null)
	victim.fully_heal(HEAL_DAMAGE)
	swing_images = null
	wielder.face_atom(victim)
	var/facing_target = wielder.dir
	var/dawn_hits_before = listener.ordinary_impacts
	sword.melee_attack_chain(wielder, victim)
	TEST_ASSERT_EQUAL(listener.ordinary_impacts - dawn_hits_before, expected_swing_aura ? 1 : 0, "The Dawn strike sound did not match the blade aura.")
	TEST_ASSERT_EQUAL(wielder.dir, facing_target, "Light Sister turned its wielder away from the target during a melee strike.")
	TEST_ASSERT_NOTNULL(swing_images, "The strike did not animate the sword.")
	TEST_ASSERT_EQUAL(get_blade_aura_state(swing_images), expected_swing_aura, "The swing showed the wrong blade aura.")
	TEST_ASSERT_EQUAL(victim.get_total_damage(), expected_damage, "An ordinary Light Sister strike dealt the wrong damage.")
	TEST_ASSERT_EQUAL(wielder.next_move - world.time, expected_delay, "An ordinary Light Sister strike applied the wrong click delay.")


/datum/unit_test/legendary_sword_sister/sting
	var/datum/turf_reservation/throw_lane

/datum/unit_test/legendary_sword_sister/sting/Destroy()
	// Release the test mobs before returning their tiles to the reservation pool.
	if(listener)
		listener.clear_important_client_contents()
		listener = null
	QDEL_LIST(allocated)
	QDEL_NULL(throw_lane)
	return ..()

/datum/unit_test/legendary_sword_sister/sting/Run()
	// The shared test room is only five tiles wide.
	throw_lane = SSmapping.request_turf_block_reservation(9, 2, 1, turf_type_override = /turf/open/indestructible)
	TEST_ASSERT_NOTNULL(throw_lane, "Could not reserve the eight-tile throw lane.")
	var/turf/origin = throw_lane.bottom_left_turfs[1]
	var/turf/seven_tiles = get_ranged_target_turf(origin, EAST, 7)
	var/turf/eight_tiles = get_step(seven_tiles, EAST)
	var/mob/living/carbon/human/consistent/wielder = allocate(/mob/living/carbon/human/consistent, origin)
	var/mob/living/carbon/human/consistent/defender = allocate(/mob/living/carbon/human/consistent, seven_tiles)
	var/obj/item/dualsaber/legendary_saber/sister/sword = allocate(/obj/item/dualsaber/legendary_saber/sister, origin)
	var/obj/item/shield/riot/shield = allocate(/obj/item/shield/riot, seven_tiles)
	var/obj/item/dualsaber/legendary_saber/other_saber = allocate(/obj/item/dualsaber/legendary_saber, seven_tiles)
	listen_from(get_step(get_ranged_target_turf(origin, EAST, 3), NORTH), 'modular_bandastation/weapon/sound/melee/sister_sting_hit.ogg', 'modular_bandastation/weapon/sound/melee/sister_sting_throw.ogg')
	for(var/mob/living/carbon/human/participant as anything in list(wielder, defender))
		participant.mind_initialize()
		participant.mind.centcom_role = SISTER_TEST_OFFICER_ROLE
	TEST_ASSERT(wielder.put_in_active_hand(sword), "The thrower could not hold Light Sister.")
	sword.attack_self(wielder)
	sword.bond_meditation_time = 22.5 SECONDS
	var/datum/action/cooldown/legendary_sword/sister_sting/sting = locate() in sword.actions
	TEST_ASSERT_NOTNULL(sting, "Light Sister did not grant Silver Sting.")
	sting.set_key("F9")
	TEST_ASSERT(!sting.Trigger(wielder, target = eight_tiles), "Silver Sting targeted an eighth tile.")
	TEST_ASSERT(wielder.is_holding(sword) && sting.IsAvailable(), "An out-of-range cast took the item or started recovery.")

	// Human defense reduces block chance according to incoming force. Make both real reactions deterministic.
	shield.block_chance = 150
	other_saber.block_chance = 150
	for(var/obj/item/defense as anything in list(shield, other_saber))
		TEST_ASSERT(defender.put_in_active_hand(defense), "Could not equip [defense] for the parry.")
		if(defense == other_saber)
			other_saber.attack_self(defender)
			TEST_ASSERT(HAS_TRAIT(other_saber, TRAIT_WIELDED), "The defender did not ignite the other saber.")
		var/sounds_before_throw = listener.ordinary_impacts
		TEST_ASSERT(sting.Trigger(wielder, target = defender), "The throw at [defense] did not start.")
		TEST_ASSERT_EQUAL(listener.ordinary_impacts, sounds_before_throw + 1, "The throw did not play exactly one launch sound.")
		var/deadline = world.time + 3 SECONDS
		UNTIL(!sword.throwing || world.time >= deadline)
		TEST_ASSERT(!sword.throwing && isturf(sword.loc) && get_dist(sword, defender) <= 1, "The parried sword did not stop on the floor by [defense].")
		TEST_ASSERT(!sword.get_embed()?.owner && !defender.has_embedded_objects(), "A block by [defense] left an embedded item.")
		TEST_ASSERT(!(locate(/datum/action/cooldown/sister_sting_recall) in wielder.actions), "A parried Sting granted recall.")
		TEST_ASSERT(!defender.has_movespeed_modifier(/datum/movespeed_modifier/sister_sting), "A block by [defense] slowed the defender.")
		TEST_ASSERT_EQUAL(defender.get_brute_loss(), 0, "A block by [defense] hurt the defender.")
		TEST_ASSERT_EQUAL(defender.get_bleed_rate(), 0, "A block by [defense] caused bleeding.")
		TEST_ASSERT_EQUAL(length(listener.impact_origins), 0, "A block by [defense] played the flesh-impact sound.")
		if(defense == shield)
			TEST_ASSERT(shield.get_integrity() < shield.max_integrity, "The standard thrown-weapon shield reaction did not run.")
		wielder.forceMove(get_turf(sword))
		TEST_ASSERT(wielder.put_in_active_hand(sword), "The caster could not recover the parried sword.")
		sword.attack_self(wielder)
		TEST_ASSERT(!sting.IsAvailable(), "Recovering the parried sword reset its cooldown.")
		sting.ResetCooldown()
		wielder.forceMove(origin)
		if(defense == other_saber)
			other_saber.attack_self(defender)
		else
			TEST_ASSERT(defender.dropItemToGround(defense), "Could not switch the defender's blocking item.")

	// The unlit legendary saber stays in hand for a negative control.
	TEST_ASSERT(!HAS_TRAIT(other_saber, TRAIT_WIELDED), "The defending saber did not deactivate.")
	// Isolate the embedded blade's bleeding from chance wounds on impact.
	sword.wound_bonus = CANT_WOUND
	TEST_ASSERT(sting.Trigger(wielder, target = defender), "The seventh-tile strike did not start.")
	var/deadline = world.time + 3 SECONDS
	UNTIL(!sword.throwing || world.time >= deadline)
	var/datum/embedding/sister_sting/embedded = sword.get_embed()
	TEST_ASSERT(embedded?.owner == defender && sword.loc == defender && (sword in embedded.owner_limb?.embedded_objects), "The real sword did not embed through the unlit saber's defense.")
	var/datum/action/cooldown/sister_sting_recall/recall = locate() in wielder.actions
	TEST_ASSERT_NOTNULL(recall, "Impaling the target did not grant the thrower recall.")
	TEST_ASSERT(!(recall in defender.actions) && !recall.Trigger(defender), "The impaled target could activate the thrower's recall.")
	TEST_ASSERT(istype(defender.alerts[ALERT_EMBEDDED_OBJECT], /atom/movable/screen/alert/embeddedobject/sister_sting), "The victim received the ordinary shrapnel alert for a sword.")
	TEST_ASSERT(embedded.blade_visual in defender.vis_contents, "The impaled target did not display the through-blade.")
	TEST_ASSERT_EQUAL(embedded.rip_time * sword.w_class, 4 SECONDS, "The embedded sword's base self-extraction time is wrong.")
	TEST_ASSERT(defender.get_brute_loss() > 0 && defender.has_movespeed_modifier(/datum/movespeed_modifier/sister_sting), "Impaling the defender did not injure and slow them.")
	var/obj/item/bodypart/pierced_limb = embedded.owner_limb
	var/obj/item/wirecutters/cutters = allocate(/obj/item/wirecutters, get_turf(defender))
	defender.zone_selected = pierced_limb.body_zone
	var/tool_result = SEND_SIGNAL(defender, COMSIG_ATOM_ITEM_INTERACTION, defender, cutters, list())
	TEST_ASSERT(!(tool_result & COMPONENT_NO_AFTERATTACK), "Wirecutters started plucking the sword like glass shrapnel.")
	TEST_ASSERT(defender.get_bleed_rate() > BLEED_OVERLAY_GUSH, "Impaling a healthy defender did not cause heavy bleeding.")
	TEST_ASSERT_EQUAL(pierced_limb.bleed_overlay_icon, "[pierced_limb.body_zone]_3", "The pierced limb did not show the gushing blood overlay.")
	TEST_ASSERT_EQUAL(length(listener.impact_origins), 1, "A successful impalement did not play exactly one hit sound.")
	TEST_ASSERT_EQUAL(listener.impact_origins[1], seven_tiles, "The impalement sound did not come from the defender.")
	var/brute_before = defender.get_brute_loss()
	var/blood_before = defender.blood_volume
	deadline = world.time + 4 SECONDS
	UNTIL((defender.get_brute_loss() > brute_before && defender.blood_volume < blood_before) || world.time >= deadline)
	TEST_ASSERT(defender.get_brute_loss() > brute_before && defender.blood_volume < blood_before, "An embedded Sting did not deal periodic damage and bleed its victim.")
	TEST_ASSERT(pierced_limb.cached_bleed_rate > BLEED_OVERLAY_GUSH, "Heavy bleeding disappeared while the sword was still embedded.")
	embedded.rip_out(defender)
	TEST_ASSERT(!embedded.owner && !defender.has_embedded_objects() && !defender.has_movespeed_modifier(/datum/movespeed_modifier/sister_sting), "Pulling the sword out did not clear the embed and slow.")
	TEST_ASSERT(QDELETED(recall) && !defender.has_alert(ALERT_EMBEDDED_OBJECT), "Manual extraction left the recall action or the impalement alert active.")
	TEST_ASSERT_EQUAL(defender.get_bleed_rate(), 0, "Pulling the sword out left its bleeding on the defender.")
	TEST_ASSERT_NULL(pierced_limb.bleed_overlay_icon, "The bleeding overlay remained after the sword was removed.")
	TEST_ASSERT_NULL(embedded.blade_visual, "Extracting the sword left the through-blade visible.")
	TEST_ASSERT(get_turf(sword) == get_turf(defender), "Extraction lost or recalled the real sword.")
	if(defender.is_holding(sword))
		defender.dropItemToGround(sword)
	wielder.forceMove(get_turf(sword))
	TEST_ASSERT(wielder.put_in_active_hand(sword), "The thrower could not recover the extracted sword.")
	sword.attack_self(wielder)
	sting.ResetCooldown()
	wielder.forceMove(origin)
	sword.AddElement(/datum/element/forced_gravity, ZERO_GRAVITY, TRUE)
	TEST_ASSERT(sting.Trigger(wielder, target = defender), "The dodge scenario did not launch the sword.")
	TEST_ASSERT(!sword.has_gravity(get_turf(sword)), "The space throw should retain zero gravity during flight.")
	defender.forceMove(get_step(seven_tiles, NORTH))
	deadline = world.time + 3 SECONDS
	UNTIL(!sword.throwing || world.time >= deadline)
	TEST_ASSERT_EQUAL(sword.loc, seven_tiles, "The missed sword did not land at the aimed tile.")
	TEST_ASSERT(!embedded.owner && !defender.has_movespeed_modifier(/datum/movespeed_modifier/sister_sting), "The missed Sting tracked its dodging target.")
	TEST_ASSERT(!(locate(/datum/action/cooldown/sister_sting_recall) in wielder.actions), "A missed Sting granted recall.")
	TEST_ASSERT_EQUAL(length(listener.impact_origins), 1, "The missed throw played the flesh-impact sound.")

	wielder.forceMove(seven_tiles)
	TEST_ASSERT(wielder.put_in_active_hand(sword), "The missed Sting could not be picked up.")
	sword.attack_self(wielder)
	sting.ResetCooldown()
	wielder.forceMove(origin)
	defender.forceMove(seven_tiles)
	ADD_TRAIT(defender, TRAIT_NOBLOOD, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(sting.Trigger(wielder, target = defender), "Could not relaunch the recovered sword.")
	deadline = world.time + 3 SECONDS
	UNTIL(!sword.throwing || world.time >= deadline)
	TEST_ASSERT_EQUAL(embedded.owner, defender, "The same recovered sword failed to embed a second time.")
	TEST_ASSERT_EQUAL(embedded.owner_limb.cached_bleed_rate, 0, "Sting caused bleeding in a bloodless target.")
	TEST_ASSERT_NULL(embedded.owner_limb.bleed_overlay_icon, "Sting showed blood on a bloodless target.")
	recall = locate() in wielder.actions
	TEST_ASSERT_NOTNULL(recall, "The second impalement did not grant a new recall.")
	// Listen for the two phases of recall across a blocked pull and a successful retry.
	listener.impact_sound = 'modular_bandastation/weapon/sound/melee/sister_sting_recall.ogg'
	listener.impact_origins.Cut()
	listener.ordinary_hit_sound = 'modular_bandastation/weapon/sound/melee/sister_sting_pull.ogg'
	listener.ordinary_impacts = 0
	var/throw_ready_at = sting.next_use_time
	var/turf/blocking_tile = get_ranged_target_turf(origin, EAST, 4)
	var/obj/structure/barricade/blocker = allocate(/obj/structure/barricade, blocking_tile)
	var/mob/living/carbon/human/consistent/bystander = allocate(/mob/living/carbon/human/consistent, eight_tiles)
	TEST_ASSERT(defender.start_pulling(bystander), "Could not set up a bystander held by the impaled target.")
	TEST_ASSERT(throw_ready_at > world.time && recall.Trigger(wielder), "Could not recall from the seventh tile during throw cooldown.")
	deadline = world.time + 4 SECONDS
	UNTIL(QDELETED(recall) || recall.IsAvailable() || world.time >= deadline)
	TEST_ASSERT_EQUAL(defender.loc, get_step(blocking_tile, EAST), "The barricade did not stop the pull on the last open tile.")
	TEST_ASSERT_EQUAL(bystander.loc, eight_tiles, "The sword pulled an unrelated bystander along with its target.")
	TEST_ASSERT(!QDELETED(recall) && embedded.owner == defender && sword.loc == defender, "A blocked recall separated the sword from its target.")
	TEST_ASSERT_EQUAL(listener.ordinary_impacts, 1, "The interrupted pull did not play exactly one departure sound.")
	TEST_ASSERT_EQUAL(length(listener.impact_origins), 0, "The blocked recall played the catch sound.")
	qdel(blocker)

	var/obj/item/shard/shard = allocate(/obj/item/shard, get_turf(defender))
	shard.wound_bonus = CANT_WOUND
	shard.get_embed().fall_chance = 0
	TEST_ASSERT(shard.force_embed(defender, defender.get_bodypart(BODY_ZONE_CHEST)), "Could not set up a concurrent glass shard.")
	TEST_ASSERT(istype(defender.alerts[ALERT_EMBEDDED_OBJECT], /atom/movable/screen/alert/embeddedobject/sister_sting), "A shard hid the sword's impalement alert.")
	// Use the original throw hotkey to retry once the path is clear.
	SEND_SIGNAL(wielder, COMSIG_MOB_KEYDOWN, "F9", null, "F9")
	deadline = world.time + 4 SECONDS
	UNTIL(wielder.is_holding(sword) || world.time >= deadline)
	TEST_ASSERT(wielder.is_holding(sword) && defender.loc == get_step(origin, EAST), "Recall did not bring the victim alongside the caster and return the actual sword to hand.")
	TEST_ASSERT_EQUAL(listener.ordinary_impacts, 2, "Retrying the pull did not play exactly one more departure sound.")
	TEST_ASSERT_EQUAL(length(listener.impact_origins), 1, "The completed recall did not play the catch sound exactly once.")
	TEST_ASSERT_EQUAL(listener.impact_origins[1], origin, "The catch sound did not come from the wielder.")
	TEST_ASSERT(QDELETED(recall) && !embedded.owner && !embedded.blade_visual && !defender.has_movespeed_modifier(/datum/movespeed_modifier/sister_sting), "A completed recall left its action, impalement, blade visual or slowdown active.")
	var/atom/movable/screen/alert/remaining_alert = defender.alerts[ALERT_EMBEDDED_OBJECT]
	TEST_ASSERT(shard.loc == defender && remaining_alert?.type == /atom/movable/screen/alert/embeddedobject, "Recalling only the sword failed to restore the remaining shard's alert.")
	TEST_ASSERT_EQUAL(sting.next_use_time, throw_ready_at, "Recall changed the original throw cooldown.")
	shard.get_embed().remove_embedding()

	if(!HAS_TRAIT(sword, TRAIT_WIELDED))
		sword.attack_self(wielder)
	sting.ResetCooldown()
	defender.fully_heal(HEAL_DAMAGE)
	TEST_ASSERT(sting.Trigger(wielder, target = defender), "The returned sword could not be thrown again.")
	deadline = world.time + 3 SECONDS
	UNTIL(!sword.throwing || world.time >= deadline)
	recall = locate() in wielder.actions
	TEST_ASSERT(embedded.owner == defender && recall, "Rethrowing the returned sword did not establish a new impalement.")
	var/turf/final_target_turf = get_turf(defender)
	qdel(defender)
	TEST_ASSERT(!QDELETED(sword) && sword.loc == final_target_turf && !embedded.owner, "Deleting the impaled target destroyed or stranded Light Sister.")
	TEST_ASSERT(QDELETED(recall), "Deleting the impaled target left a recall action.")

/datum/unit_test/legendary_sword_sister/petals
	var/datum/turf_reservation/field
	var/list/wave_damage = list()
	var/mob/living/carbon/human/consistent/sister_petals_listener/wielder

/datum/unit_test/legendary_sword_sister/petals/Destroy()
	wielder?.clear_important_client_contents()
	wielder = null
	QDEL_LIST(allocated)
	QDEL_NULL(field)
	return ..()

/// Record each petal cue delivered by the spatial sound dispatcher.
/mob/living/carbon/human/consistent/sister_petals_listener
	var/list/petal_cues = list()
	var/list/petal_origins = list()
	var/petal_pitch_varied = FALSE

/mob/living/carbon/human/consistent/sister_petals_listener/playsound_local(turf/turf_source, soundin, vol as num, vary, frequency, falloff_exponent = SOUND_FALLOFF_EXPONENT, channel = 0, pressure_affected = TRUE, sound/sound_to_use, max_distance, falloff_distance = SOUND_DEFAULT_FALLOFF_DISTANCE, distance_multiplier = 1, use_reverb = TRUE, wait = FALSE, datum/preference/numeric/volume/volume_preference = null, min_volume = 5, audible_description)
	switch(soundin)
		if('modular_bandastation/weapon/sound/melee/sister_petals_rise.ogg')
			petal_cues += "rise"
		if('modular_bandastation/weapon/sound/melee/sister_petals_flight.ogg')
			petal_cues += "flight"
		if('modular_bandastation/weapon/sound/melee/sister_petals_wave.ogg')
			petal_cues += "wave1"
		if('modular_bandastation/weapon/sound/melee/sister_petals_wave2.ogg')
			petal_cues += "wave2"
		if('modular_bandastation/weapon/sound/melee/sister_petals_finale.ogg')
			petal_cues += "finale"
		else
			return ..()
	petal_pitch_varied ||= vary
	petal_origins += turf_source
	return ..()

/datum/unit_test/legendary_sword_sister/petals/proc/record_wave(mob/living/source, damage, damage_type)
	SIGNAL_HANDLER
	if(damage_type == BRUTE)
		wave_damage += damage

/datum/unit_test/legendary_sword_sister/petals/Run()
	field = SSmapping.request_turf_block_reservation(11, 4, 1, turf_type_override = /turf/open/indestructible)
	TEST_ASSERT_NOTNULL(field, "Could not reserve the petal swarm field.")
	var/turf/origin = get_ranged_target_turf(get_step(field.bottom_left_turfs[1], NORTH), EAST, 2)
	var/turf/aim = get_ranged_target_turf(origin, EAST, 7)
	var/turf/cover = get_ranged_target_turf(origin, EAST, 4)
	wielder = allocate(/mob/living/carbon/human/consistent/sister_petals_listener, origin)
	wielder.enable_client_mobs_in_contents()
	var/mob/living/carbon/human/consistent/dodger = allocate(/mob/living/carbon/human/consistent, aim)
	var/mob/living/carbon/human/consistent/bystander = allocate(/mob/living/carbon/human/consistent, get_step(aim, NORTHWEST))
	ADD_TRAIT(bystander, TRAIT_NEVER_WOUNDED, TRAIT_SOURCE_UNIT_TESTS)
	RegisterSignal(bystander, COMSIG_MOB_AFTER_APPLY_DAMAGE, PROC_REF(record_wave))
	var/obj/item/dualsaber/legendary_saber/sister/sword = allocate(/obj/item/dualsaber/legendary_saber/sister, origin)
	wielder.mind_initialize()
	wielder.mind.centcom_role = SISTER_TEST_OFFICER_ROLE
	TEST_ASSERT(wielder.put_in_active_hand(sword), "Could not equip Light Sister for the swarm.")
	sword.attack_self(wielder)
	var/datum/action/cooldown/legendary_sword/sister_petals/petals = locate() in sword.actions
	TEST_ASSERT_NOTNULL(petals, "Light Sister did not grant the petal swarm.")
	TEST_ASSERT(!petals.Trigger(wielder, target = aim), "The swarm activated without a full bond.")
	sword.bond_meditation_time = 45 SECONDS
	TEST_ASSERT(!petals.Trigger(wielder, target = get_step(aim, EAST)), "The swarm could target an eighth tile.")
	var/obj/structure/window/reinforced/fulltile/glass = allocate(/obj/structure/window/reinforced/fulltile, cover)
	TEST_ASSERT(!petals.Trigger(wielder, target = aim), "Transparent full-tile glass did not block targeting.")
	qdel(glass)
	TEST_ASSERT_EQUAL(length(wielder.petal_cues), 0, "A rejected swarm made a sound.")

	TEST_ASSERT(petals.Trigger(wielder, target = dodger), "Could not target a mob at the seventh tile.")
	var/datum/status_effect/sister_petals/swarm = wielder.has_status_effect(/datum/status_effect/sister_petals)
	TEST_ASSERT_NOTNULL(swarm, "The cast did not enter its windup.")
	TEST_ASSERT_EQUAL(length(swarm.blades), 10, "The windup did not raise two rows of five blades.")
	for(var/side in list(NORTH, SOUTH))
		var/turf/flank = get_step(origin, side)
		for(var/offset in -2 to 2)
			var/turf/tile = locate(flank.x + offset, flank.y, flank.z)
			TEST_ASSERT(locate(/obj/effect/temp_visual/sister_petals/rise) in tile, "Missing blade on the [dir2text(side)] flank at offset [offset].")
	TEST_ASSERT_EQUAL(petals.next_use_time - world.time, 75 SECONDS, "The swarm started the wrong cooldown.")
	TEST_ASSERT_EQUAL(dodger.get_brute_loss(), 0, "The swarm damaged its target before the warning.")
	TEST_ASSERT_EQUAL(jointext(wielder.petal_cues, ","), "rise", "The windup did not start with the rising blades alone.")
	dodger.forceMove(get_ranged_target_turf(aim, NORTH, 2))
	var/deadline = world.time + 5 SECONDS
	UNTIL(!wielder.has_status_effect(/datum/status_effect/sister_petals) || world.time >= deadline)
	TEST_ASSERT(!wielder.has_status_effect(/datum/status_effect/sister_petals), "The swarm did not finish its three waves.")
	TEST_ASSERT_EQUAL(jointext(wielder.petal_cues, ","), "rise,flight,wave1,wave2,finale", "A full swarm played its cues in the wrong order or count.")
	TEST_ASSERT(!wielder.petal_pitch_varied, "The swarm randomized the pitch of a timed cue.")
	for(var/i in 1 to 5)
		TEST_ASSERT_EQUAL(wielder.petal_origins[i], i <= 2 ? origin : aim, "Swarm cue [i] came from the wrong tile.")
	TEST_ASSERT_EQUAL(jointext(wave_damage, ","), "20,30,40", "The corner of the target area did not receive the three escalating hits in order.")
	TEST_ASSERT_EQUAL(dodger.get_brute_loss(), 0, "The swarm followed a target that dodged after selection.")

	wielder.petal_cues.Cut()
	petals.ResetCooldown()
	TEST_ASSERT(petals.Trigger(wielder, target = aim), "Could not start the obstruction scenario.")
	glass = allocate(/obj/structure/window/reinforced/fulltile, cover)
	deadline = world.time + 5 SECONDS
	UNTIL(!wielder.has_status_effect(/datum/status_effect/sister_petals) || world.time >= deadline)
	TEST_ASSERT_EQUAL(length(wave_damage), 3, "The swarm passed through glass placed during the warning.")
	TEST_ASSERT_EQUAL(jointext(wielder.petal_cues, ","), "rise", "Closing off the target during windup did not silence the flight and waves.")
	qdel(glass)

	wielder.petal_cues.Cut()
	petals.ResetCooldown()
	TEST_ASSERT(petals.Trigger(wielder, target = aim), "Could not start the disarm scenario.")
	TEST_ASSERT(wielder.dropItemToGround(sword) && wielder.put_in_active_hand(sword), "Could not disarm and recover the same sword.")
	sword.attack_self(wielder)
	TEST_ASSERT(!wielder.has_status_effect(/datum/status_effect/sister_petals), "Re-wielding resumed a disarmed swarm.")
	petals.ResetCooldown()
	var/turf/nearby = get_step(origin, EAST)
	dodger.forceMove(nearby)
	ADD_TRAIT(dodger, TRAIT_NEVER_WOUNDED, TRAIT_SOURCE_UNIT_TESTS)
	TEST_ASSERT(petals.Trigger(wielder, target = nearby), "Could not cast a new swarm after the interrupted one.")
	deadline = world.time + 5 SECONDS
	UNTIL(!wielder.has_status_effect(/datum/status_effect/sister_petals) || world.time >= deadline)
	TEST_ASSERT_EQUAL(dodger.get_brute_loss(), 90, "The center did not take the full damage from all three waves.")
	TEST_ASSERT_EQUAL(wielder.get_brute_loss(), 0, "The wielder was harmed by their own swarm.")
	TEST_ASSERT_EQUAL(length(wave_damage), 3, "The old cast hit its original area after the wielder recovered the sword.")
	TEST_ASSERT_EQUAL(jointext(wielder.petal_cues, ","), "rise,rise,flight,wave1,wave2,finale", "A disarmed swarm continued playing over the next cast.")

#undef SISTER_TEST_OFFICER_ROLE
