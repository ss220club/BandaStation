/datum/crafting_recipe/food/slavic
	abstract_type = /datum/crafting_recipe/food/slavic
	dish_category = DISH_PASTRY

/** Reuses one ingredient bowl for a plated result and returns any remaining bowls. */
/datum/crafting_recipe/food/slavic/proc/return_ingredient_bowls(list/components, obj/item/food/result)
	var/reuse_bowl = result.trash_type == /obj/item/reagent_containers/cup/bowl
	for(var/obj/item/food/ingredient in components)
		if(ingredient.trash_type != /obj/item/reagent_containers/cup/bowl)
			continue
		if(reuse_bowl)
			reuse_bowl = FALSE
			continue
		SEND_SIGNAL(ingredient, COMSIG_ITEM_USED_AS_INGREDIENT, result)

// --- Blini ---

/datum/crafting_recipe/food/slavic/blini
	abstract_type = /datum/crafting_recipe/food/slavic/blini
	meal_category = MEAL_MAIN_COURSE

/datum/crafting_recipe/food/slavic/blini/breakfast
	abstract_type = /datum/crafting_recipe/food/slavic/blini/breakfast
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/slavic/blini/dessert
	abstract_type = /datum/crafting_recipe/food/slavic/blini/dessert
	meal_category = MEAL_DESSERT
	removed_foodtypes = BREAKFAST

/datum/crafting_recipe/food/slavic/blini/breakfast/tvorog
	name = "Блины с творогом"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/slavic/tvorog = 1)
	result = /obj/item/food/slavic/blini/tvorog
	removed_foodtypes = BREAKFAST

/datum/crafting_recipe/food/slavic/blini/breakfast/smetana
	name = "Блины со сметаной"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/slavic/smetana = 1)
	result = /obj/item/food/slavic/blini/smetana
	removed_foodtypes = BREAKFAST

/datum/crafting_recipe/food/slavic/blini/dessert/berries
	name = "Блины с ягодами"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/grown/berries = 1)
	result = /obj/item/food/slavic/blini/berries

/datum/crafting_recipe/food/slavic/blini/dessert/chocolate
	name = "Блины с шоколадом"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/chocolatebar = 1)
	result = /obj/item/food/slavic/blini/chocolate
	removed_foodtypes = BREAKFAST|JUNKFOOD

/datum/crafting_recipe/food/slavic/blini/dessert/apple
	name = "Блины с яблоком"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/grown/apple = 1)
	result = /obj/item/food/slavic/blini/apple

/datum/crafting_recipe/food/slavic/blini/dessert/condensed_milk
	name = "Блины со сгущенкой"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/slavic/condensed_milk = 1)
	result = /obj/item/food/slavic/blini/condensed_milk

/datum/crafting_recipe/food/slavic/blini/soy
	name = "Блины с соевыми бобами"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/soydope = 1)
	result = /obj/item/food/slavic/blini/soy
	removed_foodtypes = BREAKFAST

/datum/crafting_recipe/food/slavic/blini/dessert/pumpkin
	name = "Блины с тыквой"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/grown/pumpkin = 1)
	result = /obj/item/food/slavic/blini/pumpkin

/datum/crafting_recipe/food/slavic/blini/dessert/pineapple
	name = "Блины с ананасом"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/pineappleslice = 2)
	result = /obj/item/food/slavic/blini/pineapple

/datum/crafting_recipe/food/slavic/blini/dessert/peanut_butter
	name = "Блины с арахисовой пастой"
	reqs = list(/obj/item/food/pancakes = 5, /datum/reagent/consumable/peanut_butter = 5)
	result = /obj/item/food/slavic/blini/peanut_butter
	added_foodtypes = NUTS

/datum/crafting_recipe/food/slavic/blini/ham_cheese
	name = "Блины с ветчиной и сыром"
	reqs = list(/obj/item/food/pancakes = 2, /obj/item/food/meat/bacon = 2, /obj/item/food/cheese/wedge = 1)
	result = /obj/item/food/slavic/blini/ham_cheese
	removed_foodtypes = SUGAR

/datum/crafting_recipe/food/slavic/blini/fish_cucumber
	name = "Блины с рыбой"
	reqs = list(/obj/item/food/pancakes = 2, /obj/item/food/fishmeat = 1, /obj/item/food/grown/cucumber = 1, /obj/item/food/cheese/curd_cheese = 1)
	result = /obj/item/food/slavic/blini/fish_cucumber
	removed_foodtypes = SUGAR|BREAKFAST

/datum/crafting_recipe/food/slavic/blini/meat
	name = "Блины с мясом"
	reqs = list(/obj/item/food/pancakes = 2, /obj/item/food/meat/cutlet/plain = 2, /obj/item/food/grown/herbs = 1)
	result = /obj/item/food/slavic/blini/meat
	removed_foodtypes = SUGAR|BREAKFAST

/datum/crafting_recipe/food/slavic/blini/potato_mushroom
	name = "Блины с картошкой и грибами"
	reqs = list(/obj/item/food/pancakes = 2, /obj/item/food/grown/potato = 1, /obj/item/food/grown/mushroom/plumphelmet = 1)
	result = /obj/item/food/slavic/blini/potato_mushroom
	removed_foodtypes = SUGAR|BREAKFAST

/datum/crafting_recipe/food/slavic/blini/beetroot
	name = "Блины со свеклой"
	reqs = list(/obj/item/food/pancakes = 2, /obj/item/food/grown/redbeet = 1, /obj/item/food/grown/garlic = 1, /datum/reagent/consumable/mayonnaise = 5)
	result = /obj/item/food/slavic/blini/beetroot
	removed_foodtypes = SUGAR|BREAKFAST

/datum/crafting_recipe/food/slavic/blini/meat_cucumber
	name = "Мясные блины с огурцом"
	reqs = list(/obj/item/food/slavic/meat_blini = 2, /obj/item/food/tzatziki_sauce = 1, /obj/item/food/patty/plain = 1, /obj/item/food/onion_slice = 1)
	result = /obj/item/food/slavic/blini/meat_based/cucumber

/datum/crafting_recipe/food/slavic/blini/meat_combo
	name = "Мясные блины - мясное комбо"
	reqs = list(/obj/item/food/slavic/meat_blini = 2, /datum/reagent/consumable/ketchup = 5, /obj/item/food/patty/plain = 1, /obj/item/food/meat/bacon = 1, /obj/item/food/meatball = 1)
	result = /obj/item/food/slavic/blini/meat_based/combo
	added_foodtypes = VEGETABLES
	removed_foodtypes = BREAKFAST

/datum/crafting_recipe/food/slavic/blini/meat_cabbage
	name = "Мясные блины - голубцы наоборот"
	reqs = list(/obj/item/food/slavic/meat_blini = 2, /obj/item/food/grown/cabbage = 1, /datum/reagent/consumable/nutriment/fat/oil/olive = 5)
	result = /obj/item/food/slavic/blini/meat_based/cabbage

/datum/crafting_recipe/food/slavic/blini/meat_spicy
	name = "Мясные блины острые"
	reqs = list(/obj/item/food/slavic/meat_blini = 2, /obj/item/food/grown/cabbage = 1, /obj/item/food/grown/onion = 1, /obj/item/food/grown/garlic = 1, /obj/item/food/grown/chili = 1)
	result = /obj/item/food/slavic/blini/meat_based/spicy

/datum/crafting_recipe/food/slavic/blini/meat_mushroom
	name = "Мясные блины с грибами"
	reqs = list(/obj/item/food/slavic/meat_blini = 2, /obj/item/food/grown/mushroom/plumphelmet = 1, /obj/item/food/grown/mushroom/chanterelle = 1, /obj/item/food/grown/mushroom/reishi = 1)
	result = /obj/item/food/slavic/blini/meat_based/mushroom

/datum/crafting_recipe/food/slavic/blini/breakfast/breakfast
	name = "Блин завтрак"
	reqs = list(/obj/item/food/pancakes = 1, /obj/item/food/friedegg = 1, /obj/item/food/grown/tomato = 1, /obj/item/food/meat/bacon = 1)
	result = /obj/item/food/slavic/blini/breakfast
	removed_foodtypes = SUGAR|FRIED

/datum/crafting_recipe/food/slavic/blini/sausage
	name = "Блин с сарделькой"
	reqs = list(/obj/item/food/pancakes = 1, /obj/item/food/sausage = 1, /obj/item/food/onion_slice = 1, /datum/reagent/consumable/ketchup = 5)
	result = /obj/item/food/slavic/blini/sausage
	removed_foodtypes = SUGAR|BREAKFAST

