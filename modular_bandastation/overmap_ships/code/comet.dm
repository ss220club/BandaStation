/** Passenger conversion of the Pocket Rocket, with a separate set of powered compartments. */
/area/shuttle/overmap_ship/comet
	name = "Такси «Комета»"
	requires_power = TRUE

/area/shuttle/overmap_ship/comet/bridge
	name = "Комета: рубка"

/area/shuttle/overmap_ship/comet/cargo
	name = "Комета: грузовой отсек"

/area/shuttle/overmap_ship/comet/crew
	name = "Комета: жилой отсек"

/area/shuttle/overmap_ship/comet/crew/canteen
	name = "Комета: пассажирский салон"

/area/shuttle/overmap_ship/comet/maintenance/central
	name = "Комета: технический отсек"

/** The starting taxi has its own callsign even when a Pocket Rocket is purchased. */
/obj/item/circuitboard/computer/overmap_transponder/comet
	registration_faction = "Независимые"
	callsign = "Такси «Комета»"

/obj/machinery/computer/overmap_transponder/comet
	circuit = /obj/item/circuitboard/computer/overmap_transponder/comet

/// Single-tile markings travel and rotate with their own section of the shuttle.
/obj/effect/turf_decal/comet
	abstract_type = /obj/effect/turf_decal/comet
	icon = 'modular_bandastation/overmap_ships/icons/comet_livery.dmi'

/// Fit the stripe above the titanium skin and below the wall-mounted equipment.
/obj/effect/turf_decal/comet/hull
	abstract_type = /obj/effect/turf_decal/comet/hull
	layer = ABOVE_NORMAL_TURF_LAYER

/obj/effect/turf_decal/comet/hull/checks
	icon_state = "checks"

/obj/effect/turf_decal/comet/hull/checks_start
	icon_state = "checks_start"

/obj/effect/turf_decal/comet/hull/checks_end
	icon_state = "checks_end"

/obj/effect/turf_decal/comet/hull/checks_corner
	icon_state = "checks_corner"

/obj/effect/turf_decal/comet/hull/bow
	icon_state = "bow"

/obj/effect/turf_decal/comet/hull/name_left
	icon_state = "name_left"

/obj/effect/turf_decal/comet/hull/name_middle
	icon_state = "name_middle"

/obj/effect/turf_decal/comet/hull/name_right
	icon_state = "name_right"

/obj/effect/turf_decal/comet/hull/taxi_left
	icon_state = "taxi_left"

/obj/effect/turf_decal/comet/hull/taxi_right
	icon_state = "taxi_right"

/obj/effect/turf_decal/comet/rug_left
	icon_state = "rug_left"

/obj/effect/turf_decal/comet/rug_right
	icon_state = "rug_right"

/obj/effect/turf_decal/comet/medallion
	icon_state = "medallion"

/obj/effect/turf_decal/comet/aisle
	icon_state = "aisle"
