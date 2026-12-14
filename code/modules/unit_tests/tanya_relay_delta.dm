/// The real completion timer must print a free recipe without a silo or area power.
/datum/unit_test/tanya_relay_free_print/Run()
	var/obj/machinery/tanya_fabricator/factory = allocate(/obj/machinery/tanya_fabricator)
	factory.productivity = 45
	TEST_ASSERT_NULL(factory.connected_storage(), "The fixture must have no silo.")
	var/datum/tanya_fabrication_design/design = factory.designs[1]
	TEST_ASSERT(factory.print_chassis(design, null), "A free recipe must start without a silo.")
	factory.set_machine_stat(factory.machine_stat | NOPOWER)
	var/deadline = world.time + 3 SECONDS
	UNTIL(!factory.printing_design || world.time >= deadline)
	var/obj/item/tanya_chassis/printed = locate() in factory.drop_location()
	TEST_ASSERT_NOTNULL(printed, "A power loss must not cancel an unpowered printer's free recipe.")
	allocated += printed
	TEST_ASSERT_EQUAL(printed.droid_type, design.droid_type, "The selected class must survive printing.")

/// A total healing budget must span damage types and be enforced at the action boundary.
/datum/unit_test/tanya_relay_heal_budget/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/medic/unit = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent, get_step(home, NORTH))
	patient.adjust_brute_loss(20, forced = TRUE)
	patient.adjust_fire_loss(40, forced = TRUE)
	var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
	TEST_ASSERT(heal.Activate(patient), "A neighboring live patient must be treated in ordinary mode.")
	TEST_ASSERT_EQUAL(patient.get_total_damage(), 10, "The total healing budget is 50, not 50 per damage type.")
	TEST_ASSERT(heal.next_use_time > world.time, "An effective treatment must start cooldown.")
	TEST_ASSERT(!heal.Activate(patient), "Repeated submissions must not bypass cooldown.")
	TEST_ASSERT_EQUAL(patient.get_total_damage(), 10, "A rejected repeated click must leave damage intact.")

/// Full health, invalid range, and dead unsupported bodies must not create free cooldowns.
/datum/unit_test/tanya_relay_heal_admission/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/medic/unit = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/basic/tanya_droid/assault/patient = allocate(/mob/living/basic/tanya_droid/assault, get_step(home, NORTH))
	var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
	TEST_ASSERT(!heal.Activate(patient), "Full health must not consume the ability.")
	TEST_ASSERT_EQUAL(heal.next_use_time, 0, "No effect must mean no cooldown.")
	patient.adjust_brute_loss(20)
	patient.forceMove(get_step(get_step(home, NORTH), NORTH))
	TEST_ASSERT(!heal.Activate(patient), "Range is checked on the server at the effect.")
	TEST_ASSERT_EQUAL(patient.get_brute_loss(), 20, "An out-of-range body must remain damaged.")
	patient.forceMove(get_step(home, NORTH))
	TEST_ASSERT(heal.Activate(patient), "Living droids must be healable without changing maxHealth.")
	TEST_ASSERT_EQUAL(patient.health, patient.maxHealth, "Small amounts of damage must clamp at full health.")

/// Both medical chassis can target themselves through the medical action's click interception.
/datum/unit_test/tanya_relay_self_heal/Run()
	for(var/chassis in list(/mob/living/basic/tanya_droid/medic, /mob/living/basic/tanya_droid/commander))
		var/mob/living/basic/tanya_droid/unit = allocate(chassis, run_loc_floor_bottom_left)
		var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
		TEST_ASSERT_NOTNULL(heal, "Both medical chassis must grant the healing action.")
		TEST_ASSERT(!heal.Activate(unit), "Self-treatment at full health must not consume the action.")
		unit.adjust_brute_loss(60, forced = TRUE)
		TEST_ASSERT(heal.Trigger(), "The pilot must be able to select the healing action.")
		unit.ClickOn(unit, "left=1")
		TEST_ASSERT_EQUAL(unit.get_brute_loss(), 10, "Clicking one's own chassis must restore up to fifty HP.")
		TEST_ASSERT_NULL(unit.click_intercept, "Successful self-treatment must end targeting mode.")
		TEST_ASSERT_EQUAL(heal.next_use_time - world.time, 20 SECONDS, "Self-treatment must use the ordinary cooldown.")
		TEST_ASSERT(!heal.Activate(unit), "A repeated click must respect the cooldown.")

/// Reanimation uses the same successful result as shockpaddles, not a generic revive/full heal.
/datum/unit_test/tanya_relay_resuscitate/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/medic/unit = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent, get_step(home, NORTH))
	patient.adjust_oxy_loss(220)
	patient.death()
	TEST_ASSERT(patient.can_defib() & DEFIB_REVIVABLE_STATES, "The body must pass native defibrillation admission.")
	var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
	TEST_ASSERT(heal.Activate(patient), "An eligible dead carbon must be resuscitated.")
	TEST_ASSERT(patient.stat != DEAD, "Successful treatment must revive the patient.")
	TEST_ASSERT(patient.health < 0, "The native result leaves a revived patient in critical condition.")

