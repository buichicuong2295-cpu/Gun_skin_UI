extends Node

const Scope := preload("res://scripts/ica_skin_qa/skin_test_scope.gd")
const Progress := preload("res://scenes/event/skin_puzzle_demo/progress.gd")
const Art := preload("res://scenes/event/skin_puzzle_demo/variant_art.gd")
var failures: Array[String] = []
var checks := 0
var started := Time.get_ticks_msec()

func _ready() -> void:
	name = "HeadlessSkinQaDriver"
	Engine.time_scale = 4.0
	Engine.max_fps = 120
	GC.PROTOTYPE_SERVER = "http://127.0.0.1:8791"
	PrototypeQA.native_cookie = ""
	PrototypeQA._session_ready = false
	Progress._shared = Progress.new(ProjectSettings.globalize_path("res://qa_logs/ui-v2-verification-%d.cfg" % Time.get_ticks_usec()))
	Progress._shared_user_id = 1
	get_tree().root.add_child.call_deferred(load("res://scenes/main.tscn").instantiate())
	await _until(func(): return ScreenMgr.getCurScreenId() == ScreenMgr.SCREEN_ID.LOBBY, "guest reaches the new wardrobe", 60000)
	var hub = ScreenMgr.getCurrScreen()
	if not is_instance_valid(hub) or hub.get_script() != load("res://scripts/ica_skin_qa/skin_test_hub.gd"):
		_finish()
		return
	_check(hub.find_children("Collection_*", "Button", true, false).size() == Scope.collections().size(), "only scoped base collections appear")
	_check(not hub._guide, "guide does not open automatically")
	hub._toggle_guide()
	_check(hub._guide and hub.find_children("GuideDone", "Button", true, false).size() == 1, "guide uses the same screen with three illustrated steps")
	hub._toggle_guide()
	PrototypeQA._join_room()
	await _until(func(): return is_instance_valid(RoomScene.instance) and is_instance_valid(RoomScene.instance.myGun), "fresh guest can hunt before buying any outfit", 60000)
	await _shoot_fish(RoomScene.instance, false)
	RoomModule.getInstance().sendIngameLeaveZone(true)
	await _until(func(): return ScreenMgr.getCurScreenId() == ScreenMgr.SCREEN_ID.LOBBY, "fresh guest returns directly to the event")
	hub = ScreenMgr.getCurrScreen()
	for i in 30:
		PrototypeQA._send("pearls", 0)
	await _until(func(): return hub.progress.pearl_total() >= 30000, "pearl cheat updates the visible model", 6000)
	hub._select_collection("swords")
	ItemsManager.getInstance().addItemInventory(30050, ItemData.create(30050, 1, -1), true)
	var stale_attempts := 0
	while not hub.progress.is_complete(0) and stale_attempts < 100:
		hub.primary_action()
		await _until(func(): return not hub._busy, "stale inventory fixture forges a genuine skin", 6000)
		stale_attempts += 1
	hub.primary_action()
	await _until(func(): return not hub._busy, "server rejection completes without a disconnected UI")
	await get_tree().process_frame
	_check(Net.getIsLoggedIn() and hub.progress.owns_variant("swords", 0) and hub.progress.equipped_variant("swords") == -1, "rejected equip keeps earned skin but restores the previously accepted costume")
	_check(not ItemsManager.getInstance().hasItem(30050), "authoritative inventory removes stale base ownership")
	PrototypeQA._send("bases", 0)
	await _until(func(): return ItemsManager.getInstance().hasItem(30050), "base weapon cheat grants scoped inventory")
	_check(not ItemsManager.getInstance().hasItem(123456), "unrelated base weapons are not granted")
	for entry in Scope.collections():
		var collection := str(entry["id"])
		print("[SkinQA_PHASE] ", collection)
		hub._select_collection(collection)
		await get_tree().process_frame
		_check(hub._cells.size() == 9, collection + " has nine selectable pieces")
		for index in Scope.variant_count(collection) - 1:
			hub._select_variant(index)
			hub._equip_selected(-1)
			await _until(func(): return not hub._busy, collection + " equips base weapon")
			_check(ItemSet.getMine().getGunSkin().getId() == Scope.base_id(collection), collection + " base matches accepted equipment")
			var tries := 0
			while not hub.progress.is_complete(index) and tries < 100:
				var before: int = hub.progress.pearl_total()
				hub.primary_action()
				if tries == 0:
					var selected: String = hub.collection
					hub._select_collection("swords" if selected != "swords" else "dragon")
					_check(hub.collection == selected, "collection cannot change during forge animation")
				await _until(func(): return not hub._busy, "forge effect completes", 6000)
				_check(hub.progress.pearl_total() < before, "forge spends displayed pearls once")
				tries += 1
			_check(hub.progress.count_pieces(index) == 9, collection + " completes nine pieces")
			hub.primary_action()
			await _until(func(): return not hub._busy, collection + " claims and equips in one action")
			_check(hub.progress.owns_variant(collection, index) and hub.progress.equipped_variant(collection) == index, collection + " saves claimed and equipped skin")
			await _layout_check(hub)
		var prestige := Scope.variant_count(collection) - 1
		hub._select_variant(prestige)
		hub.primary_action()
		await _until(func(): return not hub._busy, collection + " prestige claim completes")
		_check(hub.progress.equipped_variant(collection) == Progress.BOARD_COUNT, collection + " prestige is equipped")
		var before_reload: int = hub.progress.pearl_total()
		var reopened = Progress.new(hub.progress._save_path)
		_check(reopened.owns_variant(collection, Progress.BOARD_COUNT) and reopened.pearl_total() == before_reload, collection + " collected skin survives reopening save")
		PrototypeQA.selected_collection = collection
		PrototypeQA.selected_variant = prestige
		PrototypeQA._join_room()
		await _until(func(): return is_instance_valid(RoomScene.instance) and is_instance_valid(RoomScene.instance.myGun), "room opens for " + collection, 60000)
		await _until(func(): return RoomScene.instance.myGun.typeGunSkin == Scope.base_id(collection), "room receives accepted equipment", 10000)
		var room := RoomScene.instance
		var expected := Art.spine_gun_skin(collection, Progress.BOARD_COUNT)
		if expected.has("spine_skin"):
			_check(room.myGun.gun.get_costume_skin() == expected["spine_skin"], collection + " room uses correct animated prestige costume")
		else:
			_check(is_instance_valid(room.myGun.gun._event_skin_art) and room.myGun.gun._event_skin_art.visible, collection + " room uses its existing collected skin art")
		_check(not room.btnChat.visible and not room.btnScreenshot.visible and not room.guiSkillItemList.visible, "unrelated room controls are off: chat=%s camera=%s skills=%s" % [room.btnChat.visible, room.btnScreenshot.visible, room.guiSkillItemList.visible])
		_check(is_instance_valid(room._skinPuzzleIcon) and not is_instance_valid(room.iconQuest), "only skin feature icon remains in the room")
		_check(room.has_node("RoomSkinGoal"), "event and next action are visible through the room guidance control")
		await _shoot_fish(room, collection == "dragon")
		room.typeAutoFire = RoomScene.AUTO_FIRE_TYPE.AUTO_AIM
		PrototypeQA.open_wardrobe()
		_check(room.typeAutoFire == RoomScene.AUTO_FIRE_TYPE.NULL, "opening outfits stops background gold spending")
		var overlay := room.get_node("SkinTestHubOverlay")
		var overlay_hub := overlay.get_child(0)
		_check(overlay_hub.collection == collection and overlay_hub.in_room, "room reopens the same outfit context")
		overlay_hub.close()
		await get_tree().process_frame
		_check(RoomScene.instance == room, "closing outfits keeps the existing room")
		RoomModule.getInstance().sendIngameLeaveZone(true)
		await _until(func(): return ScreenMgr.getCurScreenId() == ScreenMgr.SCREEN_ID.LOBBY, "leaving returns directly to outfits", 15000)
		hub = ScreenMgr.getCurrScreen()
	_finish()

