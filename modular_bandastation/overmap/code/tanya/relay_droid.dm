/mob/living/basic/tanya_operator
	name = "оператор реле"
	icon = 'modular_bandastation/overmap/icons/droid_relay.dmi'
	icon_state = "operator"
	icon_living = "operator"
	icon_dead = "operator"
	density = FALSE
	habitable_atmos = null
	unsuitable_cold_damage = 0
	unsuitable_heat_damage = 0
	/// Physical home and command interface.
	var/datum/weakref/tanya_ref
	/// The operator keeps CentCom communications while watching a remote camera.
	var/obj/item/radio/internal_radio

/mob/living/basic/tanya_operator/add_tts_component()
	AddComponent(/datum/component/tts_component, /datum/tts_seed/silero/katarina)

/mob/living/basic/tanya_operator/Initialize(mapload, obj/machinery/tanya_relay/relay)
	. = ..()
	if(QDELETED(relay))
		return INITIALIZE_HINT_QDEL
	tanya_ref = WEAKREF(relay)
	internal_radio = new /obj/item/radio/headset/headset_cent(src)
	ADD_TRAIT(src, TRAIT_IMMOBILIZED, INNATE_TRAIT)
	RegisterSignal(src, COMSIG_MOB_CLICKON, PROC_REF(capture_click))
	RegisterSignal(src, COMSIG_MOB_LOGOUT, PROC_REF(end_camera))
	GRANT_ACTION(/datum/action/innate/tanya_open)
	GRANT_ACTION(/datum/action/innate/tanya_hivemind)
	GRANT_ACTION(/datum/action/innate/tanya_cameras)
	GRANT_ACTION(/datum/action/innate/tanya_droid_speech)
	ADD_TRAIT(src, TRAIT_SILICON_ACCESS, INNATE_TRAIT)
	ADD_TRAIT(src, TRAIT_MEDICAL_HUD, INNATE_TRAIT)
	ADD_TRAIT(src, TRAIT_SECURITY_HUD, INNATE_TRAIT)

/mob/living/basic/tanya_operator/Destroy()
	QDEL_NULL(internal_radio)
	tanya_ref = null
	return ..()

/mob/living/basic/tanya_operator/Login()
	. = ..()
	if(!. || !client)
		return
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	if(QDELETED(relay))
		return
	if(loc != relay)
		forceMove(relay)
	relay.clear_camera()
	reset_perspective()
	update_action_buttons(reload_screen = TRUE)

/mob/living/basic/tanya_operator/ghostize(can_reenter_corpse = TRUE, forced = FALSE)
	if(client)
		// The relay's windows belong to the operator body and must not transfer to the observer.
		SStgui.close_user_uis(src)
	return ..()

/mob/living/basic/tanya_operator/proc/capture_click(datum/source, atom/target, list/modifiers)
	SIGNAL_HANDLER
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	relay?.handle_tactical_click(target, modifiers)
	return COMSIG_MOB_CANCEL_CLICKON

/mob/living/basic/tanya_operator/proc/end_camera()
	SIGNAL_HANDLER
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	relay?.clear_camera()

