## Blind box offline: BLIND_BOX_INFO (box contents) -> info popup grid; BLIND_BOX_OPEN -> queued gacha popup (skip ->
## the gift shown, claim, flow done); exchange info + pieces -> exchange sent, BLINK_BOX_EXCHANGE -> combine popup;
## BLIND_BOX_QUICK_OPEN -> reward popup, its claim tap above the lobby popups added later; normal boxes in the inventory
## list -> quick open sent once logged in and the lobby is up, at once in a room after that.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_blind_box.gd [shot_dir]
extends Node


## captures the quick open requests
class StubNetwork extends BlindBoxManager.Network:
	var quickOpens: Array = []
	func sendQuickOpenBlindBox(boxes: Array) -> void:
		quickOpens.append(boxes)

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


static func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := Proto.encode(type, msg)
	var data := PackedByteArray([1, (cmd >> 8) & 0xFF, cmd & 0xFF, 0])
	var n := body.size()
	data.append_array(PackedByteArray([n & 0xFF, (n >> 8) & 0xFF, (n >> 16) & 0xFF, (n >> 24) & 0xFF]))
	data.append_array(body)
	return data


func _send(cmd: int, type: String, msg: Dictionary) -> bool:
	return BlindBoxManager.getInstance().getNetwork().onGameMessage(cmd, _proto(cmd, "blind_box." + type, msg))


