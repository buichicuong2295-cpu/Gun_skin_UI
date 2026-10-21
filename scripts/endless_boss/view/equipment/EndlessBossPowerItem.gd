## EndlessBossPowerItem — ported from src/game/endless-boss/view/equipment/EndlessBossPowerItem.js
## (EndlessBossPowerItemBehavior + EndlessBossPowerItem1 / EndlessBossPowerItem2, variant 1 or 2) The total power
## number (runs green up / red down, pulses) with its icon placed next to it.
class_name EndlessBossPowerItem
extends BaseNode

const ORIGIN_COLOR := Color("#FEEE00")

var _variant := 1
var _inventory: EndlessBossInventoryData = null
var _power := 0.0
## the label's anchored edge (offset from the item origin): right edge when right aligned
var _edge := 0.0
var _rightAligned := true


static func adoptFrom(placeholder: Control, variant: int) -> EndlessBossPowerItem:
	var p := EndlessBossPowerItem.new()
	EventUiUtils.adopt(p, placeholder)
	p._variant = variant
	p._inventory = EndlessBossManager.getInstance().getData().getInventory()
	var txt: Label = p.ui("_txtPower")
	p._rightAligned = txt.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT
	p._edge = txt.offset_right if p._rightAligned else txt.offset_left
	return p


func updatePower(useAnim: bool, delayAnim: float = 0) -> void:
	var txt: Label = ui("_txtPower")
	txt.scale = Vector2.ONE
	Utility.setTextColor(txt, ORIGIN_COLOR)
	var power := _inventory.getTotalPower()
	if not useAnim:
		txt.text = MeowUtils.formatNumber(power, 13)
		_updateIconPos()
	else:
		_updateTxt(_power, power, delayAnim)
	_power = power


func _updateTxt(fromAmount: float, toAmount: float, delay: float) -> void:
	var txt: Label = ui("_txtPower")
	txt.text = MeowUtils.formatNumber(fromAmount, 13)
	if fromAmount == toAmount:
		return
	get_tree().create_timer(delay).timeout.connect(func():
		if not is_instance_valid(txt):
			return
		Utility.setTextColor(txt, Color("#70F345") if fromAmount < toAmount else Color("#F37045"))
		EndlessBossUi.updateTextAmount(txt, fromAmount, toAmount, 0.5, func():
			txt.pivot_offset = txt.size * 0.5
			var t := txt.create_tween()
			t.tween_property(txt, "scale", Vector2.ONE * 1.1, 0.2)
			t.tween_interval(0.5)
			t.tween_property(txt, "scale", Vector2.ONE, 0.2)
			t.tween_callback(func(): Utility.setTextColor(txt, ORIGIN_COLOR)))
		var follow := txt.create_tween().set_loops(int(0.5 * 60))
		follow.tween_callback(_updateIconPos)
		follow.tween_interval(1.0 / 60))


## variant 1: the icon left of a right-aligned number; variant 2: just left of the number's anchor
## (the label keeps its anchored edge: offsets only, the anchors are a point)
func _updateIconPos() -> void:
	var txt: Label = ui("_txtPower")
	var img: Control = ui("_imgPower")
	var w := txt.get_minimum_size().x
	if _rightAligned:
		txt.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		txt.offset_left = _edge - w
		txt.offset_right = _edge
	else:
		txt.grow_horizontal = Control.GROW_DIRECTION_END
		txt.offset_left = _edge
		txt.offset_right = _edge + w
	txt.pivot_offset = Vector2(w if _rightAligned else 0.0, txt.size.y * 0.5)
	var tx := UIUtils.getCocosX(txt)
	var x := tx - w - 5 if _variant == 1 else tx - 5
	EventUiUtils.setX(img, x)
