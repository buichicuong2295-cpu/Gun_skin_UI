## PersonalRecordCongratulationPopup — ported from src/game/profile/personal-record/view/PersonalRecordCongratulationPopup.js
## (layout Res.PERSONAL_RECORD_CONGRATULATION_POPUP_CCS): the records got since the last look as medals with their
## titles (grid of 3, smaller when more), turning glows and pulsing light circles behind. Clears the new records.
class_name PersonalRecordCongratulationPopup
extends PopupBehavior

var _data: PersonalRecordData = null
var _newRecords: Array = []
var _listIcon: Array = []
var _glowTweens: Array = []


func _init() -> void:
	super()
	syncAllChild(Res.PERSONAL_RECORD_CONGRATULATION_POPUP_CCS)
	_initPopup()
	(ui("_layoutRoot") as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	InventoryItemUI._setText(ui("_txtHint"), Localization.text("TXT_RECORD_CONGRATULATION"))
	var hint: Control = ui("_txtHint")
	if hint is Label:
		(hint as Label).clip_text = false
		(hint as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui("_nodeGlow").visible = false


func setData(data: PersonalRecordData) -> void:
	_data = data
	_newRecords = data.getNewRecords().duplicate()
	clearAllIcon()
	_showAllTitle()
	_showGlow()
	_data.clearNewRecords()


func clearAllIcon() -> void:
	for icon in _listIcon:
		icon.queue_free()
	_listIcon = []


func _showAllTitle() -> void:
	var length := _newRecords.size()
	var s := 0.75
	if length > 3:
		s = 0.65
	elif length == 3:
		s = 0.8
	else:
		s = 1.0
	var list := _newRecords.duplicate()
	list.sort_custom(func(a, b): return a.getLevel() > b.getLevel())
	var layout: Control = ui("_layoutTitle")
	var iconSize := Vector2.ZERO
	for info in list:
		var icon := PersonalRecordIcon.create()
		icon.setInfo(info.getID(), info.getLevel(), -1, _getAccumulate(info))
		icon.showTitle()
		layout.add_child(icon)
		_listIcon.append(icon)
		icon.setScaleFactor(s)
		icon.fitTitleWithMedalWidth(true)
		iconSize = icon.getContentSize() * s
	var ls := Vector2(layout.offset_right - layout.offset_left, layout.offset_bottom - layout.offset_top)
	PersonalRecordUtils.layoutGrid(_listIcon, ls * 0.5, iconSize.x + 40 * s, iconSize.y + 40 * s, 3)


func _getAccumulate(info) -> float:
	var m := _data.getMilestone(info.getID())
	return m.getCurrentAccumulate() if m else info.getCurrentAccumulate()


func _showGlow() -> void:
	for t in _glowTweens:
		if t:
			t.kill()
	_glowTweens.clear()
	ui("_nodeGlow").visible = true
	for pair in [["_imgGlow_1", 360.0], ["_imgGlow_2", -360.0]]:
		var g: Control = ui(pair[0])
		var t := g.create_tween().set_loops()
		t.tween_property(g, "rotation_degrees", pair[1], 7.0).as_relative()
		_glowTweens.append(t)
	var c1: Control = ui("_imgGlowCircle_1")
	c1.modulate.a = 0
	c1.scale = Vector2.ONE * 1.6
	var f1 := c1.create_tween().set_loops()
	f1.tween_property(c1, "modulate:a", 0.3, 0.4)
	f1.tween_property(c1, "modulate:a", 1.0, 0.27)
	f1.tween_property(c1, "modulate:a", 0.0, 0.67)
	var s1 := c1.create_tween().set_loops()
	s1.tween_property(c1, "scale", Vector2.ONE, 0.67)
	s1.tween_property(c1, "scale", Vector2.ONE * 1.1, 0.67)
	s1.tween_callback(func(): c1.scale = Vector2.ONE * 1.6)
	var c2: Control = ui("_imgGlowCircle_2")
	c2.modulate.a = 0
	c2.scale = Vector2.ONE * 0.4
	var f2 := c2.create_tween().set_loops()
	f2.tween_interval(0.23)
	f2.tween_property(c2, "modulate:a", 0.7, 0.53)
	f2.tween_property(c2, "modulate:a", 0.0, 0.4)
	f2.tween_interval(0.167)
	var s2 := c2.create_tween().set_loops()
	s2.tween_interval(0.1)
	s2.tween_property(c2, "scale", Vector2.ONE, 0.67)
	s2.tween_property(c2, "scale", Vector2.ONE * 1.2, 0.4)
	s2.tween_interval(0.167)
	s2.tween_callback(func(): c2.scale = Vector2.ONE * 0.4)
	_glowTweens.append_array([f1, s1, f2, s2])


func _onHideDone() -> void:
	super()
	ui("_nodeGlow").visible = false
