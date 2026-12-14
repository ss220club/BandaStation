/// The physical map of a destination. Berths and approach pads borrow the receiver's map.
/datum/overmap/site/space
	var/datum/overmap/site_territory/territory

/datum/overmap/site/space/proc/get_territory()
	RETURN_TYPE(/datum/overmap/site_territory)
	if(failed || host)
		return null
	if(docking_target)
		return docking_target.territory
	if(pad_parent)
		return pad_parent.get_territory()
	return territory

/// Authored maps retain their original area instances and bounds. Generated surfaces and ruins own a volume.
/datum/overmap/site_territory
	/// Reference deck for projecting the footprint and for random planetary surface insertions.
	var/level
	var/list/footprint
	var/list/area/mapped_areas
	/// Cached horizontal bounds of solid terrain, with the reference deck as the Z origin.
	var/list/deck_bounds

/datum/overmap/site_territory/New(level, list/footprint, list/areas)
	src.level = level
	src.footprint = footprint
	mapped_areas = areas

/// A fixed map hands the destination its actual loaded footprint before any guests can dock.
/datum/map_template/overmap/installation
	var/datum/overmap/site_territory/territory

/datum/map_template/overmap/installation/initTemplateBounds(list/bounds)
	. = ..()
	if(!bounds)
		return
	var/list/areas = list()
	for(var/turf/tile as anything in block(bounds[MAP_MINX], bounds[MAP_MINY], bounds[MAP_MINZ], bounds[MAP_MAXX], bounds[MAP_MAXY], bounds[MAP_MAXZ]))
		var/area/deck = get_area(tile)
		if(!isspaceturf(tile) && !istype(deck, /area/space) && !istype(deck, /area/shuttle))
			areas[deck] = TRUE
	territory = new(bounds[MAP_MAXZ], bounds.Copy(), areas)

/// A public berth belongs to a charted installation or to the authored area of an independent fixed port.
/datum/overmap/sector/space/proc/territory_at_port(obj/docking_port/stationary/port)
	RETURN_TYPE(/datum/overmap/site_territory)
	var/datum/overmap/site_territory/outpost = outpost_territories?["[port.z]"]
	if(outpost)
		return outpost
	if(is_station_level(port.z))
		if(!station_territory)
			var/list/station_levels = SSmapping.levels_by_trait(ZTRAIT_STATION)
			station_territory = new(station_levels[1])
		return station_territory
	var/list/areas = list()
	var/area/deck = get_area(port)
	if(deck && !istype(deck, /area/space) && !istype(deck, /area/shuttle))
		areas[deck] = TRUE
	return new /datum/overmap/site_territory(port.z, list(1, 1, port.z, world.maxx, world.maxy, port.z), areas)

/// Physical decks that may contain this installation's equipment.
/datum/overmap/site_territory/proc/get_levels()
	if(!footprint)
		return list(level)
	var/list/levels = list()
	for(var/z in footprint[MAP_MINZ] to footprint[MAP_MAXZ])
		levels += z
	return levels

/datum/overmap/site_territory/proc/contains(turf/tile)
	if(!tile || !footprint || tile.x < footprint[MAP_MINX] || tile.x > footprint[MAP_MAXX] || tile.y < footprint[MAP_MINY] \
		|| tile.y > footprint[MAP_MAXY] || tile.z < footprint[MAP_MINZ] || tile.z > footprint[MAP_MAXZ])
		return FALSE
	var/area/deck = get_area(tile)
	return deck && !istype(deck, /area/shuttle) && (isnull(mapped_areas) || mapped_areas[deck])

/// Exclude guest shuttle areas and vacuum when finding the installation's silhouette.
/datum/overmap/site_territory/proc/projection_bounds()
	RETURN_TYPE(/list)
	if(!deck_bounds && footprint)
		include_deck_tiles(block(footprint[MAP_MINX], footprint[MAP_MINY], footprint[MAP_MINZ], footprint[MAP_MAXX], footprint[MAP_MAXY], footprint[MAP_MAXZ]))
	return deck_bounds

