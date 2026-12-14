/// Losing a body or returning it frees exactly one deployment slot without needing linked peripherals.
/datum/unit_test/tanya_relay/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/turf/pad = get_step(home, NORTH)
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay, home)
	TEST_ASSERT_NULL(relay.linked_ship(), "The relay fixture must run outside a ship.")
	TEST_ASSERT(!relay.can_operate(relay.operator), "An operator body without an administrator client must not authorize actions.")
	for(var/index in 1 to 10)
		var/obj/item/tanya_chassis/stock = allocate(/obj/item/tanya_chassis, relay)
		TEST_ASSERT(relay.launch(stock, pad, null, null), "A standalone relay can launch each of its first ten printed chassis.")
		allocated += relay.droids[index]

	var/obj/item/tanya_chassis/extra = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(!relay.launch(extra, pad, null, null), "The eleventh launch must be rejected.")
	TEST_ASSERT_EQUAL(extra.loc, relay, "A failed launch must leave the stock in the relay.")
	var/mob/living/basic/tanya_droid/recovered = relay.droids[1]
	TEST_ASSERT(relay.recover_unit(recovered), "A local return must work without a transport.")
	TEST_ASSERT_EQUAL(length(relay.droids), 9, "A successful return must release the slot.")
	TEST_ASSERT(istype(recovered.loc, /obj/item/tanya_chassis), "A returned body is retained in a storage chassis.")
	var/obj/item/tanya_chassis/returned = recovered.loc
	TEST_ASSERT(relay.launch(returned, pad, null, null), "A returned body can be redeployed.")
	TEST_ASSERT(recovered in relay.droids, "Redeployment must retain the original body.")
	recovered.death()
	TEST_ASSERT_EQUAL(length(relay.droids), 9, "Destruction must release the deployed slot.")
	var/mob/living/basic/tanya_droid/stowed = relay.droids[1]
	TEST_ASSERT(stowed.ai_controller.get_expected_ai_status() != AI_STATUS_OFF, "An uninhabited deployed body must process without nearby clients.")
	TEST_ASSERT(relay.recover_unit(stowed), "The second body can return to the relay.")
	var/obj/item/tanya_chassis/stowed_chassis = stowed.loc
	stowed.death()
	TEST_ASSERT(QDELETED(stowed_chassis), "A dead stored body must not become a fresh chassis.")

/// Teleport effects follow the droid's tile and pods deliver without requiring an overmap site.
/datum/unit_test/tanya_relay_deployment
	var/turf/landing_pad
	var/original_pad_type

/datum/unit_test/tanya_relay_deployment/Destroy()
	. = ..()
	if(landing_pad)
		landing_pad.ChangeTurf(original_pad_type, flags = CHANGETURF_NO_AREA_CHANGE)

