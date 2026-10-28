#!/bin/sh
# set_server_env.sh <live|sandbox|dev> <build_folder> [android|ios]
# Port of client_master/scripts/set_server_id.sh for the Godot client: the server and the market of a build go into
# res://config_env.json (gitignored, read by GC.loadEnv): {"ServerConnect": "<env>", "Market": "<country>",
# "PackageName": "<id>"}. The market is the build folder's config.json "country" (see tools/ci/import_js_build.py);
# the package name its "package_name" (android) / "bundle_id" (ios): the IAP config of the server is per app id.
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
  PACKAGE_NAME=$(jq -r '.package_name // .bundle_id // ""' "$CONFIG_FILE")
else
  MARKET=$(python3 -c "import json,sys; c=json.load(open(sys.argv[1], encoding='utf-8')); print(c.get('market') or c.get('country') or 'vn')" "$CONFIG_FILE")
  PACKAGE_NAME=$(python3 -c "import json,sys; c=json.load(open(sys.argv[1], encoding='utf-8')); print(c.get('package_name') or c.get('bundle_id') or '')" "$CONFIG_FILE")
fi

printf '{\n    "ServerConnect": "%s",\n    "Market": "%s",\n    "PackageName": "%s"\n}\n' "$ENVIRONMENT" "$MARKET" "$PACKAGE_NAME" > config_env.json
echo "config_env.json ($BUILD_FOLDER_NAME/$OS_NAME):"
cat config_env.json

# project.godot for zunner build-godot (CI only, the repo keeps the editor defaults):
# - config/name = the build's app name (zunner doesn't set it, like the m3 Godot CI)
# - config/use_hidden_project_data_directory=false: zunner requires it (the import cache goes to godot/ instead of
#   .godot/ on the runner; locally we keep .godot/ so the editor and the tests don't reimport everything)
PYTHON=python3; command -v python3 >/dev/null 2>&1 || PYTHON=python
"$PYTHON" "$(dirname "$0")/patch_project_godot.py" "$CONFIG_FILE"
# social login plugins: this build folder's Facebook app id / token, google-services.json, GoogleService-Info.plist and
# iOS Google client (addons/GodotFacebook/export.cfg, addons/zps_firebase/export.cfg)
"$PYTHON" "$(dirname "$0")/set_social_config.py" "$BUILD_FOLDER_NAME" "$OS_NAME"

# Git LFS: the pipeline's images / sounds / fonts (assets/common, assets/markets) are LFS objects. A runner without
# git-lfs checks out pointer files: Godot imports no texture and the build shows the layouts without any image.
lfs_is_pointer() {
  [ -f "$1" ] && head -c 40 "$1" | grep -q "version https://git-lfs"
}
LFS_SAMPLE=$(git ls-files 'assets/markets/*.png' 'assets/common/*.png' 2>/dev/null | head -n 1)
if [ -n "$LFS_SAMPLE" ] && lfs_is_pointer "$LFS_SAMPLE"; then
  echo "Git LFS objects not checked out ($LFS_SAMPLE is a pointer): git lfs pull"
  if git lfs version >/dev/null 2>&1; then
    git lfs install --local
    git lfs pull || echo "WARN: git lfs pull failed"
  fi
  if lfs_is_pointer "$LFS_SAMPLE"; then
    # no git-lfs on this runner (the macOS one): download the objects through the GitLab LFS API with the job token
    echo "git-lfs unavailable: tools/ci/lfs_fetch.py"
    "$PYTHON" "$(dirname "$0")/lfs_fetch.py" || echo "WARN: lfs_fetch.py failed"
  fi
  if lfs_is_pointer "$LFS_SAMPLE"; then
    echo "ERROR: $LFS_SAMPLE is still a Git LFS pointer: install git-lfs on this runner (brew install git-lfs; git lfs install)" >&2
    exit 1
  fi
fi
if [ -n "$LFS_SAMPLE" ]; then
  echo "Git LFS OK ($LFS_SAMPLE: $(wc -c < "$LFS_SAMPLE" | tr -d ' ') bytes)"
fi

