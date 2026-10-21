## Live (dev/sandbox) check of Event25: login, the active list asks EVENT25_INFO, the data fills, the lobby
## all-events menu lists it, the layer opens with the server's milestones.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_event25.gd [shot_dir|-] [user_id]
## Default user 77 (the event session's sandbox user).
extends Node

const DEFAULT_USER := 77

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
	if not get_tree().current_scene is LobbyLayer:
		return _fail
	var al := EventActiveListNetworkHandler.getInstance()
	_check("active event list received", await _waitFor(func(): return not al.getActiveEventIds().is_empty(), 10.0))
	print("  active=%s visible=%s" % [al.getActiveEventIds(), al.getVisibleEventIds()])
	if not al.getVisibleEventIds().has(EventConstant.EVENT_ID.EVENT_25):
		print("SKIP: event 25 is not running on this server")
		return _fail
	var data := Event25Data.getInstance()
	_check("event25 info", await _waitFor(func(): return data.isEnabled() and not data.getMilestones().is_empty(), 10.0))
	var ms := data.getMilestones()
	print("  milestones=%d finishedToday=%s minPrice=%s remain=%d reddot=%s" % [ms.size(), not data.canPurchaseToday(),
		data.getMinTransactionValue(), int(data.getRemainTime()), data.hasReddot()])
	for m in ms:
		print("    id=%d day=%d type=%d status=%d gifts=%d bonus=%s" % [m.getID(), m.getDay(), m.getRewardType(),
			m.getStatus(), m.getGifts().size(), m.getBonusPercentage()])
	_check("in the lobby events", EventManager.getInstance().getEvents().any(func(e): return e["id"] == EventConstant.EVENT_ID.EVENT_25))
	await get_tree().create_timer(1.0).timeout
	await _shot("live_event25_lobby")
	var layer := Event25Manager.getInstance().showLayer(Callable(), false) as Event25Layer
	await get_tree().create_timer(1.5).timeout
	_check("layer rows", layer != null and layer._slots.size() == ms.size())
	await _shot("live_event25_layer")
	print("RESULT " + ("OK" if _fail == 0 else "FAIL %d" % _fail))
	return _fail
