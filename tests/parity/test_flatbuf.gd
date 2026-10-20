## Parity: FlatBuf codec vs original flatc (golden from gen_fbs_golden.js)
## 1) decode flatc-built bytes == input  2) decode(encode(input)) == input
## 3) our encoded bytes are written to user://fbs_ours/ — `node tests/parity/gen_fbs_golden.js --verify` runs flatc on them.
## Run: godot --headless --path . -s res://tests/parity/test_flatbuf.gd
extends SceneTree

var _fail := 0


func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("PASS ", name)
	else:
		_fail += 1
		print("FAIL ", name, "\n  ", detail)


## every key of `want` (flatc JSON input) must match `got`; absent keys in want must be defaults in got
func _match(got: Variant, want: Variant) -> bool:
	if want is Dictionary:
		if not got is Dictionary:
			return false
		for k in want:
			if not got.has(k) or not _match(got[k], want[k]):
				return false
		return true
	if want is Array:
		if not got is Array or got.size() != want.size():
			return false
		for i in want.size():
			if not _match(got[i], want[i]):
				return false
		return true
	if (want is float or want is int) and (got is float or got is int or got is bool):
		return is_equal_approx(float(got), float(want)) or float(got) == float(want)
	return got == want


func _typed(v: Variant) -> Variant:
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _typed(v[k])
		return d
	if v is Array:
		return v.map(_typed)
	if v is float and v == roundf(v) and absf(v) < 9.3e18:
		return int(v)
	return v


func _initialize() -> void:
	var golden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/parity/fbs_golden.json"))
	DirAccess.make_dir_recursive_absolute("user://fbs_ours")
	for g in golden["samples"]:
		var t: String = g["type"]
		var bytes := PackedByteArray(g["bytes"].map(func(x): return int(x)))
		var input = _typed(g["input"])
		var dec := FlatBuf.decode(t, bytes)
		_check(t + " decode flatc bytes", _match(dec, input), "got  %s\n  want %s" % [dec, input])
		var enc := FlatBuf.encode(t, input)
		var dec2 := FlatBuf.decode(t, enc)
		_check(t + " roundtrip", _match(dec2, input) and dec2.size() == dec.size(), "got  %s" % dec2)
		var f := FileAccess.open("user://fbs_ours/%s.bin" % t, FileAccess.WRITE)
		f.store_buffer(enc)
	print("encoded buffers: ", ProjectSettings.globalize_path("user://fbs_ours"))
	print("RESULT ", "OK" if _fail == 0 else "%d FAILED" % _fail)
	quit(_fail)
