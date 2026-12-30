/datum/reagent/consumable/pancakebatter
	/// Raw pancake type created when this batter is splashed onto a griddle.
	var/pancake_type = /obj/item/food/pancakes/raw

/datum/reagent/consumable/pancakebatter/meat
	name = "Meat Pancake Batter"
	description = "Жидкое мясное тесто для блинов. Пять единиц на горячей плите превращаются в один блин."
	taste_description = "сырое мясное тесто"
	color = "#B87970"
	pancake_type = /obj/item/food/slavic/meat_pancake_raw

/datum/chemical_reaction/food/meat_pancakebatter
	results = list(/datum/reagent/consumable/pancakebatter/meat = 15)
	required_reagents = list(/datum/reagent/consumable/eggyolk = 6, /datum/reagent/consumable/eggwhite = 12, /datum/reagent/consumable/flour = 5, /datum/reagent/consumable/nutriment/protein = 5, /datum/reagent/water = 10)

/proc/return_slavic_ingredient_bowls(list/components, obj/item/food/result)
	var/reuse_bowl = result.trash_type == /obj/item/reagent_containers/cup/bowl
	for(var/obj/item/food/ingredient in components)
		if(ingredient.trash_type != /obj/item/reagent_containers/cup/bowl)
			continue
		if(reuse_bowl)
			reuse_bowl = FALSE
			continue
		SEND_SIGNAL(ingredient, COMSIG_ITEM_USED_AS_INGREDIENT, result)

/obj/item/food/slavic
	abstract_type = /obj/item/food/slavic
	icon = 'modular_bandastation/food_and_drinks/icons/foods/station_food.dmi'
	venue_value = FOOD_PRICE_CHEAP
	var/bake_result

/obj/item/food/slavic/make_bakeable()
	if(bake_result)
		AddComponent(/datum/component/bakeable, bake_result, rand(30 SECONDS, 40 SECONDS), TRUE, TRUE)
	else
		return ..()

/obj/item/food/slavic/food_grilled(datum/source, obj/item/food/grill_result)
	. = ..()
	for(var/datum/reagent/consumable/nutriment/nutriment in grill_result.reagents.reagent_list)
		if(nutriment.carry_food_tastes)
			nutriment.data = counterlist_normalise(grill_result.tastes.Copy())

/obj/item/food/slavic/on_craft_completion(list/components, datum/crafting_recipe/current_recipe, atom/crafter)
	. = ..()
	return_slavic_ingredient_bowls(components, src)

// --- Pancakes ---

/obj/item/food/slavic/meat_pancake
	name = "meat pancake"
	desc = "Тонкий блин из мясного теста, обжаренный до румяной корочки."
	icon_state = "meat_blini"
	food_reagents = list(/datum/reagent/consumable/nutriment = 2, /datum/reagent/consumable/nutriment/protein = 2)
	foodtypes = MEAT
	crafting_complexity = FOOD_COMPLEXITY_2
	tastes = list("жареное мясо" = 2)

/obj/item/food/slavic/meat_pancake_raw
	name = "raw meat pancake"
	desc = "Сырая порция мясного теста, разлитая в форме тонкого блина. Перед подачей её нужно обжарить."
	icon_state = "meat_blini_raw"
	food_reagents = list(/datum/reagent/consumable/nutriment = 2, /datum/reagent/consumable/nutriment/protein = 2)
	tastes = list("сырое мясное тесто" = 1)
	foodtypes = MEAT | RAW
	crafting_complexity = FOOD_COMPLEXITY_1

/obj/item/food/slavic/meat_pancake_raw/make_grillable()
	AddComponent(/datum/component/grillable, /obj/item/food/slavic/meat_pancake, rand(20 SECONDS, 30 SECONDS), TRUE, TRUE)

/obj/item/food/slavic/pancakes
	abstract_type = /obj/item/food/slavic/pancakes
	foodtypes = GRAIN|DAIRY|SUGAR
	crafting_complexity = FOOD_COMPLEXITY_3

/obj/item/food/slavic/pancakes/meat_based
	abstract_type = /obj/item/food/slavic/pancakes/meat_based
	foodtypes = MEAT|VEGETABLES

/obj/item/food/slavic/pancakes/cottage_cheese
	name = "pancakes with cottage cheese"
	desc = "Тонкие блинчики с мягкой творожной начинкой и лёгкой сладостью."
	icon_state = "blini_tvorog"
	food_reagents = list(/datum/reagent/consumable/nutriment = 6, /datum/reagent/consumable/sugar = 2, /datum/reagent/consumable/nutriment/protein = 5)
	tastes = list("тонкий блин" = 2, "творог" = 1)

/obj/item/food/slavic/pancakes/sour_cream
	name = "pancakes with sour cream"
	desc = "Румяные блины с густой сметаной. Её кислинка оттеняет мягкий вкус теста."
	icon_state = "blini_smetana"
	food_reagents = list(/datum/reagent/consumable/nutriment = 6, /datum/reagent/consumable/sugar = 2, /datum/reagent/consumable/nutriment/protein = 3)
	tastes = list("тонкий блин" = 2, "сметана" = 1)

/obj/item/food/slavic/pancakes/berries
	name = "pancakes with berries"
	desc = "Блинчики с сочной ягодной начинкой и кисло-сладким вкусом."
	icon_state = "blini_berries"
	food_reagents = list(/datum/reagent/consumable/nutriment = 6, /datum/reagent/consumable/nutriment/vitamin = 5, /datum/reagent/consumable/sugar = 2)
	foodtypes = GRAIN|FRUIT|SUGAR
	tastes = list("тонкий блин" = 2, "ягоды" = 1)

/obj/item/food/slavic/pancakes/chocolate
	name = "pancakes with chocolate"
	desc = "Мягкие блины с насыщенной шоколадной начинкой."
	icon_state = "blini_chocolate"
	food_reagents = list(/datum/reagent/consumable/nutriment = 6, /datum/reagent/consumable/sugar = 5)
	foodtypes = GRAIN|SUGAR
	tastes = list("тонкий блин" = 2, "шоколад" = 1)

/obj/item/food/slavic/pancakes/apple
	name = "pancakes with apple"
	desc = "Тонкие блинчики с яблочной начинкой и лёгким фруктовым ароматом."
	icon_state = "blini_apple"
	food_reagents = list(/datum/reagent/consumable/nutriment = 6, /datum/reagent/consumable/nutriment/vitamin = 3, /datum/reagent/consumable/sugar = 2)
	foodtypes = GRAIN|FRUIT|SUGAR
	tastes = list("тонкий блин" = 2, "яблоко" = 1)

/obj/item/food/slavic/pancakes/condensed_milk
	name = "pancakes with condensed milk"
	desc = "Блины с густым сгущённым молоком и сладким сливочным вкусом."
	icon_state = "blini_condensed_milk"
	food_reagents = list(/datum/reagent/consumable/nutriment = 6, /datum/reagent/consumable/sugar = 6, /datum/reagent/consumable/nutriment/protein = 2)
	tastes = list("тонкий блин" = 2, "сгущённое молоко" = 1)

/obj/item/food/slavic/pancakes/soy
	name = "pancakes with soybeans"
	desc = "Блинчики с начинкой из соевых бобов. Мягкое тесто сочетается с плотной бобовой начинкой."
	icon_state = "blini_soy"
	food_reagents = list(/datum/reagent/consumable/nutriment = 6, /datum/reagent/consumable/nutriment/vitamin = 3, /datum/reagent/consumable/nutriment/protein = 2)
	foodtypes = GRAIN|SUGAR|VEGETABLES
	tastes = list("тонкий блин" = 2, "соевые бобы" = 1)

