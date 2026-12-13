#define ACCESS_DINER_STAFF "diner_staff"
#define ACCESS_DINER_OFFICE "diner_office"

/// Crew of the independent diner.
/datum/job/away_mission/diner
	abstract_type = /datum/job/away_mission/diner
	paycheck_department = null
	supervisors = "управляющим рестораном"

/datum/job/away_mission/diner/get_spawn_message_information()
	. = ..()
	.[1] = "<b>Закусочная «[/datum/roundstart_away_mission/diner::name]». Ваша должность — [title].</b>\n"

/// Runs the diner's shift and coordinates the staff.
/datum/job/away_mission/diner/manager
	title = "Управляющий рестораном"
	description = "Руководите сменой в закусочной «Хряк Форсаж», распределяйте работу и договаривайтесь с экипажами кораблей о заказах."
	supervisors = null
	tgui_icon = FA_ICON_CLIPBOARD_LIST
	outfit = /datum/outfit/job/diner/manager
	plasmaman_outfit = /datum/outfit/plasmaman/diner/manager

/datum/job/away_mission/diner/manager/get_spawn_message_information()
	. = ..()
	var/area/diner = GLOB.areas_by_type[/datum/roundstart_away_mission/diner::fixed_site_area]
	var/obj/structure/safe/safe = locate() in diner
	if(safe)
		. += "Сейф с деньгами закусочной стоит слева от копира. Поверните диск влево до <b>[safe.tumblers[1]]</b>, затем вправо до <b>[safe.tumblers[2]]</b>. Если нужное число уже выставлено, сделайте полный оборот."

/// The diner's double-barrel starts with the same rubber rounds as the spare box.
/obj/item/gun/ballistic/shotgun/doublebarrel/diner
	accepted_magazine_type = /obj/item/ammo_box/magazine/internal/shot/dual/rubbershot

/// Rubber load for the diner's starting equipment.
/obj/item/ammo_box/magazine/internal/shot/dual/rubbershot
	ammo_type = /obj/item/ammo_casing/shotgun/rubbershot

/// Cooks meals and keeps the diner stocked.
/datum/job/away_mission/diner/chef
	title = "Шеф-повар закусочной"
	description = "Жарьте бургеры и стейки, составляйте меню и следите за запасами на кухне."
	tgui_icon = FA_ICON_UTENSILS
	outfit = /datum/outfit/job/diner/chef
	plasmaman_outfit = /datum/outfit/plasmaman/diner/chef

/// Takes orders and serves visitors.
/datum/job/away_mission/diner/waiter
	title = "Официант закусочной"
	description = "Встречайте гостей за стойкой, принимайте заказы в зале и по телефону, подавайте еду и напитки."
	tgui_icon = FA_ICON_COCKTAIL
	outfit = /datum/outfit/job/diner/waiter
	plasmaman_outfit = /datum/outfit/plasmaman/diner/waiter

/// Watches the entrance and keeps order in the dining room.
/datum/job/away_mission/diner/guard
	title = "Охранник закусочной"
	description = "Следите за порядком у входа и в зале «Хряка Форсаж». Улаживайте споры, провожайте дебоширов к выходу и оказывайте первую помощь пострадавшим."
	tgui_icon = FA_ICON_SHIELD_ALT
	outfit = /datum/outfit/job/diner/guard
	plasmaman_outfit = /datum/outfit/plasmaman/diner/guard

/// Keeps the dining room and staff areas clean.
/datum/job/away_mission/diner/janitor
	title = "Уборщик закусочной"
	description = "Держите в чистоте зал и кухню, убирайте пролитые напитки и выносите мусор после наплыва гостей."
	tgui_icon = FA_ICON_SOAP
	outfit = /datum/outfit/job/diner/janitor
	plasmaman_outfit = /datum/outfit/plasmaman/diner/janitor

/// Manager's starting position in the office.
/obj/effect/landmark/away_mission/diner/manager
	job_type = /datum/job/away_mission/diner/manager

/// Chef's starting position in the kitchen.
/obj/effect/landmark/away_mission/diner/chef
	job_type = /datum/job/away_mission/diner/chef

/// Waiter's starting position by the dining room.
/obj/effect/landmark/away_mission/diner/waiter
	job_type = /datum/job/away_mission/diner/waiter

/// Guard's starting position at the entrance to the dining room.
/obj/effect/landmark/away_mission/diner/guard
	job_type = /datum/job/away_mission/diner/guard

/// Janitor's starting position near cleaning supplies.
/obj/effect/landmark/away_mission/diner/janitor
	job_type = /datum/job/away_mission/diner/janitor

/// Roadside sign outside the staffed overmap diner.
/obj/structure/billboard/hog_overdrive
	name = "вывеска закусочной «Хряк Форсаж»"
	desc = "Розовый хряк мчится вперёд, оставляя за собой облачко пыли. Рядом крупными буквами написано «Хряк Форсаж», а сверху — «Бургеры, стейки, BBQ»."
	icon = 'modular_bandastation/overmap/icons/diner_billboard.dmi'
	icon_state = "hog_overdrive"

