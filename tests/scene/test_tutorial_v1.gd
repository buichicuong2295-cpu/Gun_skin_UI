## The version 1 room tutorial offline (TutorialData.onInfoResponseV1): in an offline room the layer over the game
## frame walks every step (hint shoot / gold / fish, change gun + the big gun hint, catch a fish, gift items); each
## step's mascot (co_giao_tien_ca, FIXED_POSITION: the centre of the window-sized layer) + its callout are checked
## on screen and shot; the gold step's arrow by my gold (RoomScene.getTutorialStep02Config); the gift step's popup lists
## my FREEMODE items (SpriteListFistItem: ButtonItemSkill icon + amount, 80 px grid, a tap shows the description),
## OK -> the end; the items stay in the room's item bar.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_tutorial_v1.gd [shot_dir]
## A tall screen: RUNNER_WINDOW=585x1266 (and SAFE_AREA=<top>,<bottom> for the letterbox)
extends Node

const V1A := TutorialData.V1_ACTION

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


## the hint steps' report-and-next times are long: the test walks steps 1-4 itself (a stale timer would skip the gift)
func _steps() -> Array:
	return [
		{"action": V1A.HINT_SHOOT, "value": 0, "time": 300},
		{"action": V1A.HINT_GOLD, "value": 0, "time": 300},
		{"action": V1A.HINT_FISH, "value": 0, "time": 300},
		{"action": V1A.CHANGE_GUN, "value": 10, "time": 300},
		{"action": V1A.CATCH_FISH, "value": RoomConstants.FishType.FISH_CAXANH, "time": 0},
		{"action": V1A.GIFT_ITEM, "value": 0, "time": 0},
	]


## the mascot is in the middle of the visible screen, its callout (tail on the mascot) fully on screen
func _checkMascot(layer: NewTutorialLayer, step: String) -> void:
	var vr := get_viewport().get_visible_rect()
	var m := layer.nodeMascot
	_check(step + ": mascot shown", m.visible and m.is_visible_in_tree())
	var c := (layer.mascotCaNoc as Control).get_global_rect().get_center()
	var want := vr.get_center()
	# the idle bob moves the node 10 px up / down
	_check(step + ": mascot at the centre of the screen %s (want %s)" % [c, want], absf(c.x - want.x) < 2 and absf(c.y - want.y) < 14)
	var f := layer.nocCallout.frame.get_global_rect()
	_check(step + ": callout on screen %s in %s" % [f, vr], vr.grow(1).encloses(f))