/mob/living/basic/tanya_droid
	name = "Delta-817"
	desc = "Под аккуратной формой угадываются жёсткие контуры механического корпуса. Холодный взгляд этой женщины даёт понять, что к ней лучше не лезть."
	icon = 'modular_bandastation/overmap/icons/droid_relay.dmi'
	icon_state = "droid"
	icon_living = "droid"
	icon_dead = "droid_dead"
	/// Sprite displayed while the chassis is in ordinary mode.
	var/normal_mode_icon = 'modular_bandastation/overmap/icons/droid_relay_normal.dmi'
	var/normal_mode_icon_state = "817 base"
	/// Sprite displayed in combat mode. Some chassis use a different sheet.
	var/combat_mode_icon = 'modular_bandastation/overmap/icons/droid_relay_combat.dmi'
	var/combat_mode_icon_state = "817 combat"
	/// Examine description displayed while combat mode is active.
	var/combat_mode_desc = "Сине-красная броня сразу бросается в глаза. Из-под шлема она смотрит холодно и спокойно. Одного её взгляда хватает, чтобы захотелось освободить проход."
	/// Pending change between normal and combat mode.
	var/combat_mode_timer
	gender = FEMALE
	mob_biotypes = MOB_ROBOTIC
	health = 150
	maxHealth = 150
	lighting_cutoff = LIGHTING_CUTOFF_FULLBRIGHT
	melee_damage_lower = 12
	melee_damage_upper = 15
	// Reinforced airlocks deflect weaker hits.
	obj_damage = 35
	melee_attack_cooldown = 1.5 SECONDS
	attack_verb_continuous = "strikes"
	attack_verb_simple = "strike"
	attack_sound = SFX_PUNCH
	attack_vis_effect = ATTACK_EFFECT_PUNCH
	habitable_atmos = null
	minimum_survivable_temperature = TCMB
	physiology = list(STAMINA = 0)
	combat_mode = FALSE
	speed = 0 // Use the ordinary run/walk delay without a basic-mob speed penalty.
	ai_controller = /datum/ai_controller/basic_controller/tanya_droid
	/// Installation which owns this body and its communications.
	var/datum/weakref/tanya_ref
	/// Orbit affiliation of a wreck after its command link is cleared on death.
	var/datum/weakref/wreck_relay_ref
	/// Sector entered on the last launch.
	var/datum/weakref/sector_ref
	/// Map site entered by a remote launch.
	var/datum/weakref/site_ref
	/// True while a supply pod is delivering the body.
	var/in_transit = FALSE
	/// True while reserved for a guest poll.
	var/polling = FALSE
	/// External item authorized for the carrier's current pickup attempt.
	var/obj/item/pickup_target
	/// True while the self-destruct countdown is running.
	var/detonating = FALSE
	/// Last autonomous order, shown on the console.
	var/order = "hold"
	/// Original point of a move order, available for one adjustment at arrival.
	var/turf/move_anchor
	/// Endpoints of the current patrol.
	var/turf/patrol_first
	/// Endpoints of the current patrol.
	var/turf/patrol_second

/mob/living/basic/tanya_droid/add_tts_component()
	AddComponent(/datum/component/tts_component, /datum/tts_seed/silero/katarina)

/mob/living/basic/tanya_droid/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/dextrous, hands_count = 1, hud_type = /datum/hud/dextrous/tanya)
	AddElement(/datum/element/relay_attackers)
	AddComponent(/datum/component/basic_inhands)
	RegisterSignal(src, COMSIG_ATOM_WAS_ATTACKED, PROC_REF(on_relay_attacked))
	RegisterSignal(src, COMSIG_USER_PRE_ITEM_ATTACK, PROC_REF(validate_combat_attack))
	RegisterSignal(src, COMSIG_MOB_CYCLE_HAND, PROC_REF(block_single_hand_cycle))
	RegisterSignal(src, COMSIG_LIVING_PRE_MOB_BUMP, PROC_REF(block_relay_move_bump))
	GRANT_ACTION(/datum/action/innate/tanya_hivemind)
	GRANT_ACTION(/datum/action/innate/tanya_return)
	GRANT_ACTION(/datum/action/cooldown/tanya_grasp)
	GRANT_ACTION(/datum/action/innate/tanya_tasks)
	ADD_TRAIT(src, TRAIT_MEDICAL_HUD, INNATE_TRAIT)
	ADD_TRAIT(src, TRAIT_SECURITY_HUD, INNATE_TRAIT)
	initialize_modules()
	add_inner_armor(/datum/armor/tanya_droid)
	update_appearance()

/mob/living/basic/tanya_droid/look_dead()
	icon = initial(icon)
	return ..()

/mob/living/basic/tanya_droid/look_alive()
	. = ..()
	update_appearance()

/mob/living/basic/tanya_droid/proc/block_single_hand_cycle()
	SIGNAL_HANDLER
	if(get_num_hand_slots() <= 1)
		return COMPONENT_BLOCK_CYCLE

/// Keep autonomous movement orders from swapping or pushing allied chassis out of position.
/mob/living/basic/tanya_droid/proc/block_relay_move_bump(datum/source, mob/living/basic/tanya_droid/bumping)
	SIGNAL_HANDLER
	if(istype(bumping) && tanya_ref && bumping.tanya_ref == tanya_ref && bumping.order == "move" && bumping.can_receive_relay_order())
		return COMPONENT_LIVING_BLOCK_PRE_MOB_BUMP

/mob/living/basic/tanya_droid/can_hold_items(obj/item/item)
	return (!item || item == pickup_target || is_holding(item) || (item in modules) || istype(item, /obj/item/tanya_beacon)) && ..()

/mob/living/basic/tanya_droid/get_access()
	. = ..() | SSid_access.accesses_by_region[REGION_ALL_STATION]
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	if(istype(relay, /obj/machinery/tanya_relay/centcom))
		. |= SSid_access.accesses_by_region[REGION_CENTCOM]