/datum/unit_test/tanya_relay_deployment/Run()
	var/list/station_levels = SSmapping.levels_by_trait(ZTRAIT_STATION)
	TEST_ASSERT(length(station_levels), "The test station must be loaded.")
	var/station_z = station_levels[1]
	var/turf/destination = locate(40, 40, station_z)
	if(isspaceturf(destination))
		original_pad_type = destination.type
		destination = destination.ChangeTurf(/turf/open/floor/iron, flags = CHANGETURF_NO_AREA_CHANGE)
		landing_pad = destination
	TEST_ASSERT(overmap_drop_turf(destination), "The test station must provide a clear landing tile.")
	var/turf/departure = get_step(destination, NORTH)
	var/obj/machinery/tanya_relay/test_operator/relay = allocate(/obj/machinery/tanya_relay/test_operator, run_loc_floor_bottom_left)
	var/obj/item/tanya_chassis/stock = allocate(/obj/item/tanya_chassis, relay)
	TEST_ASSERT(relay.launch(stock, destination), "Portal deployment must release the droid onto the landing tile.")
	var/mob/living/basic/tanya_droid/unit = relay.droids[1]
	allocated += unit
	var/obj/effect/temp_visual/tanya_portal/arrival = locate() in destination
	TEST_ASSERT_NOTNULL(arrival, "The portal must appear on the landing tile.")
	TEST_ASSERT_EQUAL(arrival.duration, 4 SECONDS, "The arrival portal must last four seconds.")
	unit.forceMove(departure)
	TEST_ASSERT(!relay.reaches(unit), "The droid must be outside the relay's signal range.")
	relay.select_unit(unit)
	TEST_ASSERT(unit in relay.selected_units, "The squad panel must be able to select a disconnected droid.")
	TEST_ASSERT(relay.recover_unit(unit), "Recall must work without a camera or a transport, including across z-levels.")
	var/obj/effect/temp_visual/tanya_portal/recall = locate() in departure
	TEST_ASSERT_NOTNULL(recall, "The recall portal must appear on the droid's former tile.")
	TEST_ASSERT_EQUAL(recall.duration, 4 SECONDS, "The recall portal must last four seconds.")
	var/obj/item/tanya_chassis/returned = unit.loc
	TEST_ASSERT(istype(returned), "Recall must store the original body.")
	allocated.Insert(1, returned)

	var/obj/machinery/tanya_relay/centcom/centcom = allocate(/obj/machinery/tanya_relay/centcom, run_loc_floor_bottom_left)
	var/obj/item/tanya_chassis/pod_stock = allocate(/obj/item/tanya_chassis, centcom)
	TEST_ASSERT(centcom.launch(pod_stock, destination, station_pod = TRUE), "CentCom must be able to dispatch a capsule without a site.")
	var/mob/living/basic/tanya_droid/passenger = centcom.droids[1]
	allocated += passenger
	var/obj/structure/closet/supplypod/podspawn/tanya_payload/pod = passenger.loc
	TEST_ASSERT(istype(pod) && passenger.in_transit, "The droid must travel in the native supply pod.")
	TEST_ASSERT_EQUAL(pod.style, /datum/pod_style/centcom, "The capsule must use the Nanotrasen style.")
	TEST_ASSERT(pod.fallingSound && !pod.effectQuiet && !(pod.pod_flags & FIRST_SOUNDS), "The capsule must use its normal sound sequence.")
	TEST_ASSERT(!overmap_drop_turf(destination), "The incoming Tanya pod must reserve its landing tile.")
	var/obj/item/tanya_chassis/second_stock = allocate(/obj/item/tanya_chassis, centcom)
	TEST_ASSERT(!centcom.launch(second_stock, destination, station_pod = TRUE), "A second pod must wait for the landing tile to clear.")
	TEST_ASSERT_EQUAL(second_stock.loc, centcom, "A rejected pod launch must keep its chassis in storage.")
	var/deadline = world.time + 12 SECONDS
	UNTIL(!passenger.in_transit || world.time >= deadline)
	TEST_ASSERT_EQUAL(passenger.loc, destination, "The native landing and opening timers must deliver the droid to the chosen tile.")
	TEST_ASSERT(QDELETED(arrival) && QDELETED(recall), "Both portal effects must expire automatically.")
	TEST_ASSERT(!(locate(/obj/effect/temp_visual/tanya_portal) in destination), "Capsule delivery must use the native capsule effects.")

/// A paid test recipe keeps exercising the general fabricator material contract.
/datum/tanya_fabrication_design/test_iron
	name = "Iron chassis"
	droid_type = /mob/living/basic/tanya_droid/assault
	materials = list(/datum/material/iron = 3 * SHEET_MATERIAL_AMOUNT)
	build_time = 45 SECONDS

/// Exercise a catalog with different costs without registering a second production recipe.
/datum/tanya_fabrication_design/test_glass
	name = "Glass chassis"
	droid_type = /mob/living/basic/tanya_droid/assault
	materials = list(/datum/material/glass = 2 * SHEET_MATERIAL_AMOUNT)
	build_time = 30 SECONDS

/obj/machinery/tanya_fabricator/test_catalog
	design_types = list(/datum/tanya_fabrication_design/test_iron, /datum/tanya_fabrication_design/test_glass)

/// Simulate an authenticated operator without constructing a BYOND client.
/obj/machinery/tanya_relay/test_operator/can_operate(mob/actor)
	return actor == operator && actor.loc == src

/// Each relay lists its own active ground beacons in their original order, including after a transfer.
/datum/unit_test/tanya_relay_beacons
	var/datum/callback/rebind_on_shutdown

/datum/unit_test/tanya_relay_beacons/proc/on_relay_deleting()
	SIGNAL_HANDLER
	rebind_on_shutdown.Invoke()