/obj/item/food/slavic/pancakes/pumpkin
	name = "pancakes with pumpkin"
	desc = "Блины с мягкой тыквенной начинкой, придающей им лёгкую сладость."
	icon_state = "blini_pumpkin"
	food_reagents = list(/datum/reagent/consumable/nutriment = 6, /datum/reagent/consumable/nutriment/vitamin = 5)
	foodtypes = GRAIN|VEGETABLES|SUGAR
	tastes = list("тонкий блин" = 2, "тыква" = 1)

/obj/item/food/slavic/pancakes/pineapple
	name = "pancakes with pineapple"
	desc = "Тонкие блины с сочной ананасовой начинкой и выраженной фруктовой кислинкой."
	icon_state = "blini_pineapple"
	food_reagents = list(/datum/reagent/consumable/nutriment = 6, /datum/reagent/consumable/nutriment/vitamin = 5, /datum/reagent/consumable/pineapplejuice = 5)
	foodtypes = GRAIN|PINEAPPLE|SUGAR|FRUIT
	tastes = list("тонкий блин" = 2, "ананас" = 1)

/obj/item/food/slavic/pancakes/peanut_butter
	name = "pancakes with peanut butter"
	desc = "Блинчики с густой арахисовой пастой и насыщенным ореховым вкусом."
	icon_state = "blini_peanut_butter"
	food_reagents = list(/datum/reagent/consumable/nutriment = 6, /datum/reagent/consumable/peanut_butter = 5, /datum/reagent/consumable/sugar = 2)
	foodtypes = GRAIN|NUTS|SUGAR
	tastes = list("тонкий блин" = 2, "арахисовая паста" = 1)

/obj/item/food/slavic/pancakes/ham_cheese
	name = "pancakes with ham and cheese"
	desc = "Блины с обжаренным беконом и мягким сыром."
	icon_state = "blini_ham_cheese"
	food_reagents = list(/datum/reagent/consumable/nutriment = 8, /datum/reagent/consumable/nutriment/vitamin = 2, /datum/reagent/consumable/nutriment/protein = 5)
	foodtypes = GRAIN|MEAT|DAIRY|BREAKFAST
	tastes = list("тонкий блин" = 2, "бекон и сыр" = 1)
	custom_materials = list(/datum/material/meat = MEATDISH_MATERIAL_AMOUNT * 2)

/obj/item/food/slavic/pancakes/fish_cucumber
	name = "pancakes with fish"
	desc = "Блинчики с рыбной начинкой и свежим огурцом, добавляющим сочность и хруст."
	icon_state = "blini_fish_cucumber"
	food_reagents = list(/datum/reagent/consumable/nutriment = 8, /datum/reagent/consumable/nutriment/vitamin = 4, /datum/reagent/consumable/nutriment/protein = 7)
	foodtypes = GRAIN|DAIRY|SEAFOOD|VEGETABLES
	tastes = list("тонкий блин" = 2, "рыба и свежий огурец" = 1)

/obj/item/food/slavic/pancakes/meat
	name = "pancakes with meat"
	desc = "Румяные блинчики с начинкой из обжаренного мяса."
	icon_state = "blini_meat"
	food_reagents = list(/datum/reagent/consumable/nutriment = 8, /datum/reagent/consumable/nutriment/vitamin = 3, /datum/reagent/consumable/nutriment/protein = 7)
	foodtypes = GRAIN|MEAT|VEGETABLES
	tastes = list("тонкий блин" = 2, "жареное мясо" = 1)
	custom_materials = list(/datum/material/meat = MEATDISH_MATERIAL_AMOUNT * 2)

/obj/item/food/slavic/pancakes/potato_mushroom
	name = "pancakes with potatoes and mushrooms"
	desc = "Блины с картофелем и грибами. Мягкая картофельная начинка пропитана грибным ароматом."
	icon_state = "blini_potato_mushroom"
	food_reagents = list(/datum/reagent/consumable/nutriment = 8, /datum/reagent/consumable/nutriment/vitamin = 7, /datum/reagent/consumable/nutriment/protein = 2)
	foodtypes = GRAIN|VEGETABLES|MUSHROOM
	tastes = list("тонкий блин" = 2, "картофель и грибы" = 1)

/obj/item/food/slavic/pancakes/beetroot
	name = "pancakes with beetroot"
	desc = "Блинчики со свёклой и чесноком. Сладковатая овощная начинка обладает лёгкой остротой."
	icon_state = "blini_beetroot"
	food_reagents = list(/datum/reagent/consumable/nutriment = 8, /datum/reagent/consumable/nutriment/vitamin = 7, /datum/reagent/consumable/nutriment/protein = 2)
	foodtypes = GRAIN|VEGETABLES
	tastes = list("тонкий блин" = 2, "свёкла и чеснок" = 1)

/obj/item/food/slavic/pancakes/breakfast
	name = "breakfast pancake"
	desc = "Блин с беконом и жареным яйцом. Сытная начинка для плотного завтрака."
	icon_state = "blini_breakfast"
	food_reagents = list(/datum/reagent/consumable/nutriment = 7, /datum/reagent/consumable/nutriment/protein = 7, /datum/reagent/consumable/nutriment/vitamin = 3)
	foodtypes = GRAIN|VEGETABLES|MEAT|BREAKFAST|EGG
	tastes = list("тонкий блин" = 2, "бекон и жареное яйцо" = 1)
	custom_materials = list(/datum/material/meat = MEATDISH_MATERIAL_AMOUNT)

/obj/item/food/slavic/pancakes/sausage
	name = "pancake with sausage"
	desc = "Сарделька с соусом, завёрнутая в тонкий блин."
	icon_state = "blini_sausage"
	food_reagents = list(/datum/reagent/consumable/nutriment = 7, /datum/reagent/consumable/nutriment/vitamin = 3, /datum/reagent/consumable/nutriment/protein = 4)
	foodtypes = GRAIN|VEGETABLES|MEAT
	tastes = list("тонкий блин" = 2, "сарделька и соус" = 1)
	custom_materials = list(/datum/material/meat = MEATDISH_MATERIAL_AMOUNT * 3)

/obj/item/food/slavic/pancakes/veggie
	name = "pancake with vegetables"
	desc = "Блин с овощной начинкой. Свежие овощи придают ему сочность и лёгкий хруст."
	icon_state = "blini_veggie"
	food_reagents = list(/datum/reagent/consumable/nutriment = 7, /datum/reagent/consumable/nutriment/vitamin = 9)
	foodtypes = GRAIN|VEGETABLES
	tastes = list("тонкий блин" = 2, "свежие овощи" = 1)

/obj/item/food/slavic/pancakes/chicken_cream
	name = "pancake with chicken and cream"
	desc = "Блин с курицей в сливочном соусе. Нежная начинка обладает мягким сливочным вкусом."
	icon_state = "blini_chicken_cream"
	food_reagents = list(/datum/reagent/consumable/nutriment = 7, /datum/reagent/consumable/nutriment/vitamin = 3, /datum/reagent/consumable/nutriment/protein = 5)
	foodtypes = GRAIN|VEGETABLES|MEAT|DAIRY
	tastes = list("тонкий блин" = 2, "курица в сливках" = 1)
	custom_materials = list(/datum/material/meat = MEATDISH_MATERIAL_AMOUNT * 3)

/obj/item/food/slavic/pancakes/caesar
	name = "Caesar pancake"
	desc = "Блин с курицей и сырным соусом по мотивам салата «Цезарь»."
	icon_state = "blini_caesar"
	food_reagents = list(/datum/reagent/consumable/nutriment = 7, /datum/reagent/consumable/nutriment/vitamin = 4, /datum/reagent/consumable/nutriment/protein = 5)
	foodtypes = GRAIN|VEGETABLES|MEAT
	tastes = list("тонкий блин" = 2, "курица и сырный соус" = 1)
	custom_materials = list(/datum/material/meat = MEATDISH_MATERIAL_AMOUNT * 3)