## step 1: the arrow at (130, 80) of the layer (my chair bottom left), turned 90 (pointing down at my gold)
func _checkGoldArrow(layer: NewTutorialLayer, room: RoomScene) -> void:
	var arrow := layer.find_child("arrow", false, false) as Control
	_check("gold arrow", arrow != null)
	if arrow == null:
		return
	var cfg := room.getTutorialStep02Config()
	_check("gold arrow config %s" % cfg, cfg["x"] == 130.0 and cfg["y"] == 80.0 and cfg["rotation"] == 90.0)
	var tip := arrow.get_global_transform() * arrow.pivot_offset
	var want := layer.get_global_transform() * layer._cc(130, 80)
	# it bobs 25 px up / down
	_check("gold arrow at %s (want %s)" % [tip, want], absf(tip.x - want.x) < 2 and absf(tip.y - want.y) < 26 * layer.get_global_transform().get_scale().y + 1)
	_check("gold arrow turned 90", is_equal_approx(arrow.rotation_degrees, 90))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	if _shots != "":
		var ws := get_window().size
		_shots = _shots.path_join("tut_v1_%dx%d" % [ws.x, ws.y])
		DirAccess.make_dir_recursive_absolute(_shots)
	if OS.get_environment("SAFE_AREA") != "":
		SafeArea.applyLetterbox()
		await get_tree().process_frame
	var td := TutorialData.getInstance()
	td.clearLogin()
	# the newbie's FREEMODE items (the server's inventory)
	var im := ItemsManager.getInstance()
	im.clear()
	var gifts := {ItemConstants.ITEM_ID.TRACKER: 5, ItemConstants.ITEM_ID.FREEZE: 3, ItemConstants.ITEM_ID.SPEED_UP: 2}
	for id in gifts:
		im.addItemInventoryAmount(id, gifts[id], -1, true)
	var uid := 787000 + randi() % 1000
	LobbyModule.getInstance().myUserInfo = {"userId": uid, "gold": 30000, "ticket": 0, "medal": 0, "avatar": "", "level": 1, "levelReborn": 0}
	td.onInfoResponseV1(true, false, -1, _steps())
	_check("in the version 1 tutorial, step 0", td.inTutorialV1() and td.getStepV1() == 0 and td.getStepsV1().size() == 6)

	var room := RoomScene.new()
	get_tree().root.add_child.call_deferred(room)
	await get_tree().process_frame
	get_tree().current_scene = room
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": uid, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 30000, "gunPower": 1, "level": 1}]
	room.onZoneInfo(z)
	room.checkForNew()
	await get_tree().create_timer(0.6).timeout
	for p in room.find_children("*", "PopupInformWithEmo", false, false):
		(p as PopupInformWithEmo).onBtnOkClicked()
	await get_tree().create_timer(2.0).timeout  # setMySeat: the tutorial after the 2.4 s flight intro
	var layer := room.imageInGame.get_node_or_null("_tutorialLayer") as NewTutorialLayer
	_check("version 1 layer in the game frame", layer != null and TutorialManager.getInstance().getLayerTut() == layer)
	if layer == null:
		return _fail
	var vr := get_viewport().get_visible_rect()
	_check("layer covers the visible screen %s (%s)" % [layer.get_global_rect(), vr],
		layer.get_global_rect().position.distance_to(vr.position) < 1 and layer.get_global_rect().size.distance_to(vr.size) < 1)

	# step 0: hint shoot (the hand + touch bubbles at (0.5, 0.3)), after TUT_DELAY
	await get_tree().create_timer(TutorialData.V1_CONFIG.TUT_DELAY + 0.7).timeout
	_check("step 0 running", td.getStepV1() == 0)
	var hand := layer.find_child("hand", false, false) as Control
	_check("shoot hand", hand != null)
	if hand:
		var tip := hand.get_global_transform() * hand.pivot_offset
		var want := vr.position + Vector2(vr.size.x * 0.5, vr.size.y * 0.7)
		_check("hand pressing at (0.5, 0.3) of the screen %s (want %s)" % [tip, want], tip.distance_to(want) < 2)
	_checkMascot(layer, "step 0 hint shoot")
	await _shot("v1_0_hint_shoot")

	var names := ["", "v1_1_hint_gold", "v1_2_hint_fish", "v1_3_change_gun"]
	for i in range(1, 4):
		layer.run(i)
		await get_tree().create_timer(0.6).timeout
		_checkMascot(layer, "step %d" % i)
		if i == 1:
			_checkGoldArrow(layer, room)
		await _shot(names[i])
	# change gun: the big gun hint after HINT_TIME_GUN
	await get_tree().create_timer(TutorialData.V1_CONFIG.HINT_TIME_GUN).timeout
	_checkMascot(layer, "step 3 big gun hint")
	await _shot("v1_3b_big_gun_hint")

	# catch fish: the mascot once the fish appears
	layer.run(4)
	await get_tree().create_timer(TutorialData.V1_CONFIG.HINT_TIME_GUN + 0.2).timeout
	_check("catch fish: mascot waits for the fish", not layer.nodeMascot.visible)
	layer.onFishAppear(RoomConstants.FishType.FISH_CAXANH)
	await get_tree().create_timer(0.6).timeout
	_checkMascot(layer, "step 4 catch fish")
	await _shot("v1_4_catch_fish")
	layer.onFishCaught(RoomConstants.FishType.FISH_CAXANH)

	# gift items: after DELAY_AFTER_CATCH_FISH the popup with my FREEMODE items where the emoticon was
	await get_tree().create_timer(TutorialData.V1_CONFIG.DELAY_AFTER_CATCH_FISH + 0.8).timeout
	_check("step 5 gift item (%d)" % td.getStepV1(), td.getStepV1() == 5)
	var want := im.getItemsInventoryByCategory(ItemConstants.CATEGORY.FREEMODE, true)
	var popup: PopupInformWithEmo = null
	for p in get_tree().root.find_children("*", "PopupInformWithEmo", true, false):
		if p.find_child("SpriteListFistItem", true, false):
			popup = p
	_check("gift popup with the item list", popup != null)
	if popup:
		var list := popup.find_child("SpriteListFistItem", true, false) as SpriteListFistItem
		var btns := list.get_children().filter(func(c): return c is ButtonItemSkill)
		_check("gift items: %d buttons (want %d)" % [btns.size(), want.size()], btns.size() == want.size() and want.size() == gifts.size())
		var panel := popup.imagePannel.get_global_rect()
		var centre := Vector2.ZERO
		for i in btns.size():
			var b: ButtonItemSkill = btns[i]
			var d: ItemData = want[i]
			_check("gift %d: item %d x%d (want %d x%d), icon" % [i, b.itemId, int(b.getAmount()), d.getId(), int(d.getAmount())],
				b.itemId == d.getId() and int(b.getAmount()) == int(d.getAmount()) and b.texture_normal != null)
			_check("gift %d: amount text '%s'" % [i, b.item.labelQuantity.text],
				b.item.labelQuantity.text.contains(str(int(d.getAmount()))))
			var r := b.get_global_rect()
			_check("gift %d inside the popup panel %s in %s" % [i, r, panel], panel.encloses(r))
			centre += r.get_center()
			if i > 0:
				var gap: float = r.get_center().x - btns[i - 1].get_global_rect().get_center().x
				_check("gift %d: 80 px after the previous (%.1f)" % [i, gap / list.get_global_transform().get_scale().x], absf(gap / list.get_global_transform().get_scale().x - 80) < 0.5)
		centre /= maxf(1, btns.size())
		var emoC := popup.imageEmo.get_global_rect().get_center()
		_check("gift row centred on the emoticon place %s (want %s)" % [centre, emoC], centre.distance_to(emoC) < 2)
		_check("no emoticon", not popup.imageEmo.visible)
		await _shot("v1_5_gift_items")
		# a tap shows the item's description, a 2nd tap on it hides it
		var b0: ButtonItemSkill = btns[btns.size() - 1]
		b0.button_down.emit()
		b0.button_up.emit()
		await get_tree().create_timer(0.4).timeout
		var tip := list._tip
		_check("tap: the description tip '%s'" % tip.text.text, tip.visible and tip.text.text == im.getItemConfig(b0.itemId).getDescription())
		_check("tap: the item is not used (amount %d)" % int(im.getItemAmount(b0.itemId)), int(im.getItemAmount(b0.itemId)) == gifts[b0.itemId])
		await _shot("v1_5b_gift_item_tip")
		b0.button_down.emit()
		b0.button_up.emit()
		await get_tree().create_timer(0.5).timeout
		_check("2nd tap hides the tip", not tip.visible)
		popup.onBtnOkClicked()
		await get_tree().create_timer(0.6).timeout
		_check("OK: the tutorial goes past the gift step (%d)" % td.getStepV1(), td.getStepV1() == 6)
		_check("OK: the popup is gone", not is_instance_valid(popup) or not popup.is_visible_in_tree())
	# the gifts are in the room's item bar
	var bar := room.guiSkillItemList
	var ids := []
	if bar:
		for b in bar.listSkills:
			if is_instance_valid(b):
				ids.append((b as ButtonItemSkill).itemId)
	for id in gifts:
		_check("item %d in the room item bar %s" % [id, ids], ids.has(id))
	await _shot("v1_6_after_gift")

	room.queue_free()
	await get_tree().process_frame
	td.clearLogin()
	return _fail
