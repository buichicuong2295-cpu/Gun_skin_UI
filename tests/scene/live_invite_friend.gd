## Live (dev/sandbox) check of the invite friend info and the recommend update answer: login, the server's
## H5_INVITATION_INFO parsed (then the lobby community submenu), RECOMMEND_UPDATE parsed (printed).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_invite_friend.gd [shot_dir] [user_id]
extends Node

const DEFAULT_USER := 120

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


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return cond.call()


func run() -> int:
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev/sandbox")
		return 0
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	var userId := int(args[2]) if args.size() > 2 else DEFAULT_USER
	add_child(load("res://scenes/main.tscn").instantiate())
	_check("login screen", await _waitFor(func(): return get_tree().current_scene is LoginScene, 3.0))
	GC.LOGIN_USER_ID = userId
	LoginManager.loginWithID(userId)
	_check("lobby after login", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 15.0))
	var inv := InviteFriendModule.getInstance()
	_check("invite info answered", await _waitFor(func(): return inv.cmdInfo != null, 8.0))
	if inv.cmdInfo:
		var c := inv.cmdInfo
		print("invite info: result=", c.result, " rewards=", c.rewards, " unlockLevel=", c.unlockLevel, " token=", c.token,
			" new=", c.newUserCnt, " received=", c.receivedUserCnt)
	var d := RecommendUpdateData.getInstance()
	print("recommend update: new=", d.hasNewVersion(), " link=", d.getDeepLinkUpdate(), " forced=", d.isForced())
	var lobby := get_tree().current_scene as LobbyLayer
	if lobby and inv.getDataInfo():
		_check("community submenu", lobby.getFriendMenu() != null)
		lobby._funcsQueue.clear()
		for ch in lobby.get_children():
			if ch is PopupBehavior:
				ch.queue_free()
		await get_tree().create_timer(0.5).timeout
		lobby.checkBtnFriendClicked()
		await get_tree().create_timer(0.9).timeout
		await _shot("live_friend_submenu")
		inv.showguiInviteFriend(lobby)
		await get_tree().create_timer(0.8).timeout
		await _shot("live_invite_friend")
	Net.disconnectServer()
	return _fail
