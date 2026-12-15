/**
 * # Energy Katana
 *
 * The space ninja's katana.
 *
 * The katana that only space ninja spawns with.  Comes with 30 force and throwforce, along with a signature special jaunting system.
 * Upon clicking on a tile when right clicking, the user will teleport to that tile, assuming their target was not dense.
 * The katana has 3 dashes stored at maximum, and upon using the dash, it will return 20 seconds after it was used.
 * It also has a special feature where if it is tossed at a space ninja who owns it (determined by the ninja suit), the ninja will catch the katana instead of being hit by it.
 *
 */
/obj/item/energy_katana
	name = "energy katana"
	desc = "A katana infused with strong energy."
	desc_controls = "ПКМ для скачка."
	icon = 'icons/obj/weapons/sword.dmi'
	icon_state = "energy_katana"
	inhand_icon_state = "energy_katana"
	worn_icon_state = "energy_katana"
	icon_angle = 35
	lefthand_file = 'icons/mob/inhands/weapons/swords_lefthand.dmi'
	righthand_file = 'icons/mob/inhands/weapons/swords_righthand.dmi'
	force = 30
	throwforce = 30
	block_chance = 50
	armour_penetration = 50
	w_class = WEIGHT_CLASS_BULKY
	hitsound = 'sound/items/weapons/bladeslice.ogg'
	pickup_sound = 'sound/items/unsheath.ogg'
	drop_sound = 'sound/items/sheath.ogg'
	block_sound = 'sound/items/weapons/block_blade.ogg'
	attack_verb_continuous = list("attacks", "slashes", "slices", "tears", "lacerates", "rips", "dices", "cuts")
	attack_verb_simple = list("attack", "slash", "slice", "tear", "lacerate", "rip", "dice", "cut")
	slot_flags = ITEM_SLOT_BACK|ITEM_SLOT_BELT
	sharpness = SHARP_EDGED
	max_integrity = 200
	resistance_flags = LAVA_PROOF | FIRE_PROOF | ACID_PROOF
	item_flags = NEEDS_PERMIT
	var/datum/effect_system/basic/spark_spread/spark_system
	var/datum/action/innate/dash/ninja/jaunt

/obj/item/energy_katana/Initialize(mapload)
	. = ..()
	jaunt = new(src)
	spark_system = new(src, 5, FALSE)
	spark_system.attach(src)

/obj/item/energy_katana/ranged_interact_with_atom_secondary(atom/interacting_with, mob/living/user, list/modifiers)
	if(isliving(interacting_with))
		jaunt.attack_teleport(user, interacting_with)
		return ITEM_INTERACT_SUCCESS
	if(jaunt.teleport(user, interacting_with))
		return ITEM_INTERACT_SUCCESS
	return NONE

/obj/item/energy_katana/equipped(mob/user, slot, initial)
	. = ..()
	if(!QDELETED(jaunt))
		jaunt.Grant(user, src)

/obj/item/energy_katana/dropped(mob/user)
	. = ..()
	if(!QDELETED(jaunt))
		jaunt.Remove(user)

/obj/item/energy_katana/Destroy()
	QDEL_NULL(spark_system)
	QDEL_NULL(jaunt)
	return ..()

/// Clan-issued blades recognize their operator; ordinary salvage katanas keep their original handling.
/obj/item/energy_katana/spider_clan
	desc = "Энергетическая катана клана Паука. Рукоять распознаёт наёмника и ранит постороннего."
	desc_controls = "ПКМ по цели — энергорывок. Активируйте катану в руке для смены удара. Удерживайте клавишу «Парирование катаной» (Shift+G) или нажмите ПКМ по катане в руке для защитной стойки."
	icon = 'icons/obj/antags/ninja/gear.dmi'
	icon_state = "energy_katana_green"
	inhand_icon_state = "energy_katana_green"
	worn_icon_state = "energy_katana_green"
	worn_icon = 'icons/obj/antags/ninja/katana_worn.dmi'
	lefthand_file = 'icons/obj/antags/ninja/katana_lefthand.dmi'
	righthand_file = 'icons/obj/antags/ninja/katana_righthand.dmi'
	force = 40
	throwforce = 20
	block_chance = 0
	var/cleaving = FALSE
	/// Only the held clan blade can intercept attacks during this five-second stance.
	var/parry_timer
	var/parry_started
	COOLDOWN_DECLARE(parry_recovery)
	var/static/list/dash_cursors = list(
		'icons/effects/mouse_pointers/ninja_cursor_off.dmi',
		'icons/effects/mouse_pointers/ninja_cursor_one.dmi',
		'icons/effects/mouse_pointers/ninja_cursor_two.dmi',
		'icons/effects/mouse_pointers/ninja_cursor_three.dmi',
	)

