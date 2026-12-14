#define DINER_CLOTHING_ICON 'modular_bandastation/overmap/icons/diner_clothing.dmi'
#define DINER_CLOTHING_WORN_ICON 'modular_bandastation/overmap/icons/diner_clothing_worn.dmi'
#define DINER_CLOTHING_LEFT_ICON 'modular_bandastation/overmap/icons/diner_clothing_lefthand.dmi'
#define DINER_CLOTHING_RIGHT_ICON 'modular_bandastation/overmap/icons/diner_clothing_righthand.dmi'

/// The shift manager's tailored suit.
/obj/item/clothing/under/suit/burgundy/diner
	name = "костюм управляющего «Хряк Форсаж»"
	desc = "Тёмно-бирюзовый костюм управляющего закусочной. На левом лацкане блестит фирменный значок."
	icon = DINER_CLOTHING_ICON
	worn_icon = DINER_CLOTHING_WORN_ICON
	icon_state = "diner_manager"
	inhand_icon_state = "diner_manager"
	lefthand_file = DINER_CLOTHING_LEFT_ICON
	righthand_file = DINER_CLOTHING_RIGHT_ICON

/// Work shirt and trousers worn under the chef's coat.
/obj/item/clothing/under/costume/buttondown/diner
	name = "поварская форма «Хряк Форсаж»"
	desc = "Фирменная рубашка и брюки для долгой смены у гриля. Рукава можно закатать."
	icon = DINER_CLOTHING_ICON
	worn_icon = DINER_CLOTHING_WORN_ICON
	icon_state = "diner_chef"
	inhand_icon_state = "diner_chef"
	lefthand_file = DINER_CLOTHING_LEFT_ICON
	righthand_file = DINER_CLOTHING_RIGHT_ICON

/// The diner's chef jacket retains the regular coat's sleeves and storage.
/obj/item/clothing/suit/toggle/chef/diner
	name = "поварской китель «Хряк Форсаж»"
	desc = "Кремовый китель с двумя рядами бирюзовых пуговиц. На спине вышит розовый хряк с облачком."
	icon = DINER_CLOTHING_ICON
	worn_icon = DINER_CLOTHING_WORN_ICON
	icon_state = "diner_chef_coat"
	inhand_icon_state = "diner_chef_coat"
	lefthand_file = DINER_CLOTHING_LEFT_ICON
	righthand_file = DINER_CLOTHING_RIGHT_ICON

/// The chef's matching toque.
/obj/item/clothing/head/utility/chefhat/diner
	name = "поварской колпак «Хряк Форсаж»"
	desc = "Высокий поварской колпак с фирменным околышем."
	icon = DINER_CLOTHING_ICON
	worn_icon = DINER_CLOTHING_WORN_ICON
	icon_state = "diner_chef_hat"
	inhand_icon_state = "diner_chef_hat"
	lefthand_file = DINER_CLOTHING_LEFT_ICON
	righthand_file = DINER_CLOTHING_RIGHT_ICON

/// Dining-room service uniform.
/obj/item/clothing/under/misc/assistantformal/diner
	name = "форма официанта «Хряк Форсаж»"
	desc = "Коралловый жилет поверх кремовой рубашки. На коротком бирюзовом фартуке пришит карман."
	icon = DINER_CLOTHING_ICON
	worn_icon = DINER_CLOTHING_WORN_ICON
	icon_state = "diner_waiter"
	inhand_icon_state = "diner_waiter"
	lefthand_file = DINER_CLOTHING_LEFT_ICON
	righthand_file = DINER_CLOTHING_RIGHT_ICON

/// The guard's work uniform uses the standard bouncer cut.
/obj/item/clothing/under/misc/bouncer/diner
	name = "форма охранника «Хряк Форсаж»"
	desc = "Плотная форма вышибалы для долгих смен у входа в закусочную."

/// The janitor's work coveralls.
/obj/item/clothing/under/rank/civilian/janitor/diner
	name = "комбинезон уборщика «Хряк Форсаж»"
	desc = "Бирюзовый рабочий комбинезон с перекрёстными лямками. На штанинах нашиты светлые полосы."
	icon = DINER_CLOTHING_ICON
	worn_icon = DINER_CLOTHING_WORN_ICON
	icon_state = "diner_janitor"
	inhand_icon_state = "diner_janitor"
	lefthand_file = DINER_CLOTHING_LEFT_ICON
	righthand_file = DINER_CLOTHING_RIGHT_ICON

#undef DINER_CLOTHING_ICON
#undef DINER_CLOTHING_WORN_ICON
#undef DINER_CLOTHING_LEFT_ICON
#undef DINER_CLOTHING_RIGHT_ICON
