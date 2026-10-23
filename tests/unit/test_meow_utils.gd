## MeowUtils.formatNumber vs values computed with the original meow.utils.formatNumber (node)
## Run: godot --headless --path . -s res://tests/unit/test_meow_utils.gd
extends SceneTree

const CASES := [
	[0, "0", "0"], [999, "999", "999"], [1224586, "1,224,586", "1.2M"], [8106975443, "8.10B", "8.1B"],
	[14154278459, "14.15B", "14B"], [1500, "1,500", "1500"], [123456789, "123.45M", "123M"],
]


func _initialize() -> void:
	load("res://tests/tools/error_logger.gd").install("test_meow_utils")  # env ERROR_LOG=<file>
	var fail := 0
	for c in CASES:
		var a := MeowUtils.formatNumber(c[0], 9, true)
		var b := MeowUtils.formatNumber(c[0], 4, false)
		var ok: bool = a == c[1] and b == c[2]
		print(("PASS " if ok else "FAIL "), c[0], " -> ", a, " / ", b, "" if ok else "  want %s / %s" % [c[1], c[2]])
		if not ok:
			fail += 1
	print("RESULT ", "OK" if fail == 0 else "%d FAILED" % fail)
	quit(fail)
