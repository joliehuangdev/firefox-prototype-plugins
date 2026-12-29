# Changelog

Versions are those of the seven `/prototype` plugins. `brainstorm` and `qa-extension` have their own.

## 3.5.0 (December 2026)

- Each prototype gets one folder, `prototypes/<name>/`, with its code in `code/` or `extension/` and its paperwork in `notes/`. Before, they were split between `worktrees/`, `extensions/` and `_prototype/`.
- Prototypes made with an earlier version stay where they are and still open and resume.
- `brainstorm` and `qa-extension` 1.1.1 use the new folders too.

## brainstorm 1.1.0, qa-extension 1.1.0 (December 2026)

- `/brainstorm` covers the classic window and extensions. Before, it threw out any idea that wasn't for Smart Window.
- `/qa-extension` no longer gives Chrome-only advice: Firefox uses `background.scripts`, and Playwright can't load an extension into Firefox.

## 3.4.0 (December 2026)

- Local builds open in a normal Firefox when you start `run.command`. Before, they always opened in the mode Claude uses for testing, which websites can detect: Google blocked every search.
- Claude starts its own copy with `run.command --test`.
- Extensions still open in test mode, because that is how they get loaded.
- Prototypes made with an earlier version keep opening in test mode.

## 3.3.0 (December 2026)

- Adds the classic window (New Tab, sidebar, tabs, toolbar, menus) and extensions.
- Adds made-up demo data: history, searches, bookmarks and open tabs.
- Turns Firefox Sync off in new test profiles: they stay signed in to your account, but nothing you do in a prototype reaches your real data. Prototypes made with an earlier version still sync, and warn you when they start.

## 3.2.0 (October 2026)

- Runs on any machine: no hardcoded paths, and the helper scripts ship inside the `prototype` plugin.
- `/prototype setup` prepares a new machine.

## 3.1.0 (October 2026)

Learned from two v3.0 runs:

- Demo prompts are collected at intake and are the bar. Passing offline criteria no longer counts as done.
- Keys, prompts, existing inputs and the time budget are asked for up front.
- The worktree and first build start at intake, so they overlap with planning.
- Hard size limits: spec ≤120/200 lines with ≤8/12 criteria, design ≤120, distillate ≤300, reviews ≤80, QA ≤8 cases.
- Agents are reused for fixes instead of respawned.
- A progress line after every phase, and a hard stop at the time budget.
- A Figma you provide is transcribed, not redesigned. Generating Figma is opt-in.
- Distill and build read the worktree, not the main checkout, because branch bases differ.
- A handover note in the worktree: what it does, what to try, setup, limits.
