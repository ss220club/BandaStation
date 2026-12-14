#define COMET_CLOTHING_ICON 'modular_bandastation/overmap/icons/comet_clothing.dmi'
#define COMET_CLOTHING_WORN_ICON 'modular_bandastation/overmap/icons/comet_clothing_worn.dmi'
#define COMET_CLOTHING_LEFT_ICON 'modular_bandastation/overmap/icons/comet_clothing_lefthand.dmi'
#define COMET_CLOTHING_RIGHT_ICON 'modular_bandastation/overmap/icons/comet_clothing_righthand.dmi'

/// Formal uniform worn by the Comet driver.
/obj/item/clothing/under/suit/black/comet
	name = "китель водителя такси «Комета»"
	desc = "Тёмно-синий китель с золотистыми погонами и узким галстуком. На спине вышита комета."
	icon = COMET_CLOTHING_ICON
	worn_icon = COMET_CLOTHING_WORN_ICON
	icon_state = "comet_driver"
	inhand_icon_state = "comet_driver"
	lefthand_file = COMET_CLOTHING_LEFT_ICON
	righthand_file = COMET_CLOTHING_RIGHT_ICON

/// A checkerboard band makes the driver easy to spot at a busy dock.
/obj/item/clothing/head/hats/comet
	name = "фуражка водителя такси «Комета»"
	desc = "Жёлтая форменная фуражка с шашечками на околыше и тёмным лакированным козырьком."
	icon = COMET_CLOTHING_ICON
	worn_icon = COMET_CLOTHING_WORN_ICON
	icon_state = "comet_cap"
	inhand_icon_state = "comet_cap"
	lefthand_file = COMET_CLOTHING_LEFT_ICON
	righthand_file = COMET_CLOTHING_RIGHT_ICON

/// Workwear for the Comet engineer.
/obj/item/clothing/under/misc/overalls/comet
	name = "комбинезон бортинженера такси «Комета»"
	desc = "Янтарный рабочий комбинезон с усиленными коленями и светоотражающими полосами. На спине вышита комета."
	icon = COMET_CLOTHING_ICON
	worn_icon = COMET_CLOTHING_WORN_ICON
	icon_state = "comet_engineer"
	inhand_icon_state = "comet_engineer"
	lefthand_file = COMET_CLOTHING_LEFT_ICON
	righthand_file = COMET_CLOTHING_RIGHT_ICON

#undef COMET_CLOTHING_ICON
#undef COMET_CLOTHING_WORN_ICON
#undef COMET_CLOTHING_LEFT_ICON
#undef COMET_CLOTHING_RIGHT_ICON