/datum/unit_test/tanya_relay_beacons/Run()
	var/turf/pad = run_loc_floor_bottom_left
	var/obj/machinery/tanya_relay/first = allocate(/obj/machinery/tanya_relay/test_operator, pad)
	var/obj/machinery/tanya_relay/second = allocate(/obj/machinery/tanya_relay/test_operator, get_step(pad, NORTH))
	var/obj/item/tanya_beacon/older = allocate(/obj/item/tanya_beacon, pad)
	var/obj/item/tanya_beacon/newer = allocate(/obj/item/tanya_beacon, pad)
	newer.bind(first)
	older.bind(first)
	older.attack_self(first.operator)
	newer.attack_self(first.operator)
	older.bind(first)
	var/list/panel = first.ui_data(first.operator)
	var/list/beacons = panel["beacons"]
	TEST_ASSERT_EQUAL(length(beacons), 2, "Repeating a pairing must preserve both active beacons.")
	TEST_ASSERT_EQUAL(beacons[1]["id"], REF(older), "A later pairing must preserve the original beacon display order.")
	older.bind(second)
	TEST_ASSERT_NULL(older.active_turf(first), "The previous relay must lose the transferred destination.")
	TEST_ASSERT_NULL(older.active_turf(second), "Rebinding must require a new activation.")
	older.attack_self(second.operator)
	panel = first.ui_data(first.operator)
	TEST_ASSERT_EQUAL(length(panel["beacons"]), 1, "The previous relay must only list its remaining beacon.")
	panel = second.ui_data(second.operator)
	TEST_ASSERT_EQUAL(length(panel["beacons"]), 1, "The new relay must gain exactly one active destination.")
	TEST_ASSERT_EQUAL(panel["beacons"][1]["id"], REF(older), "The new relay must list its active beacon on the ground.")
	qdel(older)
	panel = second.ui_data(second.operator)
	TEST_ASSERT_EQUAL(length(panel["beacons"]), 0, "Deleting a beacon must withdraw its destination.")
	rebind_on_shutdown = CALLBACK(newer, TYPE_PROC_REF(/obj/item/tanya_beacon, bind), second)
	RegisterSignal(first, COMSIG_QDELETING, PROC_REF(on_relay_deleting))
	qdel(first)
	rebind_on_shutdown = null
	TEST_ASSERT_EQUAL(newer.tanya_ref?.resolve(), second, "The old relay must preserve a pairing transferred during deletion.")

