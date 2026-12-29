#!/bin/bash
# Installed into <project_root>/bin/ by the prototype plugin's setup.sh.
# Edit the plugin copy (prototype/skills/prototype/scripts/), not the installed one.
#
# Shared launch logic for Firefox prototypes built in a worktree, for Smart Window
# or the classic window. Extensions use launch-extension.sh instead.
#
# Each worktree's run.command calls this with $WT_DIR (its own dir), its surface
# and a mode:
#   --normal  an ordinary Firefox, for people. run.command's default.
#   --test    Marionette on, so an agent can drive it and load demo data. Websites
#             can tell: Google answers searches with its "unusual traffic" page.
# Responsibilities:
#   - Verify golden profile exists (or print actionable error)
#   - Clone golden into $WT_DIR/profile-default on first run (APFS COW when possible)
#     and, for classic, drop the clone's saved session so a classic window opens
#   - Turn Firefox Sync off in the clone (it stays signed in to the account)
#   - Sound a warning if cookies look stale (>30 days old)
#   - Test mode: pick a free Marionette port and write it to $WT_DIR/.marionette-port
#     Normal mode: remove that file, since nothing is listening
#   - Optionally run $WT_DIR/pre-launch.sh (for prototypes with side processes)
#   - Launch Nightly.app from the worktree's obj dir
#
# Usage:  launch-prototype.sh <worktree-dir> [smart-window|classic] [--normal|--test]
#
# Defaults: smart-window, --test. A run.command made before v3.4 passes no mode, and
# keeps starting in test mode.
#
set -e

WT_DIR="$1"
if [ -z "$WT_DIR" ] || [ ! -d "$WT_DIR" ]; then
  echo "ERROR: launch-prototype.sh requires a worktree directory argument" >&2
  exit 1
fi
# -P: a link to the folder must give the same profile path as the folder itself.
WT_DIR="$(cd "$WT_DIR" && pwd -P)"
NAME="$(basename "$WT_DIR")"
[ "$NAME" != code ] || NAME="$(basename "$(dirname "$WT_DIR")")"
SURFACE="${2:-smart-window}"
case "$SURFACE" in
  smart-window|classic) ;;
  *) echo "ERROR: surface must be smart-window or classic, not '$SURFACE'" >&2; exit 1 ;;
esac
MODE="${3:---test}"
case "$MODE" in
  --normal|--test) ;;
  *) echo "ERROR: mode must be --normal or --test, not '$MODE'" >&2; exit 1 ;;
esac
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

GOLDEN="$HOME/.firefox-prototype-golden"
PROFILE="$WT_DIR/profile-default"
PORT_FILE="$WT_DIR/.marionette-port"
# Resolve the objdir by glob: @CONFIG_GUESS@ changes with the macOS version
# (obj-aarch64-apple-darwin25.3.0 vs 25.6.0), so do not hardcode it.
NIGHTLY=""
for candidate in "$WT_DIR"/obj-*/dist/Nightly.app/Contents/MacOS/firefox; do
  if [ -x "$candidate" ]; then
    NIGHTLY="$candidate"
    break
  fi
done
[ -n "$NIGHTLY" ] || NIGHTLY="$WT_DIR/obj-*/dist/Nightly.app/Contents/MacOS/firefox"

if [ ! -d "$GOLDEN" ]; then
  cat <<EOF >&2
ERROR: Golden profile not found at $GOLDEN

Run the seed script first:
  $SCRIPT_DIR/seed-golden.sh

EOF
  exit 1
fi

if ! "$SCRIPT_DIR/verify-golden.sh" --quiet; then
  echo "ERROR: Golden profile failed integrity check. Run verify-golden.sh for details." >&2
  exit 1
fi

# A second copy can't use the same profile, and would overwrite the port file.
RUNNING="$(pgrep -f -- "MacOS/firefox .*-profile $PROFILE( |$)" | head -1 || true)"
if [ -n "$RUNNING" ]; then
  case "$(ps -o args= -p "$RUNNING")" in
    *" -marionette"*) RUNNING_MODE=test ;;
    *) RUNNING_MODE=normal ;;
  esac
  echo "This prototype is already running in $RUNNING_MODE mode (PID $RUNNING). Quit it first to start it again." >&2
  exit 1
fi

if [ ! -d "$PROFILE" ]; then
  echo "First run for $NAME — cloning golden profile..."
  if cp -cR "$GOLDEN" "$PROFILE" 2>/dev/null; then
    echo "  Cloned with APFS COW (shared blocks)."
  else
    echo "  APFS clone unavailable (different volume?) — falling back to plain copy..."
    cp -R "$GOLDEN" "$PROFILE"
  fi
  # Golden was last closed with a Smart Window open, and it restores its last
  # session. Without a saved session Firefox opens a classic window. Later
  # launches restore this prototype's own session, open tabs included.
  if [ "$SURFACE" = classic ]; then
    rm -rf "$PROFILE/sessionstore.jsonlz4" "$PROFILE/sessionstore-backups"
  fi
  # Golden is signed in to a real Firefox account. Keep the sign-in (Smart Window
  # needs it) but turn Sync off, or whatever happens in this test profile reaches
  # the real account: demo data gets added, cleared searches get deleted. Firefox
  # doesn't load Sync without a username. The dead server address is a second
  # lock, in case Sync is turned back on in this profile.
  [ ! -f "$PROFILE/prefs.js" ] || sed -i '' '/^user_pref("services\.sync\.username"/d' "$PROFILE/prefs.js"
  echo 'user_pref("identity.sync.tokenserver.uri", "http://127.0.0.1:9/prototype-sync-off");' >> "$PROFILE/user.js"
  if grep -qs '^user_pref("services\.sync\.username"' "$PROFILE/prefs.js" "$PROFILE/user.js"; then
    echo "ERROR: couldn't turn Sync off in $PROFILE. Not launching." >&2
    rm -rf "$PROFILE"
    exit 1
  fi
