## Parity: Proto codec vs original protobufjs build (golden from gen_proto_golden.js)
## Run: godot --headless --path . -s res://tests/parity/test_proto.gd
extends SceneTree

var _fail := 0


func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("PASS ", name)
	else:
		_fail += 1
		print("FAIL ", name, "\n  ", detail)


## JSON numbers are floats and map keys are strings: compare loosely
func _same(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for k in a:
			var bk = k if b.has(k) else str(k)
			if not b.has(bk) or not _same(a[k], b[bk]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _same(a[i], b[i]):
				return false
		return true
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b)) or float(a) == float(b)
	return a == b


func _initialize() -> void:
	var golden: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/parity/proto_golden.json"))
	for g in golden:
		var bytes := PackedByteArray(g["bytes"].map(func(x): return int(x)))
		var decoded := Proto.decode(g["type"], bytes)
		_check(g["type"] + " decode", _same(decoded, g["decoded"]), "got  %s\n  want %s" % [decoded, g["decoded"]])
		# encode the same input JS encoded -> same bytes (field order, packed, varint sign, explicit zeros kept)
		var enc := Proto.encode(g["type"], _typed(g["input"]))
		_check(g["type"] + " encode", enc == bytes, "got  %s\n  want %s" % [Array(enc), Array(bytes)])
	print("RESULT ", "OK" if _fail == 0 else "%d FAILED" % _fail)
	quit(_fail)


## JSON floats that are whole -> int, so varint fields encode as ints (doubles stay float via schema type)
func _typed(v: Variant) -> Variant:
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _typed(v[k])
		return d
	if v is Array:
		return v.map(_typed)
	if v is float and v == roundf(v) and absf(v) < 9.0e15:
		return int(v)
	return v