/// A failed defibrillation can treat tissue, but cannot bypass its rejection or revive droids.
/datum/unit_test/tanya_relay_failed_resuscitation/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/medic/unit = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent, get_step(home, NORTH))
	patient.adjust_brute_loss(60, forced = TRUE)
	patient.death()
	ADD_TRAIT(patient, TRAIT_SUICIDED, TRAIT_GENERIC)
	var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
	TEST_ASSERT(heal.Activate(patient), "Healing tissue after rejected reanimation is an effective use.")
	TEST_ASSERT_EQUAL(patient.stat, DEAD, "A failed native check must not revive the body.")
	TEST_ASSERT_EQUAL(patient.get_total_damage(), 10, "Rejected reanimation must still remove up to 50 damage.")
	var/mob/living/basic/tanya_droid/medic/second = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/basic/tanya_droid/assault/dead_unit = allocate(/mob/living/basic/tanya_droid/assault, get_step(home, EAST))
	dead_unit.death()
	heal = locate() in second.actions
	heal.Activate(dead_unit)
	TEST_ASSERT_EQUAL(dead_unit.stat, DEAD, "No amount of tissue treatment can revive a dead droid.")

/// Storage retains the actual module and every timer; normal mode denies both attack entry points.
/datum/unit_test/tanya_relay_delta_storage/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/item/tanya_chassis/chassis = allocate(/obj/item/tanya_chassis, relay, /mob/living/basic/tanya_droid/commander)
	TEST_ASSERT(relay.launch(chassis, get_step(home, NORTH), null, null), "The commander must deploy.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	allocated += unit
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, get_step(unit, EAST))
	TEST_ASSERT(!unit.receive_order("attack", door), "An ordinary autonomous body must reject attack orders.")
	var/integrity = door.get_integrity()
	unit.ClickOn(door, "")
	TEST_ASSERT_EQUAL(door.get_integrity(), integrity, "Normal-mode clicks cannot damage objects.")
	unit.set_combat_mode(TRUE)
	var/obj/item/gun/ballistic/automatic/carwo/auto/machinegun/top_fed/tanya/gun = locate() in unit.modules
	var/datum/component/tanya_weapon_reload/reload = gun.GetComponent(/datum/component/tanya_weapon_reload)
	TEST_ASSERT(unit.select_module(gun), "The commander can equip its gun.")
	qdel(gun.magazine.get_round())
	TEST_ASSERT(reload.start_reload(), "A partially spent magazine permits early reload.")
	var/timer = reload.reload_timer
	var/number = unit.network_number
	COOLDOWN_START(unit, grenade_cooldown, 15 SECONDS)
	var/grenade_deadline = COOLDOWN_TIMELEFT(unit, grenade_cooldown)
	TEST_ASSERT(relay.recover_unit(unit), "Recall must stow the body.")
	TEST_ASSERT_NULL(unit.selected_module, "Recall must holster active equipment.")
	var/obj/item/tanya_chassis/stock = unit.loc
	TEST_ASSERT(relay.launch(stock, get_step(home, NORTH), null, null), "The same stored body must redeploy.")
	TEST_ASSERT_EQUAL(unit.network_number, number, "Redeployment preserves its network identifier.")
	TEST_ASSERT_EQUAL(reload.reload_timer, timer, "Redeployment must not replace the reload timer.")
	TEST_ASSERT_EQUAL(COOLDOWN_TIMELEFT(unit, grenade_cooldown), grenade_deadline, "Recall must not reset cooldowns.")
	TEST_ASSERT_EQUAL(unit.type, /mob/living/basic/tanya_droid/commander, "The chassis class must be retained.")

/// Both weapons use their finite capacity and the same timed reload.
/datum/unit_test/tanya_relay_magazine
	var/chassis_type = /mob/living/basic/tanya_droid/assault
	var/weapon_type = /obj/item/gun/ballistic/automatic/carwo/auto/machinegun/top_fed/tanya
	var/capacity = 50

/datum/unit_test/tanya_relay_magazine/laser
	chassis_type = /mob/living/basic/tanya_droid/laser
	weapon_type = /obj/item/gun/ballistic/automatic/laser/tanya
	capacity = 30

