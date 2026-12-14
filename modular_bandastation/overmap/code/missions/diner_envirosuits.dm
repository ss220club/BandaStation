/// Staff envirohelm with a welding visor and a torch built into the striped housing.
/obj/item/clothing/head/helmet/space/plasmaman/diner
	name = "гермошлем закусочной «Хряк Форсаж»"
	desc = "На тёмно-бирюзовом корпусе тянется гоночная полоса. В лобовую часть встроен фонарь, а под ним закреплено откидное сварочное забрало."
	icon = 'modular_bandastation/overmap/icons/diner_enviro_items.dmi'
	worn_icon = 'modular_bandastation/overmap/icons/diner_enviro_worn.dmi'
	lefthand_file = 'modular_bandastation/overmap/icons/diner_enviro_lefthand.dmi'
	righthand_file = 'modular_bandastation/overmap/icons/diner_enviro_righthand.dmi'
	icon_state = "diner_envirohelm"
	inhand_icon_state = "diner_envirohelm"

/// Fire-suppressing diner uniform with the running pig embroidered on the back.
/obj/item/clothing/under/plasmaman/diner
	name = "гермокомбинезон закусочной «Хряк Форсаж»"
	desc = "Защитный комбинезон для работы в кислородной атмосфере. На спине вышит розовый хряк, за которым тянется облачко пыли."
	icon = 'modular_bandastation/overmap/icons/diner_enviro_items.dmi'
	worn_icon = 'modular_bandastation/overmap/icons/diner_enviro_worn.dmi'
	lefthand_file = 'modular_bandastation/overmap/icons/diner_enviro_lefthand.dmi'
	righthand_file = 'modular_bandastation/overmap/icons/diner_enviro_righthand.dmi'
	icon_state = "diner_enviro_manager"
	inhand_icon_state = "diner_envirosuit"

/obj/item/clothing/under/plasmaman/diner/manager
	name = "гермокомбинезон управляющего «Хряк Форсаж»"

/obj/item/clothing/under/plasmaman/diner/chef
	name = "гермокомбинезон шеф-повара «Хряк Форсаж»"
	icon_state = "diner_enviro_chef"

/obj/item/clothing/under/plasmaman/diner/waiter
	name = "гермокомбинезон официанта «Хряк Форсаж»"
	icon_state = "diner_enviro_waiter"

/obj/item/clothing/under/plasmaman/diner/guard
	name = "гермокомбинезон охранника «Хряк Форсаж»"

/obj/item/clothing/under/plasmaman/diner/janitor
	name = "гермокомбинезон уборщика «Хряк Форсаж»"
	icon_state = "diner_enviro_janitor"

/// Protective gear goes on before the job outfit so its helmet and seals stay in place.
/datum/outfit/plasmaman/diner
	name = "Плазмамен закусочной «Хряк Форсаж»"
	head = /obj/item/clothing/head/helmet/space/plasmaman/diner
	gloves = /obj/item/clothing/gloves/color/plasmaman/white

/datum/outfit/plasmaman/diner/manager
	name = "Плазмамен — управляющий рестораном"
	uniform = /obj/item/clothing/under/plasmaman/diner/manager

/datum/outfit/plasmaman/diner/chef
	name = "Плазмамен — шеф-повар закусочной"
	uniform = /obj/item/clothing/under/plasmaman/diner/chef

/datum/outfit/plasmaman/diner/waiter
	name = "Плазмамен — официант закусочной"
	uniform = /obj/item/clothing/under/plasmaman/diner/waiter

/datum/outfit/plasmaman/diner/guard
	name = "Плазмамен — охранник закусочной"
	gloves = /obj/item/clothing/gloves/color/plasmaman/black
	uniform = /obj/item/clothing/under/plasmaman/diner/guard

/datum/outfit/plasmaman/diner/janitor
	name = "Плазмамен — уборщик закусочной"
	gloves = /obj/item/clothing/gloves/color/plasmaman/janny
	uniform = /obj/item/clothing/under/plasmaman/diner/janitor
