# Инструменты и MCP

Запускай команды из корня checkout. Для агентских утилит нужны Windows, PowerShell 5.1 или 7, Git, Python 3.11+ через `py -3`, Node.js 20+ с npm, `rg` и Microsoft Edge для браузера. Игровая сборка использует собственный [bootstrap](../tools/build/README.md).

## С чего начать

| Задача | Команда |
| --- | --- |
| Состояние Git, merge и rebase | `py -3 -B tools/agents/repo/inspect-repo.py status` |
| Найти include за пределами первой страницы | `py -3 -B tools/agents/repo/inspect-repo.py includes --match modular_bandastation.dme --offset 0 --limit 30` |
| Прочитать UTF-8 по строкам | `py -3 -B tools/agents/repo/inspect-repo.py read --path tgstation.dme --start 1 --count 40` |
| Проверить установку и локальную Git-защиту | `tools/agents/doctor.ps1` |
| Проверить исходники набора в одноразовых каталогах | `tools/agents/check.ps1` или `tools/agents/check.ps1 -Maps` с подготовленным Python проекта |

У `includes` есть `--path`, `--depth` и `nextOffset`. Условия препроцессора сверяй в коде. Для обычного поиска достаточно узкого `rg`. См. также [навигацию по утилитам](../tools/agents/README.md) и [ведение задач](TASK_STATE.md).

## Установка на Windows

```powershell
# Поиск, браузер и локальная Git-защита
tools/agents/setup-tools.ps1

# Для карт сначала подготовь Python проекта
tools/bootstrap/python.bat -c "import bidict, PIL, yaml"
# Все три сервера, в том числе при обновлении со старого кэша
tools/agents/setup-tools.ps1 -WithMaps
# Только карты, без изменения Git-хуков
tools/agents/setup-maps.ps1
```

Установщик добавляет секции из [шаблона](templates/codex.toml) в локальный `.codex/config.toml`. В существующих секциях набора обновляет пути Node, launcher и checkout, сохраняет остальные настройки. При конфликте останавливается. После переноса каталога или смены Node добавь `-ConfigOnly` к соответствующей команде. Этот режим пропускает установку и проверку зависимостей. Общий установщик также настраивает [Git-защиту](PORTING.md).

Зависимости устанавливаются через `npm ci --ignore-scripts` по lock-файлам. Каталоги в `%LOCALAPPDATA%/BandaStation/agent-tools/v2/` разделены по SHA256 исходников runtime и зависимостей. Для восстановления управляемого кэша npm используй `-Repair`. Для установки из доверенной локальной копии с подходящими версиями доступны `-BrowserSeed`, `-RipgrepSeed`, `-MapsSeed`. Установщик отдельно проверяет SHA256 рендерера карт. При несовпадении разбери причину и сохрани неизвестный файл отдельно.

## Проверка готовности

```powershell
tools/agents/doctor.ps1 -Smoke -RunDreamChecker
```

- Без флагов `doctor` проверяет программы, версию DreamChecker, конфигурацию и запуск MCP с `--check`. Отключённые серверы и ненастроенные карты получают `SKIP`. Если изолированное окружение видит другой `LOCALAPPDATA`, сравни результат в разрешённом контексте установки.
- `-RunDreamChecker` запускает `dreamchecker -e tgstation.dme`. Версия закреплена в [dependencies.sh](../dependencies.sh). Укажи `-DreamChecker '<путь к exe>'` или положи бинарник в `PATH` либо `%LOCALAPPDATA%/BandaStation/agent-tools/dreamchecker/suite-<версия>/dreamchecker.exe`.
- `-Smoke` подключает тестовые MCP-клиенты через stdio. Для отдельного прогона используй команды ниже. После установки переоткрой подключение к доверенному проекту и проверь список инструментов в клиенте. Пока сервер там отсутствует, укажи это ограничение.

| Сервер | Отдельная проверка | Что проверяет |
| --- | --- | --- |
| `bandastation-ripgrep` | `node tools/agents/tests/test-ripgrep-mcp.cjs` | Поиск, счётчик, лимиты и границы путей. По умолчанию поиск буквальный |
| `bandastation-browser` | `node tools/agents/tests/test-mcp.cjs` | Локальная страница, событие и снимок в изолированном Edge 1920×1080 |
| `bandastation-maps` | `node tools/agents/tests/test-maps-mcp.cjs` | Чтение, рендер и транзакция на временной карте. Для проверки завершения процессов добавь `--lifecycle-only` |

Рабочие сценарии описаны в [TGUI](skills/bandastation-tgui/SKILL.md) и [картах](../tools/agents/maps/README.md). См. [матрицу проверок](VERIFICATION.md) и [известные ограничения](KNOWN_ISSUES.md).
