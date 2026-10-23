## Lost connection (NetworkConnector.onDisconnected / PopupManager.showPopupDisconnected), offline: a lost connection
## shows the "reconnect" popup on the current screen once, its button logs in again (LoginManager.connectAndLogin, hooked
## here); a disconnect the game asked for (logout, re-login) shows nothing; right after the app came back from the
## background it reconnects without the popup; sending while disconnected shows the popup.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_disconnect.gd
extends Node

var _fail := 0
var _logins := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _popup(scene: Node) -> Node:
	return scene.get_node_or_null("POPUP_DISCONNECTED")


func _clear(scene: Node) -> void:
	var p := _popup(scene)
	if p:
		scene.remove_child(p)
		p.queue_free()
	await get_tree().process_frame


func run() -> int:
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
	_check("... only one", scene.get_children().filter(func(c): return String(c.name).begins_with("POPUP_DISCONNECTED")).size() == 1)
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

	lm.connectHook = oldHook
	get_tree().current_scene = null
	scene.queue_free()
	return _fail