/datum/unit_test/tanya_relay_magazine/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/unit = allocate(chassis_type, home)
	unit.set_combat_mode(TRUE)
	var/obj/item/gun/ballistic/gun = locate(weapon_type) in unit.modules
	TEST_ASSERT_NOTNULL(gun, "The chassis must have its assigned gun.")
	var/datum/component/tanya_weapon_reload/reload = gun.GetComponent(/datum/component/tanya_weapon_reload)
	TEST_ASSERT_NOTNULL(reload, "The gun must use the shared reload.")
	TEST_ASSERT_EQUAL(reload.reload_duration, 15 SECONDS, "Reload must take fifteen seconds.")
	TEST_ASSERT_EQUAL(gun.magazine.ammo_count(FALSE), capacity, "The initial ammunition must match the magazine capacity.")
	TEST_ASSERT(unit.select_module(gun), "The gun must equip through the native hand path.")
	var/turf/target = locate(home.x, home.y + 4, home.z)
	for(var/shot in 1 to capacity)
		TEST_ASSERT(gun.try_fire_gun(target, unit, ""), "Shot [shot] must fire (ammo [gun.magazine.ammo_count()], ready [unit.module_ready(gun)], cooldown [gun.fire_cd]).")
		var/shot_deadline = world.time + 1 SECONDS
		UNTIL(!gun.fire_cd || reload.reload_timer || world.time >= shot_deadline)
	TEST_ASSERT(reload.reload_timer, "The last shot must start automatic reload.")
	TEST_ASSERT(has_reload_cog(unit), "Reload must display the stock animated cog above the droid.")
	TEST_ASSERT(!gun.can_shoot(), "No extra shot may escape during reload.")
	gun.try_fire_gun(target, unit, "")
	TEST_ASSERT_EQUAL(gun.magazine.ammo_count(), 0, "A click during reload cannot supply another round.")
	var/timer = reload.reload_timer
	unit.set_combat_mode(FALSE)
	unit.set_combat_mode(TRUE)
	TEST_ASSERT_EQUAL(reload.reload_timer, timer, "Mode changes must leave the existing reload timer intact.")
	var/deadline = world.time + reload.reload_duration + 1 SECONDS
	UNTIL(!reload.reload_timer || world.time >= deadline)
	TEST_ASSERT_NULL(reload.reload_timer, "Reload must complete while the gun is holstered.")
	TEST_ASSERT(!has_reload_cog(unit), "The cog must disappear when reload finishes.")
	TEST_ASSERT_EQUAL(gun.magazine.ammo_count(FALSE), capacity, "Reload must restore the full magazine.")
	TEST_ASSERT(unit.select_module(gun) && gun.try_fire_gun(target, unit, ""), "The reloaded gun must fire again.")

/datum/unit_test/tanya_relay_magazine/proc/has_reload_cog(mob/living/basic/tanya_droid/unit)
	for(var/mutable_appearance/overlay as anything in unit.overlays)
		if(overlay.icon == 'icons/effects/progressbar.dmi' && overlay.icon_state == "cog" && overlay.pixel_y == ICON_SIZE_Y)
			return TRUE
	return FALSE

/datum/unit_test/tanya_relay_magazine/autonomous/laser
	chassis_type = /mob/living/basic/tanya_droid/laser
	weapon_type = /obj/item/gun/ballistic/automatic/laser/tanya
	capacity = 30

/datum/unit_test/tanya_relay_magazine/autonomous/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/item/tanya_chassis/stock = allocate(/obj/item/tanya_chassis, relay, chassis_type)
	var/turf/launch_tile = get_step(home, NORTH)
	TEST_ASSERT(relay.launch(stock, launch_tile), "The autonomous weapon fixture must deploy.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	var/mob/living/basic/tanya_droid/target = allocate(/mob/living/basic/tanya_droid, locate(home.x + 3, launch_tile.y, home.z))
	target.setMaxHealth(100000)
	target.health = target.maxHealth
	var/obj/item/gun/ballistic/gun = locate(weapon_type) in unit.modules
	var/datum/component/tanya_weapon_reload/reload = gun.GetComponent(/datum/component/tanya_weapon_reload)
	TEST_ASSERT_EQUAL(gun.magazine.ammo_count(FALSE), capacity, "Autonomous fire must start from the configured magazine.")
	TEST_ASSERT(unit.set_autonomous_weapon(gun), "The relay must be able to assign this gun.")
	unit.set_combat_mode(TRUE)
	unit.setDir(EAST)
	TEST_ASSERT(relay.mark_hostile(target), "The relay must mark the visible target.")
	var/deadline = world.time + 3 SECONDS
	UNTIL(gun.magazine.ammo_count(FALSE) <= capacity - 6 || world.time >= deadline)
	TEST_ASSERT(gun.magazine.ammo_count(FALSE) <= capacity - 6, "The AI must keep firing between behavior ticks.")

	deadline = world.time + 12 SECONDS
	UNTIL(reload.reload_timer || world.time >= deadline)
	TEST_ASSERT(reload.reload_timer, "Exhausting the autonomous magazine must trigger reloading.")
	TEST_ASSERT_EQUAL(gun.magazine.ammo_count(FALSE), 0, "Autonomous fire must exhaust the finite magazine.")
	TEST_ASSERT(!gun.can_shoot() && has_reload_cog(unit), "Reloading must prevent fire and display the cog.")
	var/reload_observed_at = world.time
	sleep(1 SECONDS)
	TEST_ASSERT_EQUAL(gun.magazine.ammo_count(FALSE), 0, "The AI must stay empty while reloading.")
	deadline = reload_observed_at + 17 SECONDS
	UNTIL(!reload.reload_timer || world.time >= deadline)
	TEST_ASSERT(!reload.reload_timer && world.time >= reload_observed_at + 14 SECONDS, "The AI must wait for the full reload timer.")
	deadline = world.time + 3 SECONDS
	UNTIL(gun.magazine.ammo_count(FALSE) < capacity || world.time >= deadline)
	TEST_ASSERT(gun.magazine.ammo_count(FALSE) < capacity, "The AI must resume firing after reloading.")
	relay.unmark_hostile(WEAKREF(target))
	var/remaining_ammo = gun.magazine.ammo_count(FALSE)
	sleep(0.5 SECONDS)
	TEST_ASSERT_EQUAL(gun.magazine.ammo_count(FALSE), remaining_ammo, "A pending shot must stop when the operator removes the mark.")

/// Regeneration must heal damage, account for elapsed time, and stop on death.
/datum/unit_test/tanya_relay_regeneration/Run()
	var/mob/living/basic/tanya_droid/assault/unit = allocate(/mob/living/basic/tanya_droid/assault)
	unit.adjust_brute_loss(15)
	unit.Life(3)
	TEST_ASSERT_EQUAL(unit.get_brute_loss(), 12, "The assault droid must heal one point per second.")
	var/mob/living/basic/tanya_droid/laser/laser = allocate(/mob/living/basic/tanya_droid/laser)
	var/mob/living/basic/tanya_droid/medic/medic = allocate(/mob/living/basic/tanya_droid/medic)
	var/mob/living/basic/tanya_droid/commander/commander = allocate(/mob/living/basic/tanya_droid/commander)
	TEST_ASSERT_EQUAL(laser.regen_per_second, 1, "The laser droid must heal one point per second.")
	TEST_ASSERT_EQUAL(medic.regen_per_second, 1, "The medic must heal one point per second.")
	TEST_ASSERT_EQUAL(commander.regen_per_second, 2, "The commander must heal two points per second.")
	unit.death()
	unit.Life(2.5)
	TEST_ASSERT_EQUAL(unit.get_brute_loss(), 12, "Dead bodies cannot regenerate.")
	TEST_ASSERT_EQUAL(unit.stat, DEAD, "Regeneration cannot implicitly revive a body.")

/// Both integrated melee modules must respect the target's defense callbacks.
/datum/unit_test/tanya_relay_melee_block
	var/block_calls = 0

/datum/unit_test/tanya_relay_melee_block/proc/block_attack()
	SIGNAL_HANDLER
	block_calls++
	return SUCCESSFUL_BLOCK

/datum/unit_test/tanya_relay_melee_block/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/assault/unit = allocate(/mob/living/basic/tanya_droid/assault, home)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent, get_step(home, NORTH))
	RegisterSignal(patient, COMSIG_LIVING_CHECK_BLOCK, PROC_REF(block_attack))
	unit.set_combat_mode(TRUE)
	var/obj/item/blade = locate(/obj/item/melee/energy/blade/hardlight/tanya) in unit.modules
	TEST_ASSERT(unit.select_module(blade), "The blade must equip.")
	unit.ClickOn(patient, "")
	TEST_ASSERT_EQUAL(patient.get_total_damage(), 0, "A successful block must stop the blade's damage.")
	TEST_ASSERT_EQUAL(block_calls, 1, "The blade must reach the defense callback.")
	var/obj/item/borg/stun/shock_arm = locate(/obj/item/borg/stun/tanya) in unit.modules
	TEST_ASSERT(unit.select_module(shock_arm), "The shock arm must equip.")
	shock_arm.attack(patient, unit)
	TEST_ASSERT_EQUAL(patient.get_stamina_loss(), 0, "A successful block must stop the shock.")
	TEST_ASSERT_EQUAL(block_calls, 2, "The shock arm must reach the defense callback.")