/// Verify selection, interruption, delayed output and recipe-specific payment.
/datum/unit_test/tanya_relay_fabrication/Run()
	var/turf/tube_tile = get_step(run_loc_floor_bottom_left, NORTH)
	var/turf/pad = get_step(tube_tile, NORTH)
	var/obj/machinery/tanya_resource_storage/storage = allocate(/obj/machinery/tanya_resource_storage, run_loc_floor_bottom_left)
	storage.materials.insert_amount_mat(3 * SHEET_MATERIAL_AMOUNT, /datum/material/iron)
	var/obj/structure/tanya_material_conduit/section = allocate(/obj/structure/tanya_material_conduit, tube_tile)
	var/obj/machinery/tanya_fabricator/factory = allocate(/obj/machinery/tanya_fabricator/test_catalog, pad)
	var/turf/link_tile = get_step(pad, EAST)
	var/obj/structure/tanya_material_conduit/link_section = allocate(/obj/structure/tanya_material_conduit, link_tile)
	link_section.setDir(EAST)
	var/obj/machinery/tanya_relay/relay = allocate(/obj/machinery/tanya_relay/test_operator, get_step(link_tile, EAST))
	relay.refresh_device_links()
	TEST_ASSERT_EQUAL(relay.fabricator_ref?.resolve(), factory, "The relay must discover a newly wired fabricator.")
	var/datum/tanya_fabrication_design/basic = factory.designs[1]
	var/datum/tanya_fabrication_design/glass = factory.designs[2]
	section.setDir(EAST)
	TEST_ASSERT(!factory.print_chassis(basic, relay), "A pipe turned across the route must block production.")
	section.setDir(SOUTH)
	TEST_ASSERT(!factory.print_chassis(glass, relay), "Iron must not satisfy a glass recipe.")
	storage.materials.insert_amount_mat(SHEET_MATERIAL_AMOUNT, /datum/material/gold)
	var/list/catalog_data = factory.ui_data(relay.operator)
	var/list/resources = catalog_data["materials"]
	var/list/iron_resource = resources[REF(SSmaterials.get_material(/datum/material/iron))]
	var/list/glass_resource = resources[REF(SSmaterials.get_material(/datum/material/glass))]
	var/list/gold_resource = resources[REF(SSmaterials.get_material(/datum/material/gold))]
	TEST_ASSERT_EQUAL(iron_resource?["available"], 3, "The catalogue must report the actual number of iron sheets.")
	TEST_ASSERT(iron_resource?["icon"], "The iron stock must use its item sprite.")
	TEST_ASSERT_EQUAL(glass_resource?["available"], 0, "A missing recipe material must still be listed at zero.")
	TEST_ASSERT_EQUAL(gold_resource?["available"], 1, "Stored materials must appear even without a compatible recipe.")
	TEST_ASSERT_EQUAL(factory.print_duration(basic), 45 SECONDS, "The base model must run at nominal speed by default.")
	TEST_ASSERT(factory.print_chassis(basic, relay), "The available iron should start the basic print.")
	TEST_ASSERT_NULL(locate(/obj/item/tanya_chassis) in relay, "Starting the job must not create a chassis.")
	TEST_ASSERT(!factory.print_chassis(basic, relay), "A second request cannot start while the printer is busy.")
	factory.set_machine_stat(factory.machine_stat | BROKEN)
	factory.set_machine_stat(factory.machine_stat & ~BROKEN)
	TEST_ASSERT_EQUAL(storage.materials.get_material_amount(/datum/material/iron), 3 * SHEET_MATERIAL_AMOUNT, "An interrupted print must leave the stock intact.")

	factory.productivity = 45
	TEST_ASSERT_EQUAL(factory.print_duration(basic), 1 SECONDS, "Increased productivity must shorten the build time.")
	TEST_ASSERT(factory.print_chassis(basic, relay), "The intact pipe must permit a new assembly.")
	section.set_anchored(FALSE)
	var/deadline = world.time + 4 SECONDS
	UNTIL(!factory.printing_design || world.time >= deadline)
	TEST_ASSERT_NULL(locate(/obj/item/tanya_chassis) in relay, "Breaking the supply path during assembly must prevent delivery.")
	TEST_ASSERT_EQUAL(storage.materials.get_material_amount(/datum/material/iron), 3 * SHEET_MATERIAL_AMOUNT, "The broken path must prevent payment.")
	section.set_anchored(TRUE)

	TEST_ASSERT(!factory.can_interact(relay.operator), "The operator inside the relay must be outside normal hand interaction.")
	var/datum/tgui/catalog = allocate(/datum/tgui, relay.operator, factory, "DroidFabricator")
	catalog.process_status()
	TEST_ASSERT_EQUAL(catalog.status, UI_INTERACTIVE, "The linked operator's production UI must accept remote commands.")
	catalog.on_act_message("print", list("design" = REF(basic)), catalog.state)
	TEST_ASSERT_EQUAL(factory.printing_design, basic, "The relay operator's print action must start the selected design.")
	deadline = world.time + 4 SECONDS
	UNTIL(!factory.printing_design || world.time >= deadline)
	var/obj/item/tanya_chassis/printed = locate(/obj/item/tanya_chassis) in relay
	TEST_ASSERT_NOTNULL(printed, "The timer must deliver the completed body to the linked relay.")
	allocated += printed
	TEST_ASSERT_EQUAL(storage.materials.get_material_amount(/datum/material/iron), 0, "Exactly one finished print must consume the recipe.")
	TEST_ASSERT(!factory.print_chassis(basic, relay), "The same design must be denied after exhausting the stock.")

	storage.materials.insert_amount_mat(2 * SHEET_MATERIAL_AMOUNT, /datum/material/glass)
	TEST_ASSERT(factory.print_chassis(glass, relay), "The second design should now be printable without any iron.")
	link_section.set_anchored(FALSE)
	catalog.process_status()
	TEST_ASSERT_EQUAL(catalog.status, UI_CLOSE, "Disconnecting the factory must revoke the operator's production session.")
	deadline = world.time + 4 SECONDS
	UNTIL(!factory.printing_design || world.time >= deadline)
	var/obj/item/tanya_chassis/ejected = locate(/obj/item/tanya_chassis) in pad
	TEST_ASSERT_NOTNULL(ejected, "If the relay disconnects mid-print, the completed body must be ejected locally.")
	allocated += ejected
	TEST_ASSERT_EQUAL(storage.materials.get_material_amount(/datum/material/glass), 0, "The second design must consume its own material.")

