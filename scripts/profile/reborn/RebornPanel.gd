## RebornPanel — ported from src/game/profile/reborn/view/RebornPanel.js (layout Res.PROFILE_REBORN_CCS)
## Reborn tab of the profile: my reborn badge and rank name (level 0: the first rank and a note), permanent buffs,
## account level progress towards the next reborn with the next badge; once reached the bar glows, an arrow bobs
## and the reborn button pulses. Reborn -> RebornLayer, (i) -> RebornInfoLayer (both inside the profile popup).
## The node's origin is the panel centre.
class_name RebornPanel
extends BaseNode

var _mainPos := Vector2.ZERO
var _subPos := Vector2.ZERO
var _nodeEffect: RebornEffectWidget = null
var _rank: RebornArmorial = null
var _nextRank: RebornArmorial = null
var _txtNote: Label = null
var _tweens: Array = []


func _init() -> void:
	super()
	syncAllChild(Res.PROFILE_REBORN_CCS)
	_mainPos = InventoryItemUI._anchorCenter(ui("_imgRank"))
	_subPos = InventoryItemUI._anchorCenter(ui("_imgNextRank"))
	ui("_imgRank").visible = false
	ui("_imgNextRank").visible = false
	(ui("_imgProgressBar") as CanvasItem).z_index = 1
	var bgr: Control = ui("_imgBgr")
	var bs := _size(bgr)
	_nodeEffect = RebornEffectWidget.new()
	bgr.add_child(_nodeEffect)
	_nodeEffect.position = Vector2(bs.x * 0.5, bs.y * (1 - 0.2))
	InventoryItemUI._setText(ui("_labelAction"), Localization.text("txt_reborn"))
	InventoryItemUI._fitWidth(ui("_labelAction"), _size(ui("_btnAction")).x - 20)


## size from offsets (valid before the first layout pass)
static func _size(n: Control) -> Vector2:
	var p := n.get_parent() as Control
	var ps := Vector2(p.offset_right - p.offset_left, p.offset_bottom - p.offset_top) if p else Vector2.ZERO
	return Vector2((n.anchor_right - n.anchor_left) * ps.x + n.offset_right - n.offset_left,
		(n.anchor_bottom - n.anchor_top) * ps.y + n.offset_bottom - n.offset_top)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("_btnInfo"):
		_onShowLayerInfo()
	elif sender == ui("_btnAction"):
		_onReborn()


func syncData() -> void:
	var data := RebornData.getInstance()
	_setInfo(data)
	_setProgressBar(data)


func _setInfo(data: RebornData) -> void:
	var bgr: Control = ui("_imgBgr")
	var bs := _size(bgr)
	var level: int
	var expBuff: int
	var questBuff: int
	var endlessBossAttackBuff: int
	var rankName: String
	if is_instance_valid(_txtNote):
		_txtNote.queue_free()
	if data.level == 0:
		level = data.nextLevel
		expBuff = data.nextExpBuff
		questBuff = data.nextRewardBuff
		endlessBossAttackBuff = data.nextEndlessBossAttackBuff
		rankName = RebornUtils.getRebornName(data.nextLevel, true)
		_txtNote = Label.new()
		_txtNote.text = "(" + Localization.text("txt_reborn_note_first") + ")"
		var ls := LabelSettings.new()
		ls.font = Utility.getDefaultFont()
		ls.font_size = 22
		ls.outline_color = Color8(41, 47, 121)
		ls.outline_size = 2 * Utility.OUTLINE_FACTOR
		_txtNote.label_settings = ls
		_txtNote.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_txtNote.z_index = 1
		bgr.add_child(_txtNote)
		_txtNote.size = _txtNote.get_minimum_size()
		_txtNote.position = Vector2(bs.x * 0.5, bs.y * (1 - 0.82)) - _txtNote.size * 0.5
	else:
		level = data.level
		rankName = RebornUtils.getRebornName(data.level, true)
		expBuff = data.expBuff
		questBuff = data.rewardBuff
		endlessBossAttackBuff = data.endlessBossAttackBuff
	_nodeEffect.setDataExp({"name": "EXP", "value": expBuff})
	_nodeEffect.setDataQuest({"name": Localization.text("txt_reborn_buff_quest"), "value": questBuff})
	_nodeEffect.setDataEndlessBossAttack({"name": Localization.text("txt_reborn_buff_endless_boss_attack"),
		"value": endlessBossAttackBuff})
	InventoryItemUI._setText(ui("_labelName"), rankName)
	if is_instance_valid(_rank):
		_rank.queue_free()
	_rank = RebornArmorial.new(level, RebornArmorial.TYPE_NORMAL)
	_rank.position = _mainPos
	bgr.add_child(_rank)
	var w := _rank.getSize().x
	if w > 0:
		_rank.scale = Vector2.ONE * minf(_rank.scale.x, 368 / w)
	if is_instance_valid(_nextRank):
		_nextRank.queue_free()
	_nextRank = RebornArmorial.new(data.nextLevel, RebornArmorial.TYPE_MINI)
	ui("_imgProgressBar").add_child(_nextRank)
	_nextRank.position = _subPos
	_nextRank.visible = data.level != 0


func _setProgressBar(data: RebornData) -> void:
	var myLevel := int(LobbyModule.getInstance().getMyUserInfo().get("level", 0))
	var percent := clampf(myLevel * 100.0 / data.requireLevel, 0, 100) if data.requireLevel > 0 else 0.0
	InventoryItemUI._setText(ui("_labelProgress"), MeowUtils.formatNumber(myLevel, 9, true) + "/" \
		+ MeowUtils.formatNumber(data.requireLevel, 9, true))
	var bar: Control = ui("_progressBar")
	var maxWidth := _size(ui("_imgProgressBar")).x - 8
	bar.offset_right = bar.offset_left + maxf(27, maxWidth * percent / 100)
	for t in _tweens:
		if t:
			t.kill()
	_tweens.clear()
	var btn: Control = ui("_btnAction")
	if myLevel >= data.requireLevel:
		_effectWarnLevelUp()
		_tweens.append(idleBtn(btn, 1, 60))
	else:
		ui("_imgAnchor").visible = false
		ui("_nodeBright").visible = false
		btn.scale = Vector2.ONE


## ActionUtils.idleBtn(btn, scale, fps): pulse forever
static func idleBtn(btn: Control, s: float, fps: float) -> Tween:
	btn.pivot_offset = btn.size * 0.5 if btn.size != Vector2.ZERO else btn.pivot_offset
	btn.scale = Vector2.ONE * s
	var t := btn.create_tween().set_loops()
	for step in [[30, 0.2], [18, 0.3], [4, 0.25], [3, 0.35], [20, 0.2]]:
		t.tween_property(btn, "scale", Vector2.ONE * (s + step[1] * s), step[0] / fps)
	return t


## level reached: the bar glows, the arrow bobs and squashes
func _effectWarnLevelUp() -> void:
	var bright: Control = ui("_nodeBright")
	bright.visible = true
	ui("_imgDark").visible = false
	bright.modulate.a = 0
	var k := 1.7 / 30
	var fade := bright.create_tween().set_loops()
	fade.tween_property(bright, "modulate:a", 80 / 255.0, 3 * k)
	fade.tween_property(bright, "modulate:a", 1.0, 9 * k)
	fade.tween_property(bright, "modulate:a", 120 / 255.0, 13 * k)
	_tweens.append(fade)
	var arrow: Control = ui("_imgAnchor")
	arrow.z_index = 2
	arrow.visible = true
	# anchor point (bottom centre) in the bar: x 15 when the next badge is shown, 22 lower
	var p := Vector2(arrow.anchor_left * _size(ui("_imgProgressBar")).x + arrow.offset_left + arrow.pivot_offset.x,
		arrow.anchor_top * _size(ui("_imgProgressBar")).y + arrow.offset_top + arrow.pivot_offset.y)
	if _nextRank.visible:
		p.x = 15
	p.y += 22
	var sz := Vector2(arrow.offset_right - arrow.offset_left, arrow.offset_bottom - arrow.offset_top)
	arrow.set_anchors_preset(Control.PRESET_TOP_LEFT)
	arrow.size = sz
	arrow.position = p - arrow.pivot_offset
	arrow.scale = Vector2(1, 0.9)
	var y0 := arrow.position.y
	# LobbyAction.getActionButtonMove(20, ...)
	var move := arrow.create_tween().set_loops()
	move.tween_property(arrow, "position:y", y0 - 20, 12 * k)
	move.tween_property(arrow, "position:y", y0, 13 * k)
	_tweens.append(move)
	# LobbyAction.getActionButtonScale(0.16, 0.08, ...)
	var sc := arrow.create_tween().set_loops()
	sc.tween_interval(2 * k)
	sc.tween_property(arrow, "scale", Vector2(1.16, 0.84), 4 * k)
	sc.tween_property(arrow, "scale", Vector2(0.92, 1.08), 6 * k)
	sc.tween_property(arrow, "scale", Vector2.ONE, 12 * k)
	_tweens.append(sc)


## RebornLayer / RebornInfoLayer go inside the profile popup (JS: 3 parents up)
func _getParentShowPopup() -> Node:
	var p := get_parent()
	while p and not (p is ProfileLayer):
		p = p.get_parent()
	return p if p else PopupManager.getParentForPopup()


func _onReborn() -> void:
	var parent := _getParentShowPopup()
	var layer := parent.get_node_or_null("reborn_layer") as RebornLayer
	if layer == null:
		layer = RebornLayer.new()
		layer.setKeepOnHide(true)
		layer.visible = false
		PopupManager.showLayer(layer, "reborn_layer", parent)
		layer.z_index = 10
	else:
		layer.show_popup()


func _onShowLayerInfo() -> void:
	var parent := _getParentShowPopup()
	var layer := parent.get_node_or_null("info_layer") as RebornInfoLayer
	if layer == null:
		layer = RebornInfoLayer.new()
		layer.setKeepOnHide(true)
		PopupManager.showLayer(layer, "info_layer", parent)
		layer.z_index = 10
	else:
		layer.show_popup()
