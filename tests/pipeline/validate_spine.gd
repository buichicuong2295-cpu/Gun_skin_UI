## Build a SpineSkeletonDataResource for every converted spine (.spine-json + .atlas) and report failures.
## Run: godot --headless --path . -s res://tests/pipeline/validate_spine.gd
extends SceneTree

var _files: Array[String] = []


func _collect(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".spine-json"):
			_files.append(dir.path_join(f))


func _initialize() -> void:
	_collect("res://assets")
	var bad := 0
	for p in _files:
		var atlas_path := p.get_basename() + ".atlas"
		if not ResourceLoader.exists(atlas_path):
			bad += 1
			print("NO ATLAS ", p)
			continue
		var data := SpineSkeletonDataResource.new()
		data.atlas_res = load(atlas_path)
		data.skeleton_file_res = load(p)
		if not data.is_skeleton_data_loaded():
			bad += 1
			print("FAIL ", p)
	print("spines=%d failed=%d" % [_files.size(), bad])
	print("RESULT ", "OK" if bad == 0 else "ISSUES")
	quit(1 if bad else 0)