/datum/unit_test/tanya_relay_isolation/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/turf/tanya_stop = get_step(home, NORTH)
	var/turf/dozor_stop = get_step(tanya_stop, EAST)
	var/obj/machinery/tanya_relay/test_operator/tanya = allocate(/obj/machinery/tanya_relay/test_operator, home)
	var/obj/machinery/overmap_droid_relay/dozor = allocate(/obj/machinery/overmap_droid_relay, get_step(home, EAST))
	var/obj/item/tanya_chassis/tanya_stock = allocate(/obj/item/tanya_chassis, tanya)
	var/obj/item/relay_chassis/dozor_stock = allocate(/obj/item/relay_chassis, dozor)
	TEST_ASSERT(tanya.launch(tanya_stock, tanya_stop), "Tanya must accept its own chassis.")
	TEST_ASSERT(dozor.launch(dozor_stock, dozor_stop), "Dozor must still accept its original chassis.")
	var/mob/living/basic/tanya_droid/tanya_unit = tanya.droids[1]
	var/mob/living/basic/relay_droid/dozor_unit = dozor.droids[1]
	allocated += list(tanya_unit, dozor_unit)
	TEST_ASSERT(tanya.reaches(tanya_unit) && dozor.reaches(dozor_unit), "Both relays must retain their own live link.")
	TEST_ASSERT(!tanya.reaches(dozor_unit) && !dozor.reaches(tanya_unit), "Neither relay can command the other relay's droid.")
	TEST_ASSERT(!tanya.recover_unit(dozor_unit) && !dozor.recover_unit(tanya_unit), "Recall must reject the other relay's droid.")
	tanya.set_camera(dozor_unit)
	TEST_ASSERT_NULL(tanya.camera_eye, "Tanya cannot open a Dozor droid as a camera source.")
	var/obj/machinery/tanya_fabricator/tanya_factory = allocate(/obj/machinery/tanya_fabricator, tanya_stop)
	var/obj/machinery/relay_fabricator/dozor_factory = allocate(/obj/machinery/relay_fabricator, dozor_stop)
	TEST_ASSERT(!tanya.link_device(dozor_factory, list(dozor_factory)), "Tanya must reject Dozor peripherals.")
	TEST_ASSERT(!dozor.link_device(tanya_factory, list(tanya_factory)), "Dozor must reject Tanya peripherals.")

/obj/machinery/tanya_relay/centcom/test_normandy_receiver/can_operate(mob/actor)
	return !QDELETED(src) && actor == operator

