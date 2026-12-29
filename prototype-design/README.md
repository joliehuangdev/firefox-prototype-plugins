# prototype-design

Part of the `/prototype` family. Install all seven plugins with the two commands in the [main README](../README.md#installation), then run `/prototype setup`.

UX agent. Writes `design.md` (≤120 lines) for the engineer and QA.

- If the user provided a Figma (`design-figma-source.txt`), it **transcribes** it: frames → components, spacing, token mapping, missing states. It does not design a second version.
- Otherwise it designs from the spec, modeled on the closest existing component in the worktree.
- Figma generation only when `status.yaml` has `design_figma: generate`.
- Four states, tokens by name, deviations flagged.
- Widths depend on the window. Smart Window: 400px first, still works at 300px. New Tab: 1440, 1024 and 700px. Sidebar: 200 and 400px. Extension popup: up to 800 × 600px.
- Classic window and extensions: light and dark, and a full empty state, because a new profile starts there.
