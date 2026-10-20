## RebornEffectWidget — ported from src/game/profile/reborn/view/RebornEffectWidget.js
## (layout Res.REBORN_EFFECT_WIDGET_CCS): "permanent effects" box with three buff rows (EXP, quest reward, endless
## boss attack). Origin = box centre.
class_name RebornEffectWidget
extends BaseNode

var _nodeEffectExp: RebornEffectMilestone = null
var _nodeEffectQuest: RebornEffectMilestone = null
var _nodeEffectEndlessBossAttack: RebornEffectMilestone = null


func _init() -> void:
	super()
	syncAllChild(Res.REBORN_EFFECT_WIDGET_CCS)
	var bg: Control = ui("_imgEffectBackground")
	var bs := Vector2(bg.offset_right - bg.offset_left, bg.offset_bottom - bg.offset_top)
	# rows at Cocos y 128 / 96 / 33 (25 in Myanmar) of the box
	_nodeEffectExp = _addRow(bg, Vector2(bs.x * 0.5, bs.y - 128))
	_nodeEffectQuest = _addRow(bg, Vector2(bs.x * 0.5, bs.y - 96))
	var y := 25.0 if GC.DEFAULT_LANGUAGE == LangsConfig.MM else 33.0
	_nodeEffectEndlessBossAttack = _addRow(bg, Vector2(bs.x * 0.5, bs.y - y))
	InventoryItemUI._setText(ui("_labelEffectTitle"), Localization.text("txt_eternal_effect"))
	var title: Control = ui("_labelEffectTitle")
	if title is Label:
		(title as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _addRow(bg: Control, p: Vector2) -> RebornEffectMilestone:
	var row := RebornEffectMilestone.new()
	bg.add_child(row)
	row.position = p
	return row


func setDataExp(data: Dictionary) -> void:
	_nodeEffectExp.setData(data)


func setDataQuest(data: Dictionary) -> void:
	_nodeEffectQuest.setData(data)


func setDataEndlessBossAttack(data: Dictionary) -> void:
	_nodeEffectEndlessBossAttack.setData(data)


func getNodeEffectExp() -> RebornEffectMilestone:
	return _nodeEffectExp


func getNodeEffectQuest() -> RebornEffectMilestone:
	return _nodeEffectQuest


func getNodeEffectEndlessBossAttack() -> RebornEffectMilestone:
	return _nodeEffectEndlessBossAttack
