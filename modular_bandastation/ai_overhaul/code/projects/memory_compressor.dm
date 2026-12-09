/** Даёт дополнительную RAM, постоянно занимая 15% личного CPU. */
/datum/ai_project/memory_compressor
	name = "Memory Compressor"
	process_name = "memcompd"
	description = "Продвинутый алгоритм сжимает память системного ядра и освобождает 3 ТБ RAM. Требует 15% свободного CPU."
	short_description = "Освобождает 3 ТБ RAM."
	category = AI_PROJECT_EFFICIENCY
	research_cost = 2250
	runtime_cpu_cost = 0.15
	runtime_ram_bonus = 3

/datum/ai_project/memory_compressor/run_project(force_run = FALSE)
	. = ..(force_run)
	if(!.)
		return .
	dashboard.free_ram += runtime_ram_bonus
	dashboard.cpu_usage[name] = runtime_cpu_cost

/datum/ai_project/memory_compressor/stop()
	dashboard.free_ram -= runtime_ram_bonus
	dashboard.cpu_usage[name] = 0
	..()

/datum/ai_project/memory_compressor/can_run()
	. = ..()
	if(!.)
		return
	var/total_cpu_used = 0
	for(var/project_name in dashboard.cpu_usage)
		total_cpu_used += dashboard.cpu_usage[project_name]
	if(total_cpu_used + runtime_cpu_cost <= 1 + 0.00001)
		return TRUE
	to_chat(ai, span_warning("Программа не может быть запущена: требуется 15% свободного CPU!"))
	return FALSE
