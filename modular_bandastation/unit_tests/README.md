# Модульные юнит-тесты BandaStation

Все новые юнит-тесты BandaStation должны располагаться в этой директории, а не в апстримной `code/modules/unit_tests/`.

## Структура и нейминг

1. Создайте файл `modular_bandastation/unit_tests/<modpack>/<feature>.dm`, где `<modpack>` — имя существующего модпака из `modular_bandastation/`.
2. Подключите файл в `modular_bandastation/unit_tests/_unit_tests.dme` внутри блока `#if defined(UNIT_TESTS) || defined(SPACEMAN_DMM)`.
3. Называйте тип теста по схеме (без дополнительных вложенных уровней `/` после `<modpack>__<case>`):

```dm
/datum/unit_test/banda/<modpack>__<feature_or_case>/Run()
	...
```

Пример: `/datum/unit_test/banda/revolution_overhaul__headrev_conversion`.

Промежуточный тип `/datum/unit_test/banda` уже объявлен абстрактным в `_unit_tests.dm`, поэтому отдельный абстрактный тип для каждого модпака создавать не нужно. Такое имя сразу показывает в логах CI и аннотациях GitHub, какой именно модпак и какая его часть сломались.

## Проверки CI

- Добавление новых тестов в `code/modules/unit_tests/` запрещено в обычных PR (пропускается только для штатной ветки `merge-upstream` в основном репозитории).
- Все `.dm`-файлы тестов в `modular_bandastation/unit_tests/<modpack>/` обязаны быть подключены в `_unit_tests.dme` и соблюдать схему именования `/datum/unit_test/banda/<modpack>__<case>`.
