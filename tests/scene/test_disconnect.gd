## Lost connection (NetworkConnector.onDisconnected / PopupManager.showPopupDisconnected), offline: a lost connection
## shows the "reconnect" popup on the current screen once, its button logs in again (LoginManager.connectAndLogin, hooked
## here); a disconnect the game asked for (logout, re-login) shows nothing; right after the app came back from the
## background it reconnects without the popup; sending while disconnected shows the popup. The popup is on the system
## popup layer (PopupManager.getPopupLayer, the JS PopupLayer): over a mini-game (Bầu Cua) with its offer popup, a
## ClaimItemLayer (SUB_POPUP_ZORDER) and the processing layer it draws and takes a real pushed tap on its reconnect
## button; it stays through a scene change; a connection made again without it removes it.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_disconnect.gd [shot_dir]
extends Node

var _fail := 0
var _logins := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _popup(_scene: Node = null) -> Node:
	return PopupManager.getPopupLayer().get_node_or_null("POPUP_DISCONNECTED")


func _clear(_scene: Node = null) -> void:
	var p := _popup()
	if p:
		p.get_parent().remove_child(p)
		p.queue_free()
	await get_tree().process_frame


func _shot(file: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(file))


## a real tap (press + release pushed through the viewport) at a viewport point
func _tap(p: Vector2) -> void:
	var vp := get_viewport()
	var m := InputEventMouseMotion.new()
	m.position = p
	vp.push_input(m, true)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = p
	vp.push_input(press, true)
	await get_tree().process_frame
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	vp.push_input(release, true)
	await get_tree().process_frame


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var lm := LoginManager.getInstance()
	var oldHook: Callable = lm.connectHook
	lm.connectHook = func(): _logins += 1
	Net._timeShowGameFromBackground = -100000

	# the server closed the connection: the popup, once
	Net._on_disconnected()
	await get_tree().process_frame
	var p := _popup(scene) as PopupInformWithEmo
	_check("lost connection: the reconnect popup", p != null)
	Net._on_disconnected()
	await get_tree().process_frame
	_check("... only one", PopupManager.getPopupLayer().get_children().filter(func(c): return String(c.name).begins_with("POPUP_DISCONNECTED")).size() == 1)
	_check("... on the system popup layer, not the scene", scene.get_node_or_null("POPUP_DISCONNECTED") == null)
	if p:
		_check("... its message / button", p.has_method("setOkFunc"))
		p.onBtnOkClicked()
		await get_tree().create_timer(0.5).timeout
		_check("reconnect: logs in again (%d)" % _logins, _logins == 1)
	await _clear(scene)

	# a disconnect the game asked for (logout, cheat / guild re-login): no popup
	Net._hasPopupDisconnected = false
	Net._on_disconnected()
	await get_tree().process_frame
	_check("asked disconnect: no popup", _popup(scene) == null)
	# ... and the next lost connection shows it again
	Net._on_disconnected()
	await get_tree().process_frame
	_check("the next lost connection: the popup again", _popup(scene) != null)
	await _clear(scene)

	# right after the app came back from the background: reconnect, no popup
	_logins = 0
	Net.setTimeEventShow()
	Net._on_disconnected()
	await get_tree().process_frame
	_check("after resume: no popup", _popup(scene) == null)
	_check("after resume: logs in again (%d)" % _logins, _logins == 1)
	Net._timeShowGameFromBackground = -100000

	# sending while disconnected: the popup (NetworkConnector.sendPacket)
	Net._loginSuccess = true
	Net._isConnected = false
	Net.sendPacketId(PacketId.USER_INFO_REQ)
	await get_tree().process_frame
	_check("send while disconnected: the popup", _popup(scene) != null)
	Net._loginSuccess = false
	await _clear(scene)

	await _testAboveEverything(scene)

	lm.connectHook = oldHook
	get_tree().current_scene = null
	if is_instance_valid(scene):
		scene.queue_free()
	return _fail