/obj/item/food/slavic/pancakes/meat_based/cucumber
	name = "meat pancakes with cucumber"
	desc = "Мясные блины со свежим огурцом. Хрустящая начинка дополняет обжаренное мясное тесто."
	icon_state = "meat_blini_cucumber"
	food_reagents = list(/datum/reagent/consumable/nutriment = 10, /datum/reagent/consumable/nutriment/vitamin = 3, /datum/reagent/consumable/nutriment/protein = 7)
	tastes = list("жареное мясо" = 2, "свежий огурец" = 1)
	custom_materials = list(/datum/material/meat = MEATDISH_MATERIAL_AMOUNT)

/obj/item/food/slavic/pancakes/meat_based/combo
	name = "meat pancakes combo"
	desc = "Мясные блины с начинкой из нескольких мясных продуктов. Плотное и сытное блюдо."
	icon_state = "meat_blini_combo"
	food_reagents = list(/datum/reagent/consumable/nutriment = 10, /datum/reagent/consumable/nutriment/vitamin = 2, /datum/reagent/consumable/nutriment/protein = 12)
	tastes = list("жареное мясо" = 2, "мясное ассорти" = 1)
	custom_materials = list(/datum/material/meat = MEATDISH_MATERIAL_AMOUNT * 3)

/obj/item/food/slavic/pancakes/meat_based/cabbage
	name = "inside-out cabbage roll pancakes"
	desc = "Мясные блины с капустной начинкой. Сочетание мяса и капусты напоминает голубцы."
	icon_state = "meat_blini_cabbage"
	food_reagents = list(/datum/reagent/consumable/nutriment = 10, /datum/reagent/consumable/nutriment/vitamin = 5, /datum/reagent/consumable/nutriment/protein = 6)
	tastes = list("жареное мясо" = 2, "тушёная капуста" = 1)

/obj/item/food/slavic/pancakes/meat_based/spicy
	name = "spicy meat pancakes"
	desc = "Мясные блины с острым перцем. Пряная начинка оставляет заметное жгучее послевкусие."
	icon_state = "meat_blini_spicy"
	food_reagents = list(/datum/reagent/consumable/nutriment = 10, /datum/reagent/consumable/nutriment/vitamin = 8, /datum/reagent/consumable/capsaicin = 4, /datum/reagent/consumable/nutriment/protein = 6)
	tastes = list("жареное мясо" = 2, "острый перец" = 1)

/obj/item/food/slavic/pancakes/meat_based/mushroom
	name = "meat pancakes with mushrooms"
	desc = "Мясные блины с грибной начинкой и насыщенным ароматом жареных грибов."
	icon_state = "meat_blini_mushroom"
	food_reagents = list(/datum/reagent/consumable/nutriment = 10, /datum/reagent/consumable/nutriment/vitamin = 5, /datum/reagent/consumable/nutriment/protein = 9)
	foodtypes = MEAT|MUSHROOM
	tastes = list("жареное мясо" = 2, "жареные грибы" = 1)

/obj/item/food/slavic/pancakes/meat_based/kebab
	name = "kebab meat pancake"
	desc = "Мясной блин с начинкой из жареного мяса и лука."
	icon_state = "meat_blini_shashlik"
	food_reagents = list(/datum/reagent/consumable/nutriment = 8, /datum/reagent/consumable/nutriment/vitamin = 3, /datum/reagent/consumable/nutriment/protein = 12)
	tastes = list("жареное мясо" = 2, "жареное мясо и лук" = 1)
	custom_materials = list(/datum/material/meat = MEATDISH_MATERIAL_AMOUNT * 3)

/obj/item/food/slavic/pancakes/meat_based/egg
	name = "meat pancake with egg and mushrooms"
	desc = "Мясной блин с яйцом и грибами. Мягкая начинка дополнена выраженным грибным вкусом."
	icon_state = "meat_blini_egg"
	food_reagents = list(/datum/reagent/consumable/nutriment = 8, /datum/reagent/consumable/nutriment/vitamin = 4, /datum/reagent/consumable/nutriment/protein = 10)
	foodtypes = MEAT|EGG|MUSHROOM
	tastes = list("жареное мясо" = 2, "яйцо и грибы" = 1)
	custom_materials = list(/datum/material/meat = MEATDISH_MATERIAL_AMOUNT)

/obj/item/food/slavic/pancakes/meat_based/fish
	name = "meat pancake with fish"
	desc = "Мясной блин с рыбной начинкой. В одном блюде сочетаются жареное мясо и рыба."
	icon_state = "meat_blini_fish"
	food_reagents = list(/datum/reagent/consumable/nutriment = 8, /datum/reagent/consumable/nutriment/vitamin = 5, /datum/reagent/consumable/nutriment/protein = 10)
	foodtypes = VEGETABLES|MEAT|SEAFOOD
	tastes = list("жареное мясо" = 2, "рыба" = 1)

/obj/item/food/slavic/pancakes/meat_based/veggie
	name = "meat pancake with vegetables"
	desc = "Мясной блин с овощами. Сочная начинка оттеняет насыщенный вкус мясного теста."
	icon_state = "meat_blini_veggie"
	food_reagents = list(/datum/reagent/consumable/nutriment = 8, /datum/reagent/consumable/nutriment/vitamin = 9, /datum/reagent/consumable/nutriment/protein = 7)
	tastes = list("жареное мясо" = 2, "свежие овощи" = 1)

/obj/item/food/slavic/pancakes/meat_based/ambrosia
	name = "meat pancake with ambrosia"
	desc = "Мясной блин с амброзией и овощной начинкой. Зелень придаёт блюду пряный аромат."
	icon_state = "meat_blini_ambrosia"
	food_reagents = list(/datum/reagent/consumable/nutriment = 8, /datum/reagent/consumable/nutriment/vitamin = 4, /datum/reagent/consumable/nutriment/protein = 8, /datum/reagent/consumable/capsaicin = 4)
	tastes = list("жареное мясо" = 2, "пряная зелень" = 1)

/obj/item/food/slavic/pancakes/meat_based/rat
	name = "meat pancake with rat"
	desc = "Мясной блин с начинкой из крысы."
	icon_state = "meat_blini_rat"
	food_reagents = list(/datum/reagent/consumable/nutriment = 3, /datum/reagent/consumable/nutriment/protein = 7)
	foodtypes = MEAT | GROSS | RAW
	crafting_complexity = FOOD_COMPLEXITY_2
	tastes = list("жареное мясо" = 2, "дохлая крыса" = 1)

// --- Cottage cheese, sour cream, condensed milk, pastry ---

/obj/item/food/slavic/sour_cream
	name = "sour cream"
	desc = "Густая сметана с мягким сливочным вкусом и лёгкой кислинкой."
	icon_state = "smetana"
	food_reagents = list(/datum/reagent/consumable/nutriment = 4, /datum/reagent/consumable/nutriment/vitamin = 1, /datum/reagent/consumable/nutriment/protein = 2)
	foodtypes = DAIRY
	crafting_complexity = FOOD_COMPLEXITY_2
	tastes = list("сливочная кислинка" = 1)
	trash_type = /obj/item/reagent_containers/cup/bowl

