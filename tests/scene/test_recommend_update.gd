## Recommend update offline: RECOMMEND_UPDATE (a new version, a store link) -> the first lobby enter shows the update
## popup first in the queue (once per login); not forced it closes (tap outside / "update"), the queue goes on;
## forced nothing closes it. The DETECT / UPDATE request bytes.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_recommend_update.gd [shot_dir]
extends Node

const T := preload("res://tests/scene/test_friend_submenu.gd")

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


static func _answer(hasNew: bool, link: String, force: bool) -> PackedByteArray:
	return T.packet(PacketId.RECOMMEND_UPDATE, func(b: StreamPeerBuffer):
		b.put_8(1 if hasNew else 0)
		T.putString(b, link)
		b.put_8(1 if force else 0))


static func _release() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	return e


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = 783000 + randi() % 1000
	lm.getMyUserInfo()["level"] = 30
	lm.getData()["timesEnterMenu"] = 0
	PopupManager.clearOnLogin()
	var net := RecommendUpdateNetworkHandler.getInstance()
	var data := RecommendUpdateData.getInstance()
	data.clearOnLogin()
	_check("answer handled", net.onGameMessage(PacketId.RECOMMEND_UPDATE, _answer(true, "", false)))
	_check("data", data.hasNewVersion() and data.getDeepLinkUpdate() == "" and not data.isForced())
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.8).timeout
	var lobby := get_tree().current_scene as LobbyLayer
	var popup := lobby.get_node_or_null(RecommendUpdatePopup.POPUP_NAME) as RecommendUpdatePopup
	_check("first enter: update popup", popup != null)
	_check("marked once", not PopupManager.canPopup(LobbyLayer.POPUP_ID.RECOMMEND_UPDATE))
	if popup:
		_check("note with the game name", (popup.ui("_labelNote") as Label).text.contains(Localization.text("GAME_NAME")))
		await _shot("recommend_update")
		var queued := lobby.getFuncsQueue().size()
		popup._onBtnUpdateClicked()  # empty link: only a warning, then it closes (not forced)
		await get_tree().create_timer(0.6).timeout
		_check("not forced: update closes it", not is_instance_valid(popup) or not popup.is_inside_tree())
		_check("queue went on", lobby.getFuncsQueue().size() < queued or queued == 0)
	# forced
	net.onGameMessage(PacketId.RECOMMEND_UPDATE, _answer(true, "", true))
	_check("forced read", data.isForced())
	_check("showPopup", RecommendUpdatePopup.showPopup() == 1)
	_check("only one at a time", RecommendUpdatePopup.showPopup() == -1)
	await get_tree().create_timer(0.6).timeout
	var forced := lobby.get_node_or_null(RecommendUpdatePopup.POPUP_NAME) as RecommendUpdatePopup
	if forced:
		forced._bgr.gui_input.emit(_release())
		forced._onBtnUpdateClicked()
		var esc := InputEventAction.new()
		esc.action = "ui_cancel"
		esc.pressed = true
		forced._unhandled_input(esc)
		await get_tree().create_timer(0.5).timeout
		_check("forced: nothing closes it", is_instance_valid(forced) and forced.is_inside_tree())
		await _shot("recommend_update_forced")
	# requests
	var r := RecommendUpdateNetworkHandler.RecommendUpdateInfoRequest.new()
	r.action = RecommendUpdateNetworkHandler.ACTION.UPDATE
	r.putData()
	_check("request: action byte", r.getCmdId() == PacketId.RECOMMEND_UPDATE and r.getData().slice(6) == PackedByteArray([1]))
	# a new login clears it
	data.clearOnLogin()
	_check("clear on login", not data.hasNewVersion() and not data.isForced())
	return _fail
