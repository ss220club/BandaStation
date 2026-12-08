# Модульные юнит-тесты BandaStation

Новые юнит-тесты BandaStation размещаются здесь, а не в `code/modules/unit_tests/` (запрещено CI, кроме `merge-upstream`).

1. Создайте `modular_bandastation/unit_tests/<modpack>/<feature>.dm` (где `<modpack>` подключён в `modular_bandastation.dme`).
2. Добавьте `#include "<modpack>/<feature>.dm"` в `_unit_tests.dme` внутри `#if defined(UNIT_TESTS) || defined(SPACEMAN_DMM)`.
3. Называйте тест `/datum/unit_test/banda/<modpack>__<case>` (без префиксов `~`/`_` у `<modpack>` и без лишних `/`):

```dm
/datum/unit_test/banda/revolution_overhaul__headrev_conversion/Run()
	...
```

База `/datum/unit_test/banda` уже объявлена абстрактной в `_unit_tests.dm`.
