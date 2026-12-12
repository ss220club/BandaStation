/client
	/// Ограничивает частоту построения схем оборудования в консоли.
	COOLDOWN_DECLARE(ai_node_preview_cooldown)

/** Проверяет, отвечает ли узел и разрешено ли показывать его расположение. */
/obj/machinery/ai/proc/directory_location_known(atom/console)
	var/turf/home = loc
	var/area/room = get_area(home)
	if(!istype(home) || !room || room.skip_minimap_rendering || home.skip_minimap_rendering || invisibility || HAS_TRAIT(src, TRAIT_INVISIBLE_TO_CAMERA))
		return FALSE
	return Adjacent(console) || (has_power() && !(machine_stat & (BROKEN | EMPED)))

/** Показывает только оборудование выбранной сети и известные ей помещения. */
/datum/ai_network/proc/directory_data(atom/console)
	var/list/rows = list()
	for(var/obj/machinery/ai/node as anything in nodes)
		if(QDELETED(node) || !ai_same_debug_environment(console, node))
			continue
		var/responding = node.has_power() && !(node.machine_stat & (BROKEN | EMPED))
		var/known = node.directory_location_known(console)
		var/category = "Узел"
		var/status
		if(istype(node, /obj/machinery/ai/data_core))
			category = "Ядро"
			if(responding)
				status = (node.machine_stat & NOPOWER) ? "На батарее" : node.get_holder_status()
		else if(istype(node, /obj/machinery/ai/server_cabinet))
			category = "Сервер"
			var/obj/machinery/ai/server_cabinet/cabinet = node
			if(responding)
				status = cabinet.get_holder_status()
				if(!status && cabinet.valid_ticks > 0 && cabinet.thermal_factor < 1)
					status = cabinet.thermal_status()
		else if(istype(node, /obj/machinery/ai/network_bridge))
			category = "Ретранслятор"
			var/obj/machinery/ai/network_bridge/bridge = node
			if(responding)
				status = bridge.link_status()
		else if(istype(node, /obj/machinery/ai/master_subcontroller))
			category = "Координатор"
			var/obj/machinery/ai/master_subcontroller/controller = node
			if(responding && !controller.available())
				status = "Координатор недоступен"
		rows += list(list(
			"ref" = REF(node),
			"name" = node.declent_ru(),
			"kind" = category,
			"subnet" = node.ai_subnet ? REF(node.ai_subnet) : null,
			"area" = known ? ai_localized_area(node) : null,
			"status" = responding ? (status || "На связи") : "Нет ответа",
			"attention" = !!status || !responding,
			"previewable" = known,
		))
	return rows

/** Возвращает узел только из текущей сети авторизованного оператора. */
/obj/machinery/computer/ai_resource_distribution/proc/directory_node_for(mob/user, list/params)
	RETURN_TYPE(/obj/machinery/ai)
	if(!authenticated || !user?.client || !can_operate_resources(user) || !istext(params["node"]))
		return
	var/datum/ai_network/network = current_network(user)
	if(QDELETED(network) || params["network"] != REF(network) || params["revision"] != network.resource_policy_revision)
		return
	var/obj/machinery/ai/node = locate(params["node"]) in network.nodes
	if(!QDELETED(node) && ai_same_debug_environment(src, node) && node.directory_location_known(src))
		return node

/** Проверяет обзор узла действующей камерой из выбранной ИИ сети камер. */
/obj/machinery/ai/proc/directory_camera_target(mob/living/silicon/ai/ai)
	RETURN_TYPE(/turf)
	if(QDELETED(ai) || ai.stat == DEAD || ai.incapacitated || ai.control_disabled || ai.aiRestorePowerRoutine || !ai.in_network_core() || QDELETED(ai.eyeobj))
		return
	var/turf/target = get_turf(src)
	if(!target)
		return
	// Кэш видимости обновляется после изменения сети, а переход проверяет камеры сразу.
	var/datum/camerachunk/chunk = SScameras.generate_chunk(target.x, target.y, target.z)
	if(!chunk)
		return
	for(var/z_level in chunk.cameras)
		var/list/cameras_at_level = chunk.cameras[z_level]
		for(var/obj/machinery/camera/camera as anything in cameras_at_level)
			if(!QDELETED(camera) && (ai.network in camera.network) && camera.can_use() && (target in camera.can_see()))
				return target

/** Выдаёт схему только запросившему окну после проверки текущей сети. */
/obj/machinery/computer/ai_resource_distribution/proc/send_network_node_preview(datum/tgui/ui, list/params)
	var/obj/machinery/ai/node = directory_node_for(ui.user, params)
	var/client/client = ui.user?.client
	if(!node)
		return
	var/list/response = list(
		"node" = params["node"],
		"network" = params["network"],
		"revision" = params["revision"],
	)
	var/cooldown_remaining = COOLDOWN_TIMELEFT(client, ai_node_preview_cooldown)
	if(cooldown_remaining > 0)
		response["after_ms"] = (cooldown_remaining / (1 SECONDS)) * 1000
		ui.send_update(list("node_preview_retry" = response))
		return

	COOLDOWN_START(client, ai_node_preview_cooldown, 0.3 SECONDS)
	var/icon/preview = node.directory_preview_icon()
	var/mob/living/silicon/ai/ai = ui.user
	response["image"] = preview ? icon2base64(preview) : null
	response["camera_jump"] = preview && istype(ai) ? !!node.directory_camera_target(ai) : null
	ui.send_update(list("node_preview" = response, "node_preview_retry" = null))