/obj/item/energy_katana/spider_clan/Initialize(mapload)
	. = ..()
	RegisterSignals(jaunt, list(COMSIG_DASH_ACTION_DASHED, COMSIG_DASH_ACTION_CHARGED), PROC_REF(update_dash_cursor))

/obj/item/energy_katana/spider_clan/proc/update_dash_cursor()
	SIGNAL_HANDLER
	var/mob/living/holder = loc
	if(!istype(holder) || !holder.is_holding(src) || !IS_SPACE_NINJA(holder))
		return
	var/obj/item/mod/control/pre_equipped/ninja/suit = holder.get_item_by_slot(ITEM_SLOT_BACK)
	if(istype(suit))
		suit.refresh_combat_hud()
	var/client/client = holder.client
	if(client && (!client.mouse_override_icon || (client.mouse_override_icon in dash_cursors)))
		client.mouse_override_icon = dash_cursors[1 + clamp(jaunt.current_charges, 0, jaunt.max_charges)]
		holder.update_mouse_pointer()

/obj/item/energy_katana/spider_clan/proc/clear_dash_cursor(mob/user)
	if(user?.client && (user.client.mouse_override_icon in dash_cursors))
		user.client.mouse_override_icon = null
		user.update_mouse_pointer()

/obj/item/energy_katana/spider_clan/equipped(mob/living/user, slot, initial)
	. = ..()
	if(slot == ITEM_SLOT_HANDS && IS_SPACE_NINJA(user))
		RegisterSignal(user, COMSIG_MOB_LOGIN, PROC_REF(update_dash_cursor))
		RegisterSignal(user, COMSIG_KB_HUMAN_KATANA_PARRY, PROC_REF(start_parry))
		RegisterSignal(user, DEACTIVATE_KEYBIND(COMSIG_KB_HUMAN_KATANA_PARRY), PROC_REF(release_parry))
		ADD_TRAIT(user, TRAIT_PUSHIMMUNE, REF(src))
		update_dash_cursor()

/obj/item/energy_katana/spider_clan/dropped(mob/living/user)
	stop_parry(user)
	clear_dash_cursor(user)
	UnregisterSignal(user, list(COMSIG_MOB_LOGIN, COMSIG_KB_HUMAN_KATANA_PARRY, DEACTIVATE_KEYBIND(COMSIG_KB_HUMAN_KATANA_PARRY)))
	REMOVE_TRAIT(user, TRAIT_PUSHIMMUNE, REF(src))
	return ..()

/obj/item/energy_katana/spider_clan/Destroy()
	if(isliving(loc))
		var/mob/living/holder = loc
		stop_parry(holder)
		clear_dash_cursor(holder)
		REMOVE_TRAIT(holder, TRAIT_PUSHIMMUNE, REF(src))
	return ..()

/obj/item/energy_katana/spider_clan/attack_self_secondary(mob/user, list/modifiers)
	if(parry_timer)
		stop_parry(user)
	else
		start_parry(user)
	return SECONDARY_ATTACK_CANCEL_ATTACK_CHAIN

/obj/item/energy_katana/spider_clan/proc/start_parry(mob/living/user)
	SIGNAL_HANDLER
	if(!IS_SPACE_NINJA(user) || !user.is_holding(src) || user.stat || user.incapacitated || !COOLDOWN_FINISHED(src, parry_recovery))
		return NONE
	if(!parry_timer)
		parry_started = world.time
		parry_timer = addtimer(CALLBACK(src, PROC_REF(stop_parry), user), 5 SECONDS, TIMER_STOPPABLE)
		user.changeNext_move(0.8 SECONDS)
		user.balloon_alert(user, "защитная стойка")
		user.throw_alert(REF(src), /atom/movable/screen/alert/spider_parry)
		START_PROCESSING(SSfastprocess, src)
	return COMSIG_KB_ACTIVATED

/obj/item/energy_katana/spider_clan/proc/release_parry(mob/living/user)
	SIGNAL_HANDLER
	stop_parry(user)

/obj/item/energy_katana/spider_clan/proc/stop_parry(mob/living/user)
	if(!parry_timer)
		return
	deltimer(parry_timer)
	parry_timer = null
	STOP_PROCESSING(SSfastprocess, src)
	COOLDOWN_START(src, parry_recovery, 2 SECONDS)
	user?.clear_alert(REF(src))

/atom/movable/screen/alert/spider_parry
	name = "Парирование"
	desc = "Катана в защитной стойке. Парирование расходует выносливость."
	icon = 'icons/mob/actions/actions_ninja.dmi'
	icon_state = "spider_red"

/obj/item/energy_katana/spider_clan/process(seconds_per_tick)
	var/mob/living/holder = loc
	if(!istype(holder) || !holder.is_holding(src) || holder.incapacitated)
		stop_parry(istype(holder) ? holder : null)
		return PROCESS_KILL
	holder.adjust_stamina_loss(5 * seconds_per_tick)