## the info popup grid (JS CKTableViewDelegate): 3 columns centred in the clipped view, texts inside their cards
func _checkInfoLayout(info: BlindBoxInfoPopup) -> void:
	var cells := info.getCells()
	if cells.is_empty():
		return
	var view := info._scroll
	var left: float = cells[0].position.x - InventoryItemUI.SIZE.x * 0.5
	var right: float = cells[mini(2, cells.size() - 1)].position.x + InventoryItemUI.SIZE.x * 0.5
	_check("info grid centred (%.1f | %.1f)" % [left, view.size.x - right], absf(left - (view.size.x - right)) <= 1.0)
	_check("info grid clipped, inside the popup", view.clip_contents
		and view.position.y + view.size.y <= (info.ui("_imgPopup") as Control).size.y)
	var spill := []
	for cell in cells:
		var inv := (cell as Control).get_global_transform().affine_inverse()
		for n in ["_textName", "_txtATT", "_textExp"]:
			var t := cell.ui(n) as Control
			if not t.visible or t.text == "":
				continue
			var r: Rect2 = inv * t.get_global_rect()
			var w := 0.0  # one-line texts (the name, "Vĩnh viễn" / time left: CustomRichText): the drawn width
			var h := 0.0  # the attribute (a multi-line ck.Text box): the wrapped height
			if t is RichTextLabel:
				w = (t as RichTextLabel).get_content_width() * r.size.x / t.size.x  # in the cell's space
				if (t as RichTextLabel).get_line_count() > 1:
					w = INF
			else:
				h = TextUtils.wrappedHeight(t, t.text, r.size.x, Utility._settings(t).font_size)
			if r.position.x < -InventoryItemUI.SIZE.x * 0.5 - 0.5 or r.end.x > InventoryItemUI.SIZE.x * 0.5 + 0.5 \
					or w > r.size.x + 0.5 or h > r.size.y + 0.5:
				spill.append("%s %s %s w %.1f" % [cell.name, n, r, w])
	_check("info card texts fit their cards %s" % [spill], spill.is_empty())


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var im := ItemsManager.getInstance()
	var allSkins := im.getItemsConfigByCategories([ItemConstants.CATEGORY.GUN_SKIN])
	# 6 skins + the 7 longest names: > 9 cards, the grid scrolls
	var skins := allSkins.slice(0, 6)
	var longNames := allSkins.slice(6)
	longNames.sort_custom(func(a, b): return Localization.text(a.getName()).length() > Localization.text(b.getName()).length())
	skins.append_array(longNames.slice(0, 7))
	# the offline configs have no attributes: the server's eternal "+1% điểm xếp hạng" skins (the long names; cleared below)
	for c in skins.slice(6):
		c.addAttribute(ItemConstants.ATTRIBUTE_TYPE.ETERNAL_ITEM, 1)
		c.addAttribute(ItemConstants.ATTRIBUTE_TYPE.BONUS_RANKING_POINT, 1)
	var box := ItemConstants.ITEM_ID.BLIND_BOX_GUN
	var gifts := skins.map(func(c): return {"itemId": c.getId(), "amount": 7})
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	_check("info handled", _send(ProtoCmd.BLIND_BOX_INFO, "ResponseBlindBoxInfo", {"boxesInfo": [{"boxId": box, "rewards": gifts}]}))
	var m := BlindBoxManager.getInstance()
	_check("box contents", m.getBlindBoxData().getBoxInfo(box) != null and m.getBlindBoxData().getBoxInfo(box).getRewards().size() == skins.size())
	InventoryManager.getInstance().setNewSkinIds([skins[1].getId(), skins[7].getId()])  # the "new" tags
	var info := m.showBlindBoxInfoPopup(box) as BlindBoxInfoPopup
	await get_tree().create_timer(0.8).timeout
	InventoryManager.getInstance().setNewSkinIds([])
	_check("info popup grid", info != null and info.getCells().size() == skins.size())
	_checkInfoLayout(info)
	await _shot("blind_box_info")
	_check("info grid scrolls (%d cards)" % skins.size(), info._scroll.has_overflow())
	info._scroll.scroll_to_bottom()
	await _shot("blind_box_info_end")
	info.hide_popup()
	for c in skins.slice(6):
		c.clearAttributes()
	await get_tree().create_timer(0.5).timeout
	# open one box
	m.setPendingOpenBlindBox(true)
	_send(ProtoCmd.BLIND_BOX_OPEN, "ResponseOpenBlindBox", {"boxId": box, "rewards": [gifts[2]]})
	await get_tree().create_timer(3.5).timeout
	var pop := scene.get_node_or_null("BlindBoxOpenPopup") as BlindBoxOpenPopup
	_check("open popup, gacha rolling", pop != null and pop.isGachaRolling() and RewardOpeningQueueManager.getInstance().isBusy())
	await _shot("blind_box_gacha")
	# the box sprites of the open animation: the gun box keeps the default ones, the wings box has its own
	var step1 = pop.ui("_boxOpenAnim").find_child("step_1_1", true, false) if pop else null
	_check("gun box: default open-anim textures", step1 is Sprite2D and step1.texture == ResMgr.getTexture("blind_box_step_1.png"))
	var wingsPop := BlindBoxOpenPopup.new()
	wingsPop._boxOpenAnimBehavior.applyBoxId(ItemConstants.ITEM_ID.BLIND_BOX_WINGS)
	var anim: Node = wingsPop.ui("_boxOpenAnim")
	_check("wings box: wings open-anim textures", BlindBoxOpenAnimBehavior.getTextures(ItemConstants.ITEM_ID.BLIND_BOX_WINGS) 		== BlindBoxOpenAnimBehavior.WINGS_TEXTURES and (anim.find_child("step_1_1", true, false) as Sprite2D).texture 		== ResMgr.getTexture("blind_box_wings_step_1.png") and (anim.find_child("step_3_4", true, false) as Sprite2D).texture 		== ResMgr.getTexture("blind_box_wings_step_3.png"))
	wingsPop.free()
	pop._onSkipGachaPressed()
	await get_tree().create_timer(2.5).timeout
	_check("gift shown, claim", pop.getGifts().size() == 1 and pop.ui("_btnClaim").visible)
	await _shot("blind_box_result")
	pop.collectItems()
	await get_tree().create_timer(3.0).timeout
	_check("flow done", not is_instance_valid(pop) and not RewardOpeningQueueManager.getInstance().isBusy() \
		and not m.isPendingOpenBlindBox())
	# pieces -> exchange
	var pieces := im.getItemsConfigByCategories([ItemConstants.CATEGORY.BB_GUN_PIECE])
	if pieces.size() > 0:
		_send(ProtoCmd.BLINK_BOX_EXCHANGE_INFO, "ResponseBlindBoxExchangeInfo", {"blindBoxExchanges": [
			{"fragmentId": pieces[0].getId(), "quantity": 10, "boxId": box}]})
		_check("not enough pieces: kept", not m.interceptAddItem(pieces[0].getId(), 5))
		_check("enough pieces: exchanged", m.interceptAddItem(pieces[0].getId(), 10) and m.isPendingOpenBlindBox())
	_send(ProtoCmd.BLINK_BOX_EXCHANGE, "ResponseBlindBoxExchange", {"boxIdReceived": box})
	await get_tree().create_timer(0.5).timeout
	_check("combine popup", scene.get_node_or_null("BlindBoxCombinePopup") != null)
	await _shot("blind_box_combine")
	await get_tree().create_timer(4.0).timeout
	_check("combine closed, flow done", scene.get_node_or_null("BlindBoxCombinePopup") == null and not m.isPendingOpenBlindBox())
	# quick open
	_send(ProtoCmd.BLIND_BOX_QUICK_OPEN, "ResponseQuickOpenBlindBox", {"boxes": [{"boxId": box, "boxAmount": 3}],
		"rewards": [gifts[0], gifts[1], gifts[3]]})
	await get_tree().create_timer(0.8).timeout
	var rp := scene.get_node_or_null("BlindBoxRewardPopup") as BlindBoxRewardPopup
	_check("reward popup: 3 items", rp != null and rp.getItems().size() == 3)
	await _shot("blind_box_reward")
	# login: the lobby's popups (check-in, offers: PopupManager z 100, a full-screen bgr) come after the reward popup
	# (z 1000, drawn above them): Godot input goes by the tree order, the claim tap must still reach the popup
	var blocker := Control.new()
	blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	var blocked := [0]
	blocker.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: blocked[0] += 1)
	PopupManager.showLayer(blocker, "LobbyPopupAfter")
	var lobbyIcon := Control.new()  # a lobby widget added later (z 0)
	lobbyIcon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.add_child(lobbyIcon)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("reward popup input above the later popups", rp.get_index() > blocker.get_index() 		and rp.get_index() > lobbyIcon.get_index())
	var btn := rp._btnClaim
	_check("claim button shown", btn.is_visible_in_tree() and btn.scale.x > 0.5)
	var p := btn.get_global_transform_with_canvas() * (btn.size * 0.5)
	await _tap(p)
	_check("claim tap reaches the popup (not the lobby popup under it)", blocked[0] == 0 and rp._isReadyForCollect)
	await get_tree().create_timer(3.0).timeout
	_check("reward popup closed, queue free", not is_instance_valid(rp) and not RewardOpeningQueueManager.getInstance().isBusy())
	blocker.queue_free()
	lobbyIcon.queue_free()
	# normal boxes (BB_NORMAL) hold unknown gifts: the inventory list asks the server to open them, after the lobby
	var stub := StubNetwork.new()
	var realNet := m._network
	m._network = stub
	var white := ItemConstants.ITEM_ID.BLIND_BOX_WHITE
	var green := ItemConstants.ITEM_ID.BLIND_BOX_GREEN
	var tm := TutorialManager.getInstance()
	var wasLoggedIn := Net.getIsLoggedIn()
	var prevScreen = ScreenMgr._current
	# login: the inventory list comes before the lobby's first load (no user info yet, the login screen up)
	Net.setIsLoggedIn(true)
	tm._firstLoadResDone = false
	ScreenMgr._current = scene
	LobbyModule.getInstance().cmdReceiveInventory({"simpleItems": [{"itemId": white, "quantity": 3},
		{"itemId": green, "quantity": 1}]})
	await get_tree().create_timer(0.2).timeout
	_check("quick open waits for the lobby's first load", stub.quickOpens.is_empty())
	tm._firstLoadResDone = true  # user info -> the lobby; its scene is not the current one yet (change_scene deferred)
	ScreenMgr._current = Control.new()
	await get_tree().create_timer(0.6).timeout
	_check("quick open waits for the lobby scene", stub.quickOpens.is_empty())
	ScreenMgr._current.free()
	ScreenMgr._current = scene  # the lobby scene is up
	await get_tree().create_timer(0.7).timeout
	var sent: Array = stub.quickOpens[0] if stub.quickOpens.size() == 1 else []
	_check("quick open sent: 3 white + 1 green", sent.size() == 2 and sent.has({"boxId": white, "boxAmount": 3}) 		and sent.has({"boxId": green, "boxAmount": 1}))
	# later, in a free-mode room (not the lobby): an Event16 exchange gives a box -> opened at once, the popup in the room
	stub.quickOpens = []
	LobbyModule.getInstance().cmdReceiveInventory({"simpleItems": [{"itemId": white, "quantity": 1}]})
	_check("in a room: quick open sent at once", stub.quickOpens.size() == 1 and stub.quickOpens[0] == [{"boxId": white, "boxAmount": 1}])
	_send(ProtoCmd.BLIND_BOX_QUICK_OPEN, "ResponseQuickOpenBlindBox", {"boxes": [{"boxId": white, "boxAmount": 1}],
		"rewards": [gifts[4]]})
	await get_tree().create_timer(0.8).timeout
	var roomRp := scene.get_node_or_null("BlindBoxRewardPopup") as BlindBoxRewardPopup
	_check("in a room: the reward popup shows", roomRp != null and roomRp.getItems().size() == 1)
	Net.setIsLoggedIn(wasLoggedIn)  # (offline: no packets on close)
	if roomRp:
		roomRp.queue_free()
	await get_tree().process_frame
	stub.quickOpens = []
	m.setPendingOpenBlindBox(true)
	m.checkAndQuickOpenBlindBox()
	_check("pending open: no quick open", stub.quickOpens.is_empty())
	m.setPendingOpenBlindBox(false)
	m._network = realNet
	ScreenMgr._current = prevScreen
	return _fail


## a tap (press + release) at p, as the GUI gets it
func _tap(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		get_viewport().push_input(e, true)
		await get_tree().process_frame
