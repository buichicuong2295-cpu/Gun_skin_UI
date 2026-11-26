extends Node

const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const Art := preload("res://scenes/event/skin_puzzle_demo/variant_art.gd")
const Catalog := preload("res://scenes/event/skin_puzzle_demo/card_demo.gd")
const Entry := preload("res://scenes/event/skin_puzzle_demo/lobby_icon.gd")
const Guide := preload("res://scenes/event/skin_puzzle_demo/touch_guide.gd")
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
	_check(get_tree().root.find_children("SkinTouchGuide", "Control", true, false).is_empty(), "guide does not open on login")
	await _test_intro()
	PrototypeQA._send("bases", 0)
	PrototypeQA._send("pearls", 0)
	await _until(func(): return ItemsManager.getInstance().hasItem(30050) and Progress.shared().pearl_total() >= 1000, "original cheat grants QA inventory")
	for collection in ["dragon", "carrot", "swords", "duck", "trickster"]:
		print("[SkinQA_PHASE] classic ", collection)
		Entry.open_collection_shop()
		var lobby := ScreenMgr.getCurrScreen()
		var catalog := lobby.get_node("SkinPuzzleCatalog")
		_check(catalog.get_script() == Catalog and catalog.catalog_only, "original catalog used for " + collection)
		catalog._touch_guide.finish_intro()
		catalog._touch_guide.refresh()
		await _guide_layout(catalog)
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
		await get_tree().process_frame
		board._touch_guide.refresh()
		_check(board._touch_guide.step in ["piece", "continue"], "guide points to a real unopened card")
		await _guide_layout(board)
		_check(board._piece_buttons.size() == 9, "nine original card buttons remain")
		_check(is_instance_valid(board._forge_panel) and is_instance_valid(board._reward), "original forge and reward overlays remain")
		board._show_forge(0)
		board._touch_guide.refresh()
		_check(board._touch_guide.step == "forge" and board._touch_guide.target == board._forge_action, "guide points to the actual forge button")
		await _guide_layout(board)
		var wallet: int = board._progress._pearls
		board._progress._pearls = 0
		board._refresh_forge()
		board._touch_guide.refresh()
		_check(board._touch_guide.step == "need_pearls" and board._touch_guide.target == board._forge_sources_button, "insufficient pearls guide to sources instead of a disabled forge")
		board._show_pearl_sources()
		board._touch_guide.refresh()
		_check(board._touch_guide.step == "pearls" and board._touch_guide.target.get_meta("touch_guide") == "hunt", "pearl source hint points to working boss hunt")
		board._pearl_sources.hide()
		board._progress._pearls = wallet
		board._refresh_forge()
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
		await _until(func(): return not board._busy, "nine-card reveal finishes before reward guidance")
		board._show_reward()
		await _until(func(): return board._reward.visible and not board._reward_claim.disabled, "original reward becomes claimable")
		board._touch_guide.refresh()
		_check(board._touch_guide.step == "claim", "nine cards guide to the original reward claim button")
		await _guide_layout(board)
		board._reward_claim.pressed.emit()
		_check(board._progress.owns_variant(collection, 0), "original skin claim succeeds")
		board._touch_guide.refresh()
		_check(board._touch_guide.step == "claimed", "newly claimed skin has a direct route to its existing equipment screen")
		var costume := Art.spine_gun_skin(collection, 0)
		var base_id := 20997 if collection == "dragon" else Progress.gun_collection_item(collection)
		var art: Texture2D = costume.get("art", Art.DRAGONS[0])
		if costume.is_empty():
			for group in Art.GUN_SKIN_SETS:
				if group[1] == collection:
					art = Art.gun_skin_art(group[2][0][1])
		board._show_gun_skin_closeup(art, collection, -1, collection, 0)
		await _until(func(): return not board._busy, "skin preview is ready for its equipment hint")
		board._touch_guide.refresh()
		_check(board._touch_guide.step == "equip", "owned skin guides to equipment")
		await _guide_layout(board)
		var clicked := false
		for button in board._gun_skin_closeup.find_children("*", "Button", true, false):
			if button.text == "Trang bị":
				button.pressed.emit()
				clicked = true
				break
		_check(clicked and board._progress.equipped_variant(collection) == 0, "original equip button equips the earned skin")
		board._touch_guide.refresh()
		_check(board._touch_guide.step == "ready", "equipped skin guides into the room")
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

