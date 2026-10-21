## EventPopupBanner offline: the events running (Prophecy from a PROPHECY_INFO packet, Event35 / Event30 / Event33 /
## Event01-less data turned on) -> one banner each in EVENT_PRIORITY order, the popup height (3 at most), the
## countdown under a day, "play" opens the event and closes the popup without the hide callback.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_event_banner.gd [shot_dir|-]
extends Node

const EID := EventConstant.EVENT_ID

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


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var now := int(TimeUtil.now())
	ProphecyManager.getInstance().getNetwork().onGameMessage(ProtoCmd.PROPHECY_INFO, _proto(ProtoCmd.PROPHECY_INFO,
		"prophecy.ResponseProphecyInfo", {"limitPerDay": 3, "timeEnd": now + 86400 * 3, "theme": 2,
			"rollPacks": {1: {"price": 20000.0, "pointPerRoll": 1}}}))
	for d in [Event35Manager.getInstance().getData(), Event30Manager.getInstance().getData(),
			Event33Manager.getInstance().getData()]:
		d.setEnabled(true)
	Event35Manager.getInstance().getData().setEXP(now + 86400 * 2)
	Event30Manager.getInstance().getData().setEXP(now + 3600)
	Event33Manager.getInstance().getData().setEXP(now + 86400 * 5)

	var list := EventPopupBanner.getListEventAvailable()
	var ids := list.map(func(e): return int(e["id"]))
	_check("events in priority", ids == [EID.PROPHECY, EID.EVENT_30, EID.EVENT_33, EID.EVENT_35])

	var hidden := [false]
	var popup := EventPopupBanner.showPopup(func(): hidden[0] = true, "lobby")
	_check("popup", popup != null and EventPopupBanner.showPopup() == null)
	await get_tree().create_timer(0.8).timeout
	_check("banners", popup._eventsBanner.size() == 4)
	_check("fixed height (2.5 banners)", is_equal_approx(popup._imgPopup.size.y, EventConstant.POPUP_HEIGHT + 3 * 260 - 100)
		and popup._scrollList.scroll_enabled)
	var b30: EventPopupBanner.Banner = popup._eventsBanner[1]
	_check("countdown under a day", b30._ticking and b30._txtTime.text.begins_with("00:5") or b30._txtTime.text.begins_with("01:00"))
	var bP: EventPopupBanner.Banner = popup._eventsBanner[0]
	_check("prophecy banner", bP._txtTitle.visible and bP._txtTitle.text == Localization.text("txt_aladdin_title"))
	await _shot("event_banner_popup")

	# ── play: the event opens, the popup hides without its callback ──
	bP._onBtnPlayClicked()
	var shop := StreamPeerBuffer.new()  # an empty SHOP_PROPHECY shop info: the layer opens
	shop.big_endian = true
	for v in [[8, 0], [16, PacketId.SHOP_INFO], [8, 0], [8, ShopConstant.SHOP_TYPE.SHOP_PROPHECY], [8, 0], [8, 0], [8, 1],
			[8, 0], [32, 1], [8, 0]]:
		if v[0] == 8:
			shop.put_8(v[1])
		elif v[0] == 16:
			shop.put_16(v[1])
		else:
			shop.put_32(v[1])
	ShopModule.getInstance().onGameMessage(PacketId.SHOP_INFO, shop.data_array)
	await get_tree().create_timer(0.8).timeout
	_check("popup closed", not is_instance_valid(popup) or not popup.is_inside_tree())
	_check("no hide callback", not hidden[0])
	_check("prophecy opened", ProphecyManager.getInstance().getView() != null)

	# ── close: the hide callback runs ──
	ProphecyManager.getInstance().getView().queue_free()
	await get_tree().process_frame
	popup = EventPopupBanner.showPopup(func(): hidden[0] = true)
	await get_tree().create_timer(0.6).timeout
	popup._onBtnCloseClicked()
	await get_tree().create_timer(0.6).timeout
	_check("close -> callback", hidden[0])
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return 0 if _fail == 0 else 1