/datum/crafting_recipe/food/slavic/blini/veggie
	name = "Блин с овощами"
	reqs = list(/obj/item/food/pancakes = 1, /obj/item/food/grown/eggplant = 1, /obj/item/food/grown/onion = 1, /obj/item/food/grown/cucumber = 1, /obj/item/food/grown/tomato = 1)
	result = /obj/item/food/slavic/blini/veggie
	removed_foodtypes = SUGAR|BREAKFAST

/datum/crafting_recipe/food/slavic/blini/chicken_cream
	name = "Блин курица со сливками"
	reqs = list(/obj/item/food/pancakes = 1, /obj/item/food/meat/steak/chicken = 1, /datum/reagent/consumable/cream = 5, /obj/item/food/grown/herbs = 1)
	result = /obj/item/food/slavic/blini/chicken_cream
	added_foodtypes = DAIRY
	removed_foodtypes = SUGAR|BREAKFAST

/datum/crafting_recipe/food/slavic/blini/caesar
	name = "Блин цезарь"
	reqs = list(/obj/item/food/pancakes = 1, /obj/item/food/meat/steak/chicken = 1, /obj/item/food/grown/tomato = 1, /obj/item/food/grown/cabbage = 1)
	result = /obj/item/food/slavic/blini/caesar
	removed_foodtypes = SUGAR|BREAKFAST

/datum/crafting_recipe/food/slavic/blini/meat_shashlik
	name = "Мясной блин Шашлык"
	reqs = list(/obj/item/food/slavic/meat_blini = 1, /obj/item/food/meat/steak/plain = 1, /obj/item/food/onion_slice = 1, /datum/reagent/consumable/bbqsauce = 5)
	result = /obj/item/food/slavic/blini/meat_based/shashlik

/datum/crafting_recipe/food/slavic/blini/meat_egg
	name = "Мясной блин с яйцом и грибами"
	reqs = list(/obj/item/food/slavic/meat_blini = 1, /obj/item/food/friedegg = 1, /obj/item/food/grown/mushroom/plumphelmet = 1, /obj/item/food/meat/bacon = 1)
	result = /obj/item/food/slavic/blini/meat_based/egg
	removed_foodtypes = FRIED|BREAKFAST

/datum/crafting_recipe/food/slavic/blini/meat_fish
	name = "Мясной блин с рыбой"
	reqs = list(/obj/item/food/slavic/meat_blini = 1, /obj/item/food/fishmeat = 1, /obj/item/food/grown/onion = 1, /obj/item/food/pickle = 1)
	result = /obj/item/food/slavic/blini/meat_based/fish

/datum/crafting_recipe/food/slavic/blini/meat_veggie
	name = "Мясной блин с овощами"
	reqs = list(/obj/item/food/slavic/meat_blini = 1, /obj/item/food/grown/bell_pepper = 1, /obj/item/food/grown/carrotlike/carrot = 1, /obj/item/food/grown/onion = 1, /obj/item/food/grown/corn = 1)
	result = /obj/item/food/slavic/blini/meat_based/veggie

/datum/crafting_recipe/food/slavic/blini/meat_ambrosia
	name = "Мясной блин с амброзией"
	reqs = list(/obj/item/food/slavic/meat_blini = 1, /obj/item/food/grown/ambrosia/vulgaris = 2, /obj/item/food/grown/bell_pepper = 1, /obj/item/food/grown/potato = 1)
	result = /obj/item/food/slavic/blini/meat_based/ambrosia

/datum/crafting_recipe/food/grill/slavic_meat_blini
	name = "Мясной блин"
	reqs = list(/datum/reagent/consumable/pancakebatter/meat = 5)
	result = /obj/item/food/slavic/meat_blini
	steps = list(
		"Смешать в ёмкости 6 ед. желтка, 12 ед. белка, 5 ед. муки, 5 ед. животного белка и 10 ед. воды.",
		"Выплеснуть жидкое тесто на плиту: 5 ед. на один блин (ПКМ в боевом режиме).",
		"Обжарить до готовности и снять с плиты.",
	)
	dish_category = DISH_PASTRY
	meal_category = MEAL_SNACK

// --- Tvorog, smetana, condensed milk, sochnik ---