/obj/item/food/slavic/condensed_milk
	name = "condensed milk"
	desc = "Густое сладкое сгущённое молоко со сливочным вкусом. Подходит к блинам, сырникам и выпечке."
	icon_state = "condensed_milk"
	food_reagents = list(/datum/reagent/consumable/nutriment = 4, /datum/reagent/consumable/nutriment/protein = 4)
	foodtypes = DAIRY|SUGAR
	crafting_complexity = FOOD_COMPLEXITY_1
	tastes = list("сладкое молоко" = 2, "сливки" = 1)
	trash_type = /obj/item/reagent_containers/cup/bowl

/obj/item/food/slavic/cottage_cheese
	name = "cottage cheese"
	desc = "Мягкий зернистый творог с характерным кисломолочным вкусом. Основа для десертов и выпечки."
	icon_state = "tvorog"
	food_reagents = list(/datum/reagent/consumable/nutriment = 5, /datum/reagent/consumable/nutriment/vitamin = 1, /datum/reagent/consumable/nutriment/protein = 4)
	foodtypes = DAIRY
	crafting_complexity = FOOD_COMPLEXITY_2
	tastes = list("свежий творог" = 2, "молочная кислинка" = 1)

/obj/item/food/slavic/cottage_cheese_dish
	abstract_type = /obj/item/food/slavic/cottage_cheese_dish
	foodtypes = DAIRY|SUGAR
	crafting_complexity = FOOD_COMPLEXITY_3
	trash_type = /obj/item/reagent_containers/cup/bowl

/obj/item/food/slavic/cottage_cheese_porridge
	parent_type = /obj/item/food/slavic/cottage_cheese_dish
	name = "cottage cheese porridge"
	desc = "Мягкий творог, смешанный со сметаной и сахаром до нежной консистенции."
	icon_state = "tvorog_porridge"
	food_reagents = list(/datum/reagent/consumable/nutriment = 7, /datum/reagent/consumable/nutriment/vitamin = 5, /datum/reagent/consumable/sugar = 5, /datum/reagent/consumable/nutriment/protein = 4)
	tastes = list("творог" = 2, "сметана и сахар" = 1)

/obj/item/food/slavic/cottage_cheese_pumpkin
	parent_type = /obj/item/food/slavic/cottage_cheese_dish
	name = "cottage cheese with pumpkin"
	desc = "Творог с тыквой. Мягкая овощная добавка придаёт блюду сладковатый вкус."
	icon_state = "tvorog_pumpkin"
	food_reagents = list(/datum/reagent/consumable/nutriment = 8, /datum/reagent/consumable/nutriment/vitamin = 3, /datum/reagent/consumable/sugar = 5, /datum/reagent/consumable/nutriment/protein = 4)
	foodtypes = DAIRY|SUGAR|VEGETABLES
	tastes = list("творог" = 2, "тыква" = 1)

/obj/item/food/slavic/cottage_cheese_chocolate
	parent_type = /obj/item/food/slavic/cottage_cheese_dish
	name = "cottage cheese with chocolate"
	desc = "Творожный десерт с шоколадом. Сочетание лёгкой кислинки и насыщенной шоколадной сладости."
	icon_state = "tvorog_chocolate"
	food_reagents = list(/datum/reagent/consumable/nutriment = 8, /datum/reagent/consumable/nutriment/vitamin = 5, /datum/reagent/consumable/sugar = 7, /datum/reagent/consumable/nutriment/protein = 4)
	tastes = list("творог" = 2, "шоколад" = 1)

/obj/item/food/slavic/cottage_cheese_orange
	parent_type = /obj/item/food/slavic/cottage_cheese_dish
	name = "cottage cheese with orange"
	desc = "Творог с сочным апельсином. Цитрус добавляет свежий аромат и кисло-сладкий вкус."
	icon_state = "tvorog_orange"
	food_reagents = list(/datum/reagent/consumable/nutriment = 7, /datum/reagent/consumable/nutriment/vitamin = 7, /datum/reagent/consumable/sugar = 5, /datum/reagent/consumable/nutriment/protein = 4)
	foodtypes = DAIRY|SUGAR|FRUIT|ORANGES
	tastes = list("творог" = 2, "апельсин" = 1)

/obj/item/food/slavic/cottage_cheese_cherry
	parent_type = /obj/item/food/slavic/cottage_cheese_dish
	name = "cottage cheese with cherry"
	desc = "Творог с вишней. Сочные ягоды придают десерту выраженную кислинку."
	icon_state = "tvorog_cherry"
	food_reagents = list(/datum/reagent/consumable/nutriment = 7, /datum/reagent/consumable/nutriment/vitamin = 7, /datum/reagent/consumable/sugar = 7, /datum/reagent/consumable/nutriment/protein = 4)
	foodtypes = DAIRY|SUGAR|FRUIT
	tastes = list("творог" = 2, "вишня" = 1)

/obj/item/food/slavic/cottage_cheese_fruit
	parent_type = /obj/item/food/slavic/cottage_cheese_dish
	name = "cottage cheese with fruit"
	desc = "Творожный десерт с цитрусовыми и ягодами. Сочная фруктовая добавка дополняет мягкую основу."
	icon_state = "tvorog_fruit"
	food_reagents = list(/datum/reagent/consumable/nutriment = 10, /datum/reagent/consumable/nutriment/vitamin = 9, /datum/reagent/consumable/sugar = 7, /datum/reagent/consumable/nutriment/protein = 4)
	foodtypes = DAIRY|SUGAR|FRUIT|ORANGES
	crafting_complexity = FOOD_COMPLEXITY_4
	tastes = list("творог" = 2, "цитрусовые и ягоды" = 1)

/obj/item/food/slavic/cottage_cheese_banana
	parent_type = /obj/item/food/slavic/cottage_cheese_dish
	name = "cottage cheese with banana"
	desc = "Творог с бананом. Мягкая фруктовая мякоть придаёт десерту сладость и густую текстуру."
	icon_state = "tvorog_banana"
	food_reagents = list(/datum/reagent/consumable/nutriment = 9, /datum/reagent/consumable/nutriment/vitamin = 3, /datum/reagent/consumable/sugar = 5, /datum/reagent/consumable/nutriment/protein = 4)
	foodtypes = DAIRY|SUGAR|FRUIT
	tastes = list("творог" = 2, "банан" = 1)

/obj/item/food/slavic/cottage_cheese_berries
	parent_type = /obj/item/food/slavic/cottage_cheese_dish
	name = "cottage cheese with berries"
	desc = "Творог с ягодами. Лёгкая молочная кислинка сочетается с ягодной сладостью."
	icon_state = "tvorog_berries"
	food_reagents = list(/datum/reagent/consumable/nutriment = 8, /datum/reagent/consumable/nutriment/vitamin = 7, /datum/reagent/consumable/sugar = 5, /datum/reagent/consumable/nutriment/protein = 4)
	foodtypes = DAIRY|SUGAR|FRUIT
	tastes = list("творог" = 2, "ягоды" = 1)

/obj/item/food/slavic/cottage_cheese_nuts_honey
	parent_type = /obj/item/food/slavic/cottage_cheese_dish
	name = "cottage cheese with nuts and honey"
	desc = "Творожный десерт с орехами, мёдом и печеньем. Мягкая основа дополнена хрустящими кусочками."
	icon_state = "tvorog_nuts_honey"
	food_reagents = list(/datum/reagent/consumable/nutriment = 12, /datum/reagent/consumable/nutriment/vitamin = 5, /datum/reagent/consumable/sugar = 7, /datum/reagent/consumable/nutriment/protein = 4, /datum/reagent/consumable/honey = 5)
	foodtypes = DAIRY|SUGAR|NUTS|GRAIN
	crafting_complexity = FOOD_COMPLEXITY_4
	tastes = list("творог" = 2, "орехи и мёд" = 1)

