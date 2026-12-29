#!/bin/bash
# Installed into <project_root>/bin/ by the prototype plugin's setup.sh.
# Edit the plugin copy (prototype/skills/prototype/scripts/), not the installed one.
#
# Create the folder for a new extension prototype.
#
# Usage: new-extension.sh <prototype-name>
#
# Makes <project_root>/prototypes/<prototype-name>/extension/ with its own git repository,
# a .gitignore that keeps the test profile out of it, and a run.command that
# starts a test Firefox with the extension loaded. It has no manifest.json yet.
#
# <project_root> is the parent of the bin/ directory this script lives in.
#
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
NAME="$1"

if ! printf '%s' "$NAME" | grep -qE '^[a-z0-9][a-z0-9-]*$'; then
  echo "Usage: new-extension.sh <prototype-name>   (lowercase letters, digits and hyphens)" >&2
  exit 1
fi
EXT_DIR="$PROJECT_DIR/prototypes/$NAME/extension"
# Extensions made before v3.5 are in extensions/<name>.
for taken in "$EXT_DIR" "$PROJECT_DIR/extensions/$NAME"; do
  if [ -e "$taken" ]; then
    echo "Error: $taken already exists" >&2
    exit 1
  fi
done

mkdir -p "$EXT_DIR"
git init -q "$EXT_DIR"
printf '%s\n' .test-profile/ .marionette-port web-ext-artifacts/ > "$EXT_DIR/.gitignore"

cat > "$EXT_DIR/run.command" <<SCRIPT
#!/bin/bash
# Thin wrapper. All launch logic lives in launch-extension.sh
# so updates only need to be made once.
exec "$SCRIPT_DIR/launch-extension.sh" "\$(dirname "\$0")"
SCRIPT
chmod +x "$EXT_DIR/run.command"

echo "Created $EXT_DIR"
echo "Next: write manifest.json, then ./run.command"