/datum/unit_test/tanya_normandy_camera/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/turf/start = get_step(home, NORTH)
	var/turf/destination = get_step(start, EAST)
	var/obj/machinery/tanya_relay/centcom/test_normandy_receiver/relay = allocate(/obj/machinery/tanya_relay/centcom/test_normandy_receiver, home)
	var/obj/machinery/tanya_relay/centcom/test_normandy_receiver/other = allocate(/obj/machinery/tanya_relay/centcom/test_normandy_receiver, get_step(home, EAST))
	var/obj/item/tanya_normandy_camera/source = allocate(/obj/item/tanya_normandy_camera, start)
	var/mob/living/carbon/human/carrier = allocate(/mob/living/carbon/human/consistent, start)
	TEST_ASSERT_EQUAL(source.name, "Дельта", "The physical item must be called Delta.")
	TEST_ASSERT(source.pair_receiver(relay), "The transmitter must be paired to one relay.")
	TEST_ASSERT(!source.pair_receiver(other), "A second receiver must not take over the transmitter.")
	TEST_ASSERT_NULL(source.transmission_turf(relay), "The transmitter must be off at round start.")
	TEST_ASSERT(!relay.set_normandy_camera(source), "The receiver cannot open an inactive feed.")
	TEST_ASSERT(carrier.put_in_hands(source), "A player can pick up the transmitter.")
	TEST_ASSERT(source.attack_self(carrier), "Using the held transmitter must turn it on.")
	TEST_ASSERT_EQUAL(source.transmission_turf(relay), start, "The active feed starts where the player is holding it.")
	TEST_ASSERT(!other.set_normandy_camera(source) && !(source in SScameras.cameras), "The feed must stay private to its paired receiver.")
	var/list/data = relay.ui_data(relay.operator)
	TEST_ASSERT_EQUAL(data["stationCameras"][1]["name"], "Нормандия", "The active feed must appear as Normandy in the camera list.")
	TEST_ASSERT(relay.set_normandy_camera(source), "The paired receiver can open the active feed.")
	TEST_ASSERT_EQUAL(get_turf(relay.camera_eye), start, "The relay eye must start at the transmitter.")
	var/obj/item/clothing/under/color/black/uniform = allocate(/obj/item/clothing/under/color/black, start)
	carrier.equip_to_slot(uniform, ITEM_SLOT_ICLOTHING)
	carrier.equip_to_slot(source, ITEM_SLOT_LPOCKET)
	TEST_ASSERT_EQUAL(carrier.get_item_by_slot(ITEM_SLOT_LPOCKET), source, "The transmitter must be in the carrier's pocket.")
	TEST_ASSERT(!carrier.is_holding(source), "The pocketed transmitter must no longer be held.")
	carrier.forceMove(destination)
	relay.update_normandy_camera()
	TEST_ASSERT_EQUAL(get_turf(relay.camera_eye), destination, "The selected feed must follow the carrier with the transmitter in a pocket.")
	var/obj/item/storage/backpack/bag = allocate(/obj/item/storage/backpack, destination)
	carrier.equip_to_slot(bag, ITEM_SLOT_BACK)
	TEST_ASSERT(bag.atom_storage.attempt_insert(source, carrier, messages = FALSE), "The transmitter must fit in the carrier's backpack.")
	TEST_ASSERT_EQUAL(source.loc, bag, "The transmitter must be inside the backpack.")
	carrier.forceMove(start)
	relay.update_normandy_camera()
	TEST_ASSERT_EQUAL(get_turf(relay.camera_eye), start, "The selected feed must follow the carrier with the transmitter in a backpack.")
	TEST_ASSERT_EQUAL(relay.normandy_camera_ref?.resolve(), source, "Storing the transmitter must keep the same feed selected.")
	data = relay.ui_data(relay.operator)
	TEST_ASSERT_EQUAL(data["stationCameras"][1]["id"], REF(source), "The transmitter must stay in the camera list while stored.")
	var/list/coverage = relay.network_camera_coverage(list(start.x, start.y, start.x, start.y), start.z)
	TEST_ASSERT(coverage[start], "The stored transmitter must reveal its carrier's surroundings.")
	carrier.putItemFromInventoryInHandIfPossible(source, 1)
	TEST_ASSERT(carrier.is_holding(source), "The carrier must be able to take the transmitter out again.")
	TEST_ASSERT(source.attack_self(carrier), "The same control must turn the transmitter off.")
	relay.update_normandy_camera()
	TEST_ASSERT_NULL(relay.normandy_camera_ref, "The disabled feed must be unselected.")
	TEST_ASSERT_EQUAL(get_turf(relay.camera_eye), start, "The relay eye must stay at the last position when the feed ends.")
	TEST_ASSERT(!relay.set_normandy_camera(source), "A stale selection cannot reopen a disabled feed.")

/// Exercise both direct dispatch methods from each private camera without a live client.
/obj/machinery/tanya_relay/centcom/test_normandy_receiver/deployment/turf_in_camera_viewport(turf/tile)
	return tile && tile.z == camera_eye?.z && get_dist(camera_eye, tile) <= MAX_CAMERA_RANGE

/datum/unit_test/tanya_camera_deployment
	var/turf/landing_pad
	var/original_pad_type
	var/area/original_pad_area

/datum/unit_test/tanya_camera_deployment/Destroy()
	if(landing_pad && original_pad_area)
		landing_pad.change_area(get_area(landing_pad), original_pad_area)
	. = ..()
	if(landing_pad)
		landing_pad.ChangeTurf(original_pad_type, flags = CHANGETURF_NO_AREA_CHANGE)

