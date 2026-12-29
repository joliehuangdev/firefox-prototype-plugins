#!/bin/bash
# Installed into <project_root>/bin/ by the prototype plugin's setup.sh.
# Edit the plugin copy (prototype/skills/prototype/scripts/), not the installed one.
#
# Create a new Firefox prototype worktree, for Smart Window or the classic window.
#
# Usage: new-prototype.sh <prototype-name> [base-ref] [smart-window|classic]
# Example: new-prototype.sh assistant-tab-grouper            # branches from ai/main
#          new-prototype.sh my-feature-v2 my-feature        # branches from an existing branch
#          new-prototype.sh newtab-open-tabs origin/main classic
#
# What this does:
#   1. Creates a new branch from <base-ref> (default ai/main)
#   2. Sets up a worktree in <project_root>/prototypes/<prototype-name>/code/
#   3. Drops a run.command that delegates to launch-prototype.sh
#      (which handles golden-profile cloning, free Marionette port, etc.)
#      Double-clicked, it opens a normal Firefox. run.command --test opens one an
#      agent can drive.
#
# <project_root> is the parent of the bin/ directory this script lives in.
#
# Prereqs:
#   - Artifact-build mozconfig at ~/.firefox-prototype-mozconfig
#   - Golden profile seeded once via seed-golden.sh
#
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
MAIN_REPO="$PROJECT_DIR/firefox"
PROTOTYPES_DIR="$PROJECT_DIR/prototypes"

if [ -z "$1" ]; then
  echo "Usage: new-prototype.sh <prototype-name> [base-ref] [smart-window|classic]"
  echo "Example: new-prototype.sh assistant-tab-grouper"
  exit 1
fi

NAME="$1"
BASE="${2:-ai/main}"
SURFACE="${3:-smart-window}"
case "$SURFACE" in
  smart-window|classic) ;;
  *) echo "Error: surface must be smart-window or classic, not '$SURFACE'" >&2; exit 1 ;;
esac
WORKTREE_PATH="$PROTOTYPES_DIR/$NAME/code"

# Prototypes made before v3.5 are in worktrees/<name>.
for taken in "$WORKTREE_PATH" "$PROJECT_DIR/worktrees/$NAME"; do
  if [ -e "$taken" ]; then
    echo "Error: $taken already exists"
    exit 1
  fi
done

if [ ! -d "$MAIN_REPO/.git" ]; then
  echo "Error: no Firefox git checkout at $MAIN_REPO. Run /prototype setup." >&2
  exit 1
fi

if [ -z "$MOZCONFIG" ]; then
  echo "WARNING: \$MOZCONFIG is not set."
  echo "  For artifact builds (recommended), add to your shell rc:"
  echo "    export MOZCONFIG=\$HOME/.firefox-prototype-mozconfig"
  echo ""
fi

if [ ! -d "$HOME/.firefox-prototype-golden" ]; then
  echo "WARNING: golden profile not seeded yet."
  echo "  Run $SCRIPT_DIR/seed-golden.sh once before launching the new prototype."
  echo ""
fi

echo "Creating prototype: $NAME"
echo "  Branch: $NAME (from $BASE)"
echo "  Path:   $WORKTREE_PATH"
echo "  Window: $SURFACE"
echo ""

if ! git -C "$MAIN_REPO" rev-parse --verify -q "$BASE" >/dev/null; then
  echo "Error: base ref '$BASE' not found in $MAIN_REPO" >&2
  exit 1
fi
mkdir -p "$PROTOTYPES_DIR/$NAME"
git -C "$MAIN_REPO" worktree add -b "$NAME" "$WORKTREE_PATH" "$BASE"

# Keep the test profile (it holds a signed-in account) and launch files out of git.
EXCLUDE="$(git -C "$MAIN_REPO" rev-parse --path-format=absolute --git-common-dir)/info/exclude"
mkdir -p "$(dirname "$EXCLUDE")"
for entry in profile-default/ run.command .marionette-port; do
  grep -qxF "$entry" "$EXCLUDE" 2>/dev/null || echo "$entry" >> "$EXCLUDE"
done

cat > "$WORKTREE_PATH/run.command" <<SCRIPT
#!/bin/bash
# Thin wrapper. All launch logic lives in launch-prototype.sh
# so updates only need to be made once.
# Opens a normal Firefox. "run.command --test" opens one an agent can drive.
exec "$SCRIPT_DIR/launch-prototype.sh" "\$(dirname "\$0")" $SURFACE "\${1:---normal}"
SCRIPT
chmod +x "$WORKTREE_PATH/run.command"

echo ""
echo "Done. Next steps:"
echo "  cd $WORKTREE_PATH"
echo "  MOZCONFIG=\$HOME/.firefox-prototype-mozconfig ./mach build   # artifact build, ~12 min the first time"
echo "  open run.command     # double-click to launch (or ./run.command)"
echo ""
echo "First launch will clone the golden profile into profile-default/."
echo "run.command opens a normal Firefox. For testing: ./run.command --test"
echo "(the Marionette port is written to .marionette-port)."