func _test_intro() -> void:
	Entry.open_collection_shop()
	var catalog := ScreenMgr.getCurrScreen().get_node("SkinPuzzleCatalog")
	await get_tree().process_frame
	var guide: Control = catalog._touch_guide
	guide.refresh()
	_check(is_instance_valid(guide.intro) and guide.intro.visible, "feature starts a short visual preview")
	_check(not is_instance_valid(catalog._entry_guide), "automatic flow does not reopen the full text poster")
	var before: int = Progress.shared().pearl_total()
	await _guide_layout(catalog)
	guide.finish_intro()
	guide.refresh()
	_check(guide.step == "collection" and is_instance_valid(guide.target), "first hint points to an existing collection banner")
	await _guide_layout(catalog)
	for child in guide.target.get_children():
		if child is Button:
			child.pressed.emit()
			break
	guide.refresh()
	_check(guide.step == "upgrade" and is_instance_valid(guide.target), "touching banner advances to original upgrade button")
	await _guide_layout(catalog)
	catalog._show_guide(catalog._stage)
	guide.refresh()
	_check(not guide.visible and is_instance_valid(catalog._entry_guide), "question-mark poster remains available without overlapping touch guide")
	Guide.restart(catalog)
	await get_tree().process_frame
	guide.refresh()
	_check(guide.visible, "touch guidance can be replayed from the poster")
	guide.finish()
	_check(not guide.visible and not guide.journey.active, "skip hides the guidance")
	_check(Progress.shared().pearl_total() == before, "preview and skipping never spend or grant pearls")
	var saved := ConfigFile.new()
	saved.load(guide.journey.save_path)
	_check(bool(saved.get_value("guide", "finished", false)), "skip is remembered per profile")
	saved.set_value("guide", "finished", false)
	saved.save(guide.journey.save_path)
	guide.journey.active = true
	guide.journey.intro_seen = true
	catalog.queue_free()
	await get_tree().process_frame

func _guide_layout(catalog: CanvasLayer) -> void:
	catalog._root.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	for dimensions in [Vector2(640,1136), Vector2(375,812), Vector2(480,852)]:
		catalog._root.size = dimensions
		catalog._fit_stage()
		await get_tree().process_frame
		var guide: Control = catalog._touch_guide
		guide.refresh()
		await get_tree().process_frame
		var panel: Control = guide.intro if is_instance_valid(guide.intro) and guide.intro.visible else guide.bubble
		var bounds := panel.get_rect()
		_check(Rect2(Vector2.ZERO, Vector2(640,1136)).encloses(bounds), "guide stays inside phone stage " + str(dimensions))
		var physical := panel.get_global_rect()
		_check(physical.position.x >= -1 and physical.end.x <= dimensions.x+1 and physical.end.y <= dimensions.y+1, "guide stays inside phone viewport " + str(dimensions))
		for label in panel.find_children("*", "Label", true, false):
			_check(label.size.y + 1 >= label.get_minimum_size().y, "guide labels fit without clipping")
		for button in panel.find_children("*", "Button", true, false):
			if button.visible:
				_check(button.get_global_rect().size.y >= 43, "guide buttons remain easy to tap on a phone")
		if panel == guide.bubble and is_instance_valid(guide.target):
			_check(not bounds.intersects(guide.focus_rect), "guide bubble does not cover its action")
		for image in panel.find_children("*", "TextureRect", true, false):
			_check(image.expand_mode == TextureRect.EXPAND_IGNORE_SIZE and image.size.y < 500, "guide art respects its display frame")
		_check(guide.mouse_filter == Control.MOUSE_FILTER_IGNORE, "guidance leaves the original controls interactive")
	catalog._root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catalog._fit_stage()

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
