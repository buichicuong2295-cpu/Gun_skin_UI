#!/bin/bash
# Run every headless test: tests/parity + tests/unit (SceneTree scripts, -s), tests/scene (need autoloads, run through
# tests/runner.tscn) and the generated-content validators (tests/pipeline).
# Usage: bash tools/scripts/run_tests.sh [--no-pipeline]
GODOT="${GODOT:-D:/Godot_v4.7.2/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/../.." || exit 1

tests=(tests/parity/*.gd tests/unit/*.gd)
[ "$1" != "--no-pipeline" ] && tests+=(tests/pipeline/validate_scenes.gd tests/pipeline/validate_spine.gd)

fail=0
for t in "${tests[@]}" tests/scene/*.gd; do
	if [[ "$t" == tests/scene/* ]]; then
		out=$(timeout 1200 "$GODOT" --headless --path . res://tests/runner.tscn -- "res://$t" 2>&1)
	else
		out=$(timeout 1200 "$GODOT" --headless --path . -s "res://$t" 2>&1)
	fi
	res=$(echo "$out" | grep "^RESULT" | tail -1)
	printf '%-45s %s\n' "$t" "${res:-RESULT (no result line)}"
	[[ "$res" == "RESULT OK" ]] || fail=1
done
exit $fail