/// Restricts a diner door to the staff.
/obj/effect/mapping_helpers/airlock/access/all/diner_staff/get_access()
	return list(ACCESS_DINER_STAFF)

/// Restricts the diner's office to the manager and chef.
/obj/effect/mapping_helpers/airlock/access/all/diner_office/get_access()
	return list(ACCESS_DINER_OFFICE)

/// Branded credential issued to the diner staff.
/obj/item/card/id/advanced/diner
	name = "пропуск закусочной «Хряк Форсаж»"
	desc = "Пропуск закусочной «Хряк Форсаж». На тёмно-бирюзовом пластике красуются розовый хряк с облачком и значок должности владельца."
	icon = 'modular_bandastation/overmap/icons/diner_id.dmi'
	icon_state = "card_diner"

/// Credentials valid only within the diner.
/datum/id_trim/diner
	access = list(ACCESS_DINER_STAFF)
	trim_icon = 'modular_bandastation/overmap/icons/diner_id.dmi'
	department_color = "#203C4A"
	subdepartment_color = "#D96060"

/datum/id_trim/diner/manager
	assignment = /datum/job/away_mission/diner/manager::title
	trim_state = "trim_manager"
	access = list(ACCESS_DINER_STAFF, ACCESS_DINER_OFFICE)

/datum/id_trim/diner/chef
	assignment = /datum/job/away_mission/diner/chef::title
	trim_state = "trim_chef"
	access = list(ACCESS_DINER_STAFF, ACCESS_DINER_OFFICE)

/datum/id_trim/diner/waiter
	assignment = /datum/job/away_mission/diner/waiter::title
	trim_state = "trim_waiter"

/datum/id_trim/diner/guard
	assignment = /datum/job/away_mission/diner/guard::title
	trim_icon = /datum/id_trim/job/donor/guard::trim_icon
	trim_state = /datum/id_trim/job/donor/guard::trim_state

/datum/id_trim/diner/janitor
	assignment = /datum/job/away_mission/diner/janitor::title
	trim_state = "trim_janitor"

/// Diner uniforms and equipment.
/datum/outfit/job/diner
	name = /datum/roundstart_away_mission/diner::name
	id = /obj/item/card/id/advanced/diner
	ear_right = null
	belt = null
	pda_slot = null

/datum/outfit/job/diner/manager
	name = /datum/job/away_mission/diner/manager::title
	jobtype = /datum/job/away_mission/diner/manager
	id_trim = /datum/id_trim/diner/manager
	uniform = /obj/item/clothing/under/suit/burgundy/diner
	shoes = /obj/item/clothing/shoes/laceup

/datum/outfit/job/diner/chef
	name = /datum/job/away_mission/diner/chef::title
	jobtype = /datum/job/away_mission/diner/chef
	id_trim = /datum/id_trim/diner/chef
	uniform = /obj/item/clothing/under/costume/buttondown/diner
	suit = /obj/item/clothing/suit/toggle/chef/diner
	head = /obj/item/clothing/head/utility/chefhat/diner
	skillchips = list(/obj/item/skillchip/job/chef)

/datum/outfit/job/diner/waiter
	name = /datum/job/away_mission/diner/waiter::title
	jobtype = /datum/job/away_mission/diner/waiter
	id_trim = /datum/id_trim/diner/waiter
	uniform = /obj/item/clothing/under/misc/assistantformal/diner
	belt = /obj/item/storage/bag/tray

/datum/outfit/job/diner/guard
	name = /datum/job/away_mission/diner/guard::title
	jobtype = /datum/job/away_mission/diner/guard
	id_trim = /datum/id_trim/diner/guard
	uniform = /obj/item/clothing/under/misc/bouncer/diner
	suit = /obj/item/clothing/suit/jacket/leather/armored
	gloves = /obj/item/clothing/gloves/color/black
	shoes = /obj/item/clothing/shoes/jackboots
	glasses = /obj/item/clothing/glasses/sunglasses
	belt = /obj/item/radio
	suit_store = /obj/item/gun/ballistic/shotgun/lethal
	l_pocket = /obj/item/restraints/handcuffs
	backpack_contents = list(
		/obj/item/storage/box/lethalshot = 1,
		/obj/item/flashlight = 1,
		/obj/item/storage/medkit/emergency = 1,
	)

/datum/outfit/job/diner/janitor
	name = /datum/job/away_mission/diner/janitor::title
	jobtype = /datum/job/away_mission/diner/janitor
	id_trim = /datum/id_trim/diner/janitor
	uniform = /obj/item/clothing/under/rank/civilian/janitor/diner
	backpack_contents = list(/obj/item/reagent_containers/spray/cleaner = 1)
	skillchips = list(/obj/item/skillchip/job/janitor)

#undef ACCESS_DINER_STAFF
#undef ACCESS_DINER_OFFICE
