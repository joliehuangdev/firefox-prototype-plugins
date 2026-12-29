# prototype-distill

Part of the `/prototype` family. Install all seven plugins with the two commands in the [main README](../README.md#installation), then run `/prototype setup`.

Writes `distillate.md` (≤300 lines): the exact code patterns the engineer must copy, lifted from the **worktree** recorded in `status.yaml` (not the main checkout, whose branch base may differ).

What it lifts depends on the window:

- Smart Window: tool registration and handler, artifact component, actor IPC and widget+LLM coexistence if needed, moz.build/jar.mn/HTML registration.
- Classic window: the closest existing component, how its data gets there (New Tab: one full feed → action → reducer → component example), and every place new code must be registered.
- Extensions: not used, because there is no Firefox code to copy.

Sections: files to touch, pattern snippets, critical invariants, tokens verified to exist, do-nots. Re-runs patch only the gaps the engineer reported.
