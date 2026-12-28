# Launcher, Profile, and Marionette — Shared Reference

Used by: `prototype-build`, `prototype-qa`.

The single source of truth for how prototype Firefox instances are launched, what's in their profiles, and how Marionette connects.

---

## Launch entry point

Always launch via the worktree's `run.command`, which is a thin wrapper around the shared launcher:

```bash
#!/bin/bash
exec <project_root>/bin/launch-prototype.sh "$(dirname "$0")" smart-window "${1:---normal}"    # or classic
```

### Two modes

| Mode | Start it with | For |
|---|---|---|
| Normal | `run.command`, or a double-click | The user, and every demo |
| Test | `run.command --test` | You: smoke checks, QA, loading demo data |

- **Marionette only works in test mode**, and only if Firefox was started in it. To change mode, quit and start again. Both modes use the same test profile, so demo data loaded in test mode is there in normal mode.
- **Quit your test-mode Firefox when you finish.** The user's `run.command` won't start while it is open.
- **Websites can tell test mode apart** (`navigator.webdriver` is true). Google answers every search with its "unusual traffic" page. That is not a prototype bug. Don't solve the check and don't hide test mode. Confirm that the right search address opened, then list the step as "check by hand in normal mode". If the address is already `google.com/sorry/index`, the search is in its `continue` part.
- **Prototypes made before v3.4** always start in test mode, with or without `--test`. If the user wants normal mode there, replace the last line of `run.command` with the one above, keeping its window (`smart-window` if none is given).

### What the launcher does

`<project_root>/bin/launch-prototype.sh` handles: golden-profile clone, turning Sync off in it, opening the right kind of window, free Marionette port assignment (test mode), integrity check, pre-launch hook. `new-prototype.sh` writes `run.command` with that absolute path. The helpers in `bin/` are installed from the prototype plugin by `/prototype setup` (and refreshed by every `/prototype` run); edit the plugin copy, not `bin/`.

**`./mach run` is forbidden.** It creates a fresh temp profile every launch — losing prefs, FxA auth, and the MLPA model cache.

## Golden profile