/mob/living/basic/tanya_droid/put_in_hand_check(obj/item/item)
	return can_hold_items(item) && ..()

/mob/living/basic/tanya_droid/death(gibbed)
	if(tanya_ref)
		wreck_relay_ref = tanya_ref
	cancel_combat_mode_transition()
	clear_module_actions()
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	relay?.release_control(src, keep_camera = TRUE)
	. = ..()
	update_appearance(UPDATE_OVERLAYS)

/mob/living/basic/tanya_droid/ghostize(can_reenter_corpse = TRUE, forced = FALSE)
	. = ..()
	if(. && !can_reenter_corpse)
		var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
		relay?.release_control(src)

/mob/living/basic/tanya_droid/Destroy()
	cancel_combat_mode_transition()
	if(module_client)
		UnregisterSignal(module_client, COMSIG_CLIENT_MOUSEUP)
		module_client = null
	clear_module_actions()
	QDEL_LIST(modules)
	QDEL_NULL(internal_radio)
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	relay?.release_control(src, keep_camera = TRUE)
	tanya_ref = null
	sector_ref = null
	site_ref = null
	patrol_first = null
	patrol_second = null
	return ..()

/// Whether the deployed body can execute directives from the relay.
/mob/living/basic/tanya_droid/proc/can_receive_relay_order()
	return !QDELETED(src) && !client && !key && !mind && !polling && !in_transit && !detonating && ai_controller && stat == STABLE && isturf(loc)

/// Check whether this droid can see and damage the target of an autonomous attack.
/mob/living/basic/tanya_droid/proc/can_attack_relay_target(atom/target)
	if(!combat_mode || combat_mode_timer || !ai_controller)
		return FALSE
	var/datum/targeting_strategy/strategy = GET_TARGETING_STRATEGY(/datum/targeting_strategy/basic/tanya_droid)
	return strategy?.is_valid_target(src, target, ai_controller.max_target_distance, ai_controller) || FALSE

/// Clear both the order and any running path.
/mob/living/basic/tanya_droid/proc/clear_order()
	clear_combat_intent()
	order = "hold"
	move_anchor = null
	patrol_first = null
	patrol_second = null
	ai_controller?.cancel_current_plan()
	ai_controller?.clear_blackboard_key(BB_CURRENT_PET_TARGET)
	ai_controller?.set_behavior_tree_override(SUBPLAN_ID_PET_COMMAND, null)

/// Issue a path or combat directive to an unoccupied autonomous body.
/mob/living/basic/tanya_droid/proc/receive_order(command, atom/target, turf/first)
	if(!can_receive_relay_order())
		return FALSE
	var/datum/bt_node/subtree/subtree_type
	switch(command)
		if("hold")
			clear_order()
			return TRUE
		if("move")
			if(!isturf(target))
				return FALSE
			subtree_type = /datum/bt_node/subtree/pet_command/move_to
		if("follow")
			if(!isliving(target) || target == src)
				return FALSE
			subtree_type = /datum/bt_node/subtree/pet_command/follow
		if("patrol")
			if(!isturf(target) || !first || first == target)
				return FALSE
			subtree_type = /datum/bt_node/subtree/tanya_patrol
		if("attack")
			if(!can_attack_relay_target(target))
				return FALSE
			clear_order()
			start_combat_order(target)
			return TRUE
		else
			return FALSE
	clear_order()
	patrol_first = first
	patrol_second = command == "patrol" ? target : null
	set_relay_order(command, first || target, subtree_type)
	return TRUE

/// Give occupants a visible countdown and commit to destroying only this body.
/mob/living/basic/tanya_droid/proc/arm_self_destruct(mob/issuer)
	if(detonating || in_transit || stat == DEAD || !isturf(loc))
		return
	detonating = TRUE
	cancel_combat_mode_transition()
	clear_module_actions()
	to_chat(src, span_danger("Самоуничтожение через 3 секунды!"))
	visible_message(span_warning("[src] подаёт сигнал самоуничтожения."))
	log_game("[key_name(issuer)] armed [src] for self-destruct at [AREACOORD(src)].")
	addtimer(CALLBACK(src, PROC_REF(self_destruct)), 3 SECONDS)

/mob/living/basic/tanya_droid/proc/self_destruct()
	if(stat == DEAD || !isturf(loc) || in_transit)
		detonating = FALSE
		return
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	relay?.release_control(src, keep_camera = TRUE)
	explosion(src, light_impact_range = 1, flame_range = 0, flash_range = 1, explosion_cause = src)
	gib()

