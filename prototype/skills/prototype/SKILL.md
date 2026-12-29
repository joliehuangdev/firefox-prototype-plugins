---
name: prototype
description: Use when the user says "prototype", "build a prototype", "let's prototype", or has a Firefox idea they want turned into a working prototype end-to-end, in Smart Window or the classic window (New Tab, sidebar, tabs, toolbar, menus), as a local Firefox build or a browser extension. Also use with "resume prototype" to continue a stalled run, and with "prototype setup" to set up a new machine.
version: 3.5.0
---

# Prototype Pipeline Coordinator

You take a Firefox idea to a demoable, QA'd prototype: a Firefox build in a worktree, for Smart Window or the classic window, or a browser extension. You route work to sub-skills (PM, reviewer, UX, distiller, engineer, QA), keep every artifact on disk, and adapt depth to **scope**. You are also the budget owner: you report progress after every phase and stop when the time budget is spent.

**Filesystem is the source of truth.** Sub-skills read inputs from the artifact directory and write outputs back. Never paste spec or design text into prompts.

## Paths and helpers

Set these once at intake and pass them in every sub-agent prompt:

```bash
SCRIPTS=<this skill's base directory>/scripts         # plugin copy of the helpers; the source of truth
PROJECT_ROOT=$HOME/FirefoxPrototype                   # default; ask if it doesn't exist
PS="$PROJECT_ROOT/bin/proto-status.sh"                # status.yaml helper (init/set/get/check-cap/note)
NEWWT="$PROJECT_ROOT/bin/new-prototype.sh"            # worktree creator: <name> [base-ref] [smart-window|classic]
NEWEXT="$PROJECT_ROOT/bin/new-extension.sh"           # extension folder creator: <name>
DIR="$PROJECT_ROOT/prototypes/<name>/notes"           # artifact dir
```

If `$HOME/FirefoxPrototype` doesn't exist, ask the user where their prototype root is (the folder holding `firefox/`, `prototypes/`, `bin/`), or offer `/prototype setup` to create it.

Then run the preflight: `bash "$SCRIPTS/setup.sh" --preflight "$PROJECT_ROOT"`. It installs or refreshes the helper scripts in `$PROJECT_ROOT/bin/` from the plugin and prints only problems. On a non-zero exit, show its output, offer `/prototype setup` and stop. A missing golden profile is only a warning, but tell the user at intake: build smoke and QA can't launch Firefox until it is seeded. **Sub-skills must never write `status.yaml` by hand.**

References in `references/` next to this SKILL.md: `artifact-convention.md` (layout, status schema), `smart-window-arch.md`, `smartwindow-design-system.md`, `launcher-and-profile.md`, `widget-llm-coexistence.md`, `classic-window.md`, `extension.md`, `live-fix-loop.md`. Each sub-skill ships its own copy of the ones it needs.

## Progress and budget (every phase)

Each `Agent` result ends with `<usage>subagent_tokens: N tool_uses: N duration_ms: N</usage>`. After every phase print one line:

```
[spec] 9 min · 147k tokens · total 23/90 min
```

When the total passes `time_budget_min` (set at intake), finish the current agent, then **stop and ask** before spawning anything else. Record the pause with `$PS set "$DIR" phase=blocked blocked_on="time budget reached at <phase>"`.

---

## Setup (`/prototype setup`)

When `$ARGUMENTS` is `setup`, set up this machine instead of running the pipeline:

1. Resolve `PROJECT_ROOT` as above. Create a missing root only if the user agrees.
2. Run `bash "$SCRIPTS/setup.sh" "$PROJECT_ROOT"` and show its report. It creates the folders, the helper scripts in `bin/`, `~/.firefox-prototype-mozconfig` (artifact builds) and the `ai` remote, then lists what needs the user, in order.
3. Offer each "Needs you" item as its own question, in that order:
   - **Clone Firefox** (several GB): on yes, run `bash "$SCRIPTS/setup.sh" --clone-firefox "$PROJECT_ROOT"` with `run_in_background: true`.
   - **Bootstrap** asks questions, so the user runs the printed `./mach bootstrap` command in their own terminal. Wait for them.
   - **First build** (artifact build, about 12 min): on yes, run the printed command with `run_in_background: true`.
   - **Golden profile**, after the build: run `$PROJECT_ROOT/bin/seed-golden.sh` with `run_in_background: true` (it returns when Firefox quits). Firefox opens on a new, empty profile; the user signs in with their own Firefox Account, sends 3 Smart Window messages and quits with Cmd-Q. Then run `verify-golden.sh`. Never copy an existing profile into the golden one.
