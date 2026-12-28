# Firefox Prototype Plugins

Claude Code plugins that take a Firefox idea to a demoable, QA'd prototype. Start with `/prototype`.

It asks where the idea goes and how to build it:

| | Local Firefox build | Extension |
|---|---|---|
| **Smart Window** | Yes | No |
| **Classic window** | Yes: New Tab, sidebar, tabs, toolbar, menus | Yes: its own New Tab page, sidebar, toolbar button, menu items |

## What's included

| Plugin | Skill | Role |
| ------ | ----- | ---- |
| `prototype` | `/prototype` | Coordinator: intake, worktree + background build, routing, budget, handover |
| `prototype-spec` | `/prototype-spec` | PM: short spec with a demo script and tagged acceptance criteria |
| `prototype-review` | `/prototype-review` | Adversarial review of spec and design (≤80 lines) |
| `prototype-design` | `/prototype-design` | UX: transcribes your Figma if you have one, otherwise a ≤120-line UI spec |
| `prototype-distill` | `/prototype-distill` | Lifts the code patterns the engineer must copy, from the worktree |
| `prototype-build` | `/prototype-build` | Engineer: builds in the worktree, smokes the first demo prompt, writes the handover note |
| `prototype-qa` | `/prototype-qa` | QA: demo prompts first and live, then ≤5 more cases; live fix loop for build bugs |
| `brainstorm` | `/brainstorm` | Standalone ideation (the coordinator scopes inline) |
| `qa-extension` | `/qa-extension` | Standalone Firefox extension QA |

## Pipeline

```text
Intake (window, build type, scope, demo, inputs, keys, budget)
  → worktree + background build, or an extension folder
  → [risk probe, new-feature with external dependency]
  → spec → [spec review ‖ design ‖ distill] → design review
  → build (one engineer, kept alive for fixes)
  → QA: smoke → demo prompts live → ≤5 more
  → triage by class (spec/design/build/infra) with caps → handover note
```

Tweaks skip all agents: the coordinator edits, builds and smokes in the worktree itself.

What changed in v3.1, and why (learned from two v3.0 runs in Oct 2026):

- **Demo prompts are collected at intake and are the bar.** QA runs them first, live; `completed.demo` is set only when they pass. Offline criteria passing no longer counts as done.
- **Everything you'd otherwise be asked mid-run is asked up front**: keys, prompts, existing brief/Figma/branch, time budget.
- **Worktree and first build start at intake**, overlapping the ~12 min artifact build with planning.
- **Hard size limits**: spec ≤120/200 lines with ≤8/12 criteria, design ≤120, distillate ≤300, reviews ≤80, QA ≤8 cases. Agents re-read these on every turn, so length is cost.
- **Agents are reused** via `SendMessage` for fixes instead of respawned.
- **Progress line after every phase** (minutes, tokens, budget) and a hard stop at the budget.
- **Provided Figma is transcribed, not redesigned**; Figma generation is opt-in.
- **Distill and build read the worktree**, not the main checkout (branch bases differ).
- **Handover note** (`PROTOTYPE.md`) in the worktree: what it does, prompts to try, setup, limits.

v3.2 makes the plugins run on any machine: no hardcoded paths, the helper scripts ship inside the `prototype` plugin, and `/prototype setup` prepares a new machine.

v3.3 adds the classic window and extensions. It also turns Firefox Sync off in new test profiles: they stay signed in to your account, but nothing you do in a prototype reaches your real data. Prototypes made with an earlier version still sync, and warn you when they start.

v3.4 opens local builds in a normal Firefox when you start `run.command`. Before, they always opened in the mode Claude uses for testing, which websites can detect: Google blocked every search. Claude now starts its own copy with `run.command --test`. Extensions still open in test mode, because that is how they get loaded. Prototypes made with an earlier version keep opening in test mode.

## Installation

Two commands, then restart Claude Code:

```bash
claude plugin marketplace add joliehuangdev/firefox-prototype-plugins
for p in prototype prototype-spec prototype-review prototype-design prototype-distill prototype-build prototype-qa; do claude plugin install $p@firefox-prototype-plugins; done
```

## Setup (once per machine)

In Claude Code:

```text
/prototype setup
```

It works in `~/FirefoxPrototype` unless you name another folder, and:

- creates `worktrees/`, `_prototype/` and `bin/` (the helper scripts, copied from the plugin),
- clones Firefox into `firefox/` if you say yes (several GB) and adds the `ai` remote ([Firefox-AI/firefox-prototypes](https://github.com/Firefox-AI/firefox-prototypes)), whose `ai/main` is the default base for new prototypes,
- writes `~/.firefox-prototype-mozconfig` for artifact builds,
- checks the Mozilla build toolchain, the Marionette Python client and, optionally, the Figma MCP,
- lists what it couldn't do, in order.

Two steps are always yours: `./mach bootstrap` in your own terminal (it asks questions), and signing in to the golden test profile with your own Firefox Account. `seed-golden.sh` starts that profile empty; it never copies an existing one.

**First build:** the first artifact build takes about 12 minutes (it downloads compiled C++ and Rust from Mozilla CI instead of compiling them). Every prototype gets its own worktree and build; `/prototype` starts that build in the background at intake so it overlaps with the spec.

## Usage

```text
/prototype <idea, or a brief/Figma/branch to start from>
/prototype resume
/prototype setup
```

Standalone: `/prototype-spec`, `/prototype-review`, `/prototype-design`, `/prototype-distill`, `/prototype-build`, `/prototype-qa` each take an `artifact_dir` or a description.

## What it needs

- macOS with the Xcode Command Line Tools (git, python3).
- Disk: about 10 GB for the Firefox checkout, plus about 5 GB per prototype worktree (source, build output and its test profile).
- A Firefox Account for the golden profile.
- For extension prototypes: Firefox Nightly, Developer Edition or Firefox in `/Applications`.
- Figma MCP only if you want designs read from or written to Figma.

## Developing these plugins

Edit under the marketplace directory, bump `plugin.json` `version`, commit and push, then `claude plugin update <plugin>@<marketplace>` and restart the session. The plugin cache is keyed by version; unbumped edits are not picked up.

## License

MIT