Lives at `~/.firefox-prototype-golden/`, seeded once via `<project_root>/bin/seed-golden.sh` on a new, empty profile that the user signs in to with their own Firefox Account. Never copy an existing profile (anyone's) into it. The launcher clones it (APFS COW when same volume) into `<worktree>/profile-default/` on first run, so each prototype starts pre-authed and pre-warmed.

### Required prefs in golden's `user.js`

```js
user_pref("browser.ml.enable", true);                          // CRITICAL: defaults to false; LLM engine won't build without it
user_pref("browser.smartwindow.enabled", true);
user_pref("browser.smartwindow.firstrun.hasCompleted", true);
user_pref("browser.smartwindow.firstrun.modelChoice", "1");
user_pref("browser.smartwindow.tos.consentTime", 1775283133);  // any past timestamp
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("remote.prefs.recommended", false);                  // CRITICAL with -marionette: see "Sign-in loop" below
```

### Other golden contents

- **FxA auth bundle** — `signedInUser.json`, `logins.json`, `key4.db`, `cert9.db`, `cookies.sqlite` (all together; alone they don't authenticate).
- **MLPA model cache** in `storage/` — populated by exercising Smart Window features once during seed.

If golden is missing or stale, the launcher prints an actionable error pointing at `seed-golden.sh`. Without `browser.ml.enable=true`, the engine build silently fails.

### Sync is off in every clone

Golden is signed in to the user's **real** Firefox account. The clone stays signed in, because Smart Window needs that, but the launcher turns Sync off when it makes the clone: it removes `services.sync.username` and points `identity.sync.tokenserver.uri` at a dead address. Without that, demo data, cleared history and test bookmarks reach the user's real account and every device on it.

- Never turn Sync on in a prototype, and never remove either setting.
- Profiles cloned before v3.3 still sync. The launcher warns when it starts one. Don't clear or add data in it; ask the user first.

### Do NOT write per-worktree `user.js`

Golden is the single source of truth for prefs. `launch-prototype.sh` clones; never patch the per-worktree profile by hand.

## Marionette port

In test mode the launcher picks a free port and writes it to `<worktree>/.marionette-port`. Read that file — never hardcode 2828. No file means the prototype was last started in normal mode.

```bash
WT="<worktree-path>"
PORT=$(cat "$WT/.marionette-port")
```

Firefox takes one Marionette session at a time. Call `client.delete_session()` before you run `seed-demo-data.py`, or the script hangs. Then connect again.

Demos (frozen builds, no `run.command`) use port 2828 by historical convention.

## Sign-in loop / `NS_ERROR_UNKNOWN_HOST` on FxA

**Symptom:** repeated `error POSTing /oauth/token: NS_ERROR_UNKNOWN_HOST`, MLEngine 401s, auth wall in the chat. Looks like an FxA / OAuth / network problem.

**Cause:** in test mode `launch-prototype.sh` passes `-marionette`, which activates `remote/shared/RecommendedPreferences.sys.mjs`. That module injects ~112 hermetic-test prefs at startup, including:

```
identity.fxaccounts.auth.uri = "https://{server}/dummy/fxa"
services.settings.server     = "data:,#remote-settings-dummy/v1"
network.connectivity-service.enabled = false
network.manage-offline-status        = false
toolkit.telemetry.server, network.sntp.pools, extensions.update.url, ...
```

Literal `{server}` is unresolvable; everything FxA-touching fails. Marionette serializes these to `prefs.js` on shutdown, so the values persist across launches.

**The gate:** `user_pref("remote.prefs.recommended", false);` in `user.js` — read before `applyPreferences()` runs, short-circuits the injection. `launch-prototype.sh` re-asserts it on every launch and scrubs prior pollution from `prefs.js`. Both halves matter.

**If you hit this:** classify as `infra`, do NOT redo OAuth or re-seed. Self-fix:

1. Confirm `<worktree>/profile-default/user.js` contains `user_pref("remote.prefs.recommended", false);` (launcher should have written it; if missing, the launcher is broken — flag).
2. `grep -E '\{server\}|%\(server\)s|remote-settings-dummy' <worktree>/profile-default/prefs.js` should be empty.
3. If polluted: quit Firefox, then strip:
   ```bash
   sed -i '' -E '/\{server\}|%\(server\)s|remote-settings-dummy|"network\.connectivity-service\.enabled"|"network\.manage-offline-status"|"network\.sntp\.pools"|"remote\.prefs\.recommended\.applied"|"services\.settings\.server"/d' prefs.js
   ```
4. Relaunch via `run.command --test` and re-test.

## Building from a worktree

Each worktree has its own `obj-*` and builds independently. With `MOZCONFIG=$HOME/.firefox-prototype-mozconfig` (artifact builds), obj stays ~1.5 GB.

| Change shape | Build command |
|---|---|
| JS / CSS only | `./mach build faster`, then `rm -rf profile-default/startupCache` or the old code can still load |
| New `moz.build` entries (added files, new component dirs) | `./mach build` (full, once after the registration) |
| C++ / Rust | `./mach build` (full) |

**Rule of thumb (engineer auto-detects):** if the diff touches any `moz.build`, `jar.mn`, or adds a new file under `ui/components/`, run full `./mach build` instead of `faster`. Otherwise `faster` is fine.

## Killing Firefox safely

**NEVER use** `pkill firefox`, `killall firefox`, `pkill -f Firefox`, `pkill -f Nightly`, or any pattern-based kill — that can take down the user's regular Firefox Release/Nightly.

Only kill via:
- The test-mode process running this prototype's own test profile: `pgrep -f -- "MacOS/firefox .*-profile <worktree>/.* -marionette"`, then plain `kill`

A process on that profile without `-marionette` is a window the user opened themselves. Ask them to quit it; never kill it.

Never by port: `.marionette-port` stays behind after Firefox quits, and another program can be using that number.

## Demo apps (frozen)

Pre-compiled `Nightly.app` in `demos/<name>/`. Cannot be patched in place. If a fix is needed, switch to source mode (worktree) or rebuild the demo via the separate `push-to-demo` skill (not part of these plugins) after fixing in source.
