#!/bin/bash
# Installed into <project_root>/bin/ by the prototype plugin's setup.sh.
# Edit the plugin copy (prototype/skills/prototype/scripts/), not the installed one.
#
# Launch an extension prototype in a separate test Firefox, or reload it there.
#
# Usage:  launch-extension.sh <extension-dir>            start Firefox with the extension loaded
#         launch-extension.sh --reload <extension-dir>   load the current files into that Firefox
#
# Each extension's run.command calls this with its own folder. It:
#   - Picks a Firefox: $FIREFOX_BIN, else Nightly, else Developer Edition, else Firefox
#   - Uses its own test profile in <extension-dir>/.test-profile (never your everyday one)
#   - Picks a free Marionette port and writes it to <extension-dir>/.marionette-port
#   - Loads the extension as a temporary add-on, so it doesn't need to be signed
#
set -e

MODE=launch
if [ "$1" = "--reload" ]; then MODE=reload; shift; fi
EXT_DIR="$1"
if [ -z "$EXT_DIR" ] || [ ! -f "$EXT_DIR/manifest.json" ]; then
  echo "ERROR: launch-extension.sh needs a folder that contains manifest.json" >&2
  exit 1
fi
EXT_DIR="$(cd "$EXT_DIR" && pwd -P)"
PROFILE="$EXT_DIR/.test-profile"
PORT_FILE="$EXT_DIR/.marionette-port"

# Loads the extension over Marionette's own protocol (length-prefixed JSON), so
# this needs only python3. Installing the same folder again reloads it.
load_extension() {
  python3 - "$1" "$EXT_DIR" "$2" <<'PY'
import json, socket, subprocess, sys, time

port, ext_dir, pid = int(sys.argv[1]), sys.argv[2], sys.argv[3]

def firefox_quit():
    state = subprocess.run(["ps", "-o", "stat=", "-p", pid], capture_output=True, text=True).stdout
    return not state.strip() or state.startswith("Z")

def read(sock):
    head = b""
    while not head.endswith(b":"):
        byte = sock.recv(1)
        if not byte:
            raise ConnectionError("Firefox closed the connection")
        head += byte
    size, body = int(head[:-1]), b""
    while len(body) < size:
        body += sock.recv(size - len(body))
    return json.loads(body)

def send(sock, number, name, params):
    data = json.dumps([0, number, name, params]).encode()
    sock.sendall(str(len(data)).encode() + b":" + data)
    _, _, error, result = read(sock)
    if error:
        sys.exit(f"ERROR: {name}: {error.get('message', error)}")
    return result

deadline = time.time() + 60
while True:
    try:
        sock = socket.create_connection(("127.0.0.1", port), timeout=60)
        read(sock)
        break
    except OSError:
        if firefox_quit():
            sys.exit("ERROR: Firefox quit before the extension could load")
        if time.time() > deadline:
            sys.exit("ERROR: Firefox did not start within 60 seconds")
        time.sleep(0.5)

send(sock, 1, "WebDriver:NewSession", {})
addon = send(sock, 2, "Addon:Install", {"path": ext_dir, "temporary": True})
send(sock, 3, "WebDriver:DeleteSession", {})
print("Extension loaded:", addon["value"])
PY
}

RUNNING="$(pgrep -f -- "MacOS/firefox .*-profile $PROFILE( |$)" | head -1 || true)"
if [ "$MODE" = reload ]; then
  if [ -z "$RUNNING" ] || [ ! -f "$PORT_FILE" ]; then
    echo "ERROR: $EXT_DIR isn't running. Start it with run.command first." >&2
    exit 1
  fi
  load_extension "$(cat "$PORT_FILE")" "$RUNNING"
  exit
fi
if [ -n "$RUNNING" ]; then
  echo "Already running (PID $RUNNING). To load your edits: $0 --reload $EXT_DIR" >&2
  exit 1
fi

FIREFOX="$FIREFOX_BIN"
if [ -z "$FIREFOX" ]; then
  for app in "Firefox Nightly" "Firefox Developer Edition" "Firefox"; do
    if [ -x "/Applications/$app.app/Contents/MacOS/firefox" ]; then
      FIREFOX="/Applications/$app.app/Contents/MacOS/firefox"
      break
    fi
  done
fi
if [ ! -x "$FIREFOX" ]; then
  echo "ERROR: no Firefox found in /Applications. Install Firefox Nightly, or set FIREFOX_BIN." >&2
  exit 1
fi

PORT=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')
echo "$PORT" > "$PORT_FILE"

# user.js is rewritten on every launch, so these always win over prefs.js.
# remote.prefs.recommended=false stops Marionette's test prefs, which would
# block sign-in and model downloads.
mkdir -p "$PROFILE"
cat > "$PROFILE/user.js" <<EOP
user_pref("marionette.port", $PORT);
user_pref("remote.prefs.recommended", false);
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("browser.aboutwelcome.enabled", false);
user_pref("browser.startup.homepage_override.mstone", "ignore");
user_pref("startup.homepage_welcome_url", "");
user_pref("startup.homepage_welcome_url.additional", "");
user_pref("browser.sessionstore.resume_from_crash", false);
user_pref("browser.dom.window.dump.enabled", true);
user_pref("devtools.console.stdout.content", true);
user_pref("datareporting.policy.dataSubmissionEnabled", false);
user_pref("datareporting.policy.dataSubmissionPolicyBypassNotification", true);
EOP

echo "Firefox:         $FIREFOX"
echo "Marionette port: $PORT (written to .marionette-port)"
export MOZ_REMOTE_ALLOW_SYSTEM_ACCESS=1
export MOZ_CRASHREPORTER_DISABLE=1    # it would look in your own Firefox folder
"$FIREFOX" -foreground -no-remote -profile "$PROFILE" -marionette -remote-allow-system-access &
FIREFOX_PID=$!
echo "Firefox PID:     $FIREFOX_PID"
trap 'rm -f "$PORT_FILE"' EXIT
trap 'kill "$FIREFOX_PID" 2>/dev/null' INT TERM
load_extension "$PORT" "$FIREFOX_PID" || { kill "$FIREFOX_PID" 2>/dev/null; exit 1; }
wait "$FIREFOX_PID"