/datum/crafting_recipe/food/slavic/smetana
	name = "Сметана"
	reqs = list(/datum/reagent/consumable/cream = 10, /obj/item/reagent_containers/cup/bowl = 1, /datum/reagent/consumable/yoghurt = 5)
	result = /obj/item/food/slavic/smetana
	added_foodtypes = DAIRY
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/slavic/condensed_milk
	name = "Сгущенка"
	reqs = list(/datum/reagent/consumable/milk = 5, /datum/reagent/consumable/sugar = 15, /obj/item/reagent_containers/cup/bowl = 1)
	result = /obj/item/food/slavic/condensed_milk
	added_foodtypes = DAIRY|SUGAR
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/slavic/tvorog
	name = "Творог"
	reqs = list(/datum/reagent/consumable/cream = 5, /datum/reagent/toxin/bad_food = 2)
	result = /obj/item/food/slavic/tvorog
	tool_paths = list(/obj/item/stack/sheet/cloth)
	added_foodtypes = DAIRY
	meal_category = MEAL_COMPONENT
	crafting_flags = parent_type::crafting_flags & ~(CRAFT_CLEARS_REAGENTS | CRAFT_TRANSFERS_REAGENT_COMPONENTS)

/datum/crafting_recipe/food/slavic/sochnik_raw
	name = "Сочник сырой"
	reqs = list(/obj/item/food/slavic/tvorog = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/slavic/shortbread_dough_slice = 1)
	result = /obj/item/food/slavic/sochnik_raw
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/slavic_sochnik
	name = "Сочник"
	reqs = list(/obj/item/food/slavic/sochnik_raw = 1)
	result = /obj/item/food/slavic/sochnik
	dish_category = DISH_PASTRY
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/tvorog_porridge
	name = "Творог каша"
	reqs = list(/obj/item/food/slavic/tvorog = 1, /obj/item/food/slavic/smetana = 1, /datum/reagent/consumable/sugar = 5)
	result = /obj/item/food/slavic/tvorog_porridge
	added_foodtypes = SUGAR
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/slavic/tvorog_pumpkin
	name = "Творог с тыквой"
	reqs = list(/obj/item/food/slavic/tvorog = 1, /obj/item/food/slavic/smetana = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/pumpkin = 1)
	result = /obj/item/food/slavic/tvorog_pumpkin
	added_foodtypes = SUGAR
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/slavic/tvorog_chocolate
	name = "Творог с шоколадом"
	reqs = list(/obj/item/food/slavic/tvorog = 1, /obj/item/food/slavic/smetana = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/chocolatebar = 1)
	result = /obj/item/food/slavic/tvorog_chocolate
	removed_foodtypes = JUNKFOOD
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/tvorog_orange
	name = "Творог с апельсином"
	reqs = list(/obj/item/food/slavic/tvorog = 1, /obj/item/food/slavic/smetana = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/citrus/orange = 1)
	result = /obj/item/food/slavic/tvorog_orange
	added_foodtypes = SUGAR
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/tvorog_cherry
	name = "Творог с вишней"
	reqs = list(/obj/item/food/slavic/tvorog = 1, /obj/item/food/slavic/smetana = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/cherries = 1, /obj/item/food/chocolatebar = 1)
	result = /obj/item/food/slavic/tvorog_cherry
	removed_foodtypes = JUNKFOOD
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/tvorog_fruit
	name = "Творог с фруктами"
	reqs = list(/obj/item/food/slavic/tvorog = 1, /obj/item/food/slavic/smetana = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/citrus/lemon = 1, /obj/item/food/grown/berries = 1, /obj/item/food/grown/citrus/orange = 1)
	result = /obj/item/food/slavic/tvorog_fruit
	added_foodtypes = SUGAR
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/tvorog_banana
	name = "Творог с бананом"
	reqs = list(/obj/item/food/slavic/tvorog = 1, /obj/item/food/slavic/smetana = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/banana = 1)
	result = /obj/item/food/slavic/tvorog_banana
	added_foodtypes = SUGAR
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/tvorog_berries
	name = "Творог с ягодами"
	reqs = list(/obj/item/food/slavic/tvorog = 1, /obj/item/food/slavic/smetana = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/berries = 1)
	result = /obj/item/food/slavic/tvorog_berries
	added_foodtypes = SUGAR
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/tvorog_nuts_honey
	name = "Творог с орехами и медом"
	reqs = list(/obj/item/food/slavic/tvorog = 1, /obj/item/food/slavic/smetana = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/korta_nut = 1, /obj/item/food/slavic/cookie/cooked = 1, /datum/reagent/consumable/honey = 5)
	result = /obj/item/food/slavic/tvorog_nuts_honey
	unit_test_spawn_extras = list(/obj/item/food/slavic/cookie/cooked/plain = 1)
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/tvorog_apple_berries
	name = "Творог с яблоком и ягодами"
	reqs = list(/obj/item/food/slavic/tvorog = 1, /obj/item/food/slavic/smetana = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/apple = 1, /obj/item/food/grown/berries = 1, /obj/item/food/grown/korta_nut = 1)
	result = /obj/item/food/slavic/tvorog_apple_berries
	added_foodtypes = SUGAR
	meal_category = MEAL_DESSERT