/datum/unit_test/tanya_camera_deployment/Run()
	var/turf/home = run_loc_floor_bottom_left
	var/turf/origin = get_step(home, NORTH)
	var/turf/landing = get_step(origin, EAST)
	// The arena's indestructible tiles are not classified as floors for teleportation.
	original_pad_type = landing.type
	landing = landing.ChangeTurf(/turf/open/floor/iron, flags = CHANGETURF_NO_AREA_CHANGE)
	landing_pad = landing
	original_pad_area = get_area(landing)
	TEST_ASSERT(is_safe_turf(landing, no_teleport = TRUE) && overmap_drop_turf(landing), "The landing tile must meet both methods' safety checks.")
	var/obj/machinery/tanya_relay/centcom/test_normandy_receiver/deployment/relay = allocate(/obj/machinery/tanya_relay/centcom/test_normandy_receiver/deployment, home)
	var/obj/item/tanya_normandy_camera/source = allocate(/obj/item/tanya_normandy_camera, origin)
	var/mob/living/carbon/human/carrier = allocate(/mob/living/carbon/human/consistent, origin)
	TEST_ASSERT(source.pair_receiver(relay) && carrier.put_in_hands(source) && source.attack_self(carrier), "The portable camera must be paired and switched on.")
	TEST_ASSERT(relay.set_normandy_camera(source), "The relay must open the portable camera.")
	TEST_ASSERT(!relay.camera_sees(landing), "This fixture must use portable coverage alone, without station cameras.")
	TEST_ASSERT(relay.deployment_camera_sees(landing), "The portable camera must authorize its visible landing tile.")
	for(var/feed in list("portable", "droid"))
		for(var/method in list("portal", "pod", "centcom_pod"))
			if(method == "centcom_pod")
				var/area/centcom/central_command_areas/ferry/centcom = GLOB.areas_by_type[/area/centcom/central_command_areas/ferry]
				TEST_ASSERT(centcom?.area_flags & NOTELEPORT, "The regression needs the real teleport-protected CentCom area.")
				landing.change_area(original_pad_area, centcom)
				TEST_ASSERT(!relay.camera_deployment_turf(landing), "CentCom must still reject portal deployment.")
				TEST_ASSERT(!overmap_drop_turf(landing), "Ordinary overmap deployment must retain teleport restrictions.")
				var/obj/machinery/tanya_relay/ordinary = allocate(/obj/machinery/tanya_relay, home)
				TEST_ASSERT(!ordinary.pod_landing_turf(landing), "Other relays must not inherit Tanya's CentCom exception.")
				// allocate() would move the shared test room's starting turf into this restricted area.
				var/area/restricted = new
				allocated += restricted
				restricted.area_flags = NOTELEPORT
				landing.change_area(centcom, restricted)
				TEST_ASSERT(!relay.camera_deployment_turf(landing, station_pod = TRUE), "Tanya must still reject protected areas outside CentCom.")
				landing.change_area(restricted, centcom)
				var/obj/structure/closet/blocker = allocate(/obj/structure/closet, landing)
				TEST_ASSERT(!relay.camera_deployment_turf(landing, station_pod = TRUE), "The CentCom exception must still reject obstructed tiles.")
				qdel(blocker)
			var/obj/item/tanya_chassis/stock = allocate(/obj/item/tanya_chassis, relay)
			var/datum/weakref/prepared = WEAKREF(stock)
			relay.prepared_chassis += prepared
			TEST_ASSERT(relay.arm_camera_deployment(method == "centcom_pod" ? "pod" : method), "The [feed] feed must allow arming [method].")
			var/droid_count = length(relay.droids)
			relay.handle_tactical_click(landing, list(BUTTON = LEFT_CLICK))
			var/deadline = world.time + 2 SECONDS
			UNTIL(length(relay.droids) > droid_count || world.time >= deadline)
			TEST_ASSERT(length(relay.droids) > droid_count, "The [feed] feed must dispatch a droid via [method].")
			var/mob/living/basic/tanya_droid/unit = relay.droids[droid_count + 1]
			allocated += unit
			if(method != "portal")
				TEST_ASSERT(unit.in_transit, "The selected capsule must take the native delivery path.")
				deadline = world.time + 12 SECONDS
				UNTIL(!unit.in_transit || world.time >= deadline)
			TEST_ASSERT_EQUAL(unit.loc, landing, "The droid must arrive at the visible tile via [method] from the [feed] feed.")
			TEST_ASSERT(relay.reaches(unit), "Central Command must retain control of the dispatched body.")
			qdel(unit)
			landing.change_area(get_area(landing), original_pad_area)
		if(feed == "portable")
			TEST_ASSERT(source.attack_self(carrier), "Switch off the portable camera so the next launches depend on the droid.")
			carrier.forceMove(get_step(origin, NORTH))
			var/obj/item/tanya_chassis/camera_stock = allocate(/obj/item/tanya_chassis, relay)
			TEST_ASSERT(relay.launch(camera_stock, origin), "The observation droid must deploy.")
			var/mob/living/basic/tanya_droid/observer = relay.droids[1]
			allocated += observer
			relay.set_camera(observer)
			TEST_ASSERT_EQUAL(relay.viewing, observer, "The relay must switch to the observation droid.")
			TEST_ASSERT(relay.camera_sees(landing), "The observation droid must be the source for the landing tile.")