/// A treatable corpse must pass can_defib before the effect, not only after healing its injuries.
/datum/unit_test/tanya_relay_tissue_reanimation/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/medic/unit = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent, get_step(home, NORTH))
	patient.adjust_brute_loss(200, forced = TRUE)
	patient.death()
	TEST_ASSERT_EQUAL(patient.can_defib(), DEFIB_FAIL_TISSUE_DAMAGE, "The first application must fail native tissue admission.")
	var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
	TEST_ASSERT(heal.Activate(patient), "Failed reanimation can still treat tissue.")
	TEST_ASSERT_EQUAL(patient.stat, DEAD, "Healing may prepare the body but must not revive it in the same use.")
	TEST_ASSERT_EQUAL(patient.get_brute_loss(), 150, "The failed application still has only fifty healing points.")
	var/mob/living/basic/tanya_droid/medic/second = allocate(/mob/living/basic/tanya_droid/medic, home)
	heal = locate() in second.actions
	TEST_ASSERT(heal.Activate(patient) && patient.stat != DEAD, "The now eligible corpse may be revived by the next application.")

/// A defibrillator signal may invalidate reach even when it vetoes revival and falls back to healing.
/datum/unit_test/tanya_relay_medical_revalidation

/datum/unit_test/tanya_relay_medical_revalidation/proc/move_patient(mob/living/carbon/patient)
	SIGNAL_HANDLER
	patient.forceMove(get_step(get_step(patient, NORTH), NORTH))
	return COMPONENT_DEFIB_STOP

/datum/unit_test/tanya_relay_medical_revalidation/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/medic/unit = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent, get_step(home, NORTH))
	patient.adjust_brute_loss(40, forced = TRUE)
	patient.death()
	RegisterSignal(patient, COMSIG_DEFIBRILLATOR_PRE_HELP_ZAP, PROC_REF(move_patient))
	var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
	TEST_ASSERT(!heal.Activate(patient), "A patient moved by a vetoing signal must not be healed remotely.")
	TEST_ASSERT_EQUAL(patient.get_brute_loss(), 40, "A stale medical click must leave damage intact.")
	TEST_ASSERT_EQUAL(heal.next_use_time, 0, "A vetoed, out-of-range application must not consume cooldown.")