fi

# Profiles cloned before Sync was turned off (v3.3) are left as they are.
if grep -qs '^user_pref("services\.sync\.username"' "$PROFILE/prefs.js"; then
  echo ""
  echo "  ⚠  WARNING: this test profile syncs with your real Firefox account."
  echo "     Bookmarks, history and searches you add or delete here change your real ones."
  echo ""
fi

COOKIES="$PROFILE/cookies.sqlite"
if [ -f "$COOKIES" ]; then
  COOKIE_AGE_DAYS=$(( ( $(date +%s) - $(stat -f %m "$COOKIES") ) / 86400 ))
  if [ "$COOKIE_AGE_DAYS" -gt 30 ]; then
    echo ""
    echo "  ⚠  WARNING: cookies.sqlite is $COOKIE_AGE_DAYS days old."
    echo "     FxA tokens may be expired. If the LLM fails to load:"
    echo "     1) refresh golden ($HOME/.firefox-prototype-golden) by signing in there"
    echo "     2) delete $PROFILE and rerun this command"
    echo ""
  fi
fi

if [ "$MODE" = --test ]; then
  PORT=$(python3 -c 'import socket; s=socket.socket(); s.bind(("",0)); print(s.getsockname()[1]); s.close()')
  echo "$PORT" > "$PORT_FILE"
  echo "Marionette port: $PORT (written to .marionette-port)"
else
  rm -f "$PORT_FILE"
fi

# Test mode: set the marionette.port pref in user.js so Firefox uses our chosen
# port instead of the default 2828. Drop any prior line first so the pref reflects
# this launch only.
#
# Also gate Marionette's RecommendedPreferences module by setting
# remote.prefs.recommended=false. With -marionette enabled, that module
# (remote/shared/RecommendedPreferences.sys.mjs) injects ~112 hermetic-test
# prefs every startup, including identity.fxaccounts.auth.uri="https://{server}/dummy/fxa".
# That kills FxA auth (NS_ERROR_UNKNOWN_HOST) which manifests as the
# Smart Window sign-in wall. The pref must be in user.js so it's read before
# applyPreferences() runs.
USER_JS="$PROFILE/user.js"
if [ -f "$USER_JS" ]; then
  grep -v -E 'marionette\.port|remote\.prefs\.recommended' "$USER_JS" > "$USER_JS.tmp"
else
  : > "$USER_JS.tmp"
fi
echo "user_pref(\"remote.prefs.recommended\", false);" >> "$USER_JS.tmp"
[ "$MODE" != --test ] || echo "user_pref(\"marionette.port\", $PORT);" >> "$USER_JS.tmp"
mv "$USER_JS.tmp" "$USER_JS"

# Strip any Marionette dummy-pref pollution from a prior run that didn't
# shut down cleanly. These get serialized to prefs.js as user_prefs and
# persist across launches, so without this scrub the gate above doesn't
# help — the values stay in prefs.js until something deletes them.
PREFS_JS="$PROFILE/prefs.js"
if [ -f "$PREFS_JS" ]; then
  sed -i '' -E '/\{server\}|%\(server\)s|remote-settings-dummy|"network\.connectivity-service\.enabled"|"network\.manage-offline-status"|"network\.sntp\.pools"|"remote\.prefs\.recommended\.applied"|"services\.settings\.server"/d' "$PREFS_JS"
fi

if [ -x "$WT_DIR/pre-launch.sh" ]; then
  echo "Running pre-launch.sh..."
  ( cd "$WT_DIR" && "$WT_DIR/pre-launch.sh" ) || {
    echo "ERROR: pre-launch.sh failed" >&2
    exit 1
  }
fi

if [ ! -x "$NIGHTLY" ]; then
  cat <<EOF >&2
ERROR: Nightly.app not found at $NIGHTLY

Build first:
  cd "$WT_DIR" && ./mach build

EOF
  exit 1
fi

FLAGS=(-foreground -no-remote -profile "$PROFILE")
if [ "$MODE" = --test ]; then
  # Chrome-context Marionette (QA/engineer smoke checks) needs system access.
  export MOZ_REMOTE_ALLOW_SYSTEM_ACCESS=1
  FLAGS+=(-marionette -remote-allow-system-access)
fi
echo "Launching Firefox (${MODE#--} mode)..."
exec "$NIGHTLY" "${FLAGS[@]}"
