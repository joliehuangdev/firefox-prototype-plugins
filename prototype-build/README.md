# prototype-build

Part of the `/prototype` family. Install all seven plugins with the two commands in the [main README](../README.md#installation), then run `/prototype setup`.

Engineer agent. Works in the worktree the coordinator created (first command: `git branch --show-current`), or in the extension's folder.

1. Ten-line plan from spec, design, distillate and the demo.
2. Build following the distillate's manifest; report `distillate-gaps.md` instead of re-exploring.
3. `./mach build faster` (full build only when `moz.build`/`jar.mn` or new files are involved). Extensions have nothing to compile.
4. Write and load `demo-data.json` if the demo needs history, searches, bookmarks or tabs.
5. **Smoke the first demo prompt or step itself**, in test mode (`run.command --test`; an extension is always in test mode), and screenshot before handing to QA.
6. Write `launch.sh` and a ≤60-line `PROTOTYPE.md`: what it does, what to try, setup, limits, where the code is. `run.command` is already there and stays as it is.

Kept alive by the coordinator; fixes arrive as messages. Live-fix mode (from QA) is one edit, one rebuild, `BUILT` or `BUILD_FAILED`.
