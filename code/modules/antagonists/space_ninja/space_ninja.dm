/datum/antagonist/ninja
	name = "\proper Космический Ниндзя"
	antagpanel_category = ANTAG_GROUP_NINJAS
	pref_flag = ROLE_NINJA
	antag_hud_name = "ninja"
	antag_flags = parent_type::antag_flags | ANTAG_SKIP_COMBO_HUD
	hijack_speed = 1
	show_name_in_check_antagonists = TRUE
	show_to_ghosts = TRUE
	mental_conditioning = TRUE
	suicide_cry = "ЗА КЛАН ПАУКА!!"
	preview_outfit = /datum/outfit/ninja_preview
	can_assign_self_objectives = TRUE
	ui_name = "AntagInfoNinja"
	default_custom_objective = "Уничтожьте жизненно важную инфраструктуру станции, оставаясь незамеченным."
	desensitized_modifier = DESENSITIZED_THRESHOLD
	///Whether or not this ninja will obtain objectives
	var/give_objectives = TRUE
	/// Название контракта, выданного кланом.
	var/mission_name

/**
 * Proc that equips the space ninja outfit on a given individual.  By default this is the owner of the antagonist datum.
 *
 * Proc that equips the space ninja outfit on a given individual.  By default this is the owner of the antagonist datum.
 * Arguments:
 * * ninja - The human to receive the gear
 * * Returns a proc call on the given human which will equip them with all the gear.
 */
/datum/antagonist/ninja/proc/equip_space_ninja(mob/living/carbon/human/ninja = owner.current)
	return ninja.equip_species_outfit(/datum/outfit/ninja)

/**
 * Proc that adds the proper memories to the antag datum
 *
 * Proc that adds the ninja starting memories to the owner of the antagonist datum.
 */
/datum/antagonist/ninja/proc/addMemories()
	antag_memory += "Я - элитный наёмник из могущественного клана Паука. <font color='red'><B>КОСМИЧЕСКИЙ НИНДЗЯ</B></font>!<br>"
	antag_memory += "Неожиданность - мое оружие. Тень - моя броня. Без них, Я - ничто.<br>"

/datum/objective/cyborg_hijack
	explanation_text = "Используйте свои перчатки, чтобы конвертировать хотя бы одного киборга, для оказания помощи в ваших задачах."

/datum/objective/door_jack
	///How many doors that need to be opened using the gloves to pass the objective
	var/doors_required = 0

/datum/objective/plant_explosive
	var/area/detonation_location

/datum/objective/security_scramble
	explanation_text = "Используйте перчатки на консоли безопасности хотя бы один раз, чтобы установить арест на всех. Помните, что ИИ будет предупрежден, как только вы начнете!"

/datum/objective/terror_message
	explanation_text = "Используйте свои перчатки на консоли коммуникации, чтобы навлечь на станцию еще одну угрозу. Помните, что ИИ будет предупрежден, как только вы начнете!"

/datum/objective/research_secrets
	explanation_text = "Используйте свои перчатки на сервере РНД, чтобы саботировать исследовательские проекты. Помните, что ИИ будет предупрежден, как только вы начнете!"

/// Prefer a quiet maintenance entrance. A damaged or unusually small station may need another room.
/proc/get_ninja_spawn()
	RETURN_TYPE(/turf)
	var/list/entrances = GLOB.generic_maintenance_landmarks.Copy()
	while(length(entrances))
		var/turf/destination = pick_n_take(entrances)
		if(is_safe_ninja_spawn(destination))
			return destination
	for(var/area/station/room in shuffle(GLOB.areas))
		for(var/turf/open/floor/destination in room.get_turfs_from_all_zlevels())
			if(is_safe_ninja_spawn(destination))
				return destination

/proc/is_safe_ninja_spawn(turf/destination)
	if(!destination || !is_station_level(destination.z) || !istype(get_area(destination), /area/station))
		return FALSE
	if(destination.is_transition_turf() || HAS_TRAIT(destination, TRAIT_NO_TELEPORT))
		return FALSE
	return is_safe_turf(destination, extended_safety_checks = TRUE, no_teleport = TRUE)

/datum/antagonist/ninja/greet()
	. = ..()
	SEND_SOUND(owner.current, sound('sound/music/antag/ninja_greeting.ogg'))
	to_chat(owner.current, span_danger("Я элитный наёмник из могущественного клана Паука!"))
	to_chat(owner.current, span_warning("Неожиданность - мое оружие. Тень - моя броня. Без них, Я - ничто."))
	if(mission_name)
		to_chat(owner.current, span_notice("Контракт клана — [mission_name]."))
	to_chat(owner.current, span_notice("Выберите программы костюма в SpiderOS."))
	owner.announce_objectives()

/datum/antagonist/ninja/can_be_owned(datum/mind/new_owner)
	var/datum/mind/candidate = new_owner || owner
	return ishuman(candidate?.current) && ..()

/// The randomly assigned callsign remains valid if the player cancels or changes bodies.
/datum/antagonist/ninja/proc/choose_callsign(mob/living/carbon/human/operative)
	if(!operative.client)
		return
	var/callsign = sanitize_name(reject_bad_text(tgui_input_text(operative, "Каким именем клан будет называть вас?", "Позывной", operative.real_name, MAX_NAME_LEN)))
	if(callsign && !QDELETED(src) && !QDELETED(operative) && owner?.current == operative && IS_SPACE_NINJA(operative) == src)
		operative.fully_replace_character_name(operative.real_name, callsign)

/datum/antagonist/ninja/ui_static_data(mob/user)
	. = ..()
	.["mission_name"] = mission_name

/datum/antagonist/ninja/on_gain()
	SSmapping.lazy_load_template(LAZY_TEMPLATE_KEY_NINJA_DOJO)
	if(QDELETED(src) || !ishuman(owner?.current))
		return
	var/mob/living/carbon/human/operative = owner.current
	operative.unequip_everything()
	operative.fully_replace_character_name(operative.real_name, "[pick(GLOB.ninja_titles)] [pick(GLOB.ninja_names)]")
	operative.dna.update_dna_identity()
	INVOKE_ASYNC(src, PROC_REF(choose_callsign), operative)
	if(give_objectives)
		assign_clan_mission()
	addMemories()
	equip_space_ninja(owner.current)
	issue_scanner_kits(owner.current)
	owner.current.add_quirk(/datum/quirk/freerunning, announce = FALSE)
	owner.current.add_quirk(/datum/quirk/light_step, announce = FALSE)
	owner.current.mind.set_assigned_role(SSjob.get_job_type(/datum/job/space_ninja))
	return ..()

/datum/antagonist/ninja/admin_add(datum/mind/new_owner,mob/admin)
	if(!choose_admin_contract(admin) || QDELETED(new_owner) || !ishuman(new_owner.current))
		return
	new_owner.set_assigned_role(SSjob.get_job_type(/datum/job/space_ninja))
	new_owner.add_antag_datum(src)
	message_admins("[key_name_admin(admin)] has ninja'ed [key_name_admin(new_owner)].")
	log_admin("[key_name(admin)] has ninja'ed [key_name(new_owner)].")

/datum/antagonist/ninja/on_respawn(mob/new_character)
	equip_space_ninja()
	var/turf/spawnpoint = get_ninja_spawn()
	if(spawnpoint && new_character.forceMove(spawnpoint))
		new /obj/effect/temp_visual/dir_setting/ninja/phase(spawnpoint, new_character.dir)
	return TRUE
