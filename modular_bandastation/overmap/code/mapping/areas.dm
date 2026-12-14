/// Only the copied prototype has unlimited power; native shuttle maps retain their settings.
/area/shuttle/overmap_ship
	name = "Корабль"
	requires_power = FALSE
	ambientsounds = list(null)
	ambient_buzz = null

/obj/machinery/power/apc/check_access_list(list/access_list)
	return ..() || has_ship_engineering_access(access_list, ACCESS_ENGINE_EQUIP)

/obj/machinery/airalarm/check_access_list(list/access_list)
	return ..() || has_ship_engineering_access(access_list, ACCESS_ATMOS_EQUIP)

/// Recognize ship engineers on standard equipment and preserve access configured for special equipment.
/obj/machinery/proc/has_ship_engineering_access(list/access_list, default_access)
	if(!length(access_list) || length(req_access) != 1 || req_access[1] != default_access || length(req_one_access))
		return FALSE
	var/area/location = get_area(src)
	if((ACCESS_COMET_CREW in access_list) && istype(location, /area/shuttle/overmap_ship/comet))
		return TRUE
	return istype(location, /area/shuttle/overmap_ship) && ((ACCESS_EXPEDITION_ENGINEER in access_list) || (ACCESS_ENGINEERING in access_list))

/** Mapped expedition area: Открытый космос. */
/area/space/overmap_flight
	name = "Открытый космос"

/** Mapped expedition destination. */
/area/overmap_site
	requires_power = FALSE
	default_gravity = STANDARD_GRAVITY
	ambientsounds = list(null)

/** Mapped expedition area: Астероидное поле. */
/area/overmap_site/asteroid
	name = "Астероидное поле"
	default_gravity = ZERO_GRAVITY
/** Mapped expedition area: Экспедиционная база. */
/area/overmap_site/planet
	name = "Экспедиционная база"

/** Mapped expedition area: Дрейфующая грузовая платформа. */
/area/overmap_site/cargo
	name = "Дрейфующая грузовая платформа"
	default_gravity = ZERO_GRAVITY

/** Powered interiors of the Epsilon Eridani trade outposts. */
/area/overmap_trade_outpost
	name = "Торговый аванпост"
	default_gravity = STANDARD_GRAVITY

/area/overmap_trade_outpost/industrial
	name = "Торговый узел концерна Sable"

/area/overmap_trade_outpost/medical
	name = "Торговый узел «Зелёная Экспансия»"

/area/overmap_trade_outpost/agricultural
	name = "Торговый узел Ol Corp"

/area/overmap_trade_outpost/research
	name = "Торговый узел верфей Зувийена"

/area/overmap_trade_outpost/security
	name = "Торговый узел WitherVit"

/area/overmap_trade_outpost/service
	name = "Торговый узел Donk Co."

/area/overmap_trade_outpost/corporate
	name = "Торговый узел Nanotrasen"

/area/overmap_trade_outpost/interdyne
	name = "Торговый узел Interdyne Pharmaceutics"
