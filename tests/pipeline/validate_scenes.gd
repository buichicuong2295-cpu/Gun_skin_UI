## Load + instantiate every generated scene (scenes/content, scenes/ccs) and report broken ones.
## Missing ext_resources make load() fail or leave null textures; both are counted.
## Run: godot --headless --path . -s res://tests/pipeline/validate_scenes.gd
extends SceneTree

const ROOTS := ["res://scenes/content", "res://scenes/ccs"]

var _scenes: Array[String] = []


func _collect(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".tscn"):
			_scenes.append(dir.path_join(f))


func _missing_refs(path: String) -> Array:
	var out := []
	var text := FileAccess.get_file_as_string(path)
	var re := RegEx.create_from_string('\\[ext_resource [^\\]]*path="(res://[^"]+)"')
	for m in re.search_all(text):
		var p := m.get_string(1)
		if not ResourceLoader.exists(p):
			out.append(p)
	return out


func _initialize() -> void:
	for r in ROOTS:
		_collect(r)
	var failed := 0
	var missing := {}
	var started := Time.get_ticks_msec()
	for path in _scenes:
		var miss := _missing_refs(path)
		for m in miss:
			missing[m] = missing.get(m, 0) + 1
		var ps := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
		if ps == null:
			failed += 1
			print("LOAD FAIL ", path)
			continue
		var n := ps.instantiate()
		if n == null:
			failed += 1
			print("INSTANTIATE FAIL ", path)
			continue
		n.free()
	print("scenes=%d failed=%d missing_resources=%d (%.1fs)" % [_scenes.size(), failed, missing.size(), (Time.get_ticks_msec() - started) / 1000.0])
	var keys := missing.keys()
	keys.sort_custom(func(a, b): return missing[a] > missing[b])
	for k in keys.slice(0, 40):
		print("  MISSING x%d %s" % [missing[k], k])
	print("RESULT ", "OK" if failed == 0 and missing.is_empty() else "ISSUES")
	quit(1 if failed else 0)
