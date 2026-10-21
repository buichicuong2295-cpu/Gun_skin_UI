## VipDailyGiftIcon — ported from src/game/vip/view/VipDailyGiftBox.js (VipDailyGiftIcon)
## A gift icon 65 x 65 (fitted) with its amount at the bottom right (yellow, hidden for the VIP coupon).
## Zero-size node, origin = the icon centre.
class_name VipDailyGiftIcon
extends Control

const PNL_SIZE := 65.0

var _pnl: Control
var _icon: TextureRect
var _txtAmount: Label
var _id := 0
var _amount := 0.0


static func create() -> VipDailyGiftIcon:
	return VipDailyGiftIcon.new()


func _init() -> void:
	name = "VipDailyGiftIcon"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pnl = Control.new()
	_pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pnl.size = Vector2.ONE * PNL_SIZE
	_pnl.position = -_pnl.size * 0.5
	add_child(_pnl)
	_icon = TextureRect.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pnl.add_child(_icon)
	_txtAmount = Utility.createText("", 30)
	_txtAmount.name = "_txtAmount"
	_pnl.add_child(_txtAmount)
	setTextAmountColor(Color("#FFFF00"), Color("#453121"))


func setTextAmountColor(txtColor: Color, outlineColor: Color) -> void:
	var ls := Utility._settings(_txtAmount)
	ls.font_color = txtColor
	ls.outline_color = outlineColor
	ls.outline_size = 2 * 2


func setInfo(id: int, amount: float) -> void:
	_id = id
	_amount = amount
	var tex := ResMgr.getTexture(ItemUtils.getItemImage(id))
	_icon.texture = tex
	_icon.size = tex.get_size() if tex else Vector2.ONE * PNL_SIZE
	_icon.pivot_offset = _icon.size * 0.5
	_icon.position = (_pnl.size - _icon.size) * 0.5
	_txtAmount.text = GameUtils.formatTextAmountItem(id, amount)
	_txtAmount.size = _txtAmount.get_minimum_size()
	# anchor (1, 0) at (95 %, -10 %) of the panel (Cocos y up)
	_txtAmount.position = Vector2(PNL_SIZE * 0.95 - _txtAmount.size.x, PNL_SIZE * 1.1 - _txtAmount.size.y)
	var maxW := PNL_SIZE * 1.1
	if _txtAmount.size.x > maxW:
		_txtAmount.pivot_offset = Vector2(_txtAmount.size.x, _txtAmount.size.y)
		_txtAmount.scale = Vector2.ONE * (maxW / _txtAmount.size.x)
	_adjust()
	_txtAmount.visible = id != ItemConstants.ITEM_ID.VIP_COUPON


func getID() -> int: return _id
func getAmount() -> float: return _amount


func _adjust() -> void:
	if _icon.size.x <= 0 or _icon.size.y <= 0:
		return
	_icon.scale = Vector2.ONE * minf(PNL_SIZE / _icon.size.x, PNL_SIZE / _icon.size.y)


func setTargetSize(target: Vector2) -> void:
	scale = Vector2.ONE * minf(target.x / PNL_SIZE, target.y / PNL_SIZE)


## the icon centre in Cocos world (for collectItem)
func getWorldPosition() -> Vector2:
	return GameUtils.getWorldPosition(self)