#ifndef MINIMAL_CENTCOM
/// The full CentCom map contains the two machines and their shared conduit.
/datum/unit_test/tanya_relay_centcom/Run()
	var/area/centcom/central_command_areas/ferry/ferry = GLOB.areas_by_type[/area/centcom/central_command_areas/ferry]
	TEST_ASSERT_NOTNULL(ferry, "The CentCom ferry area must load.")
	var/obj/machinery/tanya_relay/centcom/relay = locate() in ferry
	TEST_ASSERT_NOTNULL(relay, "The CentCom relay must be present in the map.")
	var/area/centcom/central_command_areas/cabin/soo/office = GLOB.areas_by_type[/area/centcom/central_command_areas/cabin/soo]
	TEST_ASSERT_NOTNULL(office, "The CentCom office with the aquarium must load.")
	var/obj/item/tanya_normandy_camera/transmitter = locate() in office
	TEST_ASSERT_NOTNULL(transmitter, "The Delta transmitter must be present in the office.")
	var/turf/table_tile = get_turf(transmitter)
	TEST_ASSERT(locate(/obj/structure/table/wood/fancy/royalblack) in table_tile, "The transmitter must lie on the black table.")
	TEST_ASSERT(locate(/obj/structure/aquarium/prefilled) in get_step(table_tile, EAST), "The transmitter must lie immediately west of the aquarium.")
	TEST_ASSERT_EQUAL(transmitter.receiver_ref?.resolve(), relay, "The mapped transmitter must be paired to the CentCom relay.")
	var/obj/machinery/tanya_fabricator/fabricator = locate() in ferry
	TEST_ASSERT_NOTNULL(fabricator, "The fabricator must be present in the map.")
	var/turf/tanya_floor = get_turf(relay)
	var/turf/fabricator_floor = get_turf(fabricator)
	TEST_ASSERT_EQUAL(fabricator_floor, get_step(relay, EAST), "The fabricator must be immediately east of the relay.")
	TEST_ASSERT_EQUAL(tanya_floor.type, /turf/open/floor/iron, "The relay must sit on an ordinary iron floor.")
	TEST_ASSERT_EQUAL(fabricator_floor.type, /turf/open/floor/iron, "The fabricator must sit on an ordinary iron floor.")
	TEST_ASSERT_NULL(relay.linked_ship(), "The Central Command relay must work independently of the shuttle.")
	relay.refresh_device_links()
	TEST_ASSERT_EQUAL(relay.fabricator_ref?.resolve(), fabricator, "The local conduit must connect both machines.")
	TEST_ASSERT_EQUAL(relay.profile.deployment_limit, 10, "The relocated installation must retain the ten-drone limit.")
	TEST_ASSERT(fabricator.can_deliver_to(relay, fabricator.designs[1]), "The relocated factory must be able to deliver its chassis to the relay.")
	for(var/datum/tanya_fabrication_design/design as anything in fabricator.designs)
		TEST_ASSERT_EQUAL(fabricator.print_duration(design), 15 SECONDS, "[design.name] must take fifteen seconds to fabricate.")
#endif
