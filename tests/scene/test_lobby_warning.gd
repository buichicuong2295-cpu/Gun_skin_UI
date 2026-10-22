## Lobby warning offline: REFUND_WARNING (a message) -> on the first lobby enter, PopupInstruction titled "warning",
## once (the message is consumed).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_lobby_warning.gd [shot_dir]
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
	lm.getMyUserInfo()["userId"] = 781000 + randi() % 1000
	var p := OutPacket.new(PacketId.REFUND_WARNING)
	p.putByte(1)
	p.putShort(PacketId.REFUND_WARNING)
	p.putByte(0)
	p.putString("Tài khoản của bạn đã hoàn tiền giao dịch. Vui lòng liên hệ CSKH nếu cần hỗ trợ.")
	_check("warning handled", lm.onGameMessage(PacketId.REFUND_WARNING, p.getData()))
	_check("message kept", str(lm.getData().get("warningMessage", "")).begins_with("Tài khoản"))
	lm.getData()["timesEnterMenu"] = 0
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.6).timeout
	var popup: PopupInstruction = null
	for c in get_tree().current_scene.get_children():
		if c is PopupInstruction:
			popup = c
	_check("warning popup", popup != null and (popup.ui("_txtTitle") as Label).text == Localization.text("txt_warning"))
	_check("message consumed", str(lm.getData().get("warningMessage", "")) == "")
	await _shot("lobby_warning")
	return _fail
