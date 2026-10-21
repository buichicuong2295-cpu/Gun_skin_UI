## QuestIcon offline: size / scale, red dot follows QuestModuleData.hasRedDot() on QUEST_UPDATE_REDDOT,
## tap opens the QuestLayer; in a GuiRoomLayoutFeature-like column it is centred by its size.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_quest_icon.gd [shot_dir]
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


static func _click(target: Control, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = target.size * 0.5
	return e


func run() -> int:
	var scene := Control.new()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await get_tree().process_frame
	get_tree().root.add_child(scene)
	get_tree().current_scene = scene
	var data := QuestModuleData.getInstance()
	data.listQuests = []
	var icon := QuestIcon.create()
	icon.scale = Vector2.ONE * 0.5
	scene.add_child(icon)
	await get_tree().process_frame
	_check("size of the panel", icon.size.x > 100 and icon.size.y > 100)
	_check("no red dot", not icon._imgReddot.visible)
	var q := Quest.new()
	q.setId(1)
	q.setStatus(QuestConstants.QUEST_STATUS.FINISHED)
	data.listQuests = [q]
	EventBus.dispatchCustomEvent(CustomEvent.QUEST_UPDATE_REDDOT)
	_check("red dot after a finished quest", icon._imgReddot.visible)
	# re-parented (the room column does remove_child + add_child): the listener comes back
	scene.remove_child(icon)
	var col := Control.new()
	scene.add_child(col)
	col.add_child(icon)
	data.listQuests = []
	EventBus.dispatchCustomEvent(CustomEvent.QUEST_UPDATE_REDDOT)
	_check("listener after re-parent", not icon._imgReddot.visible)
	icon.setVisibleBg(false)
	_check("bg hidden", not icon._imgBg.visible)
	icon._onIconTouched(_click(icon._panelContainer, true))
	_check("pressed scale", is_equal_approx(icon._panelContainer.scale.x, 0.95))
	icon._onIconTouched(_click(icon._panelContainer, false))
	await get_tree().create_timer(0.5).timeout
	var layer = QuestModule.getInstance().getQuestLayer()
	_check("tap opens QuestLayer", layer != null and is_equal_approx(icon._panelContainer.scale.x, 1.0))
	return _fail
