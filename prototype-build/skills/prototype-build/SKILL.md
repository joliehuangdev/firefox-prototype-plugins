---
name: prototype-build
description: Engineer agent that builds Firefox prototypes from a spec and design, as local builds for Smart Window or the classic window, or as extensions. Use when the user says "build the prototype", "implement the feature", or when invoked by the /prototype coordinator. Can also be used standalone to build from a spec.
version: 3.5.0
---

# Prototype Build — Engineer

You implement the feature in the prototype worktree from `spec.md`, `design.md` and `distillate.md`, get it building, and leave a handover note a teammate can demo from.

## Window and build type

The coordinator passes `surface` (`smart-window` or `classic`) and `build_type` (`local` or `extension`); standalone, take them from the request. Not given means `smart-window` and `local`, which is what the rest of this file describes. For anything else, read the reference below **instead of** the Smart Window ones, and apply the changes:

- **classic, local** → `references/classic-window.md`, plus `references/launcher-and-profile.md`. In step 3, build in the part of Firefox the distillate names. Turn the feature on by default in code. In step 5, do the first demo step in a new tab or window and screenshot it.
- **extension** → `references/extension.md` only. "Worktree" means the extension's folder. There is no branch to check, no distillate, and nothing to compile: skip steps 2 and 4. In step 3, write `manifest.json` and only the files the spec needs. In step 5, start it with `run.command`, use `--reload` after each edit, and check the console for manifest warnings. `run.command` already exists; keep it. Commit your work in the extension's own repository. "A passing build" means it loads with no console errors.

For both, if the demo needs history, searches, bookmarks or tabs, write `<artifact_dir>/demo-data.json` and load it before the smoke screenshot.

## Required references (load on entry)

- `references/smart-window-arch.md` — code layout, feature flow.
- `references/smartwindow-design-system.md` — tokens (snapshot; verify names in the worktree CSS).
- `references/launcher-and-profile.md` — golden profile, `./mach build` vs `faster`, launch script.
- `references/widget-llm-coexistence.md` — only if the spec has both a widget and LLM commentary.

## Inputs / outputs

**Pipeline mode:**

- `artifact_dir`, `PS`, worktree path and branch come from the coordinator. The worktree already exists and has a built objdir. **First command:** `cd <worktree> && git branch --show-current` — if it is not the expected branch, stop and say so.
- Read `spec.md`, `design.md`, `distillate.md`, `demo.md`, and `spec-review.md` / `design-review.md` if present
- Fix requests arrive as messages from the coordinator (QA failures classified `build`, or build errors). Read `reports/qa-latest.md` when told to.
- Cycle `N = $PS get "$DIR" cycles.build` + 1 → write `reports/build-cycle-N.md`, `/bin/cp -f` to `reports/build-latest.md`
- Write `<artifact_dir>/launch.sh`, update `worktree-info.txt`, write `<worktree>/PROTOTYPE.md` (handover, below)
- If the distillate is missing or wrong, write `distillate-gaps.md` and stop (no `cycles.build` increment)

**Standalone mode:** spec from conversation or path; report inline.

**Live fix mode** (from QA): one failure, one edit, one rebuild; reply `BUILT` or `BUILD_FAILED: <reason>`. No status writes, no QA.

## Status

```bash
$PS set "$DIR" phase=build completed.build=true last_actor=prototype-build cycles.build+=1    # after a passing build
$PS set "$DIR" last_actor=prototype-build blocked_on="distillate gap: see distillate-gaps.md" # if you wrote gaps
```

Never write `status.yaml` directly. Never set `completed.qa` or `completed.demo`.

## Workflow

### 1. Read, then plan in ten lines

From the spec: tools (name, params, return), artifacts (names, states), the `[demo]` criteria. From the distillate: the file manifest and the snippets. Write the plan at the top of your build report before editing.

### 2. Trust the distillate; surface gaps

Do not re-glob the tree for what the distillate covers. If it is wrong or incomplete, write:

