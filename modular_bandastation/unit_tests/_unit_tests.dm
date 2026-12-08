/datum/modpack/unit_tests
	name = "Модульные юнит-тесты"
	desc = "Хаб для модульных юнит-тестов BandaStation"
	author = "BandaStation"

#if defined(UNIT_TESTS) || defined(SPACEMAN_DMM)
/// Абстрактная база для всех модульных юнит-тестов BandaStation.
/// Конкретные тесты называются `/datum/unit_test/banda/<modpack>__<case>`.
/datum/unit_test/banda
	abstract_type = /datum/unit_test/banda
#endif
