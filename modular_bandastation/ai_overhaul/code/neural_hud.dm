#define HUD_NEURAL_PANEL "neural_panel"
#define HUD_NEURAL_CORE "neural_core"
#define HUD_NEURAL_CPU "neural_cpu"
#define HUD_NEURAL_RAM "neural_ram"
#define NEURAL_GAUGE_SEGMENTS 8

/** Добавляет кнопку NT/OS и три прибора у середины правого края. */
/datum/hud/ai/proc/add_neural_status(refresh = FALSE)
	if(screen_objects[HUD_NEURAL_PANEL])
		return
	add_screen_object(/atom/movable/screen/ai/neural_panel, HUD_NEURAL_PANEL)
	add_screen_object(/atom/movable/screen/ai/neural_gauge/core, HUD_NEURAL_CORE)
	add_screen_object(/atom/movable/screen/ai/neural_gauge/cpu, HUD_NEURAL_CPU)
	add_screen_object(/atom/movable/screen/ai/neural_gauge/ram, HUD_NEURAL_RAM)
	update_neural_status()
	if(refresh && mymob.client)
		show_hud(hud_version)

/** Снимает один набор показаний для всех приборов владельца HUD. */
/datum/hud/ai/proc/update_neural_status()
	var/mob/living/silicon/ai/ai = mymob
	if(!screen_objects[HUD_NEURAL_PANEL] || !ai.client || !ai.dashboard)
		return
	var/static/list/gauge_keys = list(HUD_NEURAL_CORE, HUD_NEURAL_CPU, HUD_NEURAL_RAM)
	var/list/status = ai.dashboard.status_readout()
	var/list/palette = ai.client.neural_palette()
	for(var/key in gauge_keys)
		var/atom/movable/screen/ai/neural_gauge/gauge = screen_objects[key]
		gauge.update_readout(status, palette)

/** Кнопка панели рядом с нижними кнопками управления камерами. */
/atom/movable/screen/ai/neural_panel
	name = "Нейронная панель ИИ"
	icon_state = "template"
	screen_loc = "BOTTOM+1:6,LEFT+2"

/atom/movable/screen/ai/neural_panel/Initialize(mapload, datum/hud/hud_owner)
	. = ..()
	add_overlay(mutable_appearance('icons/mob/actions/actions_AI.dmi', "ai_core"))

/atom/movable/screen/ai/neural_panel/Click()
	if(..())
		return
	var/mob/living/silicon/ai/ai = get_mob()
	if(ai && usr == ai)
		ai.dashboard?.open_section("overview")

/** Показывает одно число и сегментную шкалу с переходом в NT/OS. */
/atom/movable/screen/ai/neural_gauge
	icon = null
	mouse_opacity = MOUSE_OPACITY_OPAQUE
	maptext_x = 4
	maptext_y = 9
	maptext_width = 66
	maptext_height = 13
	/// Раздел панели, соответствующий показанию.
	var/destination = "overview"
	/// Ключ программы, на которой нужно открыть раздел.
	var/destination_program
	/// Ключ цвета этого показателя в личной палитре.
	var/palette_channel

/atom/movable/screen/ai/neural_gauge/core
	name = "Целостность ядра"
	screen_loc = "EAST-2:18,CENTER:30"
	palette_channel = "core"

/atom/movable/screen/ai/neural_gauge/cpu
	name = "Распределение CPU"
	screen_loc = "EAST-2:18,CENTER:5"
	palette_channel = "cpu"
	destination = "active"

/atom/movable/screen/ai/neural_gauge/ram
	name = "Использование RAM"
	screen_loc = "EAST-2:18,CENTER-1:12"
	palette_channel = "ram"
	destination = "programs"

/atom/movable/screen/ai/neural_gauge/Click()
	if(..())
		return
	var/mob/living/silicon/ai/ai = get_mob()
	if(ai && usr == ai)
		ai.dashboard?.open_section(destination, destination_program)

/** Подбирает текст и заполнение для одного прибора. */
/atom/movable/screen/ai/neural_gauge/proc/update_readout(list/status, list/palette)
	return

