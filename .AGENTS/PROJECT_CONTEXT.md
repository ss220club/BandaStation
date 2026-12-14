# Контекст BandaStation

Русскоязычный форк tgstation для SS220. Проверяй факты по текущему checkout. Версии определяют [dependencies.sh](../dependencies.sh), `.tgs.yml` и файлы зависимостей.

| Область | Откуда начинать |
| --- | --- |
| DM | [tgstation.dme](../tgstation.dme) включает `code/` и [модули форка](../modular_bandastation/modular_bandastation.dme). У модулей есть собственные DME и метаданные, см. [пример](../modular_bandastation/example/_example.dme) |
| Озвучка | Только [TTS220](../modular_bandastation/tts/_tts.dme), `SStts220`. Проверяй с выключенным legacy TTS. Не адаптируй `SStts` без прямого запроса |
| Карты, ресурсы | `_maps/`, JSON и DM-шаблоны, `tools/mapmerge2/`, [maplint](../tools/maplint/README.md), `icons/`, `sound/`, модульные каталоги |
| TGUI | [README](../tgui/README.md), `tgui/packages/`, [скрипты](../tgui/package.json), [тестовая среда](../tgui/bunfig.toml) |
| Переводы | [Имена предметов](#имена-предметов), [схема TOML](../tools/translations/schema.json), [сборщик](../tools/translations/merge_ru_names.py) |
| Сборка | `BUILD.cmd` → `tools/build/build.bat` → `tools/bootstrap/javascript.bat` → [build.ts](../tools/build/build.ts) |
| CI и линтеры | [CI Suite](../.github/workflows/ci_suite.yml), [линтеры](../.github/workflows/run_linters.yml), [SpacemanDMM.toml](../SpacemanDMM.toml), [OpenDream](../__odlint.dm) |
| Персистентность | `SQL/` содержит схему и миграции. Конфигурацию `config/` меняют и на развёртываниях |

Не редактируй вручную сгенерированные `ru_names.toml` и сборки TGUI. До переноса проверь местные API, зависимости и лицензию. Для заимствованных спрайтов и звуков укажи автора или исходный PR по [правилам портирования](../.github/CONTRIBUTING.md#портирование-фичспрайтовзвуковинструментов-с-других-кодбаз).

Перед синхронизацией Git сверь адреса remotes, refs и локальные коммиты.

## Имена предметов

- Для `/obj/item` сохрани английское `name`. Поищи ключ с этим именем в `modular_bandastation/translations/public/ru_names/`. Перед запуском [генератора](../tools/translations/new_ru_name_fragment.ps1) убедись, что целевой файл отсутствует. Генератор перезаписывает существующий файл.
- Для нового имени добавь [один TOML-фрагмент](../.github/CONTRIBUTING.md#добавление-переводов). Заполни `nominative` и нужные падежи. Проверь текст в месте вызова, например `item.declent_ru(ACCUSATIVE)`. Для пропущенного падежа [код перевода](../modular_bandastation/translations/code/ru_names/ru_name_base.dm) подставляет именительный.