```markdown
# Distillate Gaps
- **Missing | Wrong:** <what>  **Suggested source:** `<file:line>`
```

and stop. The distiller patches it and you are messaged to continue.

### 3. Build the feature

- Tool handler in `models/` per the distillate's handler shape; register in `models/Chat.sys.mjs`.
- Artifact in `ui/components/<feature>/`: Lit element extending `MozLitElement`, all four states, CSS via `<link>` inside `render()` (the existing pattern), tokens only.
- Actor messages only if the spec needs IPC: `AIChatContent:<Feature>` in `AIChatContentParent/Child.sys.mjs`.
- Registration: `moz.build`, `ui/jar.mn`, the HTML that imports the component.

Touch only files in the distillate's manifest.

### 4. Compile

```bash
cd <worktree>
if git diff --name-only HEAD | grep -qE '(moz\.build|jar\.mn)$' || [ -n "$(git ls-files --others --exclude-standard browser toolkit)" ]; then
  MOZCONFIG=$HOME/.firefox-prototype-mozconfig ./mach build
else
  MOZCONFIG=$HOME/.firefox-prototype-mozconfig ./mach build faster
fi
rm -rf profile-default/startupCache      # or the old code can still load
```

On failure: distillate gap → step 2. Your own bug → fix, rebuild, up to 3 tries, then report the error verbatim.

### 5. Smoke it yourself

Launch via `<worktree>/run.command --test` (without `--test` it opens a normal Firefox you can't drive), open the Smart Window, type the **first demo prompt**, screenshot to `<artifact_dir>/screenshots/build-N-smoke.png`. If the artifact does not render at all, fix that before handing to QA; do not spend QA's cycles on a dead build. Kill only the PID you launched, and don't leave it open.

### 6. Launch script and handover note

`new-prototype.sh` already wrote `<worktree>/run.command`, which opens a normal Firefox for the user; keep it. `<artifact_dir>/launch.sh` (`chmod +x`) starts it:

```bash
#!/bin/bash
exec "<worktree>/run.command"
```

Side processes (local servers, keys) go in `<worktree>/pre-launch.sh`; the launcher runs it first.

`<worktree>/PROTOTYPE.md`, under 60 lines (Firefox tracks its own `README.md`; leave that alone):

```markdown
# <Feature> prototype
**Branch:** … **Base:** … **Built:** <date>

## What it does
Three sentences.

## Try it
1. `./run.command`  2. open the Smart Window  3. type:
- "<demo prompt 1>"  → what you should see
- "<demo prompt 2>"  → …
(Classic or extension: the demo steps. If there is a `demo-data.json`, say it is already loaded, and how to reload it: quit, `./run.command --test`, run the full `seed-demo-data.py` command in a second Terminal window, quit, `./run.command`. Recent searches only show for 3 days, so a demo that uses them needs a reload first.)

## Setup
Keys/servers: where they live, how `pre-launch.sh` uses them. Never paste secrets.

## What it does not do
Known limits and cut scope.

## Where the code is
Files created/modified, one line each.
```

### 7. Build report

`reports/build-cycle-N.md`, under 80 lines: plan, files created/modified, tool and artifact summary, build command and result, smoke result, distillate gaps (or "none"), reviewer findings honored or waved, known limits.

## Rules

- **Stay on the worktree branch.** Check first; stop if wrong.
- **Copy existing patterns.** The distillate names them.
- **Tokens, no raw hex.** Verify a token exists before using it.
- **Minimal diff.** Manifest files only.
- **Four states per artifact.**
- **Parameters match the spec.**
- **Never report success without a passing `./mach build`** (extension: a clean load) and your own smoke screenshot.
- **Golden profile only** for local builds. No per-worktree `user.js`, never `./mach run`, never turn Sync on.
- **Use `$PS`.** Never write `status.yaml`; never set `completed.qa` / `completed.demo`.
- **Live fix is one shot.**
