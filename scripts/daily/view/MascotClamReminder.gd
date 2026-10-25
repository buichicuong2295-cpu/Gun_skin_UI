## MascotClamReminder — ported from src/game/daily/ui/MascotClamReminder.js
## Lobby reminder when a clam waits unopened for 10 min: dim screen, the mascot (2 frames) says "open your clam",
## a daily icon with a tapping hand over the shop button; the icon opens GuiDaily, any other tap closes.
## MascotClamReminder.check(lobby): MenuLayer.checkMascotClamReminder.
class_name MascotClamReminder
extends Control

var _mascot: TextureRect = null
var _btnIconDaily: TextureButton = null
var _frames: Array = []
var _frame := 0


static func check(lobby: Control) -> MascotClamReminder:
	var d := DailyModuleData.getInstance()
	if not (DailyModule.getInstance().haveDailyReward() and d.haveClamInfo() and d.canShowMascotClamReminder()):
		return null
	var parent := PopupManager.getParentForPopup()
	if parent == null or parent.get_node_or_null("MascotClamReminder"):
		return null
	var r := MascotClamReminder.new()
	r.name = "MascotClamReminder"
	parent.add_child(r)
	r._place(lobby)
	return r


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 200 / 255.0)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	_frames = [ResMgr.getTexture("TiencaHocSinh_01.png"), ResMgr.getTexture("TiencaHocSinh_02.png")]
	_mascot = TextureRect.new()
	_mascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mascot.texture = _frames[0]
	if _mascot.texture:
		_mascot.size = _mascot.texture.get_size()
	add_child(_mascot)
	_btnIconDaily = TextureButton.new()
	_btnIconDaily.texture_normal = ResMgr.getTexture("lobby_daily_reward.png")
	if _btnIconDaily.texture_normal:
		_btnIconDaily.size = _btnIconDaily.texture_normal.get_size()
	_btnIconDaily.pressed.connect(func():
		queue_free()
		DailyModule.getInstance().showGuiDaily())
	add_child(_btnIconDaily)


## mascot at (10 %, 10 %) of the _rootNode centred on the screen (Cocos (60 %, 60 %)), callout 130 above it,
## the icon over the lobby's shop button
func _place(lobby: Control) -> void:
	var win := GameUtils.getWinSize(self)
	var m := Vector2(win.x * 0.6, win.y * 0.4)
	_mascot.position = m - _mascot.size * 0.5
	var callout := GuiCallOut.create(Localization.text("txt_open_clam_remind"))
	callout.name = "_guiCallout"
	add_child(callout)
	callout.position = m + Vector2(-20, -130)  # setPosition: keeps TYPE_TOP_LEFT (setType commented out in the JS)
	callout.show_callout()
	var p := win * 0.5
	if lobby and lobby.has_method(&"hasUi") and lobby.hasUi("_btnMedalShop"):
		var shop: Control = lobby.ui("_btnMedalShop")
		p = get_global_transform_with_canvas().affine_inverse() * (shop.get_global_transform_with_canvas() * (shop.size * 0.5))
	_btnIconDaily.position = p - _btnIconDaily.size * 0.5
	var hint := Control.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	hint.position = p
	var bubble := PersonalRecordIcon._image("circle_highlight.png", "bubble")
	bubble.pivot_offset = bubble.size * 0.5
	bubble.position = -bubble.size * 0.5
	hint.add_child(bubble)
	var tb := bubble.create_tween().set_loops()
	tb.tween_callback(func():
		bubble.scale = Vector2.ZERO
		bubble.modulate.a = 80 / 255.0)
	tb.tween_property(bubble, "scale", Vector2.ONE, 0.5)
	tb.parallel().tween_property(bubble, "modulate:a", 0.0, 0.5)
	var hand := PersonalRecordIcon._image("hand_1.png", "hand")
	hand.pivot_offset = Vector2(hand.size.x * 0.25, hand.size.y * 0.15)
	hand.scale = Vector2(0.5, 0.5)
	hand.rotation_degrees = 135
	var p0 := Vector2(-20, -20) - hand.pivot_offset
	hand.position = p0
	hint.add_child(hand)
	var th := hand.create_tween().set_loops()
	th.tween_property(hand, "position", p0 + Vector2(20, 20), 0.5)
	th.tween_property(hand, "position", p0, 0.5)
	# show: scale 0 -> 1 in 0.15 s, then the mascot animates
	pivot_offset = win * 0.5
	scale = Vector2.ZERO
	var t := create_tween()
	t.tween_property(self, "scale", Vector2.ONE, 0.15)
	t.tween_callback(_animMascot)


func _animMascot() -> void:
	var t := _mascot.create_tween().set_loops()
	t.tween_interval(0.3)
	t.tween_callback(func():
		_frame = 1 - _frame
		_mascot.texture = _frames[_frame])


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		queue_free()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