/// Defibrillator Grasp still wakes the changeling when a medical drone supplies the shock.
/datum/unit_test/tanya_relay_defib_grasp/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/mob/living/basic/tanya_droid/medic/unit = allocate(/mob/living/basic/tanya_droid/medic, home)
	var/mob/living/carbon/human/patient = allocate(/mob/living/carbon/human/consistent, get_step(home, NORTH))
	var/datum/action/changeling/defib_grasp/grasp = allocate(/datum/action/changeling/defib_grasp)
	grasp.on_purchase(patient)
	patient.adjust_oxy_loss(220)
	patient.death()
	TEST_ASSERT(patient.can_defib() & DEFIB_REVIVABLE_STATES, "The corpse must pass the native defibrillation check.")
	var/datum/action/cooldown/tanya_heal/heal = locate() in unit.actions
	heal.Activate(patient)
	var/deadline = world.time + 2 SECONDS
	UNTIL(patient.stat != DEAD || world.time >= deadline)
	TEST_ASSERT(patient.stat != DEAD, "The grasp reaction must revive the changeling without paddles.")
	TEST_ASSERT_EQUAL(patient.get_total_damage(), 0, "The grasp must replace regular revival with full healing.")
	TEST_ASSERT(unit.IsStun(), "The grasp reaction must still retaliate against the drone.")

/// A lost private link must end the message before it reaches nearby listeners.
/datum/unit_test/tanya_relay_offline_network
	var/heard_count = 0

/datum/unit_test/tanya_relay_offline_network/proc/on_hear()
	SIGNAL_HANDLER
	heard_count++

/datum/unit_test/tanya_relay_offline_network/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/item/tanya_chassis/chassis = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(chassis, get_step(home, NORTH), null, null), "The test droid must deploy.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	allocated += unit
	TEST_ASSERT(relay.reaches(unit), "The droid must start connected.")
	relay.moveToNullspace()
	TEST_ASSERT(!relay.reaches(unit), "Moving the relay off the map must sever the link.")
	var/mob/living/carbon/human/listener = allocate(/mob/living/carbon/human/consistent, get_step(unit, EAST))
	listener.mock_client = allocate(/datum/client_interface)
	RegisterSignal(listener, COMSIG_MOVABLE_HEAR, PROC_REF(on_hear))
	unit.say("Audible", ignore_spam = TRUE)
	TEST_ASSERT_EQUAL(heard_count, 1, "The nearby listener must hear ordinary speech.")
	unit.say(":f Private", ignore_spam = TRUE)
	unit.say(":а Private", ignore_spam = TRUE)
	TEST_ASSERT_EQUAL(heard_count, 1, "Both private prefixes must stay silent with no relay link.")

/// The public CentCom frequency must reach both bodies through their real internal radios.
/datum/unit_test/tanya_relay_radio
	var/list/received = list()
	var/local_heard = 0

/datum/unit_test/tanya_relay_radio/proc/on_hear(datum/source, list/hearing_args)
	SIGNAL_HANDLER
	if(hearing_args[HEARING_RADIO_FREQ] == FREQ_CENTCOM)
		received += "[REF(source)]:[hearing_args[HEARING_RAW_MESSAGE]]"
	else
		local_heard++

/datum/unit_test/tanya_relay_radio/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/item/tanya_chassis/chassis = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(chassis, get_step(home, NORTH)), "The radio fixture must deploy a droid.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	allocated += unit
	var/mob/living/carbon/human/centcom = allocate(/mob/living/carbon/human/consistent, get_step(home, EAST))
	var/obj/item/radio/headset/headset_cent/headset = allocate(/obj/item/radio/headset/headset_cent)
	TEST_ASSERT(centcom.equip_to_slot_if_possible(headset, ITEM_SLOT_EAR_RIGHT), "The human needs a real CentCom headset.")
	TEST_ASSERT(headset.can_receive(FREQ_CENTCOM, RADIO_NO_Z_LEVEL_RESTRICTION), "The standard CentCom headset must accept its protected frequency.")
	for(var/mob/living/participant as anything in list(relay.operator, unit, centcom))
		participant.mock_client = allocate(/datum/client_interface)
		RegisterSignal(participant, COMSIG_MOVABLE_HEAR, PROC_REF(on_hear))
	var/mob/living/carbon/human/bystander = allocate(/mob/living/carbon/human/consistent, get_step(unit, EAST))
	bystander.mock_client = allocate(/datum/client_interface)
	RegisterSignal(bystander, COMSIG_MOVABLE_HEAR, PROC_REF(on_hear))
	for(var/mob/living/speaker as anything in list(relay.operator, unit, centcom))
		var/message = "Centcom transmission"
		var/local_before = local_heard
		speaker.say(":н [message]", ignore_spam = TRUE)
		var/deadline = world.time + 2 SECONDS
		UNTIL(length(received) >= 3 || world.time >= deadline)
		for(var/mob/living/recipient as anything in list(relay.operator, unit, centcom))
			if(!("[REF(recipient)]:[message]" in received))
				TEST_FAIL("[speaker.type] did not reach [recipient.type] on the real CentCom frequency: [json_encode(received)].")
		if(speaker != centcom)
			TEST_ASSERT_EQUAL(local_heard, local_before, "Internal radio transmissions must not produce local speech or local TTS.")
		received.Cut()

/// Supply a connected-client inventory without needing real BYOND clients in this test.
/obj/machinery/tanya_relay/centcom/test_normandy_receiver/network
	var/list/mob/spectators = list()