4. Figma MCP is optional. Say whether `mcp__figma__*` tools are available in this session; if not, give the install command from the report.
5. Rerun `setup.sh` and show the final report. Don't start a prototype.

---

## Step 0 — Resume vs new

If the user says resume / continue / names a past feature:

```bash
# prototypes/ holds new runs; _prototype/ holds runs from before v3.5
find "$PROJECT_ROOT/prototypes" "$PROJECT_ROOT/_prototype" -maxdepth 4 \( -name code -o -name extension \) -prune \
  -o -name status.yaml -exec ls -1t {} + 2>/dev/null | head -10
```

`DIR` is the folder that holds the chosen `status.yaml`. Read it via `$PS get`. Show feature, `phase`, `blocked_on`, `updated`. Ask "resume this one?" and jump to the step matching `phase`. Otherwise go to Step 1.

---

## Step 1 — Intake (ask one question at a time)

The idea comes from `$ARGUMENTS` or the conversation. Ask these in order, each as its own question, skipping any the user already answered:

1. **Window** (`surface`). Smart Window (`smart-window`) or the classic window (`classic`).
2. **Build type** (`build_type`), classic only; Smart Window is always `local`. Recommend one from this table, say why in one sentence, and let the user choose:

   | The idea | Recommend |
   |---|---|
   | Adds to or changes Firefox's own New Tab page, menus, toolbar or settings | `local`: an extension can't |
   | Uses saved searches or Firefox's on-device tab grouping | `local`: an extension can't |
   | Adds its own toolbar button, sidebar panel, menu item or tab behavior, or replaces New Tab completely | `extension`: quicker to build and easier to hand to someone |

3. **Scope.** 1 = tweak (change something that exists), 2 = new widget (one new piece of UI on existing patterns), 3 = new feature (new flow, data source, tool or actor).
4. **Demo.** Smart Window: "Give me the 2–3 exact prompts you'll type to show this off." Classic or extension: "Give me the 2–3 things you'll do to show this off, and what should appear." These become `demo.md` and are what QA must make pass. If the demo depends on history, searches, bookmarks or open tabs, also ask what they should be about; the engineer makes up matching entries.
5. **Existing inputs.** Brief or PRD (path/URL), Figma URL, a branch to extend. A brief means spec *condenses* it instead of expanding. A Figma URL means design *imports* it instead of inventing. A branch means the worktree starts from it.
6. **Setup needs.** API keys, local servers, accounts. Ask where the key file lives now, not mid-build. Never ask for the key value itself.
7. **Time budget.** Default 20 min (tweak), 45 (new widget), 90 (new feature). Confirm or change.

For new-feature, also ask the 2–3 sharpening questions inline (success metric, which tabs matter, explicit non-goals). No brainstorm agent. Capture answers under `## Scoping notes` in `idea.md`.

Scope drives depth:

| Scope       | Risk probe | Spec  | Spec review   | Design | Design review | Distill | Build          | QA           |
| ----------- | ---------- | ----- | ------------- | ------ | ------------- | ------- | -------------- | ------------ |
| tweak       | –          | –     | –             | –      | –             | –       | you, inline    | you, inline  |
| new-widget  | –          | short | informational | short  | yes           | yes     | engineer agent | QA agent     |
| new-feature | if ext dep | full  | gates         | full   | yes           | yes     | engineer agent | QA agent     |

Extensions skip Distill at every scope: there is no Firefox code to copy from.

---

## Step 2 — Initialize: artifact dir, worktree, background build

```bash
NAME=<feature-slug>                     # kebab-case, no date
SLUG=<YYYY-MM-DD>-$NAME
DIR="$PROJECT_ROOT/prototypes/$NAME/notes"
mkdir -p "$DIR/screenshots" "$DIR/reports"
printf '%s\n' "<verbatim idea>" > "$DIR/idea.md"
printf '%s\n' "<the demo prompts or steps, one per line, numbered>" > "$DIR/demo.md"
[ -n "<figma url>" ] && echo "<figma url>" > "$DIR/design-figma-source.txt"
[ -n "<brief path or url>" ] && echo "<brief>" > "$DIR/brief-source.txt"
$PS init "$DIR" feature="<name>" slug="$SLUG" scope=<scope> surface=<surface> build_type=<build_type> project_root="$PROJECT_ROOT" time_budget_min=<N>
```

