#!/bin/sh

get_json_extends_value() {
  local json_path="$1"
  grep -o '"extends"[[:space:]]*:[[:space:]]*"[^"]*"' "$json_path" | head -n 1 | sed 's/.*"extends"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/'
}

resolve_extends_parent_json() {
  local json_path="$1"
  local extends
  extends=$(get_json_extends_value "$json_path")
  if [ -z "$extends" ]; then
    return 1
  fi

  case "$extends" in
    *.json)
      json_path="$(cd "$(dirname "$json_path")" && pwd)/$extends"
      ;;
    *)
      json_path="$(cd "$(dirname "$json_path")/.." && pwd)/$extends/$(basename "$json_path")"
      ;;
  esac
  printf '%s\n' "$json_path"
}

resolve_extends_json() {
  local json_path="$1"
  local depth=0
  local parent_path
  while [ -f "$json_path" ]; do
    parent_path=$(resolve_extends_parent_json "$json_path") || {
      break
    }

    depth=$((depth + 1))
    if [ "$depth" -gt 10 ]; then
      echo "Error: too many nested extends while resolving $1" >&2
      return 1
    fi

    json_path="$parent_path"
  done
  printf '%s\n' "$json_path"
}

has_json_extends() {
  [ -f "$1" ] && grep -q '"extends"[[:space:]]*:' "$1"
}

materialize_json_config() {
  local source_file="$1"
  local target_file="$2"
  local depth="${3:-0}"
  local parent_file
  local tmp_dir
  local parent_materialized
  local result

  if [ "$depth" -gt 10 ]; then
    echo "Error: too many nested extends while materializing $source_file" >&2
    return 1
  fi

  mkdir -p "$(dirname "$target_file")"

  if ! has_json_extends "$source_file"; then
    cp "$source_file" "$target_file"
    return $?
  fi

  parent_file=$(resolve_extends_parent_json "$source_file")
  if [ ! -f "$parent_file" ]; then
    echo "Error: resolved parent JSON not found at $parent_file" >&2
    return 1
  fi

  tmp_dir=$(mktemp -d)
  parent_materialized="$tmp_dir/parent.json"
  materialize_json_config "$parent_file" "$parent_materialized" $((depth + 1)) || {
    rm -rf "$tmp_dir"
    return 1
  }

  if command -v jq >/dev/null 2>&1; then
    jq -s '.[0] * .[1] | del(.extends)' "$parent_materialized" "$source_file" > "$target_file"
    result=$?
  elif command -v python3 >/dev/null 2>&1; then
    python3 - "$parent_materialized" "$source_file" "$target_file" <<'PY'
import json
import sys

parent_path, child_path, target_path = sys.argv[1:4]

def merge(parent, child):
    output = dict(parent)
    for key, value in child.items():
        if key == "extends":
            continue
        if isinstance(output.get(key), dict) and isinstance(value, dict):
            output[key] = merge(output[key], value)
        else:
            output[key] = value
    return output

with open(parent_path, encoding="utf-8") as file:
    parent = json.load(file)
with open(child_path, encoding="utf-8") as file:
    child = json.load(file)
with open(target_path, "w", encoding="utf-8") as file:
    json.dump(merge(parent, child), file, indent=4)
PY
    result=$?
  elif command -v python >/dev/null 2>&1; then
    python - "$parent_materialized" "$source_file" "$target_file" <<'PY'
import json
import sys

parent_path, child_path, target_path = sys.argv[1:4]

def merge(parent, child):
    output = dict(parent)
    for key, value in child.items():
        if key == "extends":
            continue
        if isinstance(output.get(key), dict) and isinstance(value, dict):
            output[key] = merge(output[key], value)
        else:
            output[key] = value
    return output

with open(parent_path) as file:
    parent = json.load(file)
with open(child_path) as file:
    child = json.load(file)
with open(target_path, "w") as file:
    json.dump(merge(parent, child), file, indent=4)
PY
    result=$?
  else
    materialize_json_config_shell_fallback "$parent_materialized" "$source_file" "$target_file"
    result=$?
  fi
  rm -rf "$tmp_dir"
  return $result
}

materialize_json_config_shell_fallback() {
  local parent_file="$1"
  local source_file="$2"
  local target_file="$3"
  local script_version

  case "$(basename "$source_file")" in
    cdn.json)
      cp "$parent_file" "$target_file"
      return $?
      ;;
    version.json)
      script_version=$(grep -o '"script_version"[[:space:]]*:[[:space:]]*[0-9]*' "$parent_file" | head -n 1 | sed 's/.*:[[:space:]]*//')
      if [ -z "$script_version" ]; then
        echo "Error: cannot inherit script_version from $parent_file" >&2
        return 1
      fi
      sed '/"extends"[[:space:]]*:/d' "$source_file" | awk -v script_version="$script_version" '
        { lines[NR] = $0 }
        END {
          for (i = 1; i <= NR; i++) {
            if (i == NR - 1 && lines[i] !~ /,[[:space:]]*$/) {
              lines[i] = lines[i] ","
            }
            if (i == NR) {
              print "    \"script_version\": " script_version
            }
            print lines[i]
          }
        }
      ' > "$target_file"
      return $?
      ;;
    *)
      echo "Error: jq or python is required to merge JSON overrides for $source_file" >&2
      return 1
      ;;
  esac
}
