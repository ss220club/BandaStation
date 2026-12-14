/** The starting fleet provides the taxi even when neither crew member joins at roundstart. */
/datum/roundstart_away_mission/comet
	name = "Такси «Комета»"
	map_path = "_maps/map_files/overmap_ships/comet.dmm"
	resident_ship = TRUE
	allow_latejoin_launch = FALSE
	commander_job = /datum/job/away_mission/comet/driver
	crew_jobs = list(
		/datum/job/away_mission/comet/driver,
		/datum/job/away_mission/comet/engineer,
	)

/** A personal account accepts fares without drawing a salary from a station department. */
/datum/job/away_mission/comet
	abstract_type = /datum/job/away_mission/comet
	supervisors = null
	paycheck = PAYCHECK_ZERO
	externally_funded_paycheck = TRUE

/** The driver coordinates pickups and flies the taxi. */
/datum/job/away_mission/comet/driver
	title = "Водитель такси «Комета»"
	description = "Принимайте заказы, договаривайтесь с пассажирами о месте встречи и доставляйте их по адресу."
	tgui_icon = FA_ICON_TAXI
	outfit = /datum/outfit/job/comet/driver

/** The engineer can run the service alone when the driver's seat is vacant. */
/datum/job/away_mission/comet/engineer
	title = "Бортинженер такси «Комета»"
	description = "Следите за двигателями, питанием и воздухом на борту. Если водителя нет, принимайте заказы и ведите корабль сами."
	tgui_icon = FA_ICON_WRENCH
	outfit = /datum/outfit/job/comet/engineer

/** Driver's starting position aboard the taxi. */
/obj/effect/landmark/away_mission/comet_driver
	job_type = /datum/job/away_mission/comet/driver

/** Engineer's starting position aboard the taxi. */
/obj/effect/landmark/away_mission/comet_engineer
	job_type = /datum/job/away_mission/comet/engineer

/** Restrict the taxi's crew compartments to either operator. */
/obj/effect/mapping_helpers/airlock/access/all/comet_crew/get_access()
	return list(ACCESS_COMET_CREW)

/// Both credentials use personal accounts and the same ship access.
/obj/item/card/id/advanced/comet
	name = "пропуск такси «Комета»"
	icon = 'modular_bandastation/overmap/icons/comet_id.dmi'
	icon_state = "card_driver"

/obj/item/card/id/advanced/comet/driver
	name = "пропуск водителя такси «Комета»"
	desc = "Тёмно-синяя карта водителя с эмблемой «Кометы» и золотистым рулём."

/obj/item/card/id/advanced/comet/engineer
	name = "пропуск бортинженера такси «Комета»"
	desc = "Янтарная карта бортинженера с эмблемой «Кометы» и гаечным ключом."
	icon_state = "card_engineer"

/** Taxi credentials grant no station department access. */
/datum/id_trim/comet
	access = list(ACCESS_COMET_CREW)
	trim_icon = 'modular_bandastation/overmap/icons/comet_id.dmi'
	department_color = "#17223A"
	subdepartment_color = "#FFC536"

/datum/id_trim/comet/driver
	assignment = /datum/job/away_mission/comet/driver::title
	trim_state = "trim_driver"

/datum/id_trim/comet/engineer
	assignment = /datum/job/away_mission/comet/engineer::title
	trim_state = "trim_engineer"
	subdepartment_color = "#17223A"

/** The driver's standard crew PDA stays on the belt. */
/datum/outfit/job/comet/driver
	name = /datum/job/away_mission/comet/driver::title
	jobtype = /datum/job/away_mission/comet/driver
	id = /obj/item/card/id/advanced/comet/driver
	id_trim = /datum/id_trim/comet/driver
	uniform = /obj/item/clothing/under/suit/black/comet
	head = /obj/item/clothing/head/hats/comet
	shoes = /obj/item/clothing/shoes/laceup

/** Leave the belt free for tools and register the engineer's PDA in the pocket. */
/datum/outfit/job/comet/engineer
	name = /datum/job/away_mission/comet/engineer::title
	jobtype = /datum/job/away_mission/comet/engineer
	id = /obj/item/card/id/advanced/comet/engineer
	id_trim = /datum/id_trim/comet/engineer
	uniform = /obj/item/clothing/under/misc/overalls/comet
	head = /obj/item/clothing/head/utility/hardhat/welding/up
	shoes = /obj/item/clothing/shoes/workboots
	gloves = /obj/item/clothing/gloves/color/yellow
	belt = /obj/item/storage/belt/utility/full
	l_pocket = /obj/item/modular_computer/pda/crew
	pda_slot = ITEM_SLOT_LPOCKET
	skillchips = list(/obj/item/skillchip/job/engineer)
