/datum/supply_pack/security/webbings
	name = "Ammo Webbings"
	crate_name = "ammo webbings crate"
	desc = "В этом ящике находятся две тактические разгрузки под магазины - обычная и темная, которые практично и удобно надеваются поверх униформы."
	cost = CARGO_CRATE_VALUE * 5
	access_view = ACCESS_SECURITY
	contains = list(
		/obj/item/clothing/accessory/ammo_vest = 1,
		/obj/item/clothing/accessory/ammo_vest/black = 1,
	)

/datum/supply_pack/security/gp9_pistols
	name = "GP-9 Pistols Crate"
	desc = "В этом ящике находятся два пистолета GP-9 калибра 9x25мм, и четыре магазина калибра 9x25мм НТ."
	cost = CARGO_CRATE_VALUE * 10
	access_view = ACCESS_SECURITY
	contains = list(
		/obj/item/storage/toolbox/guncase/ntcase/pistol/gp9 = 1,
	)
	crate_name = "GP-9 handguns crate"

/datum/supply_pack/security/gp9_ammo
	name = "9x25mm NT Ammo Crate"
	desc = "В этом ящике находятся два нелетальных магазина и два летальных магазина калибра 9x25мм НТ, и соответствующие коробки с боеприпасами."
	cost = CARGO_CRATE_VALUE * 6
	access_view = ACCESS_SECURITY
	contains = list(
		/obj/item/ammo_box/magazine/c9x25mm_pistol/sec_force = 2,
		/obj/item/ammo_box/magazine/c9x25mm_pistol/sec_force/rubber = 2,
		/obj/item/ammo_box/c9x25mm = 1,
		/obj/item/ammo_box/c9x25mm/rubber = 1,
	)
	crate_name = "9x25mm NT ammo crate"

/datum/supply_pack/security/gp9_ammospecial
	name = "9x25mm NT Special Ammo Crate"
	desc = "В этом ящике находятся два бронебойных магазина и два экспансивных магазина калибра 9x25мм НТ, и соответствующие коробки с боеприпасами."
	cost = CARGO_CRATE_VALUE * 8
	access_view = ACCESS_SECURITY
	contains = list(
		/obj/item/ammo_box/magazine/c9x25mm_pistol/sec_force/ap = 2,
		/obj/item/ammo_box/magazine/c9x25mm_pistol/sec_force/hp = 2,
		/obj/item/ammo_box/c9x25mm/ap = 1,
		/obj/item/ammo_box/c9x25mm/hp = 1,
	)
	crate_name = "9x25mm NT special ammo crate"

/datum/supply_pack/security/gp9_mags_extended
	name = "9x25mm NT Extended Magazines Crate"
	desc = "В этом ящике находятся два увеличенных магазина калибра 9x25мм НТ."
	cost = CARGO_CRATE_VALUE * 6
	access_view = ACCESS_SECURITY
	contains = list(
		/obj/item/ammo_box/magazine/c9x25mm_pistol/stendo = 1,
		/obj/item/ammo_box/magazine/c9x25mm_pistol/stendo/rubber = 1,
	)
	crate_name = "9x25mm NT extended magazines crate"

/datum/supply_pack/goody/gp9_mags_extended_single
	name = "9x25mm NT Extended Magazine Crate"
	desc = "B этом ящике находится один увеличенный магазин калибра 9x25мм НТ."
	cost = CARGO_CRATE_VALUE * 4
	access_view = ACCESS_WEAPONS
	contains = list(
		/obj/item/ammo_box/magazine/c9x25mm_pistol/stendo/starts_empty = 1,
	)

/datum/supply_pack/goody/gp9_single
	name = "GP-9 Pistol Single-Pack"
	desc = "В этом ящике находится один пистолет GP-9 калибра 9x25мм НТ с пустым магазином."
	cost = CARGO_CRATE_VALUE * 6
	access_view = ACCESS_WEAPONS
	contains = list(
		/obj/item/storage/toolbox/guncase/ntcase/pistol/gp9/no_ammo = 1,
	)

/datum/supply_pack/goody/c9x25mm/rubber
	name = "9x25mm NT Rubber Ammo Box"
	desc = "В этом ящике находится коробка резиновых патронов калибра 9x25мм НТ."
	cost = CARGO_CRATE_VALUE * 2
	contains = list(
		/obj/item/ammo_box/c9x25mm/rubber = 1,
	)

/datum/supply_pack/goody/c9x25mm/hp
	name = "9x25mm NT HP Ammo Box"
	desc = "В этом ящике находится коробка экспансивных патронов калибра 9x25мм НТ."
	cost = CARGO_CRATE_VALUE * 2
	contains = list(
		/obj/item/ammo_box/c9x25mm/hp = 1,
	)