/obj/machinery/tanya_relay/centcom/test_normandy_receiver/network/network_recipients()
	return list(operator) + droids + spectators

/obj/machinery/tanya_relay/centcom/test_normandy_receiver/network/Destroy()
	spectators.Cut()
	return ..()

/// An online private transmission must never enter a nearby human's local speech or TTS.
/datum/unit_test/tanya_relay_network_privacy
	var/heard_count = 0
	var/private_tts_count = 0
	var/previous_tts220
	var/previous_legacy_tts
	var/mob/living/bystander

/datum/unit_test/tanya_relay_network_privacy/proc/on_hear()
	SIGNAL_HANDLER
	heard_count++

/datum/unit_test/tanya_relay_network_privacy/proc/on_tts(datum/source, listeners, message, atom/location, is_local)
	SIGNAL_HANDLER
	TEST_ASSERT(!is_local, "Network TTS must never be positioned as local speech.")
	TEST_ASSERT(islist(listeners) && !(bystander in listeners), "The bystander must not receive private TTS.")
	TEST_ASSERT_EQUAL(length(listeners), 2, "Only the operator and its connected droid may receive network audio.")
	private_tts_count++

/datum/unit_test/tanya_relay_network_privacy/Destroy()
	SStts220.is_enabled = previous_tts220
	SStts.tts_enabled = previous_legacy_tts
	bystander = null
	return ..()

/datum/unit_test/tanya_relay_network_privacy/Run()
	previous_tts220 = SStts220.is_enabled
	previous_legacy_tts = SStts.tts_enabled
	SStts220.is_enabled = TRUE
	SStts.tts_enabled = FALSE
	var/turf/home = run_loc_floor_bottom_left
	var/obj/machinery/tanya_relay/centcom/test_normandy_receiver/network/relay = allocate(/obj/machinery/tanya_relay/centcom/test_normandy_receiver/network, home)
	var/obj/item/tanya_chassis/chassis = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(chassis, get_step(home, NORTH)), "The privacy fixture must deploy a connected droid.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	allocated += unit
	bystander = allocate(/mob/living/carbon/human/consistent, get_step(unit, EAST))
	bystander.mock_client = allocate(/datum/client_interface)
	relay.spectators += bystander
	RegisterSignal(bystander, COMSIG_MOVABLE_HEAR, PROC_REF(on_hear))
	unit.say("Audible", ignore_spam = TRUE)
	TEST_ASSERT_EQUAL(heard_count, 1, "The ordinary living bystander must hear normal speech.")
	for(var/mob/living/speaker as anything in list(relay.operator, unit))
		// The modular signal define is included after the unit-test files.
		RegisterSignal(speaker, "atom_tts_cast", PROC_REF(on_tts))
		for(var/prefix in list(":f", ":а", ":F", ":А", ";:а"))
			speaker.say("[prefix] Private", ignore_spam = TRUE)
	TEST_ASSERT_EQUAL(heard_count, 1, "No private prefix may reach nearby local hearing.")
	TEST_ASSERT_EQUAL(private_tts_count, 10, "Each online transmission must request only private TTS220 playback.")

/// The native HUD uses the real camera cache without requiring a connected client in the fixture.
/obj/machinery/tanya_relay/centcom/test_normandy_receiver/deployment/speech/camera_view()
	return camera_eye?.visible_tiles || list()

/// Camera markers need a real client; this fixture exercises speech and native action availability.
/obj/machinery/tanya_relay/centcom/test_normandy_receiver/deployment/speech/update_order_displays()
	return

/// Remote text is spoken by every selected body and cannot carry over to another selection.
/datum/unit_test/tanya_relay_remote_speech
	var/list/heard_speakers = list()
	var/list/heard_messages = list()
	var/list/radio_frequencies = list()

/datum/unit_test/tanya_relay_remote_speech/proc/on_hear(datum/source, list/hearing_args)
	SIGNAL_HANDLER
	heard_speakers += hearing_args[HEARING_SPEAKER]
	heard_messages += hearing_args[HEARING_RAW_MESSAGE]
	if(hearing_args[HEARING_RADIO_FREQ])
		radio_frequencies += hearing_args[HEARING_RADIO_FREQ]

