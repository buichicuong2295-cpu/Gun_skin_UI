## Daily leftovers offline: mascot clam reminder (clam waiting > 10 min -> mascot, the icon opens the medal shop),
## GuiGetFreeGold (daily row -> medal shop, closes itself).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_daily_reminder.gd [shot_dir]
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


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	LobbyModule.getInstance().getMyUserInfo()["level"] = 30
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var d := DailyModuleData.getInstance()
	d.setClamInfoList([DailyModuleData.ClamInfo.new(9001, 0, 3600, 0), DailyModuleData.ClamInfo.new(9002, 0, 7200, 1)])
	_check("no reminder before 10 min", MascotClamReminder.check(scene) == null)
	d._timeHasClamAvailableToOpen = TimeUtil.now() - 700
	var r := MascotClamReminder.check(scene)
	await get_tree().create_timer(0.5).timeout
	_check("mascot reminder", r != null and is_instance_valid(r))
	# JS: mascot (0.1, 0.1) of the _rootNode at the screen centre = (60 %, 60 %) Cocos; TYPE_TOP_LEFT callout
	var win := GameUtils.getWinSize(r)
	var mc: Vector2 = r._mascot.position + r._mascot.size * 0.5
	_check("mascot at 60 % / 40 % (y down)", mc.distance_to(Vector2(win.x * 0.6, win.y * 0.4)) < 1)
	var co := r.get_node("_guiCallout") as GuiCallOut
	_check("callout top-left", co.type == GuiCallOut.TYPE_TOP_LEFT)
	# a callout built off the tree refits the frame to the wrapped text: text inside the frame
	var fr := co.frame.get_global_transform() * Rect2(Vector2.ZERO, co.frame.size)
	var tr := co.text.get_global_transform() * Rect2(Vector2.ZERO, co.text.size)
	_check("callout text %s inside frame %s" % [tr, fr], co.text.get_line_count() > 1 and fr.encloses(tr))
	await _shot("mascot_reminder")
	r._btnIconDaily.pressed.emit()
	await get_tree().create_timer(0.6).timeout
	_check("icon opens the medal shop", not is_instance_valid(r) and MedalShopUI.getCurrent() != null)
	MedalShopUI.getCurrent().queue_free()
	await get_tree().process_frame
	DailyModule.getInstance().showGuiGetFreeGold()
	await get_tree().create_timer(0.6).timeout
	var g := scene.get_node_or_null("GuiGetFreeGold") as GuiGetFreeGold
	_check("free gold ways: daily", g != null and g.listQuestIds.has(GuiGetFreeGold.DAILY_ATTENDANCE) and g._scroll.get_item_count() >= 1)
	await _shot("get_free_gold")
	var slot = g._scroll.get_items()[0].get_child(0)
	slot.onTouchEndEvent(slot.ui("btnOk"))
	await get_tree().create_timer(0.6).timeout
	_check("go: closes, shop opens", not is_instance_valid(g) and MedalShopUI.getCurrent() != null)
	return _fail
