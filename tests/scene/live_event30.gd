## Live (dev/sandbox) check of the event session: login, lobby asks EVENT_ACTIVE_LIST_INFO, the running events get
## their info, the lobby all-events menu shows their icons; Event30 icon -> ENTER -> Event30Popup (+ ranking info).
## Plays one normal turn when the user has enough tokens (sandbox users usually have 0).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_event30.gd [shot_dir|-] [user_id]
## Default user 77 (other sessions use 32 / 41 / 120).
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
	var lobby: LobbyLayer = get_tree().current_scene
	var al := EventActiveListNetworkHandler.getInstance()
	_check("active event list received", await _waitFor(func(): return not al.getActiveEventIds().is_empty(), 10.0))
	print("  active=%s visible=%s" % [al.getActiveEventIds(), al.getVisibleEventIds()])
	# ── event 01 (accumulated top-up) ──
	if al.getVisibleEventIds().has(EventConstant.EVENT_ID.EVENT_01):
		var acc := AccumulatePayModule.getInstance()
		_check("event01 info", await _waitFor(func(): return acc.getData() != null, 10.0))
		if acc.getData():
			print("  event01 milestones=%d pay=%s remain=%d reddot=%s" % [acc.getData().nMilestoneSize,
				acc.getData().payValue, acc.getRemainTime(), acc.haveReddot()])
		await get_tree().create_timer(1.5).timeout
		lobby.loadEvents()
		var all1 := lobby._eventMenu.getItem(EventConstant.EVENT_ID.EVENT_ALL) as AllEventItem
		var icon1 = all1.getItem(EventConstant.EVENT_ID.EVENT_01) if all1 else null
		_check("lobby Event01 icon", icon1 is EventItemAccumulate)
		if icon1:
			icon1._btn.pressed.emit()
			await get_tree().create_timer(1.0).timeout
			var gui := acc.getAccumulatePopup() as GuiAccumulatePay
			_check("GuiAccumulatePay", gui != null and gui._list.get_item_count() == acc.getData().nMilestoneSize)
			await _shot("live_event01")
			if gui:
				gui.onBtnCloseClicked()
				await get_tree().create_timer(0.6).timeout
	var data := Event30Manager.getInstance().getData()
	if not al.getVisibleEventIds().has(EventConstant.EVENT_ID.EVENT_30):
		print("SKIP: event 30 not running on this server")
		return _fail
	_check("event30 info", await _waitFor(func(): return data.isEnabled(), 10.0))
	print("  event30 token=%d timeLeft=%d modes=%d ranking=%s" % [data.getToken(), data.getTimeLeft(),
		data.getModes().size(), data.isRanking()])
	await get_tree().create_timer(1.5).timeout  # _scheduleLobbyMenuRefresh / loadEvents
	lobby.loadEvents()
	var allItem := lobby._eventMenu.getItem(EventConstant.EVENT_ID.EVENT_ALL) as AllEventItem
	_check("lobby all-events icon", allItem != null)
	var icon := allItem.getItem(EventConstant.EVENT_ID.EVENT_30) if allItem else null
	_check("lobby Event30 icon", icon is Event30Icon)
	await get_tree().create_timer(0.6).timeout
	await _shot("live_lobby_events")
	if not icon:
		return _fail
	(icon as Event30Icon)._btn.pressed.emit()
	_check("Event30Popup after ENTER", await _waitFor(func(): return Event30Manager.getInstance().getPopup() != null, 8.0))
	var popup := Event30Manager.getInstance().getPopup() as Event30Popup
	if not popup:
		return _fail
	await get_tree().create_timer(1.5).timeout
	_check("modes from server", popup._nodeMode._btns.size() == data.getModes().size())
	await _shot("live_event30_popup")
	if data.getToken() >= data.getCurrentCost():
		var before := data.getToken()
		popup._onBtnNormalPlayClicked()
		_check("turn: token spent", await _waitFor(func(): return data.getToken() < before, 8.0))
		await get_tree().create_timer(4.0).timeout
		await _shot("live_event30_turn")
		await get_tree().create_timer(4.0).timeout
	else:
		popup._onBtnNormalPlayClicked()
		await get_tree().create_timer(0.8).timeout
		_check("out of token popup", PopupManager.getParentForPopup().has_node("PopupEvent30OutOfToken"))
		await _shot("live_event30_no_token")
	popup._onBtnCloseClicked()
	await get_tree().create_timer(0.8).timeout
	_check("popup closed", Event30Manager.getInstance().getPopup() == null)
	print("  Net.unhandled=%s" % [Net.unhandled])
	return _fail
