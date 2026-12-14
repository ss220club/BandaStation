---
name: bandastation-dm
description: Изменения Dream Maker в BandaStation, включая TTS220, сигналы, компоненты и DM-тесты.
---

# DM в BandaStation

1. Найди включение через `tgstation.dme` и локальные DME. Проследи родителя, overrides, вызовы и владельца состояния. Ищи существующие компоненты и сигналы в `code/__DEFINES/`, `modular_bandastation/_defines220/` и `modular_bandastation/_signals220/`.
2. Соблюдай [STYLE](../../../.github/guides/STYLE.md), [STANDARDS](../../../.github/guides/STANDARDS.md) и [AUTODOC](../../../.github/guides/AUTODOC.md). Используй табы, полные typepaths и статические типы. Уменьшай вложенность ранним выходом, сохраняя нужные вызовы родителя и очистку. После последнего использования локального макроса ставь `#undef`.
3. Пройди затронутые пункты [контракта и жизненного цикла](../../CODE_REVIEW.md), включая очистку ссылок, повторные действия и отмену за время ожидания. Для озвучки следуй [контексту TTS220](../../PROJECT_CONTEXT.md).
4. Выбери [проверки](../../VERIFICATION.md) и при необходимости [штатный DM-тест](../../../code/modules/unit_tests/README.md).

## Состояние и отложенные действия

Для поля, общего для экземпляров типа, используй `var/static`. Для списка на весь сервер подойдут [`GLOBAL_LIST_INIT` или `GLOBAL_LIST_EMPTY`](../../../code/__DEFINES/__globals.dm) с доступом через `GLOB`.

Перед заменой ожидания на `addtimer` проверь срок жизни владельца и порядок вызовов. Таймер возвращает управление сразу, поэтому вызывающий proc может продолжить работу до выполнения действия.

Если отложенное действие не должно удерживать цель, передай [слабую ссылку](../../../code/datums/weakrefs.dm) через `addtimer(CALLBACK(src, PROC_REF(finish), WEAKREF(target)), delay)`. В `finish(datum/weakref/target_ref)` получи цель через `target_ref?.resolve()` и выйди при `null`. Для сохранённой прямой ссылки проверь `QDELETED(target)`. Перед эффектом заново проверь условия действия.
