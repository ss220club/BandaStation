# BandaStation

BandaStation is a downstream fork of `tgstation/tgstation` (Space Station 13) for the Russian-speaking SS220 community. The codebase is primarily BYOND Dream Maker (DM), along with TGUI (TypeScript/React), SQL, maps (`.dmm`), and game assets. It is large, old, and tightly coupled — do not judge DM code from a diff alone.

Respond to the user in Russian. Keep code, symbol names, file paths, and commands in their original form.

## Glossary

- **you** — the agent reading this file.
- **we** — the BandaStation development team.
- **user** — the person who gave you the task.
- **bug fix** — a change that restores expected behavior.
- **feature** — any change beyond a bug fix, including new mechanics, balance changes, and reworks of existing systems.
- **approval** — explicit permission from a senior BandaStation developer to implement a proposal.

## Discuss features before implementation

Features must be discussed in the [BandaStation proposals channel on Discord](https://discord.com/channels/1097181193939730453/1181261198096875670) and approved before implementation (see [CONTRIBUTING.md](.github/CONTRIBUTING.md)).

When the user asks to implement a feature, check whether it has approval. If not, warn the user that maintainers may close the PR without it. While approval is pending, you can still help refine the design and draft the proposal.

In the PR description, link to the Discord discussion where approval was given.

## Extending upstream with minimal changes

Keep edits to upstream files minimal by using the modular system — this lowers upstream merge costs.

If you confirm that a bug originates upstream, stop working on a local fix and tell the user it should be fixed upstream.

Implement new BandaStation features in a modpack under `modular_bandastation/`. Keep the feature's assets, objects, systems, state, and upstream overrides inside that modpack, choosing the smallest extension that preserves the upstream contract:

- **Configure an object:** set subtype fields or adjust the object's state after initialization.
- **React to an existing signal or hook:** reuse it after verifying when it fires and what the handler is allowed to do.
- **Check a condition before an upstream action:** check it in a modular override before calling the parent.
- **Extend a return value:** capture the parent result with `. = ..()` and modify it according to its contract.
- **Act at a specific point inside an upstream proc:** add a narrow hook in upstream and keep the implementation and state in the modpack.

Make sure every new `.dm` file is reachable through the `#include` chain from its modpack through `modular_bandastation/modular_bandastation.dme` to `tgstation.dme`, otherwise it will not compile. Use [`example`](modular_bandastation/example) as a template and [`job_restrictions`](modular_bandastation/job_restrictions) as a compiled reference for the include chain and parent lifecycle calls.

### Modular overrides and extensions

- **Parent calls and return values:** Use `. = ..()` when you need to preserve and extend the parent's result, and `return ..()` when the parent call finishes the override. Check the actual return contract instead of relying on truthiness (for example, `JOB_AVAILABLE` is `0`, so `if(!.)` matches success). Call `..()` where the parent's contract requires it and follow the normal inheritance chain.
- **Side effects:** Check permissions and eligibility before calling a parent that creates a body, grants items, or saves data — changing the return value afterward does not undo those effects. If rollback is needed, run it while the required objects still exist.
- **Shared lists and yields:** Copy a shared list before modifying it when the contract requires an independent list (`Copy()` is shallow). Do not temporarily replace global job datums or active preferences across a call that can yield. After any yield, recheck the client, ownership, and required state.
- **TGUI extensions:** Inspect the DM `ui_data`/`ui_act` contract and the existing component first. Add local changes at the narrowest existing composition point, reusing existing components, styles, interface, dispatcher, and render path.

### Narrow upstream hooks

Add a direct hook in upstream code only when an override or signal lacks essential local data or runs at the wrong point. For each upstream hunk, document its purpose, the owning modpack, and why existing extension points are insufficient. Place validation before the side effect it can block, and account for side effects that have already happened.

```dm
	native_validate()
	// BANDASTATION EDIT START - Feature admission
	if(!module_can_continue())
		return FALSE
	// BANDASTATION EDIT END - Feature admission
	native_commit()
```

Here, `module_can_continue()` is defined in the modpack.

**Upstream edit markers** (for upstream files only; use one form per change):
- Single line: `// BANDASTATION EDIT - <reason>`
- Block: matching `// BANDASTATION EDIT START - <reason>` and `// BANDASTATION EDIT END - <reason>`
- Use `ADDITION` or `REMOVAL` instead of `EDIT` where appropriate.

**Rules for upstream edits:**
- Preserve the upstream algorithm and extend only the relevant step. Do not copy the whole algorithm into a modpack, disable the original with an unconditional return or constant predicate, bypass a required parent by calling a more distant ancestor, or restructure upstream just to save hooks or shrink the diff cosmetically.
- If correctness requires replacing or removing upstream behavior outside your requested scope, show the conflict and propose the smallest exception. When replacement is in scope, remove the superseded path.

## Repository facts

- `code/` — upstream-derived DM code.
- `modular_bandastation/` — fork modpacks.
- `tgui/` — frontend.
- `SQL/` — database schema and changelog.
- `_maps/` — maps.
- `config/` — server configuration managed by deployments.
- `tools/` — build tools, CI scripts, and linters.
- `icons/`, `sound/`, `strings/`, `interface/` — game assets.

**Sources of truth, in order:**
1. The checked-out code.
2. `.github/guides/*` (`STANDARDS.md`, `STYLE.md`, `AUTODOC.md`, `HARDDELETES.md`, `CI.md`, `ATOMIZATION.md`, etc.).
3. `.github/CONTRIBUTING.md`.
4. `tgui/README.md` and `tgui/docs/`.
5. `code/modules/unit_tests/README.md`.
6. Lint config (`SpacemanDMM.toml`, `__odlint.dm`).

General tg/DM knowledge comes after these. Legacy code shows what exists, not what is acceptable for new code. If this file disagrees with the guides or the code, the guides and the code win — report the discrepancy.

**Fork conventions:**
- When drafting a PR for code written or modified with an agent, list each model and its harness in the PR description, as required by [CONTRIBUTING.md](.github/CONTRIBUTING.md).
- Credit new sounds, `.dmi` files, and other images in the relevant commit message, the PR description, or both. Name the author (or the generating model for generated assets); for reused assets, link the source and verify that reuse is permitted. Do not create standalone attribution files.

## Game translation

Translation is encouraged, though optional. When translating:

- **Object names:** Keep DM `name` values in English. Add Russian translations as individual `.toml` fragments (one per English name) in [`modular_bandastation/translations/public/ru_names/`](modular_bandastation/translations/public/ru_names/). Fill in `nominative` and add other Russian grammatical cases as needed (omitted cases fall back to `nominative`). Never edit `ru_names.toml` directly — it is generated from these fragments.
- **Item descriptions:** Translate existing descriptions directly in the DM `desc` field. Do not invent original descriptions yourself — only translate existing or user-provided text, and ask the user when an item needs a new description.
- **Messages and logs:** Translate player-facing chat messages; keep logs in English.

See [CONTRIBUTING.md](.github/CONTRIBUTING.md#добавление-переводов) for the fragment format and [`tools/translations/`](tools/translations/) for translation tools.

## Boundaries

- Before reviewing a PR, read [CODE_REVIEW.md](.github/guides/CODE_REVIEW.md). Apply its relevant checks during implementation as well.
- Edit only the working tree during implementation. Commit, push, open a PR, or deploy only on explicit request. Never overwrite the user's uncommitted edits.
- When creating a commit that includes your work, add a `Co-authored-by` trailer after a blank line at the end of the commit message, using your model name and the provider's co-author email (for example, `Co-authored-by: gpt-6.1-sol <codex@openai.com>`).
- Never edit generated files by hand (such as `ru_names.toml` or built TGUI bundles).

### Plans and work artifacts

- Keep implementation plans, research notes, temporary checklists, and agent scratch files outside the Git worktree. Share feature proposals and design decisions in the Discord discussion or the tracking issue.
- Attach verification evidence (screenshots, recordings, relevant log excerpts) directly to the PR. Keep game assets and test fixtures alongside the code that uses them.

## Evidence-based PRs

When preparing a PR, fill its Testing section with a Markdown task list: use `- [x]` for checks that ran and passed, and `- [ ]` for checks that remain open. For each completed check, state the scenario, observed result, and supporting evidence. Explain any open checks and omit checks that do not apply.

- **Unit tests:** For regression or behavior-change tests, run the same test against the commit immediately before the PR and against the final PR commit to show it fails before the change and passes after it; record both commit SHAs, the test names, and the results. For tests covering new entities or pure coverage additions where a pre-change failure does not apply, record the commit SHA, test names, and results.
- **Gameplay:** Add a task for each new item or entity and each changed behavior. Record what was verified in game (or which unit test covered it) and the observed result.
- **TGUI:** Embed screenshots of the same scenario before and after the change in a PR table with `Scenario`, `Before`, and `After` columns. For a new interface, include the `After` screenshot and leave the `Before` cell empty.
