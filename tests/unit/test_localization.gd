## Localization (LanguageMgr.js port) against the real lang_VI.json mirrored by the pipeline.
## Run: godot --headless --path . -s res://tests/unit/test_localization.gd
extends SceneTree

var _fail := 0


func _check(name: String, got: Variant, want: Variant) -> void:
	if got == want:
		print("PASS ", name)
	else:
		_fail += 1
		print("FAIL ", name, "\n  got:  ", got, "\n  want: ", want)


func _initialize() -> void:
	load("res://tests/tools/error_logger.gd").install("test_localization")  # env ERROR_LOG=<file>
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GC.marketPath("localizeText/lang_VI.json")))
	var texts: Dictionary = raw["text"]
	var some_key: String = texts.keys()[0]
	_check("existing key", Localization.text(some_key), texts[some_key])
	_check("missing key returns key", Localization.text("__no_such_key__"), "__no_such_key__")
	_check("non-string key", Localization.text(42), "UNDEFINED")
	_check("TXT_CONNECTING_SERVER", Localization.text("TXT_CONNECTING_SERVER"), texts.get("TXT_CONNECTING_SERVER", "TXT_CONNECTING_SERVER"))
	# RU plural units are only applied when the game language is RU
	_check("ru unit ignored for VN", Localization.text(some_key, {"@ru_gold_unit@": 1}), texts[some_key])
	GC.DEFAULT_LANGUAGE = LangsConfig.RU
	_check("ru 1", Localization.addRuUnit("@ru_gold_unit@", {"@ru_gold_unit@": 21}), "золото")
	_check("ru 2-4", Localization.addRuUnit("@ru_gold_unit@", {"@ru_gold_unit@": 3}), "золота")
	_check("ru 11", Localization.addRuUnit("@ru_fish_unit@", {"@ru_fish_unit@": 11}), "рыб")
	GC.DEFAULT_LANGUAGE = LangsConfig.VN
	print("RESULT ", "OK" if _fail == 0 else "%d FAILED" % _fail)
	quit(_fail)
