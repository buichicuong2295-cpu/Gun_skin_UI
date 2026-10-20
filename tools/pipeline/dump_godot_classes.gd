## Dump Godot native class names (used by gen_proto_schema.js to avoid shadowing). Run: godot --headless --path . -s res://tools/pipeline/dump_godot_classes.gd -- <out.txt>
extends SceneTree
func _initialize() -> void:
	var names := ClassDB.get_class_list()
	names.sort()
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string("\n".join(names) + "\n")
	quit()