/datum/unit_test/tanya_relay_remote_speech/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/obj/machinery/tanya_relay/centcom/test_normandy_receiver/deployment/speech/relay = allocate(/obj/machinery/tanya_relay/centcom/test_normandy_receiver/deployment/speech, home)
	var/datum/action/innate/tanya_droid_speech/speech = locate() in relay.operator.actions
	TEST_ASSERT_NOTNULL(speech, "Tanya must receive a separate native HUD action.")
	TEST_ASSERT(!speech.IsAvailable(), "The action must start unavailable without a camera selection.")
	var/icon/speech_icon = icon(speech.button_icon, speech.button_icon_state)
	TEST_ASSERT_EQUAL(speech_icon.Width(), 32, "The chosen artwork must fit the native 32-pixel action button.")
	TEST_ASSERT_EQUAL(speech_icon.Height(), 32, "The native action icon must be square.")
	fcopy(speech_icon, "data/tanya_droid_speech-preview.png")
	for(var/direction in list(NORTH, NORTHEAST))
		var/obj/item/tanya_chassis/chassis = allocate(/obj/item/tanya_chassis, relay)
		TEST_ASSERT(relay.launch(chassis, get_step(home, direction)), "Both speech bodies must deploy.")
	var/mob/living/basic/tanya_droid/first = relay.droids[1]
	var/mob/living/basic/tanya_droid/second = relay.droids[2]
	allocated += list(first, second)
	relay.set_camera(first)
	relay.select_unit(first)
	relay.select_unit(second, additive = TRUE)
	relay.camera_eye.visible_tiles = relay.network_camera_coverage(list(home.x, home.y, home.x + 3, home.y + 3), home.z)
	TEST_ASSERT(speech.IsAvailable(), "The native action must become available for the visible selected group.")
	var/list/mob/living/basic/tanya_droid/targets = relay.selected_units.Copy()
	var/mob/living/carbon/human/listener = allocate(/mob/living/carbon/human/consistent, get_step(home, EAST))
	listener.mock_client = allocate(/datum/client_interface)
	RegisterSignal(listener, COMSIG_MOVABLE_HEAR, PROC_REF(on_hear))
	TEST_ASSERT(relay.speak_through_units(relay.operator, targets, "Remote speech"), "Tanya must speak through the selected group.")
	TEST_ASSERT_EQUAL(length(heard_speakers), 2, "The nearby listener must hear one utterance from each selected droid.")
	TEST_ASSERT((first in heard_speakers) && (second in heard_speakers), "The speakers must be the droids, not Tanya.")
	relay.select_unit(first)
	TEST_ASSERT(!relay.speak_through_units(relay.operator, targets, "Stale selection"), "Changing the selection while entering text must cancel the old group.")
	TEST_ASSERT(!relay.speak_through_units(listener, list(first), "Unauthorized"), "Only Tanya's operator may relay speech.")
	TEST_ASSERT_EQUAL(length(heard_speakers), 2, "Rejected submissions must remain silent.")
	TEST_ASSERT(relay.speak_through_units(relay.operator, list(first), ":н Literal speech"), "A single selected droid must also be able to speak.")
	TEST_ASSERT_EQUAL(length(heard_speakers), 3, "The single-body message must be local speech.")
	TEST_ASSERT_EQUAL(heard_messages[3], ":н Literal speech", "Input must remain a literal utterance instead of selecting a radio channel.")
	TEST_ASSERT_EQUAL(length(radio_frequencies), 0, "The speech button must not transmit its input to the radio.")
	relay.clear_camera()
	TEST_ASSERT(!speech.IsAvailable(), "The native action must become unavailable after closing the camera.")
	TEST_ASSERT(!relay.speak_through_units(relay.operator, list(first), "No camera"), "Closing the camera must disable remote speech.")

/// Accept display in a clientless fixture, matching the existing tts_listener speech tests.
/mob/living/basic/tanya_operator/test_camera_listener/show_message(msg, type, alt_msg, alt_type, avoid_highlighting = FALSE)
	return TRUE

/// Remote hearing must use the active feed, not the operator's physical distance from a speaker.
/datum/unit_test/tanya_relay_camera_hearing
	var/list/heard = list()
	var/list/tts_local = list()
	var/previous_tts220
	var/previous_legacy_tts

/datum/unit_test/tanya_relay_camera_hearing/proc/on_hear(datum/source, list/hearing_args)
	SIGNAL_HANDLER
	heard += hearing_args[HEARING_RAW_MESSAGE]

/datum/unit_test/tanya_relay_camera_hearing/proc/on_tts(datum/source, listeners, message, atom/location, is_local)
	SIGNAL_HANDLER
	tts_local += is_local

/datum/unit_test/tanya_relay_camera_hearing/Destroy()
	SStts220.is_enabled = previous_tts220
	SStts.tts_enabled = previous_legacy_tts
	return ..()

