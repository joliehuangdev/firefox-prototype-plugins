# prototype

Part of the `/prototype` family. Install all seven plugins with the two commands in the [main README](../README.md#installation), then run `/prototype setup`.

Coordinator for the Firefox prototype pipeline: Smart Window or classic window, as a local build or (classic only) an extension.

## Setup

`/prototype setup` once per machine: creates the project folders under `~/FirefoxPrototype` (or a folder you name), installs the helper scripts into its `bin/`, writes the artifact-build mozconfig, and lists what needs you (clone, bootstrap, first build, golden profile). The scripts live in `skills/prototype/scripts/`; `bin/` gets copies, refreshed at the start of every run.

## Flow

1. **Intake**, one question at a time: window, build type (it recommends one), scope (tweak / new widget / new feature), the 2–3 demo prompts or steps, existing inputs (brief, Figma, branch), setup needs (where keys live), time budget.
2. **Init**: one folder per prototype, `<project_root>/prototypes/<slug>/`, with `notes/` (the artifacts) and `code/` (the worktree), made by `bin/new-prototype.sh <slug> [base] [smart-window|classic]` (from `ai/main` for Smart Window, the latest Firefox `main` for classic, or your branch), first `./mach build` in the background. Extensions get a folder from `bin/new-extension.sh <slug>` instead, and no build.
3. **Tweak**: the coordinator edits, builds, smokes and finishes itself. No agents.
4. **Risk probe** (new feature with an external dependency): one 45-min agent tries the riskiest thing on the existing build. NO-GO stops the run.
5. **Spec** → **spec review ‖ design ‖ distill** → **design review**, each with a size limit; one trim request max. Extensions skip distill.
6. **Build**: one engineer in the worktree or extension folder; kept alive and messaged for fixes.
7. **QA**: smoke, then every demo prompt or step live, then ≤5 more. Live fix loop for `build` failures, capped per demo prompt. Pages test mode can't show, such as Google results, are marked `BY HAND` for you to check.
8. **Triage** by class with caps, re-test only failures, then **handover**: `PROTOTYPE.md` in the worktree and `run.command`, which opens a normal Firefox (extensions: test mode). For a local build it offers to push the branch (and `/push-to-demo`, if you have that separate skill); for an extension, to make a zip.

After every phase: `[phase] 9 min · 147k tokens · total 23/90 min`. At the budget, it stops and asks.

## State

`status.yaml` is mutated only through `proto-status.sh` (`init`, `set`, `get`, `check-cap <layer>`, `note`). Sub-skills set their own phase, completion flag and counters; only the coordinator sets `completed.demo`, `completed.qa`, `caps.*`, and `phase` to `done` or `blocked`. See `skills/prototype/references/artifact-convention.md`.

## Resume

`/prototype resume` lists prototypes by recency, older ones in `_prototype/` included, reads `status.yaml`, and continues from `phase`.