// --- Syrniki ---

/datum/crafting_recipe/food/slavic/syrnik_raw
	name = "Сырой сырник"
	reqs = list(/obj/item/food/slavic/tvorog = 1, /obj/item/food/egg = 1, /datum/reagent/consumable/flour = 5, /datum/reagent/consumable/sugar = 5)
	result = /obj/item/food/slavic/syrnik/raw
	added_foodtypes = SUGAR|RAW
	removed_foodtypes = MEAT|EGG
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/grill/slavic_syrnik
	name = "Сырник"
	reqs = list(/obj/item/food/slavic/syrnik/raw = 1)
	result = /obj/item/food/slavic/syrnik/cooked
	dish_category = DISH_PASTRY
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/slavic/syrnik_honey
	name = "Сырники с медом"
	reqs = list(/obj/item/food/slavic/syrnik/cooked = 3, /datum/reagent/consumable/honey = 5)
	result = /obj/item/food/slavic/syrnik/serving/honey
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/slavic/syrnik_berries
	name = "Сырники с ягодами"
	reqs = list(/obj/item/food/slavic/syrnik/cooked = 3, /datum/reagent/consumable/berryjuice = 5)
	result = /obj/item/food/slavic/syrnik/serving/berries
	added_foodtypes = FRUIT
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/slavic/syrnik_chocolate
	name = "Сырники с шоколадом"
	reqs = list(/obj/item/food/slavic/syrnik/cooked = 3, /obj/item/food/chocolatebar = 1)
	result = /obj/item/food/slavic/syrnik/serving/chocolate
	removed_foodtypes = JUNKFOOD
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/slavic/syrnik_condensed_milk
	name = "Сырники со сгущенкой"
	reqs = list(/obj/item/food/slavic/syrnik/cooked = 3, /obj/item/food/slavic/condensed_milk = 1)
	result = /obj/item/food/slavic/syrnik/serving/condensed_milk
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/slavic/syrnik_smetana
	name = "Сырники со сметаной"
	reqs = list(/obj/item/food/slavic/syrnik/cooked = 3, /obj/item/food/slavic/smetana = 1)
	result = /obj/item/food/slavic/syrnik/serving/smetana
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/slavic/syrnik_peanut
	name = "Сырники с арахисовой пастой"
	reqs = list(/obj/item/food/slavic/syrnik/cooked = 3, /datum/reagent/consumable/peanut_butter = 5)
	result = /obj/item/food/slavic/syrnik/serving/peanut
	added_foodtypes = NUTS
	meal_category = MEAL_BREAKFAST

// --- Shortbread dough & cookies ---