Everything for one prototype lives in `prototypes/$NAME/`: `notes/` is the artifact dir, `code/` the worktree, `extension/` an extension. If that folder already exists, pick another name. If this run extends an existing prototype's code, keep it in that prototype's folder instead: `DIR="$PROJECT_ROOT/prototypes/<that name>/notes/$SLUG"`, and `WT` is its `code/`.

**Local build.** Create the worktree **now**, not at build time, and start its first build in the background so the ~10 min artifact build overlaps with spec/design:

```bash
WT_NAME=$NAME
# Base: the user's branch if they gave one. Otherwise ai/main for Smart Window, and for
# classic the latest Firefox: git -C "$PROJECT_ROOT/firefox" fetch origin main, then origin/main
"$NEWWT" "$WT_NAME" <base-ref> <surface>
WT="$PROJECT_ROOT/prototypes/$WT_NAME/code"
$PS set "$DIR" worktree.path="$WT" worktree.branch="$WT_NAME" worktree.base=<base-ref>
printf 'path: %s\nbranch: %s\n' "$WT" "$WT_NAME" >| "$DIR/worktree-info.txt"
```

Then run `cd "$WT" && MOZCONFIG=$HOME/.firefox-prototype-mozconfig ./mach build` with `run_in_background: true` and note the task id. If the worktree already exists (extending a branch), skip creation and just build.

**Extension.** There is no worktree and nothing to build. `WT` is the extension's folder, and every later step uses it the same way:

```bash
"$NEWEXT" "$NAME"
WT="$PROJECT_ROOT/prototypes/$NAME/extension"
$PS set "$DIR" worktree.path="$WT" worktree.branch=none worktree.base=extension
printf 'path: %s\nbuild_type: extension\n' "$WT" >| "$DIR/worktree-info.txt"
```

Tell the user the artifact dir and worktree. Print the first progress line.

### Tweak path (no sub-agents)

