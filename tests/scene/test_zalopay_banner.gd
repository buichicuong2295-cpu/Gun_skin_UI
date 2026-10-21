## ZaloPay sale offline: ZALOPAY_PROMOTION (first pay list, offer ends in 3 h) -> the first lobby enter pops the
## -90% banner (at most twice a day) and the offer column gets the ZaloPay sale icon with the time left.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_zalopay_banner.gd [shot_dir]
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


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	var me := lm.getMyUserInfo()
	me["userId"] = 783000 + randi() % 1000
	me["level"] = 60
	for k in ["USE_EVENT_ZALOPAY", "USE_EVENT_ZALOPAY_1ST", "USE_EVENT_ZALOPAY_RE"]:
		SystemModule.GAME_FUNCTION[k] = true
	UserData.setNumberFromKey("ZaloPay_Popup", 0)
	var p := OutPacket.new(PacketId.ZALOPAY_PROMOTION)
	p.putByte(1)
	p.putShort(PacketId.ZALOPAY_PROMOTION)
	p.putByte(0)
	p.putInt(1)
	p.putInt(50000)
	p.putInt(45000)
	p.putInt(0)
	p.putInt(0)
	p.putInt(0)
	p.putInt(int(TimeUtil.now()) + 3 * 3600)
	ShopModule.getInstance().onGameMessage(PacketId.ZALOPAY_PROMOTION, p.getData())
	lm.getData()["timesEnterMenu"] = 0
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.6).timeout
	var lobby := get_tree().current_scene as LobbyLayer
	var banner := lobby.get_node_or_null(EventZalopayBanner.NAME[0]) as EventZalopayBanner
	_check("first enter: -90% banner", banner != null)
	_check("shown count today", int(UserData.getNumberFromKey("ZaloPay_Popup_Count", 0)) == 1)
	var icon := lobby.ui("_layoutOffer1").get_node_or_null("ZaloPayOfferFisrtPayIcon")
	_check("offer column: ZaloPay icon", icon != null)
	await _shot("zalopay_banner")
	if banner:
		banner._onBtnPayClicked()
		await get_tree().create_timer(0.6).timeout
	_check("pay hides the banner", lobby.get_node_or_null(EventZalopayBanner.NAME[0]) == null)
	await _shot("zalopay_icon")
	return _fail