/datum/crafting_recipe/food/slavic/shortbread_dough
	name = "Песочное тесто"
	reqs = list(/datum/reagent/consumable/flour = 15, /obj/item/food/butter = 1, /datum/reagent/consumable/sugar = 5)
	result = /obj/item/food/slavic/shortbread_dough
	added_foodtypes = GRAIN|SUGAR|RAW
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/slavic/choco_shortbread_dough
	name = "Шоколадное песочное тесто"
	reqs = list(/datum/reagent/consumable/flour = 15, /obj/item/food/butter = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/chocolatebar = 1)
	result = /obj/item/food/slavic/choco_shortbread_dough
	added_foodtypes = GRAIN|RAW
	removed_foodtypes = JUNKFOOD
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/rollingpin/slavic_shortbread_dough_flat
	name = "Раскатанное песочное тесто"
	reqs = list(/obj/item/food/slavic/shortbread_dough = 1)
	result = /obj/item/food/slavic/shortbread_dough_flat
	dish_category = DISH_COOKIE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/knife/slavic_shortbread_dough_slice
	name = "Порезанное песочное тесто"
	reqs = list(/obj/item/food/slavic/shortbread_dough_flat = 1)
	result = /obj/item/food/slavic/shortbread_dough_slice
	dish_category = DISH_COOKIE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/rollingpin/slavic_choco_shortbread_dough_flat
	name = "Раскатанное шоколадное песочное тесто"
	reqs = list(/obj/item/food/slavic/choco_shortbread_dough = 1)
	result = /obj/item/food/slavic/choco_shortbread_dough_flat
	dish_category = DISH_COOKIE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/knife/slavic_choco_shortbread_dough_slice
	name = "Порезанное шоколадное песочное тесто"
	reqs = list(/obj/item/food/slavic/choco_shortbread_dough_flat = 1)
	result = /obj/item/food/slavic/choco_shortbread_dough_slice
	dish_category = DISH_COOKIE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/slavic/cookie_raw
	name = "Сырое песочное печенье"
	reqs = list(/obj/item/food/slavic/shortbread_dough_slice = 1)
	result = /obj/item/food/slavic/cookie/raw/plain
	dish_category = DISH_COOKIE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/slavic_cookie
	name = "Песочное печенье"
	reqs = list(/obj/item/food/slavic/cookie/raw/plain = 1)
	result = /obj/item/food/slavic/cookie/cooked/plain
	dish_category = DISH_COOKIE
	meal_category = MEAL_SNACK

/datum/crafting_recipe/food/slavic/cookie_glazed
	name = "Песочное печенье с глазурью"
	reqs = list(/obj/item/food/slavic/cookie/cooked/plain = 1, /obj/item/food/chocolatebar = 1)
	result = /obj/item/food/slavic/cookie/cooked/glazed
	removed_foodtypes = JUNKFOOD
	dish_category = DISH_COOKIE
	meal_category = MEAL_SNACK

/datum/crafting_recipe/food/slavic/cookie_jam
	name = "Песочное печенье с джемом"
	reqs = list(/obj/item/food/slavic/cookie/cooked/plain = 1, /datum/reagent/consumable/berryjuice = 2)
	result = /obj/item/food/slavic/cookie/cooked/jam
	added_foodtypes = FRUIT
	dish_category = DISH_COOKIE
	meal_category = MEAL_SNACK

/datum/crafting_recipe/food/slavic/cookie_zebra_raw
	name = "Сырое песочное печенье зебра"
	reqs = list(/obj/item/food/slavic/shortbread_dough_slice = 1, /obj/item/food/slavic/choco_shortbread_dough_slice = 1)
	result = /obj/item/food/slavic/cookie/raw/zebra
	dish_category = DISH_COOKIE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/slavic_cookie_zebra
	name = "Песочное печенье зебра"
	reqs = list(/obj/item/food/slavic/cookie/raw/zebra = 1)
	result = /obj/item/food/slavic/cookie/cooked/zebra
	dish_category = DISH_COOKIE
	meal_category = MEAL_SNACK

// --- Cakes & pies ---

