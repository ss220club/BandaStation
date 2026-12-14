# Инструменты агентов

Команды выполняются из корня репозитория.

| Путь | Назначение |
| --- | --- |
| [doctor.ps1](doctor.ps1) | Диагностика локальных инструментов. `-Smoke` вызывает MCP, `-RunDreamChecker` проверяет основной DME |
| [setup-tools.ps1](setup-tools.ps1) | Поиск и браузер, `-WithMaps` добавляет карты, `-ConfigOnly` пропускает зависимости |
| [check.ps1](check.ps1) | Офлайн-тесты набора, `-Maps` включает тесты карт |
| [export-toolkit.ps1](export-toolkit.ps1) | Экспорт общего набора вне checkout |
| [setup/](setup/) | Реализация установщика |
| [tasks/](tasks/) | Создание, чтение и миграция локальных задач |
| [repo/](repo/) | Read-only инспектор репозитория и локальная Git-защита |
| [mcp/](mcp/) | MCP launchers, package locks и адаптер ripgrep |
| [setup-maps.ps1](setup-maps.ps1), [maps/](maps/README.md) | Отдельная установка MCP карт, визуальный цикл, адресные правки и maplint |
| [lib/](lib/) | Общие PowerShell/Python функции и перенос набора |
| [tests/](tests/) | Проверка содержимого и сценарии инструментария/MCP |

Установка и MCP smoke — [TOOLS](../../.AGENTS/TOOLS.md), задачи — [TASK_STATE](../../.AGENTS/TASK_STATE.md), перенос — [PORTING](../../.AGENTS/PORTING.md). Зависимости и рабочие данные остаются вне версионируемых исходников.
