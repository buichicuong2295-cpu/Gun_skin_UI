## Pinball (wheel) offline: PINBALL_ENTER -> WheelData + the screen (12 hole gifts, 3 multiples, milestone bar);
## orbits loaded; hold / release + PINBALL_SPIN -> the ball runs into the hole, the gift goes to the gold;
## the milestone passed -> its gift; milestone popup; leave.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_pinball.gd [shot_dir]
extends Node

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


func _send(cmd: int, type: String, msg: Dictionary) -> void:
	WheelNetworkHandler.getInstance().onGameMessage(cmd, _proto(cmd, "pinball." + type, msg))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 999009
	if not ScreenMgr.hasScreen(ScreenMgr.SCREEN_ID.WHEEL):
		ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.WHEEL, func(): return PinballLayer.new())
	if not ScreenMgr.hasScreen(ScreenMgr.SCREEN_ID.LOBBY):
		ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return Control.new())
	var gold := ItemConstants.ITEM_ID.GOLD
	var items := []
	for i in range(1, 13):
		var id := ItemConstants.ITEM_ID.GEM if i == 3 else gold
		items.append({"index": i, "itemID": id, "amount": 1000 * (13 - i) if id == gold else 5})
	var ms := []
	for i in 6:
		ms.append({"ID": i + 1, "milestone": 100 * (i + 1), "gifts": [{"itemId": gold, "amount": 5000 * (i + 1)}]})
	_send(ProtoCmd.PINBALL_ENTER, "ResponsePinballEnter", {"result": 1, "ticket": 1000, "gold": 50000, "ticketPerRound": 10,
		"items": items, "multiples": [1, 5, 10], "milestones": ms, "milestone": 95,
		"milestoneResetTime": int((TimeUtil.now() + 3600) * 1000)})
	await get_tree().create_timer(0.8).timeout
	var layer := WheelManager.getInstance().getWheelLayer() as PinballLayer
	_check("rating badge: the loose particular/rating.png", layer != null
		and (layer.ui("_imgRating") as TextureRect).texture == ResMgr.getTexture(Res.rating_png))
	var d := WheelData.getInstance()
	_check("enter: data + screen", layer != null and d.getWheelItems().size() == 12 and d.getCost() == 10 \
		and d.getMilestones().size() == 6)
	_check("table gifts, multiples, orbits", layer.table.getRewardWidgets().size() == 12 \
		and layer.getBetButtons().filter(func(b): return b.visible).size() == 3 and PinballConstants.isInitialized())
	_check("default multiple x5, milestone 95/100", d.getMultipleValue() == 5 and not layer.milestoneWidget.isMax() \
		and layer.milestoneWidget.getNearestGift() != null)
	await _shot("pinball")
	# the "i" icon (left of its 50x50 panel, on the wide _imgBg near its edge) opens the milestone popup
	var infoAt := (layer.milestoneWidget.n("_imgBtnInfo") as Control).get_global_rect().get_center()
	await _tap(infoAt)
	await get_tree().create_timer(1.0).timeout
	var infoPopup := get_tree().current_scene.get_node_or_null("PinballMsPopup")
	_check("tap the info icon: milestone popup", infoPopup != null)
	if infoPopup:
		infoPopup.queue_free()
		await get_tree().process_frame
	# hold, spin answer, release -> the ball to hole 7 (_reward1)
	layer._onTouchBtnPlayBegan()
	layer._sendPlayRequest()
	await get_tree().create_timer(0.4).timeout
	_send(ProtoCmd.PINBALL_SPIN, "ResponsePinballSpin", {"result": 1, "ticket": 950, "gold": 50000, "itemIndex": 7,
		"milestone": 145, "milestoneRewards": [1]})
	layer._onTouchBtnPlayEnded()
	await get_tree().create_timer(0.3).timeout
	_check("ball running", not layer.table.isPlaying() and layer.is_processing())
	await _shot("pinball_ball")
	var goldBefore := layer._currentGold
	await get_tree().create_timer(6.0).timeout
	_check("ball in the hole, gift to the gold", layer.table.isPlaying() and layer._currentGold > goldBefore)
	_check("milestone passed: 145/200", layer.milestoneWidget.getCurrent() >= 145 and d.getCurrentAccumulate() == 145)
	await _shot("pinball_after")
	layer.showMilestonesPopup()
	await get_tree().create_timer(1.0).timeout
	var popup := get_tree().current_scene.get_node_or_null("PinballMsPopup")
	_check("milestone popup", popup != null)
	if popup:  # the list's clip starts right under the line below the final milestone (no empty band)
		var lineBottom: float = (popup.ui("_imgLine") as Control).get_global_rect().end.y
		var listTop: float = popup._scrollView.get_global_rect().position.y
		_check("milestone list clipped at the line", absf(listTop - lineBottom) <= 2.0)
	await _shot("pinball_milestones")
	if popup:
		popup.queue_free()
	# progress inside the final milestone: the current-token badge stays on the final widget's bar
	var saved := d.getCurrentAccumulate()
	d.setCurrentAccumulate(550)
	await get_tree().process_frame
	layer.showMilestonesPopup()
	await get_tree().create_timer(1.0).timeout
	popup = get_tree().current_scene.get_node_or_null("PinballMsPopup")
	_check("milestone popup (final progress)", popup != null)
	await _shot("pinball_milestones_final")
	if popup:
		popup.queue_free()
	d.setCurrentAccumulate(saved)
	_send(ProtoCmd.PINBALL_LEAVE, "ResponsePinballLeave", {"ticket": 950, "gold": 60000})
	await get_tree().create_timer(0.5).timeout
	_check("left to the lobby", ScreenMgr.getCurScreenId() == ScreenMgr.SCREEN_ID.LOBBY)
	return _fail


func _tap(p: Vector2) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		e.position = get_tree().root.get_final_transform() * p
		e.global_position = e.position
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame
