/mob/living/basic/spider/giant/ambush
	maxHealth = 150
	health = 150
	speed = 3
	player_speed_modifier = -2.5
	web_speed = 0.1

/mob/living/basic/spider/giant/ambush/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/web_walker, /datum/movespeed_modifier/average_web)

/mob/living/basic/spider/giant/guard
	maxHealth = 200
	health = 200
	speed = 3
	player_speed_modifier = -2.7

/mob/living/basic/spider/giant/hunter
	maxHealth = 100
	health = 100
	poison_per_bite = 8
	speed = 2
	player_speed_modifier = -2.2

/mob/living/basic/spider/giant/hunter/Initialize(mapload)
	. = ..()
	ADD_TRAIT(src, TRAIT_VENTCRAWLER_ALWAYS, INNATE_TRAIT)

/mob/living/basic/spider/giant/scout
	maxHealth = 80
	health = 80
	speed = 2
	player_speed_modifier = -2.4

/mob/living/basic/spider/giant/nurse
	maxHealth = 85
	health = 85
	speed = 3
	player_speed_modifier = -2.9

/mob/living/basic/spider/giant/tangle
	maxHealth = 80
	health = 80
	melee_damage_lower = 5
	melee_damage_upper = 8
	web_speed = 0.10
	speed = 3
	player_speed_modifier = -2.9

/mob/living/basic/spider/giant/tank
	melee_damage_lower = 5
	melee_damage_upper = 8
	obj_damage = 25
	speed = 3
	player_speed_modifier = -2.7

/mob/living/basic/spider/giant/breacher
	maxHealth = 150
	health = 150
	melee_damage_lower = 20
	melee_damage_upper = 20
	speed = 3
	player_speed_modifier = -2.7

/mob/living/basic/spider/giant/tarantula
	speed = 4
	player_speed_modifier = -2.5

/mob/living/basic/spider/giant/tarantula/Initialize(mapload)
	. = ..()
	AddElement(/datum/element/web_walker, /datum/movespeed_modifier/average_web)

/mob/living/basic/spider/giant/viper
	maxHealth = 70
	health = 70
	poison_per_bite = 15
	speed = 2
	player_speed_modifier = -2.8

/mob/living/basic/spider/giant/midwife
	maxHealth = 280
	health = 280
	speed = 3
	player_speed_modifier = -2.9
	web_speed = 0.10
