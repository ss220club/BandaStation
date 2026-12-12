/** Проверяет, сохранились ли рабочее ядро и доступ к оборудованию через камеры. */
/mob/living/silicon/ai/proc/can_poll_neural_interface(atom/target)
	if(QDELETED(src) || QDELETED(target) || control_disabled || incapacitated || stat == DEAD)
		return FALSE
	if(!istype(loc, /obj/machinery/ai/data_core))
		return FALSE
	var/obj/machinery/ai/data_core/host = loc
	if(!host.has_power() || (host.machine_stat & (BROKEN | EMPED)))
		return FALSE
	if(!can_see(target) || !can_interact_with(target))
		return FALSE
	var/obj/machinery/machine = target
	if(istype(machine) && ((machine.machine_stat & EMPED) || !machine.can_interact(src)))
		return FALSE
	if(istype(target, /obj/machinery/power/apc))
		var/obj/machinery/power/apc/apc = target
		return apc.can_use(src)
	if(istype(target, /obj/machinery/airalarm))
		var/obj/machinery/airalarm/alarm = target
		return !alarm.aidisabled && !alarm.shorted && alarm.buildstage == AIR_ALARM_BUILD_COMPLETE
	return TRUE

/** Ожидает ответа оборудования вне зоны координатора и повторно проверяет доступ. */
/mob/living/silicon/ai/proc/poll_neural_interface(atom/target)
	if(!decentralized || !istype(loc, /obj/machinery/ai/data_core))
		return TRUE
	if(!istype(target, /obj/machinery) && !istype(target, /obj/item/radio/intercom) && !istype(target, /obj/item/modular_computer))
		return TRUE
	if(!can_poll_neural_interface(target))
		return FALSE
	if(find_subcontroller(get_area(target)))
		return TRUE
	if(LAZYACCESS(do_afters, "neural_interface_poll"))
		return FALSE
	to_chat(src, span_notice("Нет связи с разрешённым координатором ИИ. Подключение к [target.declent_ru(DATIVE)] (1 секунда)..."))
	var/completed = do_after(src, 1 SECONDS, target,
		timed_action_flags = IGNORE_HELD_ITEM | IGNORE_SLOWDOWNS,
		extra_checks = CALLBACK(src, PROC_REF(can_poll_neural_interface), target),
		interaction_key = "neural_interface_poll", cog_icon = null)
	return completed && can_poll_neural_interface(target)