## Bầu Cua with its offer popup (Z_POPUP_OFFER), a ClaimItemLayer (SUB_POPUP_ZORDER) on the scene, the processing
## layer on: the lost connection popup draws above all of them and its reconnect button takes a real pushed tap
func _testAboveEverything(scene: Control) -> void:
	var of: Node = load("res://tests/scene/test_offer_features.gd").new()
	add_child(of)
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 41
	me["gold"] = 500000.0
	UserData.currentUserId = 41
	of._seedShop()
	OfferData.getInstance().clearOnLogin()
	BCModule.getInstance().getData().setMode(BCUtils.BC_MODE.GOLD)
	of._offerInfo(OfferConstant.TYPE.MG02_GOLD, [of.GOLD_OFFER])
	var bc := BCScene.new()
	scene.add_child(bc)
	await get_tree().create_timer(0.6).timeout
	var icon: OfferIcon = bc._offerIconContainer.getIcons()[0] if bc._offerIconContainer.getNIcons() > 0 else null
	_check("BC: the offer icon", icon != null)
	if icon:
		await _tap(icon._btnOffer.get_global_rect().get_center())
		await get_tree().create_timer(0.6).timeout
	var offer := bc.get_node_or_null(OfferManager.POPUP_OFFER + str(icon.getID() if icon else 0)) as OfferLayer
	_check("BC: the offer popup open", offer != null)
	var claim := RewardManager.showClaimItemLayer([RewardItemData.createWithData(ItemConstants.ITEM_ID.GOLD, 120000),
		RewardItemData.createWithData(ItemConstants.ITEM_ID.GEM, 50)])
	await get_tree().create_timer(0.8).timeout
	_check("a ClaimItemLayer open", claim != null and claim.is_inside_tree())

	_logins = 0
	Net._hasPopupDisconnected = true
	Net._on_disconnected()
	SystemManager.showProcessing()  # a request sent after it: the processing layer on too
	await get_tree().create_timer(0.8).timeout
	var p := _popup() as PopupInformWithEmo
	_check("heavy layers: the reconnect popup", p != null)
	if p == null:
		of.queue_free()
		return
	var canvas := PopupManager.getPopupLayer()
	_check("... its canvas layer above the processing (%d) / notification layers (%d > %d, %d)" % [canvas.layer,
		canvas.layer, SystemManager.getProcessingLayer().layer, NotificationLayer.CANVAS_LAYER],
		canvas.layer > SystemManager.getProcessingLayer().layer and canvas.layer > NotificationLayer.CANVAS_LAYER)
	var maxLayer := -1000
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if c != canvas and (c as CanvasLayer).visible and c.get_script() != preload("res://scripts/core/debug_overlay.gd"):
			maxLayer = maxi(maxLayer, (c as CanvasLayer).layer)
	_check("... above every other visible canvas layer (%d > %d)" % [canvas.layer, maxLayer], canvas.layer > maxLayer)
	var btn := p.btnOk as Control
	var at := btn.get_global_rect().get_center()
	var m := InputEventMouseMotion.new()
	m.position = at
	get_viewport().push_input(m, true)
	await get_tree().process_frame
	var h := get_viewport().gui_get_hovered_control()
	_check("... the reconnect button takes the touch (hovered %s)" % [h.name if h else "null"], h != null and (h == btn
		or btn.is_ancestor_of(h)))
	await _shot("disconnect_popup_after.png")
	await _tap(at)
	await get_tree().create_timer(0.6).timeout
	_check("... a real tap on reconnect logs in again (%d)" % _logins, _logins == 1)
	_check("... the popup closes", _popup() == null or (_popup() as PopupInformWithEmo)._isHiding)
	SystemManager.hideProcessing()
	await get_tree().create_timer(0.5).timeout
	await _clear()

	# a scene change: the popup stays (on the root)
	Net._on_disconnected()
	await get_tree().process_frame
	var scene2 := Control.new()
	scene2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(scene2)
	get_tree().current_scene = scene2
	scene.queue_free()
	await get_tree().create_timer(0.3).timeout
	_check("scene change: the popup stays", _popup() != null and _popup().is_inside_tree())
	# connected again without it (the app back from the background): removed
	Net.connected.emit(true)
	await get_tree().create_timer(0.6).timeout
	_check("connected again: the popup removed", _popup() == null)
	get_tree().current_scene = null
	scene2.queue_free()
	OfferData.getInstance().clearOnLogin()
	ShopModule.getInstance().reset()
	ShopModuleData.getInstance().clearListChannels()
	of.queue_free()