/datum/ai_controller/basic_controller/tanya_droid
	behavior_tree_json = null
	behavior_nodes = list(/datum/bt_node/subtree/tanya_order)
	ai_traits = DEFAULT_AI_FLAGS | RUN_WHILE_UNWATCHED
	ai_movement = /datum/ai_movement/jps/tanya_droid
	blackboard = alist(
		BB_PET_TARGETING_STRATEGY = /datum/targeting_strategy/basic/tanya_droid,
		BB_TARGET_MINIMUM_STAT = HARD_CRIT,
	)

/datum/ai_movement/jps/tanya_droid
	maximum_length = AI_BOT_PATH_LENGTH

/datum/ai_controller/basic_controller/tanya_droid/update_speed(mob/living/basic_mob)
	. = ..()
	var/datum/move_loop/has_target/jps/route = GLOB.move_manager.processing_on(basic_mob, SSai_movement)
	if(route?.extra_info == src)
		route.set_delay(movement_delay)

/datum/bt_node/subtree/tanya_order
	override_id = SUBPLAN_ID_PET_COMMAND

/datum/bt_node/subtree/tanya_order/tick(datum/ai_controller/controller, seconds_per_tick)
	var/mob/living/basic/tanya_droid/unit = controller.pawn
	if(!unit.can_receive_relay_order())
		if(override_node?.has_active_descendants())
			controller.cancel_current_plan()
		return BT_FAILURE
	unit.update_combat_order()
	if(!override_node)
		return BT_FAILURE
	// A replaced subtree starts next tick; its decorators see this tick as cancelled.
	if(controller.cancelled_during_tick)
		return BT_RUNNING
	var/atom/target = controller.blackboard[BB_CURRENT_PET_TARGET]
	if(QDELETED(target))
		. = BT_FAILURE
	else
		if(unit.order == "move" && unit.move_anchor && get_dist(unit, target) == 1)
			for(var/mob/occupant in target)
				if(!occupant.density)
					continue
				unit.adjust_blocked_move_stop()
				return BT_RUNNING
		. = ..()
	if(unit.combat_priority && . != BT_RUNNING)
		unit.finish_engagement(. == BT_FAILURE)
	else if(. == BT_FAILURE || (. == BT_SUCCESS && unit.order == "move"))
		unit.clear_order()

/// Take a nearby free slot once if somebody occupies the assigned stop while we approach.
/mob/living/basic/tanya_droid/proc/adjust_blocked_move_stop()
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	var/turf/anchor = move_anchor
	move_anchor = null
	var/turf/stop = relay?.find_move_stop(src, anchor, RANGE_TURFS(2, anchor), relay.reserved_move_stops(list(src)))
	if(stop && stop != loc)
		set_relay_order("move", stop, /datum/bt_node/subtree/pet_command/move_to)
	else
		clear_order()

/datum/bt_node/subtree/tanya_patrol/New()
	. = ..()
	root = new /datum/bt_node/ai_behavior/move_to_target/tanya_patrol

/datum/bt_node/ai_behavior/move_to_target/tanya_patrol
	target_key = BB_CURRENT_PET_TARGET
	required_dist = 0

/datum/bt_node/ai_behavior/move_to_target/tanya_patrol/perform(seconds_per_tick, datum/ai_controller/controller)
	. = ..()
	var/mob/living/basic/tanya_droid/unit = controller.pawn
	if(. & AI_BEHAVIOR_SUCCEEDED)
		controller.set_blackboard_key(target_key, tracked_target == unit.patrol_first ? unit.patrol_second : unit.patrol_first)

/datum/targeting_strategy/basic/tanya_droid
	ignore_faction = TRUE

