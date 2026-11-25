extends Node

const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const Art := preload("res://scenes/event/skin_puzzle_demo/variant_art.gd")
const Catalog := preload("res://scenes/event/skin_puzzle_demo/card_demo.gd")
const Entry := preload("res://scenes/event/skin_puzzle_demo/lobby_icon.gd")
var failures: Array[String] = []
var checks := 0
var started := Time.get_ticks_msec()

func _ready() -> void:
	Engine.time_scale = 4.0
	Engine.max_fps = 120
	GC.PROTOTYPE_SERVER = "http://127.0.0.1:8791"
	PrototypeQA.native_cookie = ""
	PrototypeQA._session_ready = false
	Progress._shared = Progress.new(ProjectSettings.globalize_path("res://qa_logs/classic-verification-%d.cfg" % Time.get_ticks_usec()))
	Progress._shared_user_id = 1
	Catalog._catalog_intro_shown = true
	get_tree().root.add_child.call_deferred(load("res://scenes/main.tscn").instantiate())
	await _until(func(): return ScreenMgr.getCurrScreen() is LobbyLayer, "original lobby opens", 60000)
	PrototypeQA._send("bases", 0)
	PrototypeQA._send("pearls", 0)
	await _until(func(): return ItemsManager.getInstance().hasItem(30050) and Progress.shared().pearl_total() >= 1000, "original cheat grants QA inventory")
	for collection in ["dragon", "carrot", "swords", "duck", "trickster"]:
		print("[SkinQA_PHASE] classic ", collection)
		Entry.open_collection_shop()
		var lobby := ScreenMgr.getCurrScreen()
		var catalog := lobby.get_node("SkinPuzzleCatalog")
		_check(catalog.get_script() == Catalog and catalog.catalog_only, "original catalog used for " + collection)
		catalog._open_collection(collection, 0)
		var board: CanvasLayer
		for child in catalog.get_children():
			if child is CanvasLayer and child.get_script() == Catalog:
				board = child
		_check(is_instance_valid(board), "original upgrade opens original board")
		if board == null:
			continue
		if is_instance_valid(board._entry):
			board._close_entry()
		_check(board._piece_buttons.size() == 9, "nine original card buttons remain")
		_check(is_instance_valid(board._forge_panel) and is_instance_valid(board._reward), "original forge and reward overlays remain")
		board._show_forge(0)
		var before: int = board._progress.pearl_total()
		board._on_forge_pressed()
		await _until(func(): return not board._busy, "original pearl flight and gold effect complete", 12000)
		_check(board._progress.pearl_total() < before, "original forge spends pearls")
		if board._forge_panel.visible:
			board._dismiss_forge()
		board._progress.add_universal_pearls(5000, "isolated verification")
		for piece in 9:
			var attempts := 0
			while not board._progress.has_piece(0, piece) and attempts < 20:
				board._progress.forge_piece(0, piece / 3, "classic-%s-%d-%d" % [collection, piece, attempts], piece)
				attempts += 1
		_check(board._progress.count_pieces(0) == 9, "original progress completes nine pieces")
		_check(board._progress.claim_skin(0), "original skin claim succeeds")
		var costume := Art.spine_gun_skin(collection, 0)
		var base_id := 20997 if collection == "dragon" else Progress.gun_collection_item(collection)
		var art: Texture2D = costume.get("art", Art.DRAGONS[0])
		if costume.is_empty():
			for group in Art.GUN_SKIN_SETS:
				if group[1] == collection:
					art = Art.gun_skin_art(group[2][0][1])
		board._show_gun_skin_closeup(art, collection, -1, collection, 0)
		var clicked := false
		for button in board._gun_skin_closeup.find_children("*", "Button", true, false):
			if button.text == "Trang bị":
				button.pressed.emit()
				clicked = true
				break
		_check(clicked and board._progress.equipped_variant(collection) == 0, "original equip button equips the earned skin")
		await get_tree().create_timer(.5, true, false, true).timeout
		catalog.queue_free()
		await get_tree().process_frame
		PrototypeQA._join_room()
		await _until(func(): return is_instance_valid(RoomScene.instance) and is_instance_valid(RoomScene.instance.myGun), "original room opens", 60000)
		var room := RoomScene.instance
		await _until(func(): return room.myGun.typeGunSkin == base_id, "room applies accepted equipment", 10000)
		_check(room.myGun.typeGunSkin == base_id, "original room receives equipped base")
		if costume.has("spine_skin"):
			_check(room.myGun.gun.get_costume_skin() == costume["spine_skin"], "original animated costume remains")
		else:
			_check(is_instance_valid(room.myGun.gun._event_skin_art), "original collected costume art remains")
		_check(is_instance_valid(room._skinPuzzleIcon), "original in-room skin icon remains")
		Entry.open_collection_shop()
		_check(room.has_node("SkinPuzzleCatalog"), "room opens original catalog")
		room.get_node("SkinPuzzleCatalog").queue_free()
		RoomModule.getInstance().sendIngameLeaveZone(true)
		await _until(func(): return ScreenMgr.getCurrScreen() is LobbyLayer, "return to original lobby", 15000)
	print("[SkinQA_RESULT] ", JSON.stringify({"checks": checks, "failures": failures, "elapsed_ms": Time.get_ticks_msec() - started, "screen_capture": false, "ui": "classic"}))
	get_tree().quit(0 if failures.is_empty() else 1)

func _until(predicate: Callable, description: String, timeout_ms := 8000) -> void:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_check(bool(predicate.call()), description)

func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
		push_error("[SkinQA] " + description)