/obj/item/energy_katana/spider_clan/hit_reaction(mob/living/carbon/human/owner, atom/movable/hitby, attack_text, final_block_chance, damage, attack_type, damage_type)
	if(!parry_timer || owner != loc || !owner.is_holding(src) || owner.incapacitated || attack_type == OVERWHELMING_ATTACK)
		return FALSE
	var/obj/item/incoming = hitby
	var/penetration = istype(incoming) ? max(incoming.armour_penetration, 0) : 0
	if(penetration >= 100)
		return FALSE
	owner.adjust_stamina_loss(2 + 0.5 * (damage + penetration))
	if(owner.get_stamina_loss() >= 100)
		stop_parry(owner)
		return FALSE
	if(attack_type == MELEE_ATTACK && istype(incoming) && world.time <= parry_started + 1 SECONDS)
		var/mob/living/attacker = incoming.loc
		if(istype(attacker) && attacker != owner && attacker.is_holding(incoming))
			attacker.Knockdown(2 SECONDS)
	playsound(owner, attack_type == PROJECTILE_ATTACK ? SFX_RICOCHET : 'sound/items/weapons/parry.ogg', 60, TRUE)
	owner.visible_message(span_danger("[owner] парирует [attack_text] катаной!"))
	return TRUE

/obj/item/energy_katana/spider_clan/proc/set_blade_color(blade_color)
	icon_state = "energy_katana_[blade_color]"
	inhand_icon_state = icon_state
	worn_icon_state = icon_state
	update_appearance()
	update_slot_icon()
	if(istype(loc, /obj/item/storage/belt/sheath/ninja))
		loc.update_appearance(UPDATE_ICON_STATE)

/obj/item/energy_katana/spider_clan/pickup(mob/living/user)
	. = ..()
	if(ishuman(user) && !IS_SPACE_NINJA(user))
		var/obj/item/bodypart/hand = user.get_active_hand()
		if(hand)
			user.apply_damage(20, BRUTE, hand)
			to_chat(user, span_userdanger("При касании катана обжигает вам ладонь!"))

/obj/item/energy_katana/spider_clan/proc/check_operator(mob/living/user)
	if(IS_SPACE_NINJA(user) || iscyborg(user))
		return TRUE
	var/obj/item/bodypart/hand = user.get_active_hand()
	if(hand?.dismember())
		user.visible_message(span_danger("Защита катаны отсекает руку [user.declent_ru(GENITIVE)]!"))
	return FALSE

/obj/item/energy_katana/spider_clan/ranged_interact_with_atom_secondary(atom/interacting_with, mob/living/user, list/modifiers)
	if(!check_operator(user))
		return ITEM_INTERACT_BLOCKING
	return ..()

/obj/item/energy_katana/spider_clan/attack(mob/living/target_mob, mob/living/user, list/modifiers, list/attack_modifiers)
	if(!check_operator(user))
		return TRUE
	return ..()

/obj/item/energy_katana/spider_clan/attack_self(mob/user, modifiers)
	cleaving = !cleaving
	balloon_alert(user, cleaving ? "размашистый удар" : "одиночный удар")

/obj/item/energy_katana/spider_clan/afterattack(atom/target, mob/user, list/modifiers, list/attack_modifiers)
	. = ..()
	if(!cleaving || !isliving(target) || user == target || !IS_SPACE_NINJA(user) || LAZYACCESS(attack_modifiers, "cleave"))
		return
	var/facing = get_dir(user, target)
	if(!facing)
		return
	LAZYSET(attack_modifiers, "cleave", TRUE)
	user.changeNext_move(CLICK_CD_MELEE * 1.75)
	for(var/angle in list(-45, 45))
		var/turf/side = get_step(user, turn(facing, angle))
		for(var/mob/living/other in side)
			if(other != target && other.IsReachableBy(user, reach))
				melee_attack_chain(user, other, modifiers, attack_modifiers)

/datum/action/innate/dash/ninja
	current_charges = 3
	max_charges = 3
	charge_rate = 200
	beam_length = 1 SECONDS
	recharge_sound = null

/datum/action/innate/dash/ninja/GiveAction(mob/viewer) //this action should be invisible, as its handled by right-click
	return

/datum/action/innate/dash/ninja/HideFrom(mob/viewer)
	return

/// Teleports to a tile adjacent to a mob, then attacks it
/datum/action/innate/dash/ninja/proc/attack_teleport(mob/living/user, mob/living/stabbing)
	var/list/turf/line = get_line(user, stabbing)
	var/obj/item/sword = target
	if(length(line) <= 1 || !teleport(user, line[length(line) - 1])) // teleports to the second last turf, should be adjacent to the target
		return
	if(!stabbing.IsReachableBy(user, sword?.reach))
		return
	sword.melee_attack_chain(user, stabbing)
	if(prob(5) && check_holidays(APRIL_FOOLS))
		user.say("Heh, nothin' personnel kid!", forced = "*teleports behind you**")