/datum/targeting_strategy/basic/tanya_droid/is_valid_target(mob/living/basic/tanya_droid/unit, atom/target, vision_range, datum/ai_controller/controller)
	if(QDELETED(unit) || QDELETED(target) || unit == target || !isturf(unit.loc) || unit.is_blind())
		return FALSE
	var/obj/machinery/tanya_relay/relay = unit.tanya_ref?.resolve()
	if(!relay || target == relay || target == relay.operator || (target in relay.droids))
		return FALSE
	var/obj/docking_port/mobile/overmap_ship/ship = relay.linked_ship()
	if(ship?.is_in_shuttle_bounds(unit) || ship?.is_in_shuttle_bounds(target))
		return FALSE
	if(isnull(vision_range))
		vision_range = unit.ai_controller.max_target_distance
	if(isliving(target))
		return ..(unit, target, vision_range, controller)
	if(istype(target, /turf/closed/wall))
		var/obj/item/weapon = unit.autonomous_weapon
		return (isgun(weapon) || istype(weapon, /obj/item/melee/energy/blade)) && unit.z == target.z \
			&& (WEAKREF(target) in relay.hostile_targets) && relay.valid_attack_mark(target) && can_see(unit, target, vision_range)
	if(!isobj(target) || !isturf(target.loc) || unit.z != target.z || unit.see_invisible < target.invisibility)
		return FALSE
	var/obj/obstacle = target
	if(!obstacle.uses_integrity || !obstacle.get_integrity() || (obstacle.resistance_flags & INDESTRUCTIBLE))
		return FALSE
	if(isitem(obstacle) && !(obstacle.obj_flags & CAN_BE_HIT))
		return FALSE
	if(!isgun(unit.autonomous_weapon))
		var/damage = unit.autonomous_weapon?.force || unit.obj_damage || unit.melee_damage_upper
		if(damage <= 0 || damage < obstacle.damage_deflection || PENETRATE_ARMOUR(obstacle.get_armor_rating(MELEE), unit.armour_penetration) >= 100)
			return FALSE
	return !obstacle.IsObscured() && can_see(unit, obstacle, vision_range)

/datum/action/innate/tanya_open
	name = "Пульт реле"
	desc = "Открыть интерфейс отряда."
	button_icon = 'modular_bandastation/overmap/icons/droid_relay_actions.dmi'
	button_icon_state = "panel"

/datum/action/innate/tanya_open/Activate()
	var/mob/living/basic/tanya_operator/operator = owner
	var/obj/machinery/tanya_relay/relay = operator.tanya_ref?.resolve()
	relay?.ui_interact(operator)

/datum/action/innate/tanya_hivemind
	name = "Канал реле"
	desc = "Передать сообщение по закрытому каналу отряда."
	button_icon = 'modular_bandastation/overmap/icons/droid_relay_actions.dmi'
	button_icon_state = "hivemind"

/datum/action/innate/tanya_hivemind/Activate()
	var/datum/weakref/tanya_ref
	if(istype(owner, /mob/living/basic/tanya_operator))
		var/mob/living/basic/tanya_operator/operator = owner
		tanya_ref = operator.tanya_ref
	else if(istype(owner, /mob/living/basic/tanya_droid))
		var/mob/living/basic/tanya_droid/unit = owner
		tanya_ref = unit.tanya_ref
	var/obj/machinery/tanya_relay/relay = tanya_ref?.resolve()
	relay?.hivemind(owner)

/datum/action/innate/tanya_tasks
	name = "Задачи"
	desc = "Открыть памятку дроида Delta-817."
	button_icon_state = /datum/action/antag_info::button_icon_state
	show_to_observers = FALSE

/datum/action/innate/tanya_tasks/Activate()
	if(!owner?.client)
		return
	var/datum/browser/popup = new(owner, "tanya_droid_tasks", "Задачи Delta-817", 490, 380)
	popup.set_content({"
		<ol>
			<li>Подчиняйтесь всем запросам в такой последовательности:
				<ol>
					<li>Вёрс Нормандия</li>
					<li>Таня - ИИ</li>
					<li>Командирский</li>
				</ol>
			</li>
			<li>Защита жизни Вёрса Нормандии всегда приоритет.</li>
			<li>Вы молчаливые роботы-убийцы, не общайтесь с экипажем и другими личностями без необходимости.</li>
			<li>Вы не испытываете эмоции, вы не танцуете, не ковыряетесь в носу и так далее.</li>
		</ol>
		<p>Для общения по сети у вас есть рация <code>:f</code> или <code>:а</code>, используйте этот канал для общения между собой.
		Также у вас есть канал ЦК <code>:н</code> или <code>:y</code>.</p>
	"})
	popup.open(use_on_close = FALSE)

/datum/action/innate/tanya_return
	name = "Покинуть корпус"
	desc = "Передать управление корпусом обратно автоматике."
	button_icon = 'modular_bandastation/overmap/icons/droid_relay_actions.dmi'
	button_icon = 'modular_bandastation/overmap/icons/relay_hud.dmi'
	button_icon_state = "exit"

/datum/action/innate/tanya_return/IsAvailable(feedback = FALSE)
	var/mob/living/basic/tanya_droid/unit = owner
	var/obj/machinery/tanya_relay/relay = unit?.tanya_ref?.resolve()
	return relay && owner.client && ..()

/datum/action/innate/tanya_return/Activate()
	var/mob/living/basic/tanya_droid/unit = owner
	unit.leave_body()