/datum/overmap/site_territory/proc/include_deck_tiles(list/tiles)
	for(var/turf/tile as anything in tiles)
		if(isspaceturf(tile) || tile.is_transition_turf() || !contains(tile))
			continue
		if(!deck_bounds)
			deck_bounds = list(tile.x, tile.y, level, tile.x, tile.y, level)
			continue
		deck_bounds[MAP_MINX] = min(deck_bounds[MAP_MINX], tile.x)
		deck_bounds[MAP_MINY] = min(deck_bounds[MAP_MINY], tile.y)
		deck_bounds[MAP_MAXX] = max(deck_bounds[MAP_MAXX], tile.x)
		deck_bounds[MAP_MAXY] = max(deck_bounds[MAP_MAXY], tile.y)

/datum/overmap/site_territory/proc/random_drop_turf()
	if(footprint)
		return pick_drop_turf(block(footprint[MAP_MINX], footprint[MAP_MINY], level, footprint[MAP_MAXX], footprint[MAP_MAXY], level))

/datum/overmap/site_territory/proc/pick_drop_turf(list/tiles)
	var/count = length(tiles)
	if(!count)
		return null
	var/offset = rand(0, count - 1)
	for(var/index in 0 to count - 1)
		var/turf/tile = tiles[(offset + index) % count + 1]
		if(contains(tile) && overmap_drop_turf(tile))
			return tile
		CHECK_TICK
		if(length(tiles) != count)
			return null
	return null

/// Station areas span the native station levels.
/datum/overmap/site_territory/station/get_levels()
	return SSmapping.levels_by_trait(ZTRAIT_STATION)

/datum/overmap/site_territory/station/contains(turf/tile)
	if(!tile || !is_station_level(tile.z))
		return FALSE
	var/area/deck = get_area(tile)
	return deck && (deck.type in GLOB.the_station_areas) && GLOB.areas_by_type[deck.type] == deck && !istype(deck, /area/shuttle)

/datum/overmap/site_territory/station/projection_bounds()
	if(!deck_bounds)
		var/list/levels = get_levels()
		for(var/area_type in GLOB.the_station_areas)
			var/area/deck = GLOB.areas_by_type[area_type]
			for(var/deck_z in levels)
				include_deck_tiles(deck?.get_turfs_by_zlevel(deck_z))
	return deck_bounds

/datum/overmap/site_territory/station/random_drop_turf()
	var/list/levels = shuffle(SSmapping.levels_by_trait(ZTRAIT_STATION))
	for(var/area_type in shuffle(GLOB.the_station_areas))
		var/area/deck = GLOB.areas_by_type[area_type]
		if(!deck || (deck.area_flags & (NOTELEPORT | LOCAL_TELEPORT)))
			continue
		for(var/deck_z in levels)
			var/turf/tile = pick_drop_turf(deck.get_turfs_by_zlevel(deck_z))
			if(tile)
				return tile
	return null

/// Terrain and obstructions shared by remote insertion and physical capsules.
/proc/overmap_drop_turf(turf/tile, atom/movable/ignore_pod, exclude_mobs = FALSE, ignore_area_teleport = FALSE)
	if(QDELETED(tile) || !isopenturf(tile) || isspaceturf(tile) || isopenspaceturf(tile) || islava(tile) || ischasm(tile) \
		|| tile.is_transition_turf() || HAS_TRAIT(tile, TRAIT_NO_TELEPORT) || HAS_TRAIT(tile, TRAIT_AI_AVOID_TURF))
		return FALSE
	var/area/deck = get_area(tile)
	return deck && !istype(deck, /area/shuttle) && (ignore_area_teleport || !(deck.area_flags & (NOTELEPORT | LOCAL_TELEPORT))) \
		&& !(locate(/obj/effect/pod_landingzone/relay_payload) in tile) \
		&& !(locate(/obj/effect/pod_landingzone/tanya_payload) in tile) \
		&& !tile.is_blocked_turf(exclude_mobs = exclude_mobs, ignore_atoms = ignore_pod ? list(ignore_pod) : null)
