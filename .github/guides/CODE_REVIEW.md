# Code Review Rules

- Write PR review comments in Russian.
- Review the diff against the PR's stated goal. For each finding, cite the changed line, the affected scenario, and its consequence.
- Check modpack changes and upstream edits against [AGENTS.md](../../AGENTS.md). If an existing extension point would work instead of an upstream edit, name it and explain why.
- Check commit messages and the PR description for asset credits (either place is sufficient). If details are missing, identify the asset and what is missing: author, generating model, or source link.
- Check that the reported testing covers the changed behavior. If a material scenario is unverified, name the scenario and the check needed to cover it.

## Config

- Check that changes under `/config` preserve existing behavior for deployments that have not updated their config.
- If the PR changes server configuration, leave a separate review comment for maintainers:
  - Group changes by file, replacing `<путь к файлу>` with the actual config file path.
  - Use one `ADD`, `CHANGE`, or `REMOVE` entry per affected setting (even if it spans multiple lines), naming the key or nested path.
  - For lists and dictionaries, specify which entries to add, change, or remove so maintainers can keep local values intact.
  - Include a snippet in the file's actual syntax for every nontrivial value or entry.

Comment template (example):

````markdown
Мейнтейнеры, обратите внимание на изменения конфигурации сервера в этом PR.

- [ ] После мержа обновить серверный конфиг `<путь к файлу>`.

```text
ADD: door_rules
  [door_rules]
  delay = 3
  allowed_roles = ["engineer", "atmospheric_technician"]

CHANGE: access_overrides.engineering
  engineer = true  # добавить ключ в существующую таблицу

REMOVE: legacy_door_mode
```
````
