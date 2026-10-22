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

# project.godot for zunner build-godot (CI only, the repo keeps the editor defaults):
# - config/name = the build's app name (zunner doesn't set it, like the m3 Godot CI)
# - config/use_hidden_project_data_directory=false: zunner requires it (the import cache goes to godot/ instead of
#   .godot/ on the runner; locally we keep .godot/ so the editor and the tests don't reimport everything)
PYTHON=python3; command -v python3 >/dev/null 2>&1 || PYTHON=python
"$PYTHON" "$(dirname "$0")/patch_project_godot.py" "$CONFIG_FILE"

# zunner reads the build configs from .build/<folder>/<os> (the docker zunner_test) or build/<folder>/<os> (the macOS
# iOS runner's zunner): mirror the folder into build/ (gitignored) so both find it
mkdir -p build
rm -rf "build/$BUILD_FOLDER_NAME"
cp -R ".build/$BUILD_FOLDER_NAME" "build/$BUILD_FOLDER_NAME"
echo "mirrored .build/$BUILD_FOLDER_NAME -> build/$BUILD_FOLDER_NAME"