/obj/item/food/slavic/cottage_cheese_apple_berries
	parent_type = /obj/item/food/slavic/cottage_cheese_dish
	name = "cottage cheese with apple and berries"
	desc = "Творог с яблоком и ягодами. Сочная начинка добавляет свежий кисло-сладкий вкус."
	icon_state = "tvorog_apple_berries"
	food_reagents = list(/datum/reagent/consumable/nutriment = 10, /datum/reagent/consumable/nutriment/vitamin = 6, /datum/reagent/consumable/sugar = 6, /datum/reagent/consumable/nutriment/protein = 4)
	foodtypes = DAIRY|SUGAR|FRUIT|NUTS
	crafting_complexity = FOOD_COMPLEXITY_4
	tastes = list("творог" = 2, "яблоко и ягоды" = 1)

/obj/item/food/slavic/cottage_cheese_pastry
	food_flags = FOOD_FINGER_FOOD
	name = "cottage cheese pastry"
	desc = "Сочник из рассыпчатого теста с мягкой творожной начинкой, сложенный в форме полумесяца."
	icon_state = "sochnik"
	food_reagents = list(/datum/reagent/consumable/nutriment = 5, /datum/reagent/consumable/sugar = 6, /datum/reagent/consumable/nutriment/protein = 2)
	foodtypes = DAIRY|SUGAR|GRAIN
	crafting_complexity = FOOD_COMPLEXITY_2
	tastes = list("песочное тесто" = 2, "сладкая творожная начинка" = 1)

/obj/item/food/slavic/cottage_cheese_pastry_raw
	name = "raw cottage cheese pastry"
	desc = "Сложенная пополам заготовка из песочного теста с творожной начинкой. Готова к выпечке."
	icon_state = "sochnik_raw"
	food_reagents = list(/datum/reagent/consumable/nutriment = 4, /datum/reagent/consumable/sugar = 6, /datum/reagent/consumable/nutriment/protein = 2)
	foodtypes = DAIRY|SUGAR|GRAIN|RAW
	crafting_complexity = FOOD_COMPLEXITY_2
	tastes = list("сырое творожное тесто" = 1)
	bake_result = /obj/item/food/slavic/cottage_cheese_pastry

// --- Cottage cheese fritters ---

/obj/item/food/slavic/cottage_cheese_fritter
	abstract_type = /obj/item/food/slavic/cottage_cheese_fritter
	foodtypes = DAIRY|SUGAR
	crafting_complexity = FOOD_COMPLEXITY_2

/obj/item/food/slavic/cottage_cheese_fritter/cooked
	food_flags = FOOD_FINGER_FOOD
	name = "cottage cheese fritter"
	desc = "Обжаренный сырник с золотистой корочкой и мягкой творожной серединой."
	icon_state = "syrnik"
	food_reagents = list(/datum/reagent/consumable/nutriment = 5, /datum/reagent/consumable/sugar = 3, /datum/reagent/consumable/nutriment/protein = 2)
	tastes = list("обжаренный творог" = 2)

/obj/item/food/slavic/cottage_cheese_fritter/raw
	name = "raw cottage cheese fritter"
	desc = "Небольшая заготовка из сладкой творожной массы. Перед подачей её нужно обжарить."
	icon_state = "syrnik_raw"
	food_reagents = list(/datum/reagent/consumable/nutriment = 4, /datum/reagent/consumable/sugar = 3, /datum/reagent/consumable/nutriment/protein = 2)
	foodtypes = DAIRY|SUGAR|RAW
	crafting_complexity = FOOD_COMPLEXITY_1
	tastes = list("сырой творог" = 2, "тесто" = 1)

/obj/item/food/slavic/cottage_cheese_fritter/raw/make_grillable()
	AddComponent(/datum/component/grillable, /obj/item/food/slavic/cottage_cheese_fritter/cooked, rand(30 SECONDS, 40 SECONDS), TRUE, TRUE)

/obj/item/food/slavic/cottage_cheese_fritter/raw/food_grilled(datum/source, obj/item/food/grill_result)
	grill_result.reagents.convert_reagent(/datum/reagent/consumable/flour, /datum/reagent/consumable/nutriment)
	grill_result.reagents.convert_reagent(/datum/reagent/consumable/eggyolk, /datum/reagent/consumable/nutriment/protein)
	grill_result.reagents.convert_reagent(/datum/reagent/consumable/eggwhite, /datum/reagent/consumable/nutriment/protein)
	return ..()

/obj/item/food/slavic/cottage_cheese_fritter/serving
	abstract_type = /obj/item/food/slavic/cottage_cheese_fritter/serving
	crafting_complexity = FOOD_COMPLEXITY_3

/obj/item/food/slavic/cottage_cheese_fritter/serving/honey
	name = "cottage cheese fritters with honey"
	desc = "Порция румяных сырников с густым мёдом и нежной творожной серединой."
	icon_state = "syrnik_honey"
	food_reagents = list(/datum/reagent/consumable/nutriment = 15, /datum/reagent/consumable/nutriment/vitamin = 2, /datum/reagent/consumable/sugar = 10, /datum/reagent/consumable/nutriment/protein = 6, /datum/reagent/consumable/honey = 5)
	tastes = list("обжаренный творог" = 2, "мёд" = 1)

/obj/item/food/slavic/cottage_cheese_fritter/serving/berries
	name = "cottage cheese fritters with berries"
	desc = "Сырники с ягодами. Кисло-сладкий сок дополняет мягкий творожный вкус."
	icon_state = "syrnik_berries"
	food_reagents = list(/datum/reagent/consumable/nutriment = 15, /datum/reagent/consumable/nutriment/vitamin = 5, /datum/reagent/consumable/sugar = 9, /datum/reagent/consumable/nutriment/protein = 6, /datum/reagent/consumable/berryjuice = 5)
	foodtypes = DAIRY|SUGAR|FRUIT
	tastes = list("обжаренный творог" = 2, "ягоды" = 1)

/obj/item/food/slavic/cottage_cheese_fritter/serving/chocolate
	name = "cottage cheese fritters with chocolate"
	desc = "Румяные сырники с шоколадом. Сладкое покрытие сочетается с нежной творожной основой."
	icon_state = "syrnik_chocolate"
	food_reagents = list(/datum/reagent/consumable/nutriment = 15, /datum/reagent/consumable/sugar = 12, /datum/reagent/consumable/nutriment/protein = 6)
	tastes = list("обжаренный творог" = 2, "шоколад" = 1)

/obj/item/food/slavic/cottage_cheese_fritter/serving/condensed_milk
	name = "cottage cheese fritters with condensed milk"
	desc = "Сырники со сгущённым молоком. Густая сладкая подливка покрывает золотистую корочку."
	icon_state = "syrnik_condmilk"
	food_reagents = list(/datum/reagent/consumable/nutriment = 15, /datum/reagent/consumable/sugar = 12, /datum/reagent/consumable/nutriment/protein = 8)
	tastes = list("обжаренный творог" = 2, "сгущённое молоко" = 1)

/obj/item/food/slavic/cottage_cheese_fritter/serving/sour_cream
	name = "cottage cheese fritters with sour cream"
	desc = "Сырники с густой сметаной. Её лёгкая кислинка уравновешивает сладость творожного теста."
	icon_state = "syrnik_smetana"
	food_reagents = list(/datum/reagent/consumable/nutriment = 15, /datum/reagent/consumable/sugar = 9, /datum/reagent/consumable/nutriment/protein = 10)
	tastes = list("обжаренный творог" = 2, "сметана" = 1)

