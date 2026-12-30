/datum/crafting_recipe/food/slavic
	abstract_type = /datum/crafting_recipe/food/slavic
	dish_category = DISH_PASTRY

// --- Pancakes ---

/datum/crafting_recipe/food/slavic/pancakes
	abstract_type = /datum/crafting_recipe/food/slavic/pancakes
	meal_category = MEAL_MAIN_COURSE

/datum/crafting_recipe/food/slavic/pancakes/breakfast
	abstract_type = /datum/crafting_recipe/food/slavic/pancakes/breakfast
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/slavic/pancakes/savory
	abstract_type = /datum/crafting_recipe/food/slavic/pancakes/savory
	removed_foodtypes = SUGAR|BREAKFAST

/datum/crafting_recipe/food/slavic/pancakes/dessert
	abstract_type = /datum/crafting_recipe/food/slavic/pancakes/dessert
	meal_category = MEAL_DESSERT
	removed_foodtypes = BREAKFAST

/datum/crafting_recipe/food/slavic/pancakes/breakfast/cottage_cheese
	name = "Pancakes with cottage cheese"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/slavic/cottage_cheese = 1)
	result = /obj/item/food/slavic/pancakes/cottage_cheese
	removed_foodtypes = BREAKFAST

/datum/crafting_recipe/food/slavic/pancakes/breakfast/sour_cream
	name = "Pancakes with sour cream"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/slavic/sour_cream = 1)
	result = /obj/item/food/slavic/pancakes/sour_cream
	removed_foodtypes = BREAKFAST

/datum/crafting_recipe/food/slavic/pancakes/dessert/berries
	name = "Pancakes with berries"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/grown/berries = 1)
	result = /obj/item/food/slavic/pancakes/berries

/datum/crafting_recipe/food/slavic/pancakes/dessert/chocolate
	name = "Pancakes with chocolate"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/chocolatebar = 1)
	result = /obj/item/food/slavic/pancakes/chocolate
	removed_foodtypes = BREAKFAST|JUNKFOOD

/datum/crafting_recipe/food/slavic/pancakes/dessert/apple
	name = "Pancakes with apple"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/grown/apple = 1)
	result = /obj/item/food/slavic/pancakes/apple

/datum/crafting_recipe/food/slavic/pancakes/dessert/condensed_milk
	name = "Pancakes with condensed milk"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/slavic/condensed_milk = 1)
	result = /obj/item/food/slavic/pancakes/condensed_milk

/datum/crafting_recipe/food/slavic/pancakes/soy
	name = "Pancakes with soybeans"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/soydope = 1)
	result = /obj/item/food/slavic/pancakes/soy
	removed_foodtypes = BREAKFAST

/datum/crafting_recipe/food/slavic/pancakes/dessert/pumpkin
	name = "Pancakes with pumpkin"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/grown/pumpkin = 1)
	result = /obj/item/food/slavic/pancakes/pumpkin

/datum/crafting_recipe/food/slavic/pancakes/dessert/pineapple
	name = "Pancakes with pineapple"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/pineappleslice = 2)
	result = /obj/item/food/slavic/pancakes/pineapple

/datum/crafting_recipe/food/slavic/pancakes/dessert/peanut_butter
	name = "Pancakes with peanut butter"
	reqs = list(/obj/item/food/pancakes = 5, /datum/reagent/consumable/peanut_butter = 5)
	result = /obj/item/food/slavic/pancakes/peanut_butter
	added_foodtypes = NUTS

/datum/crafting_recipe/food/slavic/pancakes/ham_cheese
	name = "Pancakes with ham and cheese"
	reqs = list(/obj/item/food/pancakes = 2, /obj/item/food/meat/bacon = 2, /obj/item/food/cheese/wedge = 1)
	result = /obj/item/food/slavic/pancakes/ham_cheese
	removed_foodtypes = SUGAR

/datum/crafting_recipe/food/slavic/pancakes/savory/fish_cucumber
	name = "Pancakes with fish"
	reqs = list(/obj/item/food/pancakes = 2, /obj/item/food/fishmeat = 1, /obj/item/food/grown/cucumber = 1, /obj/item/food/cheese/curd_cheese = 1)
	result = /obj/item/food/slavic/pancakes/fish_cucumber

/datum/crafting_recipe/food/slavic/pancakes/savory/meat
	name = "Pancakes with meat"
	reqs = list(/obj/item/food/pancakes = 2, /obj/item/food/meat/cutlet/plain = 2, /obj/item/food/grown/herbs = 1)
	result = /obj/item/food/slavic/pancakes/meat

/datum/crafting_recipe/food/slavic/pancakes/savory/potato_mushroom
	name = "Pancakes with potatoes and mushrooms"
	reqs = list(/obj/item/food/pancakes = 2, /obj/item/food/grown/potato = 1, /obj/item/food/grown/mushroom/plumphelmet = 1)
	result = /obj/item/food/slavic/pancakes/potato_mushroom

/datum/crafting_recipe/food/slavic/pancakes/savory/beetroot
	name = "Pancakes with beetroot"
	reqs = list(/obj/item/food/pancakes = 2, /obj/item/food/grown/redbeet = 1, /obj/item/food/grown/garlic = 1, /datum/reagent/consumable/mayonnaise = 5)
	result = /obj/item/food/slavic/pancakes/beetroot

/datum/crafting_recipe/food/slavic/pancakes/meat_cucumber
	name = "Meat pancakes with cucumber"
	reqs = list(/obj/item/food/slavic/meat_pancake = 2, /obj/item/food/tzatziki_sauce = 1, /obj/item/food/patty/plain = 1, /obj/item/food/onion_slice = 1)
	result = /obj/item/food/slavic/pancakes/meat_based/cucumber

/datum/crafting_recipe/food/slavic/pancakes/meat_combo
	name = "Meat pancakes combo"
	reqs = list(/obj/item/food/slavic/meat_pancake = 2, /datum/reagent/consumable/ketchup = 5, /obj/item/food/patty/plain = 1, /obj/item/food/meat/bacon = 1, /obj/item/food/meatball = 1)
	result = /obj/item/food/slavic/pancakes/meat_based/combo
	added_foodtypes = VEGETABLES
	removed_foodtypes = BREAKFAST

/datum/crafting_recipe/food/slavic/pancakes/meat_cabbage
	name = "Inside-out cabbage roll pancakes"
	reqs = list(/obj/item/food/slavic/meat_pancake = 2, /obj/item/food/grown/cabbage = 1, /datum/reagent/consumable/nutriment/fat/oil/olive = 5)
	result = /obj/item/food/slavic/pancakes/meat_based/cabbage

/datum/crafting_recipe/food/slavic/pancakes/meat_spicy
	name = "Spicy meat pancakes"
	reqs = list(/obj/item/food/slavic/meat_pancake = 2, /obj/item/food/grown/cabbage = 1, /obj/item/food/grown/onion = 1, /obj/item/food/grown/garlic = 1, /obj/item/food/grown/chili = 1)
	result = /obj/item/food/slavic/pancakes/meat_based/spicy

/datum/crafting_recipe/food/slavic/pancakes/meat_mushroom
	name = "Meat pancakes with mushrooms"
	reqs = list(/obj/item/food/slavic/meat_pancake = 2, /obj/item/food/grown/mushroom/plumphelmet = 1, /obj/item/food/grown/mushroom/chanterelle = 1, /obj/item/food/grown/mushroom/reishi = 1)
	result = /obj/item/food/slavic/pancakes/meat_based/mushroom

/datum/crafting_recipe/food/slavic/pancakes/breakfast/breakfast
	name = "Breakfast pancake"
	reqs = list(/obj/item/food/pancakes = 1, /obj/item/food/friedegg = 1, /obj/item/food/grown/tomato = 1, /obj/item/food/meat/bacon = 1)
	result = /obj/item/food/slavic/pancakes/breakfast
	removed_foodtypes = SUGAR|FRIED

/datum/crafting_recipe/food/slavic/pancakes/savory/sausage
	name = "Pancake with sausage"
	reqs = list(/obj/item/food/pancakes = 1, /obj/item/food/sausage = 1, /obj/item/food/onion_slice = 1, /datum/reagent/consumable/ketchup = 5)
	result = /obj/item/food/slavic/pancakes/sausage

/datum/crafting_recipe/food/slavic/pancakes/savory/veggie
	name = "Pancake with vegetables"
	reqs = list(/obj/item/food/pancakes = 1, /obj/item/food/grown/eggplant = 1, /obj/item/food/grown/onion = 1, /obj/item/food/grown/cucumber = 1, /obj/item/food/grown/tomato = 1)
	result = /obj/item/food/slavic/pancakes/veggie

/datum/crafting_recipe/food/slavic/pancakes/savory/chicken_cream
	name = "Pancake with chicken and cream"
	reqs = list(/obj/item/food/pancakes = 1, /obj/item/food/meat/steak/chicken = 1, /datum/reagent/consumable/cream = 5, /obj/item/food/grown/herbs = 1)
	result = /obj/item/food/slavic/pancakes/chicken_cream
	added_foodtypes = DAIRY

/datum/crafting_recipe/food/slavic/pancakes/savory/caesar
	name = "Caesar pancake"
	reqs = list(/obj/item/food/pancakes = 1, /obj/item/food/meat/steak/chicken = 1, /obj/item/food/grown/tomato = 1, /obj/item/food/grown/cabbage = 1)
	result = /obj/item/food/slavic/pancakes/caesar

/datum/crafting_recipe/food/slavic/pancakes/meat_kebab
	name = "Kebab meat pancake"
	reqs = list(/obj/item/food/slavic/meat_pancake = 1, /obj/item/food/meat/steak/plain = 1, /obj/item/food/onion_slice = 1, /datum/reagent/consumable/bbqsauce = 5)
	result = /obj/item/food/slavic/pancakes/meat_based/kebab

/datum/crafting_recipe/food/slavic/pancakes/meat_egg
	name = "Meat pancake with egg and mushrooms"
	reqs = list(/obj/item/food/slavic/meat_pancake = 1, /obj/item/food/friedegg = 1, /obj/item/food/grown/mushroom/plumphelmet = 1, /obj/item/food/meat/bacon = 1)
	result = /obj/item/food/slavic/pancakes/meat_based/egg
	removed_foodtypes = FRIED|BREAKFAST

/datum/crafting_recipe/food/slavic/pancakes/meat_fish
	name = "Meat pancake with fish"
	reqs = list(/obj/item/food/slavic/meat_pancake = 1, /obj/item/food/fishmeat = 1, /obj/item/food/grown/onion = 1, /obj/item/food/pickle = 1)
	result = /obj/item/food/slavic/pancakes/meat_based/fish

/datum/crafting_recipe/food/slavic/pancakes/meat_veggie
	name = "Meat pancake with vegetables"
	reqs = list(/obj/item/food/slavic/meat_pancake = 1, /obj/item/food/grown/bell_pepper = 1, /obj/item/food/grown/carrotlike/carrot = 1, /obj/item/food/grown/onion = 1, /obj/item/food/grown/corn = 1)
	result = /obj/item/food/slavic/pancakes/meat_based/veggie

/datum/crafting_recipe/food/slavic/pancakes/meat_ambrosia
	name = "Meat pancake with ambrosia"
	reqs = list(/obj/item/food/slavic/meat_pancake = 1, /obj/item/food/grown/ambrosia/vulgaris = 2, /obj/item/food/grown/bell_pepper = 1, /obj/item/food/grown/potato = 1)
	result = /obj/item/food/slavic/pancakes/meat_based/ambrosia

/datum/crafting_recipe/food/slavic/pancakes/meat_rat
	name = "Meat pancake with rat"
	reqs = list(/obj/item/food/slavic/meat_pancake = 1, /obj/item/food/deadmouse = 1)
	result = /obj/item/food/slavic/pancakes/meat_based/rat
	added_foodtypes = GROSS
	removed_foodtypes = GORE

/datum/crafting_recipe/food/grill/slavic_meat_pancake
	name = "Meat pancake"
	reqs = list(/datum/reagent/consumable/pancakebatter/meat = 5)
	result = /obj/item/food/slavic/meat_pancake
	steps = list(
		"Смешать в ёмкости 6 ед. желтка, 12 ед. белка, 5 ед. муки, 5 ед. животного белка и 10 ед. воды.",
		"Выплеснуть жидкое тесто на плиту: 5 ед. на один блин (ПКМ в боевом режиме).",
		"Обжарить до готовности и снять с плиты.",
	)
	dish_category = DISH_PASTRY
	meal_category = MEAL_SNACK

// --- Cottage cheese, sour cream, condensed milk, pastry ---

/datum/crafting_recipe/food/slavic/sour_cream
	name = "Sour cream"
	reqs = list(/datum/reagent/consumable/cream = 10, /obj/item/reagent_containers/cup/bowl = 1, /datum/reagent/consumable/yoghurt = 5)
	result = /obj/item/food/slavic/sour_cream
	added_foodtypes = DAIRY
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/slavic/condensed_milk
	name = "Condensed milk"
	reqs = list(/datum/reagent/consumable/milk = 5, /datum/reagent/consumable/sugar = 15, /obj/item/reagent_containers/cup/bowl = 1)
	result = /obj/item/food/slavic/condensed_milk
	added_foodtypes = DAIRY|SUGAR
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/slavic/cottage_cheese
	name = "Cottage cheese"
	reqs = list(/datum/reagent/consumable/cream = 5, /datum/reagent/toxin/bad_food = 2)
	result = /obj/item/food/slavic/cottage_cheese
	tool_paths = list(/obj/item/stack/sheet/cloth)
	added_foodtypes = DAIRY
	meal_category = MEAL_COMPONENT
	crafting_flags = parent_type::crafting_flags & ~(CRAFT_CLEARS_REAGENTS | CRAFT_TRANSFERS_REAGENT_COMPONENTS)

/datum/crafting_recipe/food/slavic/cottage_cheese_pastry_raw
	name = "Raw cottage cheese pastry"
	reqs = list(/obj/item/food/slavic/cottage_cheese = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/slavic/shortbread_dough_slice = 1)
	result = /obj/item/food/slavic/cottage_cheese_pastry_raw
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/slavic_cottage_cheese_pastry
	name = "Cottage cheese pastry"
	reqs = list(/obj/item/food/slavic/cottage_cheese_pastry_raw = 1)
	result = /obj/item/food/slavic/cottage_cheese_pastry
	dish_category = DISH_PASTRY
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/cottage_cheese_dish
	abstract_type = /datum/crafting_recipe/food/slavic/cottage_cheese_dish
	added_foodtypes = SUGAR
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/cottage_cheese_dish/porridge
	name = "Cottage cheese porridge"
	reqs = list(/obj/item/food/slavic/cottage_cheese = 1, /obj/item/food/slavic/sour_cream = 1, /datum/reagent/consumable/sugar = 5)
	result = /obj/item/food/slavic/cottage_cheese_porridge
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/slavic/cottage_cheese_dish/pumpkin
	name = "Cottage cheese with pumpkin"
	reqs = list(/obj/item/food/slavic/cottage_cheese = 1, /obj/item/food/slavic/sour_cream = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/pumpkin = 1)
	result = /obj/item/food/slavic/cottage_cheese_pumpkin
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/slavic/cottage_cheese_dish/chocolate
	name = "Cottage cheese with chocolate"
	reqs = list(/obj/item/food/slavic/cottage_cheese = 1, /obj/item/food/slavic/sour_cream = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/chocolatebar = 1)
	result = /obj/item/food/slavic/cottage_cheese_chocolate
	added_foodtypes = NONE
	removed_foodtypes = JUNKFOOD

/datum/crafting_recipe/food/slavic/cottage_cheese_dish/orange
	name = "Cottage cheese with orange"
	reqs = list(/obj/item/food/slavic/cottage_cheese = 1, /obj/item/food/slavic/sour_cream = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/citrus/orange = 1)
	result = /obj/item/food/slavic/cottage_cheese_orange

/datum/crafting_recipe/food/slavic/cottage_cheese_dish/cherry
	name = "Cottage cheese with cherry"
	reqs = list(/obj/item/food/slavic/cottage_cheese = 1, /obj/item/food/slavic/sour_cream = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/cherries = 1, /obj/item/food/chocolatebar = 1)
	result = /obj/item/food/slavic/cottage_cheese_cherry
	added_foodtypes = NONE
	removed_foodtypes = JUNKFOOD

/datum/crafting_recipe/food/slavic/cottage_cheese_dish/fruit
	name = "Cottage cheese with fruit"
	reqs = list(/obj/item/food/slavic/cottage_cheese = 1, /obj/item/food/slavic/sour_cream = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/citrus/lemon = 1, /obj/item/food/grown/berries = 1, /obj/item/food/grown/citrus/orange = 1)
	result = /obj/item/food/slavic/cottage_cheese_fruit

/datum/crafting_recipe/food/slavic/cottage_cheese_dish/banana
	name = "Cottage cheese with banana"
	reqs = list(/obj/item/food/slavic/cottage_cheese = 1, /obj/item/food/slavic/sour_cream = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/banana = 1)
	result = /obj/item/food/slavic/cottage_cheese_banana

/datum/crafting_recipe/food/slavic/cottage_cheese_dish/berries
	name = "Cottage cheese with berries"
	reqs = list(/obj/item/food/slavic/cottage_cheese = 1, /obj/item/food/slavic/sour_cream = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/berries = 1)
	result = /obj/item/food/slavic/cottage_cheese_berries

/datum/crafting_recipe/food/slavic/cottage_cheese_dish/nuts_honey
	name = "Cottage cheese with nuts and honey"
	reqs = list(/obj/item/food/slavic/cottage_cheese = 1, /obj/item/food/slavic/sour_cream = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/korta_nut = 1, /obj/item/food/slavic/cookie/cooked = 1, /datum/reagent/consumable/honey = 5)
	result = /obj/item/food/slavic/cottage_cheese_nuts_honey
	added_foodtypes = NONE
	unit_test_spawn_extras = list(/obj/item/food/slavic/cookie/cooked/plain = 1)

/datum/crafting_recipe/food/slavic/cottage_cheese_dish/apple_berries
	name = "Cottage cheese with apple and berries"
	reqs = list(/obj/item/food/slavic/cottage_cheese = 1, /obj/item/food/slavic/sour_cream = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/grown/apple = 1, /obj/item/food/grown/berries = 1, /obj/item/food/grown/korta_nut = 1)
	result = /obj/item/food/slavic/cottage_cheese_apple_berries

// --- Cottage cheese fritters ---

/datum/crafting_recipe/food/slavic/cottage_cheese_fritter
	abstract_type = /datum/crafting_recipe/food/slavic/cottage_cheese_fritter
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/slavic/cottage_cheese_fritter/raw
	name = "Raw cottage cheese fritter"
	reqs = list(/obj/item/food/slavic/cottage_cheese = 1, /obj/item/food/egg = 1, /datum/reagent/consumable/flour = 5, /datum/reagent/consumable/sugar = 5)
	result = /obj/item/food/slavic/cottage_cheese_fritter/raw
	added_foodtypes = SUGAR|RAW
	removed_foodtypes = MEAT|EGG

/datum/crafting_recipe/food/grill/slavic_cottage_cheese_fritter
	name = "Cottage cheese fritter"
	reqs = list(/obj/item/food/slavic/cottage_cheese_fritter/raw = 1)
	result = /obj/item/food/slavic/cottage_cheese_fritter/cooked
	dish_category = DISH_PASTRY
	meal_category = MEAL_BREAKFAST

/datum/crafting_recipe/food/slavic/cottage_cheese_fritter/honey
	name = "Cottage cheese fritters with honey"
	reqs = list(/obj/item/food/slavic/cottage_cheese_fritter/cooked = 3, /datum/reagent/consumable/honey = 5)
	result = /obj/item/food/slavic/cottage_cheese_fritter/serving/honey

/datum/crafting_recipe/food/slavic/cottage_cheese_fritter/berries
	name = "Cottage cheese fritters with berries"
	reqs = list(/obj/item/food/slavic/cottage_cheese_fritter/cooked = 3, /datum/reagent/consumable/berryjuice = 5)
	result = /obj/item/food/slavic/cottage_cheese_fritter/serving/berries
	added_foodtypes = FRUIT

/datum/crafting_recipe/food/slavic/cottage_cheese_fritter/chocolate
	name = "Cottage cheese fritters with chocolate"
	reqs = list(/obj/item/food/slavic/cottage_cheese_fritter/cooked = 3, /obj/item/food/chocolatebar = 1)
	result = /obj/item/food/slavic/cottage_cheese_fritter/serving/chocolate
	removed_foodtypes = JUNKFOOD

/datum/crafting_recipe/food/slavic/cottage_cheese_fritter/condensed_milk
	name = "Cottage cheese fritters with condensed milk"
	reqs = list(/obj/item/food/slavic/cottage_cheese_fritter/cooked = 3, /obj/item/food/slavic/condensed_milk = 1)
	result = /obj/item/food/slavic/cottage_cheese_fritter/serving/condensed_milk

/datum/crafting_recipe/food/slavic/cottage_cheese_fritter/sour_cream
	name = "Cottage cheese fritters with sour cream"
	reqs = list(/obj/item/food/slavic/cottage_cheese_fritter/cooked = 3, /obj/item/food/slavic/sour_cream = 1)
	result = /obj/item/food/slavic/cottage_cheese_fritter/serving/sour_cream

/datum/crafting_recipe/food/slavic/cottage_cheese_fritter/peanut
	name = "Cottage cheese fritters with peanut butter"
	reqs = list(/obj/item/food/slavic/cottage_cheese_fritter/cooked = 3, /datum/reagent/consumable/peanut_butter = 5)
	result = /obj/item/food/slavic/cottage_cheese_fritter/serving/peanut
	added_foodtypes = NUTS

// --- Shortbread dough & cookies ---

/datum/crafting_recipe/food/slavic/shortbread_dough
	name = "Shortbread dough"
	reqs = list(/datum/reagent/consumable/flour = 15, /obj/item/food/butter = 1, /datum/reagent/consumable/sugar = 5)
	result = /obj/item/food/slavic/shortbread_dough
	added_foodtypes = GRAIN|SUGAR|RAW
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/slavic/choco_shortbread_dough
	name = "Chocolate shortbread dough"
	reqs = list(/datum/reagent/consumable/flour = 15, /obj/item/food/butter = 1, /datum/reagent/consumable/sugar = 5, /obj/item/food/chocolatebar = 1)
	result = /obj/item/food/slavic/choco_shortbread_dough
	added_foodtypes = GRAIN|RAW
	removed_foodtypes = JUNKFOOD
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/rollingpin/slavic_shortbread_dough_flat
	name = "Rolled shortbread dough"
	reqs = list(/obj/item/food/slavic/shortbread_dough = 1)
	result = /obj/item/food/slavic/shortbread_dough_flat
	dish_category = DISH_COOKIE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/knife/slavic_shortbread_dough_slice
	name = "Cut shortbread dough"
	reqs = list(/obj/item/food/slavic/shortbread_dough_flat = 1)
	result = /obj/item/food/slavic/shortbread_dough_slice
	dish_category = DISH_COOKIE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/rollingpin/slavic_choco_shortbread_dough_flat
	name = "Rolled chocolate shortbread dough"
	reqs = list(/obj/item/food/slavic/choco_shortbread_dough = 1)
	result = /obj/item/food/slavic/choco_shortbread_dough_flat
	dish_category = DISH_COOKIE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/knife/slavic_choco_shortbread_dough_slice
	name = "Cut chocolate shortbread dough"
	reqs = list(/obj/item/food/slavic/choco_shortbread_dough_flat = 1)
	result = /obj/item/food/slavic/choco_shortbread_dough_slice
	dish_category = DISH_COOKIE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/slavic/cookie
	abstract_type = /datum/crafting_recipe/food/slavic/cookie
	dish_category = DISH_COOKIE
	meal_category = MEAL_SNACK

/datum/crafting_recipe/food/slavic/cookie/raw
	name = "Raw shortbread cookie"
	reqs = list(/obj/item/food/slavic/shortbread_dough_slice = 1)
	result = /obj/item/food/slavic/cookie/raw/plain
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/slavic_cookie
	name = "Shortbread cookie"
	reqs = list(/obj/item/food/slavic/cookie/raw/plain = 1)
	result = /obj/item/food/slavic/cookie/cooked/plain
	dish_category = DISH_COOKIE
	meal_category = MEAL_SNACK

/datum/crafting_recipe/food/slavic/cookie/glazed
	name = "Glazed shortbread cookie"
	reqs = list(/obj/item/food/slavic/cookie/cooked/plain = 1, /obj/item/food/chocolatebar = 1)
	result = /obj/item/food/slavic/cookie/cooked/glazed
	removed_foodtypes = JUNKFOOD

/datum/crafting_recipe/food/slavic/cookie/jam
	name = "Shortbread cookie with jam"
	reqs = list(/obj/item/food/slavic/cookie/cooked/plain = 1, /datum/reagent/consumable/berryjuice = 2)
	result = /obj/item/food/slavic/cookie/cooked/jam
	added_foodtypes = FRUIT

/datum/crafting_recipe/food/slavic/cookie/zebra_raw
	name = "Raw zebra shortbread cookie"
	reqs = list(/obj/item/food/slavic/shortbread_dough_slice = 1, /obj/item/food/slavic/choco_shortbread_dough_slice = 1)
	result = /obj/item/food/slavic/cookie/raw/zebra
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/slavic_cookie_zebra
	name = "Zebra shortbread cookie"
	reqs = list(/obj/item/food/slavic/cookie/raw/zebra = 1)
	result = /obj/item/food/slavic/cookie/cooked/zebra
	dish_category = DISH_COOKIE
	meal_category = MEAL_SNACK

// --- Cakes & pies ---

/datum/crafting_recipe/food/slavic/sour_cream_cake_choco_raw
	name = "Raw chocolate sour cream cake"
	reqs = list(/obj/item/food/slavic/sour_cream = 1, /obj/item/food/egg = 2, /datum/reagent/consumable/sugar = 10, /obj/item/food/slavic/choco_shortbread_dough_flat = 1)
	result = /obj/item/food/slavic/sour_cream_cake_choco_raw
	removed_foodtypes = MEAT|EGG
	dish_category = DISH_CAKE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/slavic_sour_cream_cake_choco
	name = "Chocolate sour cream cake"
	reqs = list(/obj/item/food/slavic/sour_cream_cake_choco_raw = 1)
	result = /obj/item/food/cake/slavic/sour_cream_cake_choco
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/knife/slavic_sour_cream_cake_choco_slice
	name = "Chocolate sour cream cake slice"
	reqs = list(/obj/item/food/cake/slavic/sour_cream_cake_choco = 1)
	result = /obj/item/food/cakeslice/slavic/sour_cream_cake_choco
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/sour_cream_cake_raw
	name = "Raw sour cream cake"
	reqs = list(/obj/item/food/slavic/sour_cream = 1, /obj/item/food/egg = 2, /datum/reagent/consumable/sugar = 10, /obj/item/food/slavic/shortbread_dough_flat = 1)
	result = /obj/item/food/slavic/sour_cream_cake_raw
	removed_foodtypes = MEAT|EGG
	dish_category = DISH_CAKE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/slavic_sour_cream_cake
	name = "Sour cream cake"
	reqs = list(/obj/item/food/slavic/sour_cream_cake_raw = 1)
	result = /obj/item/food/cake/slavic/sour_cream_cake
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/knife/slavic_sour_cream_cake_slice
	name = "Sour cream cake slice"
	reqs = list(/obj/item/food/cake/slavic/sour_cream_cake = 1)
	result = /obj/item/food/cakeslice/slavic/sour_cream_cake
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/pancake_cake
	name = "Pancake cake"
	reqs = list(/obj/item/food/pancakes = 5, /obj/item/food/slavic/sour_cream = 1, /datum/reagent/consumable/sugar = 15, /obj/item/food/chocolatebar = 1, /obj/item/food/grown/berries = 1)
	result = /obj/item/food/slavic/pancake_cake
	removed_foodtypes = BREAKFAST|JUNKFOOD
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/meat_pancake_pie
	name = "Meat pancake pie"
	reqs = list(/obj/item/food/slavic/meat_pancake = 5, /obj/item/food/grown/mushroom/plumphelmet = 1, /obj/item/food/onion_slice = 6, /obj/item/food/meat/steak/plain = 1, /datum/reagent/consumable/ketchup = 10)
	result = /obj/item/food/slavic/meat_pancake_pie
	added_foodtypes = SUGAR
	meal_category = MEAL_MAIN_COURSE

/datum/crafting_recipe/food/slavic/cottage_cheese_cake_raw
	name = "Raw cottage cheese cake"
	reqs = list(/obj/item/food/slavic/cottage_cheese = 2, /obj/item/food/slavic/sour_cream = 2, /datum/reagent/consumable/sugar = 5, /obj/item/food/egg = 1, /datum/reagent/consumable/flour = 5)
	result = /obj/item/food/slavic/cottage_cheese_cake_raw
	added_foodtypes = SUGAR|GRAIN
	removed_foodtypes = MEAT|EGG
	dish_category = DISH_CAKE
	meal_category = MEAL_COMPONENT

/datum/crafting_recipe/food/oven/slavic_cottage_cheese_cake
	name = "Cottage cheese cake"
	reqs = list(/obj/item/food/slavic/cottage_cheese_cake_raw = 1)
	result = /obj/item/food/cake/slavic/cottage_cheese_cake
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/cake
	abstract_type = /datum/crafting_recipe/food/slavic/cake
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/slavic/cake/cottage_cheese_cake_berries
	name = "Berry cottage cheese cake"
	reqs = list(/obj/item/food/cake/slavic/cottage_cheese_cake = 1, /obj/item/food/grown/berries = 1)
	result = /obj/item/food/cake/slavic/cottage_cheese_cake_berries

/datum/crafting_recipe/food/slavic/cake/cottage_cheese_cake_condensed_milk
	name = "Condensed milk cottage cheese cake"
	reqs = list(/obj/item/food/cake/slavic/cottage_cheese_cake = 1, /obj/item/food/slavic/condensed_milk = 1)
	result = /obj/item/food/cake/slavic/cottage_cheese_cake_condensed_milk

/datum/crafting_recipe/food/slavic/cake/cottage_cheese_cake_berry_sour_cream
	name = "Berry and sour cream cottage cheese cake"
	reqs = list(/obj/item/food/cake/slavic/cottage_cheese_cake = 1, /obj/item/food/slavic/sour_cream = 1, /obj/item/food/grown/berries = 1)
	result = /obj/item/food/cake/slavic/cottage_cheese_cake_berry_sour_cream

/datum/crafting_recipe/food/knife/slavic_cottage_cheese_cake_slice
	name = "Cottage cheese cake slice"
	reqs = list(/obj/item/food/cake/slavic/cottage_cheese_cake = 1)
	result = /obj/item/food/cakeslice/slavic/cottage_cheese_cake
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/knife/slavic_cottage_cheese_cake_berries_slice
	name = "Berry cottage cheese cake slice"
	reqs = list(/obj/item/food/cake/slavic/cottage_cheese_cake_berries = 1)
	result = /obj/item/food/cakeslice/slavic/cottage_cheese_cake_berries
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/knife/slavic_cottage_cheese_cake_condensed_milk_slice
	name = "Condensed milk cottage cheese cake slice"
	reqs = list(/obj/item/food/cake/slavic/cottage_cheese_cake_condensed_milk = 1)
	result = /obj/item/food/cakeslice/slavic/cottage_cheese_cake_condensed_milk
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT

/datum/crafting_recipe/food/knife/slavic_cottage_cheese_cake_berry_sour_cream_slice
	name = "Berry and sour cream cottage cheese cake slice"
	reqs = list(/obj/item/food/cake/slavic/cottage_cheese_cake_berry_sour_cream = 1)
	result = /obj/item/food/cakeslice/slavic/cottage_cheese_cake_berry_sour_cream
	dish_category = DISH_CAKE
	meal_category = MEAL_DESSERT