/** Переиспользует рисунок для каждого числа заполненных сегментов. */
/atom/movable/screen/ai/neural_gauge/proc/show_readout(label, hint, ratio, warning, list/palette)
	var/static/list/gauges = list()
	palette ||= GLOB.neural_palettes["blue"]
	var/fill_color = warning ? "#efbd79" : palette[palette_channel]
	var/filled = round(clamp(ratio, 0, 1) * NEURAL_GAUGE_SEGMENTS + 0.5)
	var/key = "[palette["id"]]-[fill_color]-[filled]"
	if(!gauges[key])
		var/icon/background = icon('icons/hud/screen_ai.dmi', "template")
		background.Scale(74, 22)
		var/accent = palette["core"]
		background.DrawBox(BlendRGB("#242a31", accent, 0.25), 1, 1, 74, 22)
		background.DrawBox(BlendRGB("#10151c", accent, 0.05), 2, 2, 73, 21)
		var/empty_color = BlendRGB("#262d35", accent, 0.14)
		for(var/segment in 1 to NEURAL_GAUGE_SEGMENTS)
			var/start = 5 + (segment - 1) * 8
			background.DrawBox(segment <= filled ? fill_color : empty_color, start, 4, start + 6, 7)
		gauges[key] = background
	if(icon != gauges[key])
		icon = gauges[key]
	var/text = "<span style='font-family:Tahoma;font-size:7pt;color:[warning ? "#ffce91" : "#e1eaf4"]'>[html_encode(label)]</span>"
	if(maptext != text)
		maptext = text
	if(name != hint)
		name = hint

/atom/movable/screen/ai/neural_gauge/core/update_readout(list/status, list/palette)
	var/integrity = status["integrity_percent"]
	var/intrusion = status["law_alert"]
	var/on_backup_power = status["on_backup_power"]
	var/warning = intrusion || on_backup_power || integrity < 70 || status["core_state"] != "Online"
	destination = intrusion ? "laws" : (on_backup_power ? "power" : "overview")
	var/hint = "[status["core_label"]]. Целостность ядра: [integrity]%."
	if(intrusion)
		hint += " Обнаружено подключение к стойке законов. Нажмите, чтобы открыть директивы."
	else if(on_backup_power)
		hint += " Нажмите, чтобы открыть диагностику питания."
	show_readout("Ядро [integrity]%[warning ? " !" : ""]", hint, integrity / 100, warning, palette)

/atom/movable/screen/ai/neural_gauge/cpu/update_readout(list/status, list/palette)
	var/cpu = round(status["current_cpu"], 0.01)
	var/nominal = status["nominal_cpu"]
	var/throttle_notice = status["cpu_throttle_notice"]
	var/reserved = status["used_cpu"] || 0
	destination = throttle_notice ? "cooling" : "active"
	var/hint = "Доступная мощность CPU: [cpu] из [round(nominal, 0.01)] ТГц. Назначено задачам: [round(reserved * 100)]%."
	if(throttle_notice)
		hint += " [throttle_notice] — открыть охлаждение."
	show_readout("CPU [cpu][throttle_notice ? " ↓" : ""]", hint, reserved, throttle_notice || !cpu, palette)

/atom/movable/screen/ai/neural_gauge/ram/update_readout(list/status, list/palette)
	var/used = status["used_ram"]
	var/capacity = status["current_ram"]
	destination_program = status["memory_fault_program"]
	destination = destination_program ? "active" : "programs"
	var/hint = "RAM: [used] из [capacity] ТБ."
	var/label = "RAM [used]/[capacity]"
	if(destination_program)
		var/code = status["memory_fault_code"]
		var/others = status["memory_fault_count"] - 1
		var/suffix = others ? " +[others]" : ""
		label = "[code] · [used]/[capacity]"
		hint += " [status["memory_fault_notice"]] — открыть [status["memory_fault_label"]] ([status["memory_fault_process"]][suffix])."
	show_readout(label, hint, capacity ? used / capacity : 0, !!destination_program, palette)

#undef HUD_NEURAL_PANEL
#undef HUD_NEURAL_CORE
#undef HUD_NEURAL_CPU
#undef HUD_NEURAL_RAM
#undef NEURAL_GAUGE_SEGMENTS