/datum/unit_test/tanya_relay_camera_hearing/Run()
	previous_tts220 = SStts220.is_enabled
	SStts220.is_enabled = TRUE
	previous_legacy_tts = SStts.tts_enabled
	SStts.tts_enabled = FALSE
	var/turf/feed = run_loc_floor_top_right
	var/turf/home = locate(feed.x + MESSAGE_RANGE + EAVESDROP_RANGE + 2, feed.y, feed.z)
	TEST_ASSERT_NOTNULL(home, "The fixture needs an off-camera tile for the physical relay.")
	var/obj/machinery/tanya_relay/centcom/test_normandy_receiver/deployment/speech/relay = allocate(/obj/machinery/tanya_relay/centcom/test_normandy_receiver/deployment/speech, home)
	QDEL_NULL(relay.operator)
	relay.operator = allocate(/mob/living/basic/tanya_operator/test_camera_listener, relay, relay)
	relay.operator.mock_client = allocate(/datum/client_interface)
	RegisterSignal(relay.operator, COMSIG_MOVABLE_HEAR, PROC_REF(on_hear))
	var/mob/living/basic/tanya_droid/unit = allocate(/mob/living/basic/tanya_droid, feed)
	unit.tanya_ref = WEAKREF(relay)
	relay.droids += unit
	relay.set_camera(unit)
	var/mob/living/carbon/human/speaker = allocate(/mob/living/carbon/human/consistent, get_step(feed, WEST))
	// The modular signal define is included after unit-test files.
	RegisterSignal(speaker, "atom_tts_cast", PROC_REF(on_tts))
	speaker.say("Drone camera speech", ignore_spam = TRUE)
	TEST_ASSERT_EQUAL(length(heard), 1, "A real say near the drone must reach the distant operator.")
	TEST_ASSERT_EQUAL(heard[1], "Drone camera speech", "Camera speech must not be muffled by the operator's physical distance.")
	TEST_ASSERT_EQUAL(length(tts_local), 1, "Remote speech must request TTS220 playback for Tanya.")
	TEST_ASSERT_EQUAL(tts_local[1], FALSE, "Camera audio must be private playback, not positioned at the distant body.")
	relay.camera_eye.Hear(speaker, speaker.get_selected_language(), "Radio", FREQ_CENTCOM, null, null, list(), list(), MESSAGE_RANGE)
	TEST_ASSERT_EQUAL(length(heard), 1, "The camera must not retransmit nearby radio traffic.")
	speaker.forceMove(get_step(get_step(feed, WEST), WEST))
	relay.operator.eavesdrop_range = 0
	relay.camera_eye.Hear(speaker, speaker.get_selected_language(), "Distant whisper", null, null, null, list(), list(WHISPER_MODE = TRUE), WHISPER_RANGE)
	TEST_ASSERT_EQUAL(length(heard), 1, "A whisper outside camera hearing range must remain private.")
	relay.operator.eavesdrop_range = initial(relay.operator.eavesdrop_range)
	relay.camera_eye.Hear(speaker, speaker.get_selected_language(), "Whisper", null, null, null, list(), list(WHISPER_MODE = TRUE), WHISPER_RANGE)
	TEST_ASSERT_EQUAL(length(heard), 2, "A nearby whisper can be overheard through the feed.")
	unit.forceMove(relay)
	speaker.say("Disconnected drone", ignore_spam = TRUE)
	TEST_ASSERT_EQUAL(length(heard), 2, "A stowed drone must not keep supplying camera audio.")
	var/obj/item/tanya_normandy_camera/source = allocate(/obj/item/tanya_normandy_camera, feed)
	TEST_ASSERT(source.pair_receiver(relay), "The portable feed must be paired to this relay.")
	source.active = TRUE
	TEST_ASSERT(relay.set_normandy_camera(source), "The active Normandy feed must be selectable.")
	speaker.say("Normandy speech", ignore_spam = TRUE)
	TEST_ASSERT_EQUAL(length(heard), 3, "Portable camera coverage must also carry real speech.")
	TEST_ASSERT_EQUAL(heard[3], "Normandy speech", "The portable feed must preserve the utterance.")
	source.active = FALSE
	speaker.say("Disabled feed", ignore_spam = TRUE)
	TEST_ASSERT_EQUAL(length(heard), 3, "A disabled portable camera must stop transmitting speech immediately.")
	source.active = TRUE
	relay.forceMove(feed)
	speaker.say("No duplicate", ignore_spam = TRUE)
	TEST_ASSERT_EQUAL(length(heard), 4, "Speech audible to the physical body must not be delivered a second time by the camera.")
	relay.forceMove(home)
	relay.clear_camera()
	speaker.say("Camera closed", ignore_spam = TRUE)
	TEST_ASSERT_EQUAL(length(heard), 4, "Closing the camera must end remote hearing.")

/// CentCom doors authorize Tanya's own drones, without expanding an ordinary relay's permissions.
/datum/unit_test/tanya_relay_centcom_access/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/obj/machinery/tanya_relay/centcom/tanya = allocate(/obj/machinery/tanya_relay/centcom, get_step(home, NORTH))
	var/mob/living/basic/tanya_droid/unit = allocate(/mob/living/basic/tanya_droid, get_step(home, EAST))
	var/obj/machinery/door/airlock/door = allocate(/obj/machinery/door/airlock, get_step(home, NORTHEAST))
	door.req_access = list(ACCESS_CENT_GENERAL, ACCESS_CENT_OFFICER)
	TEST_ASSERT(!door.allowed(unit), "An unlinked drone must not gain CentCom access.")
	unit.tanya_ref = WEAKREF(relay)
	TEST_ASSERT(!door.allowed(unit), "Station relay drones must remain unauthorized on CentCom.")
	unit.tanya_ref = WEAKREF(tanya)
	TEST_ASSERT(door.allowed(unit), "A CentCom relay drone must pass the real airlock access check.")
	unit.tanya_ref = null
	TEST_ASSERT(!door.allowed(unit), "Clearing the owning relay must revoke the extra access.")

/// Holding admin rights in a living body must not grant membership in a private squad channel.
/datum/unit_test/tanya_relay_network_admin_privacy
	var/datum/client_interface/living_admin

/datum/unit_test/tanya_relay_network_admin_privacy/Destroy()
	GLOB.admins -= living_admin
	living_admin = null
	return ..()

/datum/unit_test/tanya_relay_network_admin_privacy/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	var/mob/living/carbon/human/avatar = allocate(/mob/living/carbon/human/consistent, get_step(home, EAST))
	living_admin = allocate(/datum/client_interface)
	living_admin.mob = avatar
	avatar.mock_client = living_admin
	GLOB.admins += living_admin
	TEST_ASSERT(!(avatar in relay.network_recipients()), "A living administrator outside the squad must not receive its network messages.")
