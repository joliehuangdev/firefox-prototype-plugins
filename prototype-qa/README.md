# prototype-qa

Part of the `/prototype` family. Install all seven plugins with the two commands in the [main README](../README.md#installation), then run `/prototype setup`.

QA agent. Drives the prototype through Marionette, in test mode (`run.command --test`; extensions are always in test mode).

Order, hard-capped at 8 cases: smoke → **every demo prompt or step, live, verbatim** (flaky sites: 3 runs, report n/3) → ≤5 more spec criteria by risk. Classic window and extensions: one case is always the empty state, before the demo data is loaded, so ≤4 more. Every failure classified `spec | design | build | infra`. `infra` is self-fixed; `build` may go through the live fix loop (capped per demo prompt); anything else is reported for the coordinator to route.

A demo step that ends on a page test mode can't show, such as Google results, is marked `BY HAND`: not a failure, but listed for you to check in a normal Firefox.

Reports go to `reports/qa-cycle-N.md` (+ `qa-latest.md`) with a separate demo table, embedded diagnostics and screenshots. Never sets `completed.*`. Never kills Firefox broadly.

The Firefox DevTools MCP server is not attached to prototype builds; QA relies on Marionette, the console service and screenshots.