/obj/item/food/slavic/cottage_cheese_fritter/serving/peanut
	name = "cottage cheese fritters with peanut butter"
	desc = "Сырники с арахисовой пастой. Плотное ореховое дополнение к мягкой творожной основе."
	icon_state = "syrnik_peanut"
	food_reagents = list(/datum/reagent/consumable/nutriment = 15, /datum/reagent/consumable/sugar = 9, /datum/reagent/consumable/nutriment/protein = 6, /datum/reagent/consumable/peanut_butter = 5)
	foodtypes = DAIRY|SUGAR|NUTS
	tastes = list("обжаренный творог" = 2, "арахисовая паста" = 1)

// --- Shortbread dough & cookies ---

/obj/item/food/slavic/shortbread_dough
	name = "shortbread dough"
	desc = "Плотное песочное тесто с маслянистой текстурой. Подходит для печенья и сладкой выпечки."
	icon_state = "shortbread_dough"
	food_reagents = list(/datum/reagent/consumable/nutriment = 6, /datum/reagent/consumable/sugar = 5, /datum/reagent/consumable/nutriment/protein = 2)
	foodtypes = GRAIN|DAIRY|SUGAR|RAW
	crafting_complexity = FOOD_COMPLEXITY_1
	tastes = list("сырое песочное тесто" = 2, "сливочное масло" = 1)

/obj/item/food/slavic/shortbread_dough/make_processable()
	AddElement(/datum/element/processable, TOOL_ROLLINGPIN, /obj/item/food/slavic/shortbread_dough_flat, 1, 3 SECONDS, table_required = TRUE, screentip_verb = "Flatten", sound_to_play = /datum/sound_effect/rolling_pin_rolling)

/obj/item/food/slavic/shortbread_dough_flat
	name = "rolled shortbread dough"
	desc = "Тонко раскатанный пласт песочного теста, готовый к разделке."
	icon_state = "shortbread_dough_flat"
	food_reagents = list(/datum/reagent/consumable/nutriment = 6, /datum/reagent/consumable/sugar = 5, /datum/reagent/consumable/nutriment/protein = 2)
	foodtypes = GRAIN|DAIRY|SUGAR|RAW
	crafting_complexity = FOOD_COMPLEXITY_1
	tastes = list("сырое песочное тесто" = 2, "сливочное масло" = 1)

/obj/item/food/slavic/shortbread_dough_flat/make_processable()
	AddElement(/datum/element/processable, TOOL_KNIFE, /obj/item/food/slavic/shortbread_dough_slice, 6, 3 SECONDS, table_required = TRUE, screentip_verb = "Slice", sound_to_play = /datum/sound_effect/knife_slice)

/obj/item/food/slavic/shortbread_dough_slice
	name = "cut shortbread dough"
	desc = "Порция песочного теста для формирования печенья и небольшой выпечки."
	icon_state = "shortbread_dough_slice"
	food_reagents = list(/datum/reagent/consumable/nutriment = 2, /datum/reagent/consumable/sugar = 1, /datum/reagent/consumable/nutriment/protein = 1)
	foodtypes = GRAIN|DAIRY|SUGAR|RAW
	crafting_complexity = FOOD_COMPLEXITY_1
	tastes = list("сырое песочное тесто" = 2, "сливочное масло" = 1)

/obj/item/food/slavic/choco_shortbread_dough
	name = "chocolate shortbread dough"
	desc = "Песочное тесто с шоколадом. После выпечки приобретает рассыпчатую текстуру."
	icon_state = "choco_shortbread_dough"
	food_reagents = list(/datum/reagent/consumable/nutriment = 6, /datum/reagent/consumable/sugar = 6, /datum/reagent/consumable/nutriment/protein = 2)
	foodtypes = GRAIN|DAIRY|SUGAR|RAW
	crafting_complexity = FOOD_COMPLEXITY_1
	tastes = list("сырое песочное тесто" = 2, "шоколад" = 1)

/obj/item/food/slavic/choco_shortbread_dough/make_processable()
	AddElement(/datum/element/processable, TOOL_ROLLINGPIN, /obj/item/food/slavic/choco_shortbread_dough_flat, 1, 3 SECONDS, table_required = TRUE, screentip_verb = "Flatten", sound_to_play = /datum/sound_effect/rolling_pin_rolling)

/obj/item/food/slavic/choco_shortbread_dough_flat
	name = "rolled chocolate shortbread dough"
	desc = "Раскатанный пласт шоколадного песочного теста для печенья и коржей."
	icon_state = "choco_shortbread_dough_flat"
	food_reagents = list(/datum/reagent/consumable/nutriment = 6, /datum/reagent/consumable/sugar = 6, /datum/reagent/consumable/nutriment/protein = 2)
	foodtypes = GRAIN|DAIRY|SUGAR|RAW
	crafting_complexity = FOOD_COMPLEXITY_1
	tastes = list("сырое песочное тесто" = 2, "шоколад" = 1)

/obj/item/food/slavic/choco_shortbread_dough_flat/make_processable()
	AddElement(/datum/element/processable, TOOL_KNIFE, /obj/item/food/slavic/choco_shortbread_dough_slice, 6, 3 SECONDS, table_required = TRUE, screentip_verb = "Slice", sound_to_play = /datum/sound_effect/knife_slice)

/obj/item/food/slavic/choco_shortbread_dough_slice
	name = "cut chocolate shortbread dough"
	desc = "Небольшая порция шоколадного песочного теста, подготовленная к формовке."
	icon_state = "choco_shortbread_dough_slice"
	food_reagents = list(/datum/reagent/consumable/nutriment = 2, /datum/reagent/consumable/sugar = 2, /datum/reagent/consumable/nutriment/protein = 1)
	foodtypes = GRAIN|DAIRY|SUGAR|RAW
	crafting_complexity = FOOD_COMPLEXITY_1
	tastes = list("сырое песочное тесто" = 2, "шоколад" = 1)

/obj/item/food/slavic/cookie
	abstract_type = /obj/item/food/slavic/cookie
	foodtypes = GRAIN|DAIRY|SUGAR
	crafting_complexity = FOOD_COMPLEXITY_2
	var/cookie_shape
	var/shape_prefix

/obj/item/food/slavic/cookie/Initialize(mapload)
	. = ..()
	if(shape_prefix)
		set_shape(pick("heart", "star_big", "star_small", "round", "pendant", "stick", "fish"))

/obj/item/food/slavic/cookie/proc/set_shape(new_shape)
	cookie_shape = new_shape
	icon_state = "[shape_prefix][cookie_shape]"

/obj/item/food/slavic/cookie/on_craft_completion(list/components, datum/crafting_recipe/current_recipe, atom/crafter)
	. = ..()
	if(!shape_prefix)
		return
	var/obj/item/food/slavic/cookie/source_cookie = locate() in components
	if(source_cookie?.cookie_shape)
		set_shape(source_cookie.cookie_shape)

/obj/item/food/slavic/cookie/cooked
	name = "shortbread cookie"
	abstract_type = /obj/item/food/slavic/cookie/cooked
	icon_state = "cookie_round"
	food_flags = FOOD_FINGER_FOOD

/obj/item/food/slavic/cookie/raw
	abstract_type = /obj/item/food/slavic/cookie/raw
	icon_state = "cookie_raw_round"
	foodtypes = GRAIN|DAIRY|SUGAR|RAW

/obj/item/food/slavic/cookie/raw/food_baked(datum/source, obj/item/food/baked_result)
	. = ..()
	if(istype(baked_result, /obj/item/food/slavic/cookie) && cookie_shape)
		var/obj/item/food/slavic/cookie/baked_cookie = baked_result
		baked_cookie.set_shape(cookie_shape)

