## PinballMilestoneRewardWidget — ported from src/game/wheel/view/pinball/PinballMilestoneLayout.js
## (PinballMilestoneRewardWidget + ProphecyMilestoneRewardWidgetBehavior; layout Ccs.PinballMilestoneRewardWidget)
## A milestone gift (icon 55 + amount, rotating light when highlighted, the gems it needs). A controller over the
## layout's root: the milestone layout's nested instances, or create() for a new one (root = the new node).
class_name PinballMilestoneRewardWidget
extends RefCounted

var root: Control = null
var _itemId := 0
var _amount := 0.0
var _requiredToken := 0.0
var _lightTween: Tween = null


static func create() -> PinballMilestoneRewardWidget:
	var r := (load(Ccs.PinballMilestoneRewardWidget) as PackedScene).instantiate() as Control
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return PinballMilestoneRewardWidget.new(r)


func _init(r: Control) -> void:
	root = r
	setIsHighlight(false)


func n(nodeName: String) -> Node:
	return root.find_child(nodeName, true, false)


func setIsHighlight(v: bool) -> void:
	var light: Control = n("_nodeLight")
	light.visible = v
	if _lightTween:
		_lightTween.kill()
		_lightTween = null
	if v:
		# AnimationUtils.rotateForever
		_lightTween = light.create_tween().set_loops()
		_lightTween.tween_property(light, "rotation", TAU, 6.0).from(0.0)


func setData(itemId: int, amount: float) -> void:
	_itemId = itemId
	_amount = amount
	var img: Control = n("_imgItem")
	Utility.reloadImageTexture(img, ItemUtils.getItemImage(itemId))
	setItemSize(55, 55)
	(n("_txtAmount") as Label).text = GameUtils.formatTextAmountItem(itemId, amount, 6)


func setItemSize(w: float, h: float) -> void:
	var img: Control = n("_imgItem")
	img.pivot_offset = img.size * 0.5
	img.scale = Vector2.ONE
	EventUiUtils.fitMin(img, w, h)


func getRequiredToken() -> float: return _requiredToken
func setRequiredToken(v: float) -> void: _requiredToken = v
func getItemId() -> int: return _itemId
func getAmount() -> float: return _amount