/** Переводит глаз на видимый узел и сохраняет предыдущую позицию камеры. */
/mob/living/silicon/ai/proc/look_at_directory_node(obj/machinery/ai/node)
	var/turf/target = node?.directory_camera_target(src)
	if(!target)
		return FALSE
	ai_tracking_tool.reset_tracking()
	cam_prev = get_turf(eyeobj)
	eyeobj.setLoc(target)
	return TRUE

/** Собирает схему 3×3 из базовых спрайтов в пределах известного помещения. */
/obj/machinery/ai/proc/directory_preview_icon()
	RETURN_TYPE(/icon)
	var/turf/home = loc
	var/area/room = get_area(home)
	if(!istype(home) || !room || room.skip_minimap_rendering || home.skip_minimap_rendering)
		return null
	var/icon/preview = icon('icons/blanks/96x96.dmi', "nothing")
	preview.DrawBox("#101817", 1, 1, 3 * ICON_SIZE_X, 3 * ICON_SIZE_Y)
	for(var/dx in -1 to 1)
		for(var/dy in -1 to 1)
			var/turf/tile = locate(home.x + dx, home.y + dy, home.z)
			if(!tile || get_area(tile) != room || tile.skip_minimap_rendering)
				continue
			var/icon/cell = icon('icons/blanks/32x32.dmi', "nothing")
			cell.DrawBox(tile.density ? "#515954" : "#27322f", 1, 1, ICON_SIZE_X, ICON_SIZE_Y)
			blend_ai_directory_sprite(cell, tile)
			for(var/obj/fixture in tile)
				if(fixture == src || !fixture.anchored || fixture.invisibility || HAS_TRAIT(fixture, TRAIT_INVISIBLE_TO_CAMERA))
					continue
				if(istype(fixture, /obj/machinery/door) || istype(fixture, /obj/structure/window) || istype(fixture, /obj/machinery/computer))
					blend_ai_directory_sprite(cell, fixture)
				else if(istype(fixture, /obj/machinery/ai))
					var/obj/machinery/ai/nearby_node = fixture
					if(ai_network && nearby_node.ai_network == ai_network)
						blend_ai_directory_sprite(cell, fixture)
			if(tile == home)
				blend_ai_directory_sprite(cell, src)
			for(var/obj/structure/ai_ethernet/cable as anything in ai_cables_on_tile(tile))
				if(ai_network && cable.ai_network == ai_network)
					draw_ai_directory_cable(cell, cable.visible_ports(), cable.color)
			preview.Blend(cell, ICON_OVERLAY, (dx + 1) * ICON_SIZE_X + 1, (dy + 1) * ICON_SIZE_Y + 1)
	return preview

/** Показывает направление оптоволокна поверх оборудования, включая диагональные разъёмы. */
/proc/draw_ai_directory_cable(icon/cell, ports, cable_color)
	var/middle = ICON_SIZE_X / 2
	cell.DrawBox(cable_color, middle, middle, middle + 1, middle + 1)
	for(var/direction in GLOB.ai_cable_directions)
		if(!(ports & ai_cable_port(direction)))
			continue
		var/dx = (direction & EAST) ? 1 : ((direction & WEST) ? -1 : 0)
		var/dy = (direction & NORTH) ? 1 : ((direction & SOUTH) ? -1 : 0)
		var/end_x = clamp(middle + dx * middle, 1, ICON_SIZE_X)
		var/end_y = clamp(middle + dy * middle, 1, ICON_SIZE_Y)
		if(!dx || !dy)
			cell.DrawBox(cable_color, min(end_x, middle), min(end_y, middle), min(ICON_SIZE_X, max(end_x, middle) + 1), min(ICON_SIZE_Y, max(end_y, middle) + 1))
			continue
		for(var/step in 1 to middle)
			var/x = clamp(middle + dx * step, 1, ICON_SIZE_X)
			var/y = clamp(middle + dy * step, 1, ICON_SIZE_Y)
			cell.DrawBox(cable_color, x, y, min(ICON_SIZE_X, x + 1), min(ICON_SIZE_Y, y + 1))

/** Рисует базовый спрайт без временных оверлеев и содержимого объекта. */
/proc/blend_ai_directory_sprite(icon/cell, atom/source)
	if(!source.icon)
		return
	var/icon/sprite = icon(source.icon, source.icon_state, source.dir, frame = 1)
	if(sprite.Width() > ICON_SIZE_X || sprite.Height() > ICON_SIZE_Y)
		var/scale = min(ICON_SIZE_X / sprite.Width(), ICON_SIZE_Y / sprite.Height())
		sprite.Scale(max(1, round(sprite.Width() * scale)), max(1, round(sprite.Height() * scale)))
	cell.Blend(sprite, ICON_OVERLAY, 1 + round((ICON_SIZE_X - sprite.Width()) * 0.5), 1 + round((ICON_SIZE_Y - sprite.Height()) * 0.5))