/datum/supply_pack/goody/c9x25mm/ap
	name = "9x25mm NT AP Ammo Box"
	desc = "В этом ящике находится коробка бронебойных патронов калибра 9x25мм НТ."
	cost = CARGO_CRATE_VALUE * 2
	contains = list(
		/obj/item/ammo_box/c9x25mm/ap = 1,
	)

/datum/supply_pack/goody/c9x25mm
	name = "9x25mm NT Ammo Box"
	desc = "В этом ящике находится коробка летальных патронов калибра 9x25мм НТ."
	cost = CARGO_CRATE_VALUE * 2
	access_view = ACCESS_WEAPONS
	contains = list(
		/obj/item/ammo_box/c9x25mm = 1,
	)

/datum/supply_pack/security/armory/sledgehammer
	name = "D4 Tactical Sledgehammer"
	crate_name = "D4 tactical sledgehammer crate"
	desc = "В этом ящике находится композитный молот для создания брешей или уничтожения препятствий."
	cost = CARGO_CRATE_VALUE * 15
	access_view = ACCESS_ARMORY
	contains = list(
		/obj/item/sledgehammer/tactical = 1,
	)

/datum/supply_pack/security/holsters
	name = "Holsters (uniform)"
	crate_name = "holsters crate"
	desc = "В этом ящике находятся две обычные кобуры для пистолетов, которые надеваются поверх униформы."
	cost = CARGO_CRATE_VALUE * 10
	access_view = ACCESS_SECURITY
	contains = list(
		/obj/item/clothing/accessory/holster = 2
	)

/datum/supply_pack/security/armory/pdh_mags
	name = "PDH 'Osprey' .357 Magazines"
	crate_name = "PDH 'Osprey' magazines crate"
	desc = "В этом ящике находится три магазина калибра .357 для пистолетов PDH 'Osprey'."
	cost = CARGO_CRATE_VALUE * 10
	access_view = ACCESS_WEAPONS
	contains = list(
		/obj/item/ammo_box/magazine/c357 = 3,
	)

/datum/supply_pack/security/armory/ladon_mags
	name = "PDH 'Ladon' .50 AE Magazines"
	crate_name = "PDH 'Ladon' magazines crate"
	desc = "В этом ящике находится три магазина калибра .50 для пистолетов PDH 'Ladon'."
	cost = CARGO_CRATE_VALUE * 12
	access_view = ACCESS_WEAPONS
	contains = list(
		/obj/item/ammo_box/magazine/m50/lowpower = 3,
	)

/datum/supply_pack/security/armory/gp45m_special_mags
	name = "GP-45M Special Ammo Magazines"
	crate_name = "GP-45M special ammo crate"
	desc = "В этом ящике находятся два бронебойных магазина, два экспансивных магазина, один зажигательный магазин калибра .45, и соответствующие коробки с боеприпасами."
	cost = CARGO_CRATE_VALUE * 20
	access_view = ACCESS_WEAPONS
	contains = list(
		/obj/item/ammo_box/magazine/c45/ap = 2,
		/obj/item/ammo_box/magazine/c45/hp = 2,
		/obj/item/ammo_box/magazine/c45/incendiary = 1,
		/obj/item/ammo_box/c45/ap = 1,
		/obj/item/ammo_box/c45/hp = 1,
		/obj/item/ammo_box/c45/incendiary = 1,
	)

/datum/supply_pack/security/armory/gp38_special_mags
	name = "GP-38 Special Ammo Magazines"
	crate_name = "GP-38 special ammo crate"
	desc = "В этом ящике находятся два бронебойных магазина, два экспансивных магазина, один зажигательный магазин калибра .38, и соответствующие коробки с боеприпасами."
	cost = CARGO_CRATE_VALUE * 20
	access_view = ACCESS_WEAPONS
	contains = list(
		/obj/item/ammo_box/magazine/c38/ap = 2,
		/obj/item/ammo_box/magazine/c38/hp = 2,
		/obj/item/ammo_box/magazine/c38/hotshot = 1,
		/obj/item/ammo_box/c38/ap = 1,
		/obj/item/ammo_box/c38/hp = 1,
		/obj/item/ammo_box/c38/hotshot = 1,
	)

/datum/supply_pack/security/armory/x_02_laser_pistol
	name = "X-02 Energy Magazines"
	crate_name = "ящик с блоками питания"
	desc = "В этом ящике находятся блоки питания для лазерного пистолета X-02"
	cost = CARGO_CRATE_VALUE * 32
	access_view = ACCESS_WEAPONS
	contains = list(
		/obj/item/ammo_box/magazine/recharge/small = 2
	)