/obj/item/food/slavic/cookie/raw/plain
	name = "raw shortbread cookie"
	desc = "Фигурная заготовка из песочного теста. Перед подачей её нужно испечь."
	shape_prefix = "cookie_raw_"
	bake_result = /obj/item/food/slavic/cookie/cooked/plain
	food_reagents = list(/datum/reagent/consumable/nutriment = 5, /datum/reagent/consumable/sugar = 2)
	tastes = list("сырое песочное тесто" = 1)

/obj/item/food/slavic/cookie/cooked/plain
	name = "shortbread cookie"
	desc = "Золотистое песочное печенье с рассыпчатой текстурой и мягким сливочным вкусом."
	shape_prefix = "cookie_"
	food_reagents = list(/datum/reagent/consumable/nutriment = 5, /datum/reagent/consumable/sugar = 2)
	tastes = list("рассыпчатое песочное тесто" = 1)

/obj/item/food/slavic/cookie/cooked/glazed
	name = "glazed shortbread cookie"
	desc = "Рассыпчатое песочное печенье, покрытое сладкой сахарной глазурью."
	icon_state = "cookie_glazed_round"
	shape_prefix = "cookie_glazed_"
	food_reagents = list(/datum/reagent/consumable/nutriment = 5, /datum/reagent/consumable/sugar = 5)
	tastes = list("песочное тесто" = 2, "сахарная глазурь" = 1)

/obj/item/food/slavic/cookie/cooked/jam
	name = "shortbread cookie with jam"
	desc = "Песочное печенье с ягодным джемом. Кисло-сладкая начинка дополняет маслянистое тесто."
	icon_state = "cookie_jam_round"
	shape_prefix = "cookie_jam_"
	foodtypes = GRAIN|DAIRY|SUGAR|FRUIT
	food_reagents = list(/datum/reagent/consumable/nutriment = 5, /datum/reagent/consumable/nutriment/vitamin = 2, /datum/reagent/consumable/sugar = 4)
	tastes = list("песочное тесто" = 2, "ягодный джем" = 1)

/obj/item/food/slavic/cookie/raw/zebra
	name = "raw zebra shortbread cookie"
	desc = "Фигурная заготовка с чередующимися участками обычного и шоколадного теста. Готова к выпечке."
	icon_state = "cookie_zebra_raw_round"
	shape_prefix = "cookie_zebra_raw_"
	bake_result = /obj/item/food/slavic/cookie/cooked/zebra
	food_reagents = list(/datum/reagent/consumable/nutriment = 5, /datum/reagent/consumable/sugar = 3)
	tastes = list("сырое шоколадное тесто" = 1)

/obj/item/food/slavic/cookie/cooked/zebra
	name = "zebra shortbread cookie"
	desc = "Двухцветное песочное печенье из обычного и шоколадного теста."
	icon_state = "cookie_zebra_round"
	shape_prefix = "cookie_zebra_"
	food_reagents = list(/datum/reagent/consumable/nutriment = 5, /datum/reagent/consumable/sugar = 3)
	tastes = list("шоколадное песочное тесто" = 1)

// --- Cakes & pies ---

/obj/item/food/cake/slavic
	abstract_type = /obj/item/food/cake/slavic
	icon = 'modular_bandastation/food_and_drinks/icons/foods/station_food.dmi'
	venue_value = FOOD_PRICE_CHEAP
	foodtypes = DAIRY|SUGAR|GRAIN
	crafting_complexity = FOOD_COMPLEXITY_3
	yield = 6

/obj/item/food/cake/slavic/on_craft_completion(list/components, datum/crafting_recipe/current_recipe, atom/crafter)
	. = ..()
	return_slavic_ingredient_bowls(components, src)

/obj/item/food/cakeslice/slavic
	abstract_type = /obj/item/food/cakeslice/slavic
	icon = 'modular_bandastation/food_and_drinks/icons/foods/station_food.dmi'
	venue_value = FOOD_PRICE_CHEAP
	foodtypes = DAIRY|SUGAR|GRAIN

/obj/item/food/cake/slavic/sour_cream_cake_choco
	slice_type = /obj/item/food/cakeslice/slavic/sour_cream_cake_choco
	name = "chocolate sour cream cake"
	desc = "Шоколадный сметанник с мягким коржиком и сметанным кремом. Умеренная кислинка дополняет насыщенный шоколадный вкус."
	icon_state = "smetannik_choco"
	food_reagents = list(/datum/reagent/consumable/nutriment = 18, /datum/reagent/consumable/sugar = 14, /datum/reagent/consumable/nutriment/protein = 4)
	tastes = list("сметанный крем" = 2, "шоколадный бисквит" = 1)

/obj/item/food/cakeslice/slavic/sour_cream_cake_choco
	name = "chocolate sour cream cake slice"
	desc = "Кусок шоколадного сметанника с мягким коржиком и нежным сметанным кремом."
	icon_state = "smetannik_choco_slice"
	food_reagents = list(/datum/reagent/consumable/nutriment = 3, /datum/reagent/consumable/sugar = 3, /datum/reagent/consumable/nutriment/protein = 2)
	tastes = list("сметанный крем" = 2, "шоколадный бисквит" = 1)

/obj/item/food/slavic/sour_cream_cake_choco_raw
	name = "raw chocolate sour cream cake"
	desc = "Заготовка шоколадного сметанника из теста и сметаны. Перед подачей её нужно испечь."
	icon_state = "smetannik_choco_raw"
	food_reagents = list(/datum/reagent/consumable/nutriment = 18, /datum/reagent/consumable/sugar = 14, /datum/reagent/consumable/nutriment/protein = 4)
	foodtypes = DAIRY|SUGAR|GRAIN|RAW
	crafting_complexity = FOOD_COMPLEXITY_3
	tastes = list("сырое тесто" = 2, "сметана" = 1)
	bake_result = /obj/item/food/cake/slavic/sour_cream_cake_choco

/obj/item/food/cake/slavic/sour_cream_cake
	slice_type = /obj/item/food/cakeslice/slavic/sour_cream_cake
	name = "sour cream cake"
	desc = "Сметанник с мягким коржиком и нежным кремом. Лёгкая кислинка сметаны оттеняет сладость выпечки."
	icon_state = "smetannik"
	food_reagents = list(/datum/reagent/consumable/nutriment = 18, /datum/reagent/consumable/sugar = 12, /datum/reagent/consumable/nutriment/protein = 4)
	tastes = list("сметанный крем" = 2, "бисквит" = 1)

/obj/item/food/cakeslice/slavic/sour_cream_cake
	name = "sour cream cake slice"
	desc = "Порционный кусок сметанника с мягким коржиком и сметанным кремом."
	icon_state = "smetannik_slice"
	food_reagents = list(/datum/reagent/consumable/nutriment = 3, /datum/reagent/consumable/sugar = 2, /datum/reagent/consumable/nutriment/protein = 2)
	tastes = list("сметанный крем" = 2, "бисквит" = 1)

/obj/item/food/slavic/sour_cream_cake_raw
	name = "raw sour cream cake"
	desc = "Заготовка сметанника из теста и сметаны. Готова к выпечке в духовке."
	icon_state = "smetannik_raw"
	food_reagents = list(/datum/reagent/consumable/nutriment = 18, /datum/reagent/consumable/sugar = 12, /datum/reagent/consumable/nutriment/protein = 4)
	foodtypes = DAIRY|SUGAR|GRAIN|RAW
	crafting_complexity = FOOD_COMPLEXITY_3
	tastes = list("сырое тесто" = 2, "сметана" = 1)
	bake_result = /obj/item/food/cake/slavic/sour_cream_cake

