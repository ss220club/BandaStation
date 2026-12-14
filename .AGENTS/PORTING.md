# Git-защита и перенос

Общие исходники — `AGENTS.md`, `.AGENTS/` и `tools/agents/`. Машинные `.codex/`, `task_state/` и старый `.AGENTS/local/` исключены. Установка добавляет недостающие локальные исключения и обновляет известные версии хука.

```powershell
tools/agents/repo/local-only.ps1 -Action install
tools/agents/repo/local-only.ps1 -Action check
```

`check` проверяет игнорирование и индекс независимо от хука. При проблеме он оставляет индекс без изменений. Отсутствие автоматической защиты, собственный хук или `core.hooksPath` дают отдельное предупреждение. Чтобы включить защиту в свой shell-хук, вызови `sh .AGENTS/templates/pre-commit || exit $?` до действий с индексом.

[Установщик карт](../tools/hooks/README.md) и guard этого checkout совместимы в обоих порядках. При совместной установке сначала проверяется индекс, затем вызывается mapmerge. Удаление mapmerge сохраняет guard. Хуки могут быть общими для нескольких worktree.

## Другой checkout

Предпочтительно получить изменения через Git и следовать [инструкции установки](TOOLS.md). Для передачи только агентских файлов без Git доступен экспорт.

```powershell
tools/agents/export-toolkit.ps1 -Destination (Join-Path $env:TEMP 'BandaStation-agent-toolkit')
# В созданном каталоге
py -3 -B payload/tools/agents/lib/toolkit.py verify --bundle .
./Install.ps1 -Repository '<путь к BandaStation checkout>'
```

Экспорт создаёт новый каталог. Внутри — общие документы, навыки, шаблоны, `tools/agents/`, установщик и SHA256 manifest. Личные задачи, конфиг машины, зависимости, Git metadata и изменения игрового репозитория вне этого набора не переносятся. Обновление самого `tools/hooks/install.py` получай через Git.

Install проверяет Git root, пути проекта, конфигурацию и совпадение файлов перед копированием. Он сохраняет отличающиеся файлы и останавливается при конфликте, не индексирует и не коммитит. По умолчанию он настраивает поиск и браузер в режиме `-ConfigOnly`. Ключ `-InstallDependencies` устанавливает их зависимости. Для карт запусти `tools/agents/setup-maps.ps1`. Проверь результат в целевом checkout по [TOOLS](TOOLS.md).

Для другого проекта сначала адаптируй инструкции и точки входа. Установщик ожидает `tgstation.dme` и `modular_bandastation/modular_bandastation.dme`.