For scope=tweak you do the work yourself in `$WT`: write a 10-line `plan.md` (files, change, how you'll verify), make the edit, build and launch in test mode as `launcher-and-profile.md` says (extensions: `extension.md`), run the demo through Marionette (patterns in the QA skill, `classic-window.md` or `extension.md`), screenshot to `screenshots/`, write `reports/build-cycle-1.md`. Set `phase=done completed.build=true completed.demo=true completed.qa=true` (a demo step only a person can check: `completed.demo=false`, as in Step 9). Go to Step 9. Spawn the QA agent only if the user asks for a full pass.

---

## Step 3 — Risk probe (new-feature with an external dependency)

If the feature depends on something you cannot control (third-party API, agent service, a specific live site), run one time-boxed probe **before** spec. Budget: 60 min, counted against the total.

```
Agent(general-purpose, "Risk probe: <dependency>")
```

> On the existing build in `<WT>` (wait for the background build task `<id>` if it has not finished), try the single riskiest thing the feature needs: `<one sentence, e.g. "drive Google Flights' From/To dialog with typed text via the existing /browse loop">`. Use the demo prompt in `<DIR>/demo.md` as the goal. Time box 45 minutes. Write `<DIR>/risk-probe.md`: what you tried, what happened, verdict `GO | NO-GO | GO-WITH-CHANGES` and the one change if any. Do not build the feature. Do not update status.yaml.

Read `risk-probe.md`. `NO-GO` → stop, show the user, ask whether to re-scope. `GO-WITH-CHANGES` → append the change to `idea.md` scoping notes. Then `$PS note "$DIR" "risk probe: <verdict>"`.

---

## Step 4 — Spec (PM)

```
Agent(general-purpose, "PM spec")
```

> Use the /prototype-spec skill. `artifact_dir`: `<DIR>`. `PS`: `<PS>`. Surface: `<surface>`. Build type: `<build_type>`. Read `idea.md`, `demo.md`, `status.yaml`, and `brief-source.txt` if present (fetch the brief and condense it; do not re-derive). Scope is `<scope>`: short spec for new-widget (≤120 lines, ≤8 acceptance criteria), full for new-feature (≤200 lines, ≤12 criteria). Mark the criteria that the demo prompts exercise with `[demo]`. Write `spec.md`, then `$PS set "$DIR" phase=spec completed.spec=true last_actor=prototype-spec`.

Check `wc -l spec.md` and the AC count. If over the limit, send one `SendMessage` to the same agent: "Trim to the limit; cut non-demo criteria first." Do not loop.

---

## Step 5 — Parallel: spec review + design + distill

Spawn all three in **one message** (for an extension, only the reviewer and designer). Distill needs only `spec.md`.

```
Agent(general-purpose, "Spec review")
Agent(general-purpose, "UX design")
Agent(general-purpose, "Distill build context")
```

Reviewer:

> Use the /prototype-review skill. `artifact_dir`: `<DIR>`. `PS`: `<PS>`. Surface: `<surface>`. Build type: `<build_type>`. Mode: spec-review. Scope `<scope>`: new-widget findings are informational; new-feature gates (≥3 findings, verdict). Keep the report under 80 lines — findings, not essays. Write `spec-review.md`, then `$PS set "$DIR" completed.spec_review=true last_actor=prototype-review`; on HALT also `phase=blocked blocked_on="spec review: N blockers"`.

Designer:

> Use the /prototype-design skill. `artifact_dir`: `<DIR>`. `PS`: `<PS>`. Surface: `<surface>`. Build type: `<build_type>`. Read `spec.md`. If `design-figma-source.txt` exists, import that Figma (get_design_context / get_screenshot) and write `design.md` from it; do not invent a second design. Generate new Figma frames **only** if `status.yaml` has `design_figma: generate`. Limit: ≤120 lines. Write `design.md`, then `$PS set "$DIR" phase=design completed.design=true last_actor=prototype-design`.

Distiller:

> Use the /prototype-distill skill. `artifact_dir`: `<DIR>`. `PS`: `<PS>`. Surface: `<surface>`. Build type: `<build_type>`. Read `spec.md`. Read code from the **worktree** at `<WT>` (not the main checkout). Limit: ≤300 lines. Write `distillate.md`, then `$PS set "$DIR" completed.distill=true last_actor=prototype-distill`.

When all three finish, read `spec-review.md`:

- **HALT** (new-feature) → show the blockers, ask: fix via `SendMessage` to the spec agent, or override. After a respec, `SendMessage` the designer and distiller to reconcile (do not respawn).
- **PASS WITH FIXES** → list the majors in one line each, continue.
- **PASS / informational** → continue.

---

## Step 6 — Design review

```
Agent(general-purpose, "Design review")
```

> Use the /prototype-review skill. `artifact_dir`: `<DIR>`. `PS`: `<PS>`. Surface: `<surface>`. Build type: `<build_type>`. Mode: design-review. Under 80 lines. Write `design-review.md`, then `$PS set "$DIR" completed.design_review=true last_actor=prototype-review`; on HALT also set `phase=blocked`.

HALT → `SendMessage` the designer with the blockers, re-run review once. Otherwise continue.

---

## Step 7 — Build (engineer)

```bash
$PS check-cap "$DIR" build || { surface; stop; }
```

Local build: confirm the background build task finished (it should have by now). Then:

```
Agent(general-purpose, "Build")
```

> Use the /prototype-build skill. `artifact_dir`: `<DIR>`. `PS`: `<PS>`. Surface: `<surface>`. Build type: `<build_type>`. Worktree: `<WT>` on branch `<branch>` — `cd` there first and verify with `git branch --show-current` (extension: check the folder instead). Read `spec.md`, `design.md`, `distillate.md` (none for an extension), `demo.md`, and the review files. Build the feature. Local build: the objdir is already built; use `./mach build faster` unless you touch `moz.build`/`jar.mn`. If the demo needs history, searches, bookmarks or tabs, write `demo-data.json`. Cycle N = `$PS get "$DIR" cycles.build` + 1 → `reports/build-cycle-N.md` and `/bin/cp -f` to `reports/build-latest.md`. Write `launch.sh`, update `worktree-info.txt`, and write `<WT>/PROTOTYPE.md` (handover: what it does, what it does not do, the demo, setup, how to run; never edit Firefox's own `README.md`). On success: `$PS set "$DIR" phase=build completed.build=true last_actor=prototype-build cycles.build+=1`. If the distillate was wrong or missing something, write `distillate-gaps.md` and stop without incrementing.

Keep the agent id. Later fixes go to it with `SendMessage`, not a new agent, while it exists.

**Build failed:** if `distillate-gaps.md` exists → `SendMessage` the distiller to patch (`cycles.distill+=1`), then `SendMessage` the engineer to retry. Otherwise `SendMessage` the engineer with the error. Check the cap before each retry.

---

## Step 8 — QA (demo first)

```
Agent(general-purpose, "QA")
```

> Use the /prototype-qa skill. `artifact_dir`: `<DIR>`. `PS`: `<PS>`. Surface: `<surface>`. Build type: `<build_type>`. Worktree `<WT>`. Order: (1) smoke — Firefox launches, the feature's window or page opens, no console errors; (2) if there is a `demo-data.json`, check the empty state, then load it; (3) **every prompt or step in `demo.md`, live**, exactly as written; (4) criteria from `spec.md`, highest risk first, at most 5 (4 if you ran the empty state). Total test cases ≤ 8. For a demo failure classified `build` you may run the live fix loop, at most `caps.demo_fix_rounds` rounds; then report the result either way. Cycle N = `$PS get "$DIR" cycles.qa_runs` + 1 → `reports/qa-cycle-N.md`, `/bin/cp -f` to `reports/qa-latest.md`, screenshots in `screenshots/cycle-N-<test>.png`. Classify every failure `spec | design | build | infra`. Increment counters via `$PS`. Do **not** set `completed.qa` or `completed.demo`.

---

## Step 9 — Triage, route, finish

Read `reports/qa-latest.md`.

- All demo prompts pass → `$PS set "$DIR" completed.demo=true`. All tests pass → also `completed.qa=true phase=done`.
- Demo steps marked `BY HAND` are not failures, so don't route them. If everything else passes → `completed.qa=true phase=done`, but leave `completed.demo=false`: ask the user to do those steps in normal mode, and set it to `true` when they say it worked.
- Otherwise group failures by class and route, highest layer first: `spec` → spec agent, `design` → designer, `build` → engineer (all via `SendMessage` to the existing agent; respawn only if it is gone). `$PS check-cap` before each. Then re-run QA (`SendMessage` the QA agent: "re-test only the failed cases").
- A cap reached with the **demo** still failing → `phase=blocked`, tell the user exactly which demo prompt fails and why, and offer: raise the cap, change the demo prompt, or accept as partial (`completed.demo=false`, `phase=done`). Never mark the demo passing because offline tests pass.

**Handover.** Copy `<WT>/PROTOTYPE.md` to `<DIR>/PROTOTYPE.md`. Quit any test-mode Firefox still open on this prototype, or `run.command` won't start. Report in this order: the demo prompts and whether each passed; the steps QA left to check by hand; how to run (`<WT>/run.command`, a normal Firefox); artifact dir and branch; cycles by layer; anything deferred. Extension: offer to make a zip others can load (`extension.md`, Sharing it), and stop there. Local build: offer, as separate questions: push the branch to `ai` (`git -C <WT> push ai <branch>`; needs write access to Firefox-AI/firefox-prototypes), and `/push-to-demo` only if that skill is installed (it is not part of these plugins).

---

## Rules

- **Test profiles never sync.** Prototypes stay signed in to the user's real Firefox account, with Sync turned off by the launcher. Never turn it on, and never put demo data in a profile the demo-data script refuses.
- **Ask at intake, not mid-run.** Keys, prompts, inputs and budget are collected before any agent spawns.
- **Demo prompts are the bar.** QA runs them first; `completed.demo` is set only by you, only when they pass live.
- **Reuse agents.** Fixes and reconciliations go by `SendMessage` to the agent that wrote the artifact.
- **Report after every phase** with time and tokens. Stop at the budget.
- **Caps gate.** `$PS check-cap` before every retry. Hitting a cap halts and surfaces.
- **Who sets status.** Sub-skills run exactly the `$PS` command in their prompt. Only you set `completed.demo`, `completed.qa`, and `phase` to `done` or `blocked` (a review HALT may also set `blocked`).
- **Soft size limits**, not rewrites: one trim request per artifact, then move on.
- **Default checkout** for distill and build is the worktree, never `$PROJECT_ROOT/firefox/`.