func _shoot_fish(room: RoomScene, boss: bool) -> void:
	if boss:
		PrototypeQA._send("boss", 0)
		await _until(func(): return room.fishManager.getAliveFish(20) != null, "QA boss appears in the actual room")
	else:
		await _until(func(): return not room.fishManager.liveFish.is_empty(), "fish appear in the actual room")
	var fish = room.fishManager.getAliveFish(20) if boss else room.fishManager.liveFish[0]
	if fish == null:
		return
	var horde: int = fish.hordeId
	var before: int = Progress.shared().pearl_total()
	for i in (20 if boss else 1):
		var bullet := 900000 + i
		RoomModule.getInstance().cmdSendIngameOpenFire(10, bullet, Vector2(320, 568), horde)
		RoomModule.getInstance().cmdSendIngameFire(horde, 1, bullet)
		await get_tree().create_timer(.06, true, false, true).timeout
	if boss:
		await _until(func(): return Progress.shared().pearl_total() > before, "catching a boss earns pearls through the real reward path")
	_check(Net.getIsLoggedIn(), "normal firing and hit responses preserve the room connection")

func _layout_check(hub: Control) -> void:
	for viewport_size in [Vector2(640,1136), Vector2(375,812), Vector2(480,852)]:
		hub.size = viewport_size
		hub._fit()
		await get_tree().process_frame
		var frame: Rect2 = hub._stage.get_global_rect()
		_check(frame.position.x >= -.1 and frame.end.x <= viewport_size.x + .1 and frame.end.y <= viewport_size.y + .1, "wardrobe fits portrait viewport " + str(viewport_size))
	hub.size = Vector2(640,1136)
	hub._fit()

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

func _finish() -> void:
	print("[SkinQA_RESULT] ", JSON.stringify({"checks":checks,"failures":failures,"elapsed_ms":Time.get_ticks_msec()-started,"screen_capture":false}))
	get_tree().quit(0 if failures.is_empty() else 1)
