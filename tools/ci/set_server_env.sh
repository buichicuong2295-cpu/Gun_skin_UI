#!/bin/sh
# set_server_env.sh <live|sandbox|dev> <build_folder> [android|ios]
# Port of client_master/scripts/set_server_id.sh for the Godot client: the server and the market of a build go into
# res://config_env.json (gitignored, read by GC.loadEnv): {"ServerConnect": "<env>", "Market": "<country>"}.
# The market is the build folder's config.json "country" (see tools/ci/import_js_build.py).
set -e

if [ $# -lt 2 ]; then
  echo "Usage: $0 <live|sandbox|dev> <build_folder> [android|ios]" >&2
  exit 1
fi

ENVIRONMENT="$1"
BUILD_FOLDER_NAME=${2#.build/}
OS_NAME="${3:-android}"

case "$ENVIRONMENT" in
  live|sandbox|dev) ;;
  *)
    echo "Invalid environment '$ENVIRONMENT'. Use 'live', 'sandbox' or 'dev'." >&2
    exit 1
    ;;
esac

CONFIG_FILE="./.build/$BUILD_FOLDER_NAME/$OS_NAME/config.json"
if [ ! -f "$CONFIG_FILE" ]; then
  echo "Error: $CONFIG_FILE not found" >&2
  exit 1
fi

if command -v jq >/dev/null 2>&1; then
  MARKET=$(jq -r '.market // .country // "vn"' "$CONFIG_FILE")
else
  MARKET=$(python3 -c "import json,sys; c=json.load(open(sys.argv[1], encoding='utf-8')); print(c.get('market') or c.get('country') or 'vn')" "$CONFIG_FILE")
fi

printf '{\n    "ServerConnect": "%s",\n    "Market": "%s"\n}\n' "$ENVIRONMENT" "$MARKET" > config_env.json
echo "config_env.json ($BUILD_FOLDER_NAME/$OS_NAME):"
cat config_env.json

# app name of the build -> project.godot config/name (zunner build-godot doesn't, like the m3 Godot CI)
PYTHON=python3; command -v python3 >/dev/null 2>&1 || PYTHON=python
"$PYTHON" - "$CONFIG_FILE" <<'PY'
import json, re, sys
name = json.load(open(sys.argv[1], encoding="utf-8")).get("app_name", "")
if name:
    with open("project.godot", encoding="utf-8") as f:
        text = f.read()
    text = re.sub(r'^config/name="[^"]*"', 'config/name="%s"' % name.replace('"', ''), text, count=1, flags=re.M)
    with open("project.godot", "w", encoding="utf-8", newline="") as f:
        f.write(text)
    print("project.godot config/name = " + name)
PY
