## RebornEffectMilestone — ported from src/game/profile/reborn/view/RebornEffectMilestone.js
## (layout Res.REBORN_EFFECT_MILESTONE_CCS): one buff row "• name   +value%", or "• name  +prev% > +value%" when
## prevValue is given. setData({name, value, prevValue?, scaleName?, scaleFontSize?}). Origin = row centre.
class_name RebornEffectMilestone
extends BaseNode

const MARGIN := 10.0

var _data: Dictionary = {}
var _buffX := 0.0
var _buffW := 0.0
var _buffTop := 0.0


func _init() -> void:
	super()
	syncAllChild(Res.REBORN_EFFECT_MILESTONE_CCS)
	if GC.DEFAULT_LANGUAGE == LangsConfig.MM:
		Utility._settings(ui("_txtBuff")).font_size = 19
	# the layout's text box: x 115, 200 wide, top 4 above the row (anchored on the row's bottom)
	var buff: Label = ui("_txtBuff")
	var root: Control = ui("_root")
	_buffX = buff.offset_left
	_buffW = buff.offset_right - buff.offset_left
	_buffTop = (root.offset_bottom - root.offset_top) + buff.offset_top
	buff.clip_text = false
	buff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	buff.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	buff.set_anchors_preset(Control.PRESET_TOP_LEFT)


func setData(data: Dictionary) -> void:
	if data.is_empty():
		return
	_data = data
	var root: Control = ui("_root")
	var rs := Vector2(root.offset_right - root.offset_left, root.offset_bottom - root.offset_top)
	var buff: Label = ui("_txtBuff")
	buff.text = str(data.get("name", ""))
	buff.position.y = _buffTop
	buff.pivot_offset = Vector2.ZERO
	if data.has("scaleName"):
		buff.scale = Vector2.ONE * float(data["scaleName"])
	if data.has("scaleFontSize"):
		Utility._settings(buff).font_size = int(Utility._settings(buff).font_size * float(data["scaleFontSize"]))
	var cur: Label = ui("_txtCurrentValue")
	var prev: Label = ui("_txtPrevValue")
	var up: Control = ui("_imgLevelUp")
	cur.text = "+" + str(data.get("value", 0)) + "%"
	TextUtils.fitTextWidth(cur, 85)
	var hasPrev: bool = data.get("prevValue") != null
	up.visible = hasPrev
	prev.visible = hasPrev
	var node: Control = ui("_nodeBuffValue")
	if hasPrev:
		prev.text = "+" + str(data["prevValue"]) + "%"
		TextUtils.fitTextWidth(prev, 85)
		# UIUtils.alignCenterNodes([prev, up, cur], margin) around the value node's origin
		var nodes := [prev, up, cur]
		var widths := []
		var total := MARGIN * (nodes.size() - 1)
		for n in nodes:
			var w: float = (n.get_minimum_size().x if n is Label else n.size.x) * n.scale.x
			widths.append(w)
			total += w
		var x := -total * 0.5
		for i in nodes.size():
			var n: Control = nodes[i]
			var h: float = n.offset_bottom - n.offset_top
			var ay: float = n.offset_top + n.pivot_offset.y  # alignCenterNodes keeps y (zero-size parent: offsets)
			n.set_anchors_preset(Control.PRESET_TOP_LEFT)
			if n is Label:
				(n as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				n.size = Vector2(widths[i] / n.scale.x, h)
			n.position = Vector2(x, ay - n.pivot_offset.y)
			x += widths[i] + MARGIN
		buff.position.x = 30
		buff.size = Vector2(_buffW, 0)
		var buffRight := buff.position.x + _buffW * buff.scale.x
		var s := minf(1.0, (rs.x - buffRight - 10) / total)
		node.scale = Vector2(s, s)
		node.set_anchors_preset(Control.PRESET_TOP_LEFT)
		node.position = Vector2(rs.x - total * s * 0.5, rs.y * 0.5)
	else:
		buff.position.x = _buffX
		buff.size = Vector2((rs.x - _buffX) / buff.scale.x, 0)


func getNodeBuffValue() -> Control:
	return ui("_nodeBuffValue")
