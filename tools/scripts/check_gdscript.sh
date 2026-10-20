#!/bin/bash
# Check a GDScript file for compile errors using Godot headless mode
# Usage: check_gdscript.sh <absolute_path_to_gd_file>

file="$1"

# Only process .gd files
if [[ "$file" != *.gd ]]; then
  exit 0
fi

# Convert absolute path to res:// path
res_path="res://$(echo "$file" | sed 's|.*ica_gd/||')"

# Run Godot check
output=$("D:/Godot_v4.7.2/Godot_v4.7.2-stable_win64_console.exe" --headless --check-only --script "$res_path" --path "D:/project/ica/ica_gd" 2>&1)

# Filter for errors only
errors=$(echo "$output" | grep -E "ERROR|SCRIPT ERROR" || true)

if [ -n "$errors" ]; then
  echo "$errors"
  exit 2
fi
