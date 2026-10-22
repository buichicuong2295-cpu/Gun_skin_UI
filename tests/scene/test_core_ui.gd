## Core UI: EventBus, GameLoop, ScreenMgr scene switch (popups die with the screen), PopupManager inform/confirm.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_core_ui.gd
extends Node

var _fail := 0


func _check(name: String, ok: bool, detail: String = "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if ok or detail == "" else "\n  " + detail))
	if not ok:
		_fail += 1


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _release() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	return e


func run() -> int:
	var tree := get_tree()
	# keep the runner alive across change_scene: the test lives on the root, not in the current scene
	reparent.call_deferred(tree.root)
	await tree.process_frame

	# EventBus: node-bound listener, removed with the node
	var got := []
	var n := Node.new()
	add_child(n)
	EventBus.addListenerToNode(n, CustomEvent.PROFILE_UPDATED, func(d): got.append(d))
	EventBus.dispatchCustomEvent(CustomEvent.PROFILE_UPDATED, 7)
	n.queue_free()
	await tree.process_frame
	EventBus.dispatchCustomEvent(CustomEvent.PROFILE_UPDATED, 8)
	_check("EventBus node listener", got == [7], str(got))

	# GameLoop
	var ticks := [0]
	ScreenMgr.addFunction("t", func(_dt): ticks[0] += 1)
	await tree.process_frame
	await tree.process_frame
	ScreenMgr.removeFunction("t")
	_check("GameLoop ticks", ticks[0] >= 1)

	# ScreenMgr: two screens, popup on the first must be gone after switching
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOGIN, func():
		var c := Control.new()
		c.name = "LoginScreen"
		c.set_anchors_preset(Control.PRESET_FULL_RECT)  # a screen fills the window (popups centre on it)
		return c)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func():
		var c := Control.new()
		c.name = "LobbyScreen"
		c.set_anchors_preset(Control.PRESET_FULL_RECT)  # a screen fills the window (popups centre on it)
		return c)
	var entered := [false]
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOGIN, func(): entered[0] = true)
	await _wait(0.1)
	_check("screen LOGIN running", tree.current_scene != null and tree.current_scene.name == "LoginScreen")
	_check("entered callback", entered[0])

	var popup: PopupInformWithEmo = PopupManager.inform("Xin chào", "emo_11.png")
	_check("inform created", popup != null and popup.labelMessage.text == "Xin chào")
	_check("emo texture loaded", popup != null and popup.imageEmo.texture != null)
	_check("OK label localized", popup != null and popup.labelOk.text == Localization.text("txt_ok"))
	await _wait(0.4)  # show animation (0.25s)
	popup._onTouch(_release())  # tap outside the panel
	await _wait(0.4)  # hide animation (0.25s)
	_check("tap outside closes inform", not is_instance_valid(popup))

	var yes := [0]
	var confirm := PopupManager.showPopupConfirm("confirm_test", "Chắc chưa?", "emo_2.png", func(): yes[0] += 1)
	_check("confirm created", confirm != null and confirm.labelMessage.text == "Chắc chưa?")
	_check("confirm unique by name", PopupManager.showPopupConfirm("confirm_test", "x") == confirm)
	confirm._onTouch(_release())
	_check("confirm ignores taps while showing", is_instance_valid(confirm) and not confirm.is_queued_for_deletion())
	await _wait(0.4)
	confirm.onTouchEndEvent(confirm.btnYes)
	_check("confirm yes callback", yes[0] == 1)

	var p2 := PopupManager.inform("will die with screen")
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await _wait(0.1)
	_check("screen LOBBY running", tree.current_scene.name == "LobbyScreen" and ScreenMgr.getPreviousScreenId() == ScreenMgr.SCREEN_ID.LOGIN)
	_check("popup removed with previous screen", not is_instance_valid(p2))
	return _fail
