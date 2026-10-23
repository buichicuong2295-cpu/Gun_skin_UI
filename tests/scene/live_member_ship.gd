## Live (dev/sandbox) check of the membership: after login the server sends MEMBER_SHIP_RANK_INFO by itself (the JS
## LoginManager asks nothing); the card infos are decoded, the lobby's membership tag opens the main popup and the
## leveling popup. Nothing is bought.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/live_member_ship.gd [shot_dir] [user_id]
extends Node

const DEFAULT_USER := 133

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


func _closePopups() -> void:
	var lobby := get_tree().current_scene as LobbyLayer
	if lobby:
		lobby._funcsQueue.clear()
	for c in get_tree().current_scene.get_children():
		if c is PopupBehavior:
			c.queue_free()
	await get_tree().process_frame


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
	var data := MemberShipData.getInstance()
	var got: bool = await _waitFor(func(): return data.isAvailable(), 10.0)
	if not got and Net.unhandled.has(ProtoCmd.MEMBER_SHIP_INFO):
		# the server still runs the old membership (MEMBER_SHIP_INFO 4035): the new JS client (RANK_INFO 4037) sees no
		# membership there either -> nothing to check on this server
		print("SKIP: the server sends the old MEMBER_SHIP_INFO (4035), not MEMBER_SHIP_RANK_INFO (4037)")
		return _fail
	_check("MEMBER_SHIP_RANK_INFO received", got)
	print("membership: member id %d active %s points %s/%s relegation %s expire %s cost %s cards %d" % [data.getCurrentMemberId(),
		data.isHavingCard(), data.getPoint3M(), data.getPromotionPoint(), data.getRelegationPoint(),
		data.getExpirePoint(), data.getCost(), data.getInfos().size()])
	for c in data.getInfos():
		print("  card %d point %d benefits %s" % [c.getLevel(), c.getPoint(),
			str(c.getBenefits().map(func(b): return [b.getID(), b.getValue()]))])
	_check("card infos", data.getInfos().size() > 0)
	await get_tree().create_timer(3.0).timeout
	await _closePopups()
	var lobby: LobbyLayer = get_tree().current_scene
	var info := lobby.find_child("_extendInfo", true, false) as UserNodeInfo
	var tag = info.getIconByTag(UserNodeInfo.Tag.TYPE.MEMBER_SHIP) if info else null
	if tag:
		tag._onTouched()
	await get_tree().create_timer(0.8).timeout
	var popup := lobby.get_node_or_null("MemberShipPopup") as MemberShipPopup
	_check("main popup", popup != null)
	await _shot("live_member_ship_popup")
	if popup:
		popup._onBtnInfoClicked()
		await get_tree().create_timer(0.8).timeout
		_check("leveling popup", lobby.get_node_or_null("MemberShipLevelingPopup") != null)
		await _shot("live_member_ship_leveling")
	await _closePopups()
	MemberShipExtendPopup.showPopup()
	await get_tree().create_timer(0.8).timeout
	await _shot("live_member_ship_extend")
	return _fail