/obj/item/food/slavic/pancake_cake
	name = "pancake cake"
	desc = "Торт из тонких блинов, прослоенных сладкой сметаной, с шоколадом и ягодами."
	icon_state = "blini_cake"
	food_reagents = list(/datum/reagent/consumable/nutriment = 14, /datum/reagent/consumable/nutriment/vitamin = 5, /datum/reagent/consumable/sugar = 17, /datum/reagent/consumable/nutriment/protein = 4)
	foodtypes = GRAIN|DAIRY|SUGAR|FRUIT
	crafting_complexity = FOOD_COMPLEXITY_4
	tastes = list("тонкие блины" = 2, "сладкая сметана" = 1, "шоколад" = 1, "ягоды" = 1)

/obj/item/food/slavic/meat_pancake_pie
	name = "meat pancake pie"
	desc = "Слоёный пирог из мясных блинов со стейком, грибами, луком и кетчупом."
	icon_state = "meat_blini_pie"
	food_reagents = list(/datum/reagent/consumable/nutriment = 10, /datum/reagent/consumable/nutriment/vitamin = 6, /datum/reagent/consumable/sugar = 3, /datum/reagent/consumable/nutriment/protein = 14)
	foodtypes = MEAT|VEGETABLES|SUGAR|MUSHROOM
	crafting_complexity = FOOD_COMPLEXITY_4
	tastes = list("жареное мясо" = 2, "грибы и лук" = 1, "томатный соус" = 1)
	custom_materials = list(/datum/material/meat = MEATDISH_MATERIAL_AMOUNT * 3)

/obj/item/food/cakeslice/slavic/cottage_cheese_cake
	name = "cottage cheese cake slice"
	desc = "Кусок творожного пирога с мягкой серединой и румяной корочкой."
	icon_state = "tvorozhnik_slice"
	food_reagents = list(/datum/reagent/consumable/nutriment = 4, /datum/reagent/consumable/nutriment/vitamin = 1, /datum/reagent/consumable/sugar = 2, /datum/reagent/consumable/nutriment/protein = 2)
	tastes = list("запечённый творог" = 2, "сладкое тесто" = 1)

/obj/item/food/cakeslice/slavic/cottage_cheese_cake_berries
	name = "berry cottage cheese cake slice"
	desc = "Кусок творожника с ягодами. Сочная кисло-сладкая добавка оттеняет запечённый творог."
	icon_state = "tvorozhnik_berries_slice"
	food_reagents = list(/datum/reagent/consumable/nutriment = 4, /datum/reagent/consumable/nutriment/vitamin = 2, /datum/reagent/consumable/sugar = 2, /datum/reagent/consumable/nutriment/protein = 2)
	foodtypes = DAIRY|SUGAR|GRAIN|FRUIT
	tastes = list("запечённый творог" = 2, "ягоды" = 1)

/obj/item/food/cakeslice/slavic/cottage_cheese_cake_condensed_milk
	name = "condensed milk cottage cheese cake slice"
	desc = "Кусок творожного пирога, покрытый густым сгущённым молоком."
	icon_state = "tvorozhnik_condmilk_slice"
	food_reagents = list(/datum/reagent/consumable/nutriment = 4, /datum/reagent/consumable/nutriment/vitamin = 1, /datum/reagent/consumable/sugar = 3, /datum/reagent/consumable/nutriment/protein = 2)
	tastes = list("запечённый творог" = 2, "сгущённое молоко" = 1)

/obj/item/food/cakeslice/slavic/cottage_cheese_cake_berry_sour_cream
	name = "berry and sour cream cottage cheese cake slice"
	desc = "Кусок творожника с ягодами и сметаной. Нежная основа дополнена свежей кислинкой."
	icon_state = "tvorozhnik_berry_smetana_slice"
	food_reagents = list(/datum/reagent/consumable/nutriment = 4, /datum/reagent/consumable/nutriment/vitamin = 1, /datum/reagent/consumable/sugar = 2, /datum/reagent/consumable/nutriment/protein = 3)
	foodtypes = DAIRY|SUGAR|GRAIN|FRUIT
	tastes = list("запечённый творог" = 2, "ягоды" = 1)

/obj/item/food/cake/slavic/cottage_cheese_cake
	slice_type = /obj/item/food/cakeslice/slavic/cottage_cheese_cake
	name = "cottage cheese cake"
	desc = "Запечённый творожный пирог с нежной серединой и золотистой корочкой."
	icon_state = "tvorozhnik"
	food_reagents = list(/datum/reagent/consumable/nutriment = 20, /datum/reagent/consumable/nutriment/vitamin = 3, /datum/reagent/consumable/sugar = 9, /datum/reagent/consumable/nutriment/protein = 9)
	tastes = list("запечённый творог" = 2, "сладкое тесто" = 1)

/obj/item/food/cake/slavic/cottage_cheese_cake_berries
	slice_type = /obj/item/food/cakeslice/slavic/cottage_cheese_cake_berries
	name = "berry cottage cheese cake"
	desc = "Творожный пирог с ягодами. Сочная кисло-сладкая добавка сочетается с мягкой запечённой основой."
	icon_state = "tvorozhnik_berries"
	food_reagents = list(/datum/reagent/consumable/nutriment = 24, /datum/reagent/consumable/nutriment/vitamin = 6, /datum/reagent/consumable/sugar = 9, /datum/reagent/consumable/nutriment/protein = 9)
	foodtypes = DAIRY|SUGAR|FRUIT|GRAIN
	tastes = list("запечённый творог" = 2, "ягоды" = 1)

/obj/item/food/cake/slavic/cottage_cheese_cake_condensed_milk
	slice_type = /obj/item/food/cakeslice/slavic/cottage_cheese_cake_condensed_milk
	name = "condensed milk cottage cheese cake"
	desc = "Творожник, покрытый сгущённым молоком. Густое сладкое покрытие дополняет нежный пирог."
	icon_state = "tvorozhnik_condmilk"
	food_reagents = list(/datum/reagent/consumable/nutriment = 24, /datum/reagent/consumable/nutriment/vitamin = 3, /datum/reagent/consumable/sugar = 12, /datum/reagent/consumable/nutriment/protein = 9)
	tastes = list("запечённый творог" = 2, "сгущённое молоко" = 1)

/obj/item/food/cake/slavic/cottage_cheese_cake_berry_sour_cream
	slice_type = /obj/item/food/cakeslice/slavic/cottage_cheese_cake_berry_sour_cream
	name = "berry and sour cream cottage cheese cake"
	desc = "Творожный пирог с ягодами и сметаной. Мягкая основа, сочные ягоды и лёгкая сливочная кислинка."
	icon_state = "tvorozhnik_berry_smetana"
	food_reagents = list(/datum/reagent/consumable/nutriment = 24, /datum/reagent/consumable/nutriment/vitamin = 6, /datum/reagent/consumable/sugar = 9, /datum/reagent/consumable/nutriment/protein = 12)
	foodtypes = DAIRY|SUGAR|FRUIT|GRAIN
	tastes = list("запечённый творог" = 2, "ягоды" = 1)

/obj/item/food/slavic/cottage_cheese_cake_raw
	name = "raw cottage cheese cake"
	desc = "Сырая творожная масса с мукой, яйцом, сахаром и сметаной, подготовленная для выпечки пирога."
	icon_state = "tvorozhnik_raw"
	food_reagents = list(/datum/reagent/consumable/nutriment = 20, /datum/reagent/consumable/nutriment/vitamin = 3, /datum/reagent/consumable/sugar = 9, /datum/reagent/consumable/nutriment/protein = 9)
	foodtypes = DAIRY|SUGAR|GRAIN|RAW
	crafting_complexity = FOOD_COMPLEXITY_2
	tastes = list("сырое творожное тесто" = 1)
	bake_result = /obj/item/food/cake/slavic/cottage_cheese_cake