/datum/crafting_recipe/food/slavic/smetannik_choco_raw
	name = "Сметанник шоколадный сырой"
	reqs = list(/obj/item/food/slavic/smetana = 1, /obj/item/food/egg = 2, /datum/reagent/consumable/sugar = 10, /obj/item/food/slavic/choco_shortbread_dough_flat = 1)
	result = /obj/item/food/slavic/smetannik_choco_raw
	removed_foodtypes = MEAT|EGG
	dish_category = DISH_CAKE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/slavic_smetannik_choco
	name = "Сметанник шоколадный"
	reqs = list(/obj/item/food/slavic/smetannik_choco_raw = 1)
	result = /obj/item/food/cake/slavic/smetannik_choco
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/knife/slavic_smetannik_choco_slice
	name = "Кусок шоколадного сметанника"
	reqs = list(/obj/item/food/cake/slavic/smetannik_choco = 1)
	result = /obj/item/food/cakeslice/slavic/smetannik_choco
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/smetannik_raw
	name = "Сметанник сырой"
	reqs = list(/obj/item/food/slavic/smetana = 1, /obj/item/food/egg = 2, /datum/reagent/consumable/sugar = 10, /obj/item/food/slavic/shortbread_dough_flat = 1)
	result = /obj/item/food/slavic/smetannik_raw
	removed_foodtypes = MEAT|EGG
	dish_category = DISH_CAKE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/slavic_smetannik
	name = "Сметанник"
	reqs = list(/obj/item/food/slavic/smetannik_raw = 1)
	result = /obj/item/food/cake/slavic/smetannik
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/knife/slavic_smetannik_slice
	name = "Кусок сметанника"
	reqs = list(/obj/item/food/cake/slavic/smetannik = 1)
	result = /obj/item/food/cakeslice/slavic/smetannik
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/blini_cake
	name = "Блинный торт"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/slavic/smetana = 1, /datum/reagent/consumable/sugar = 15, /obj/item/food/chocolatebar = 1, /obj/item/food/grown/berries = 1)
	result = /obj/item/food/slavic/blini_cake
	removed_foodtypes = BREAKFAST|JUNKFOOD
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/meat_blini_pie
	name = "Мясно-блинный пирог"
	reqs = list(/obj/item/food/slavic/meat_blini = 5, /obj/item/food/grown/mushroom/plumphelmet = 1, /obj/item/food/onion_slice = 6, /obj/item/food/meat/steak/plain = 1, /datum/reagent/consumable/ketchup = 10)
	result = /obj/item/food/slavic/meat_blini_pie
	added_foodtypes = SUGAR
	meal_category = MEAL_MAIN_COURSE

/datum/crafting_recipe/food/slavic/tvorozhnik_raw
	name = "Сырой творожник"
	reqs = list(/obj/item/food/slavic/tvorog = 2, /obj/item/food/slavic/smetana = 2, /datum/reagent/consumable/sugar = 5, /obj/item/food/egg = 1, /datum/reagent/consumable/flour = 5)
	result = /obj/item/food/slavic/tvorozhnik_raw
	added_foodtypes = SUGAR|GRAIN
	removed_foodtypes = MEAT|EGG
	dish_category = DISH_CAKE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/slavic_tvorozhnik
	name = "Творожник"
	reqs = list(/obj/item/food/slavic/tvorozhnik_raw = 1)
	result = /obj/item/food/cake/slavic/tvorozhnik
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/tvorozhnik_berries
	name = "Творожник с ягодами"
	reqs = list(/obj/item/food/cake/slavic/tvorozhnik = 1, /obj/item/food/grown/berries = 1)
	result = /obj/item/food/cake/slavic/tvorozhnik_berries
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/tvorozhnik_condensed_milk
	name = "Творожник со сгущенкой"
	reqs = list(/obj/item/food/cake/slavic/tvorozhnik = 1, /obj/item/food/slavic/condensed_milk = 1)
	result = /obj/item/food/cake/slavic/tvorozhnik_condensed_milk
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/tvorozhnik_berry_smetana
	name = "Творожник с ягодами и сметаной"
	reqs = list(/obj/item/food/cake/slavic/tvorozhnik = 1, /obj/item/food/slavic/smetana = 1, /obj/item/food/grown/berries = 1)
	result = /obj/item/food/cake/slavic/tvorozhnik_berry_smetana
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/knife/slavic_tvorozhnik_slice
	name = "Кусок творожника"
	reqs = list(/obj/item/food/cake/slavic/tvorozhnik = 1)
	result = /obj/item/food/cakeslice/slavic/tvorozhnik
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/knife/slavic_tvorozhnik_berries_slice
	name = "Кусок творожника с ягодами"
	reqs = list(/obj/item/food/cake/slavic/tvorozhnik_berries = 1)
	result = /obj/item/food/cakeslice/slavic/tvorozhnik_berries
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/knife/slavic_tvorozhnik_condensed_milk_slice
	name = "Кусок творожника со сгущенкой"
	reqs = list(/obj/item/food/cake/slavic/tvorozhnik_condensed_milk = 1)
	result = /obj/item/food/cakeslice/slavic/tvorozhnik_condensed_milk
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/knife/slavic_tvorozhnik_berry_smetana_slice
	name = "Кусок творожника с ягодами и сметаной"
	reqs = list(/obj/item/food/cake/slavic/tvorozhnik_berry_smetana = 1)
	result = /obj/item/food/cakeslice/slavic/tvorozhnik_berry_smetana
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT
