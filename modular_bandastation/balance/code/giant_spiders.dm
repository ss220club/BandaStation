/mob/living/basic/spider/giant/ambush
	maxHealth = 150
	health = 150
	speed = 2.5
	player_speed_modifier = -2.5

/mob/living/basic/spider/giant/guard
	maxHealth = 200
	health = 200
	speed = 2.5
	player_speed_modifier = -2.2

/mob/living/basic/spider/giant/hunter
	maxHealth = 100
	health = 100
	speed = 3
	player_speed_modifier = -3.2

/mob/living/basic/spider/giant/hunter/Initialize(mapload)
	. = ..()
	ADD_TRAIT(src, TRAIT_VENTCRAWLER_ALWAYS, INNATE_TRAIT)

/mob/living/basic/spider/giant/scout
	maxHealth = 80
	health = 80
	speed = 2.5
	player_speed_modifier = -2.8

/mob/living/basic/spider/giant/nurse
	maxHealth = 80
	health = 80
	speed = 2.5
	player_speed_modifier = -2.3

/mob/living/basic/spider/giant/tangle
	maxHealth = 80
	health = 80
	web_speed = 0.10
	speed = 3
	player_speed_modifier = -2.7

/mob/living/basic/spider/giant/tank
	melee_damage_lower = 5
	melee_damage_upper = 10
	obj_damage = 20
	speed = 3
	player_speed_modifier = -2.6

/mob/living/basic/spider/giant/breacher
	maxHealth = 150
	health = 150
	melee_damage_lower = 20
	melee_damage_upper = 20
	speed = 3
	player_speed_modifier = -2.5

/mob/living/basic/spider/giant/tarantula
	speed = 3
	player_speed_modifier = -2.7

/mob/living/basic/spider/giant/viper
	maxHealth = 80
	health = 80
	poison_per_bite = 15
	speed = 2
	player_speed_modifier = -2.1

/mob/living/basic/spider/giant/midwife
	speed = 2.5
	player_speed_modifier = -2.2
	web_speed = 0.10
