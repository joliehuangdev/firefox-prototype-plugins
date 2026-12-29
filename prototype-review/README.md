# prototype-review

Part of the `/prototype` family. Install all seven plugins with the two commands in the [main README](../README.md#installation), then run `/prototype setup`.

Adversarial reviewer for `spec.md` and `design.md`. Reads only the artifact files, never the conversation.

- Spec review: testability, scope leaks, hidden assumptions. Smart Window adds tool completeness, artifact/tool alignment and integration realism. Classic window and extensions add data completeness, whether every UI part has its data, and whether it can be built that way: an extension that needs to change Firefox itself is a blocker.
- Design review adds: fit at the window's widths, state completeness, token discipline, pattern reuse, interaction specificity, accessibility floor.
- Scope-aware: informational for new widgets, gating (≥3 findings, HALT / PASS WITH FIXES / PASS) for new features.
- ≤80 lines. Findings with quote, problem and fix; no essays.
