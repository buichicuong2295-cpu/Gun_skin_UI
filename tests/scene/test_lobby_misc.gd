## Lobby small features offline: the shell counter's tip while held, the friend clean-up suggestion, the mini-game
## ranking points flying back, the playing-time limit (PROFILE_DAILY_ONLINE).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_lobby_misc.gd [shot_dir]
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


func _press(c: Control, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	c.gui_input.emit(e)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = 784000 + randi() % 1000
	lm.getMyUserInfo()["level"] = 120
	lm.getData()["timesEnterMenu"] = 1
	ExpMinigameDataModule.getInstance().setSessionExp(MiniGameConstants.MINIGAME_ID.BINGO, 25000)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(0.6).timeout
	var lobby := get_tree().current_scene as LobbyLayer
	_check("no assistant above level 100", lobby.getAssistant() == null)
	_check("mini-game exp consumed", ExpMinigameDataModule.getInstance().getSessionExp(MiniGameConstants.MINIGAME_ID.BINGO) == 0)
	await get_tree().create_timer(1.0).timeout
	var frame: Control = lobby.ui("_imgFrameShell")
	_press(frame, true)
	await get_tree().create_timer(0.4).timeout
	_check("shell tip while held", lobby.get_node("_medalTip").visible)
	await _shot("lobby_medal_tip")
	_press(frame, false)
	await get_tree().create_timer(0.5).timeout
	# friend clean-up
	FriendModule.getInstance().getData().setSuggestClearFriendMessage("Bạn có 5 bạn bè lâu không online, xóa bớt nhé?")
	lobby.checkSuggestClearFriend()
	await get_tree().create_timer(0.4).timeout
	_check("clean-up suggestion", lobby.get_node_or_null("popup_friend_clear_suggestion") != null \
		and not FriendModule.getInstance().getData().haveSuggestClearFriend())
	for c in lobby.get_children():
		if c is PopupBehavior or c.name == "popup_friend_clear_suggestion":
			c.queue_free()
	# playing time: 60 min allowed, 61 already played
	var p := OutPacket.new(PacketId.PROFILE_DAILY_ONLINE)
	p.putByte(1)
	p.putShort(PacketId.PROFILE_DAILY_ONLINE)
	p.putByte(0)
	p.putInt(60)
	p.putInt(61)
	_check("daily online handled", lm.onGameMessage(PacketId.PROFILE_DAILY_ONLINE, p.getData()) and int(lm.getData()["limitTime"]) == 60)
	lobby._checkPlayingTime()
	await get_tree().create_timer(0.4).timeout
	_check("playing time limit popup", lobby.get_node_or_null("popup_limit_playingTime") != null)
	lm.getData()["limitTime"] = 0
	return _fail
