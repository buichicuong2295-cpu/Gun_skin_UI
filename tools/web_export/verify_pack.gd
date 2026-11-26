extends SceneTree

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not ProjectSettings.load_resource_pack(args[0], true):
		push_error("Provide the exported pack and the verbose runtime log")
		quit(1)
		return
	var missing: Array[String] = []
	var media := {}
	for line in FileAccess.get_file_as_string(args[1]).split("\n"):
		if not line.begins_with("Loading resource: res://"):
			continue
		var resource := line.trim_prefix("Loading resource: ").get_slice(" ", 0)
		if resource.get_extension() in ["png", "jpg", "jpeg", "webp", "mp3", "ogg", "wav", "spine-json", "skel"]:
			media[resource] = true
	for resource in media:
		if FileAccess.file_exists(resource):
			continue
		var remap := ConfigFile.new()
		var metadata: String = resource + (".remap" if FileAccess.file_exists(resource + ".remap") else ".import")
		if remap.load(metadata) != OK:
			missing.append(resource)
			continue
		var found := false
		for key in remap.get_section_keys("remap"):
			if key.begins_with("path"):
				found = true
				if not FileAccess.file_exists(str(remap.get_value("remap", key))):
					missing.append(resource + " -> " + str(remap.get_value("remap", key)))
		if not found:
			missing.append(resource + " (no remap)")
	for resource in ["res://scenes/event/skin_puzzle_demo/card_demo.gd", "res://scenes/event/skin_puzzle_demo/lobby_icon.gd", "res://scenes/event/skin_puzzle_demo/variant_art.gd", "res://scenes/event/skin_puzzle_demo/touch_guide.gd", "res://scenes/event/skin_puzzle_demo/seal_board.gd", "res://scenes/event/skin_puzzle_demo/seal_gem.gdshader", "res://scenes/event/skin_puzzle_demo/seal_preview.gdshader"]:
		if not FileAccess.file_exists(resource) and not FileAccess.file_exists(resource + ".remap"):
			missing.append(resource)
	var config = JSON.parse_string(FileAccess.get_file_as_string("res://config_env.json"))
	if not config is Dictionary or config.get("PrototypeServer") != "auto" or config.get("ServerConnect") != "local":
		missing.append("Independent prototype connection config")
	var catalog = JSON.parse_string(FileAccess.get_file_as_string("res://protocol/skin_test_catalog.json"))
	if not catalog is Dictionary or catalog.get("collections", []).size() != 5:
		missing.append("Five collection catalog")
	for forbidden in ["res://tools/ica_skin_qa_server/.zdeploy.yml", "res://qa_logs/ui-v2-processes.json", "res://tests/scene/skin_qa_headless_driver.gd"]:
		if FileAccess.file_exists(forbidden):
			missing.append("Unexpected development file: " + forbidden)
	print("[SkinQA_PACK] ", JSON.stringify({"media":media.size(), "missing":missing, "screen_capture":false}))
	quit(0 if missing.is_empty() else 1)
