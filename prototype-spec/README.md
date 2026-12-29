# prototype-spec

Part of the `/prototype` family. Install all seven plugins with the two commands in the [main README](../README.md#installation), then run `/prototype setup`.

PM agent. Writes `spec.md` from `idea.md`, `demo.md` and an optional brief.

- Opens with the **demo script** (the prompts or steps from intake, verbatim) and tags the criteria they exercise `[demo]`.
- Hard limits: new-widget ≤120 lines / 8 criteria; new-feature ≤200 / 12.
- A provided brief is condensed, never expanded.
- Smart Window: complete tool definitions (name, typed params, return, LLM context) and artifacts with four states.
- Classic window and extensions: where it lives, each data source and how it stays up to date, UI parts with four states, and the demo data it needs. If an extension can't do the idea, the spec says so in its first line.
- External dependencies, with where the keys live.

Used by `/prototype`; standalone: `/prototype-spec <idea>`.
