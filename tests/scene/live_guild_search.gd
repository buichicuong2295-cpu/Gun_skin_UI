## Live (dev/sandbox) guild entry: login -> the guild connects -> the lobby's guild button appears (locked for a new
## user: its tap shows the "unlocks after N days" callout) -> the real search popup with the real guild list.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_guild_search.gd [shot_dir] [user_id]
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
	_shots = args[1] if args.size() > 1 else ""
	var userId := int(args[2]) if args.size() > 2 else DEFAULT_USER
	add_child(load("res://scenes/main.tscn").instantiate())
	_check("login screen", await _waitFor(func(): return get_tree().current_scene is LoginScene, 3.0))
	GC.LOGIN_USER_ID = userId
	LoginManager.loginWithID(userId)
	_check("lobby after login", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 15.0))
	var gm := GuildManager.getInstance()
	# the sandbox's first guild connect can hang to the 10 s timeout, then the 7 s retry connects (as live_guild)
	_check("guild connected", await _waitFor(func(): return GuildNetworkClient.getInstance().isConnected(), 30.0))
	_check("common info", await _waitFor(func(): return gm.getGuildCommonInfo() != null, 6.0))
	await get_tree().create_timer(1.0).timeout
	# the queue's popups may cover the lobby: close them
	var lobby := get_tree().current_scene as LobbyLayer
	for c in lobby.get_children():
		if c is PopupBehavior:
			c.queue_free()
	var btn := lobby.getBtnGuild()
	_check("guild button", btn != null and gm.getGuildIcon() == btn)
	var c := gm.getGuildCommonInfo()
	print("  unlock in %d days, red dot %s" % [c.getNumDayToUnlockFeature(), gm.hasRedDot()])
	if btn:
		_check("lock state", btn.isLock() == (c.getNumDayToUnlockFeature() >= 1))
		btn._onBtnClicked()
		await get_tree().create_timer(0.6).timeout
		await _shot("live_guild_button")
	var search := GuildSearchPopup.showPopupSearch()
	_check("search popup", search != null)
	_check("real list", await _waitFor(func(): return search.getMilestones().size() > 0, 6.0))
	await get_tree().create_timer(0.8).timeout
	print("  milestones %d, load more %s" % [search.getMilestones().size(), search.ui("_btnLoadMore").visible])
	for m in search.getMilestones().slice(0, 4):
		print("    %d %s" % [m.getGuildId(), (m.ui("_txtGuildName") as Label).text])
	await _shot("live_guild_search")
	return _fail
