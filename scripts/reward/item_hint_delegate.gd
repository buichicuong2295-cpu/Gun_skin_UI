## ItemHintDelegate — ported from src/base/ui/ItemHintDelegate.js
## JS mixes it into popups; here the popup owns one: `_hintDelegate = ItemHintDelegate.new(hintParent)`.
## Positions are Godot local positions in the hint parent (JS passes Cocos points in that parent).
## TODO: card chest hints (CCHintNormal / CCHintPity), endless boss gear,
## Event16 fruit ids (no hint in JS).
class_name ItemHintDelegate
extends RefCounted

const HINT_TYPE := {ITEM = "item", CARD_CHEST_NORMAL = "card_chest_normal", CARD_CHEST_PITY = "card_chest_pity"}

var _parent: Node = null
var _zOrder = null
var _hint: ItemHint = null
var _targetNode: Node = null
var _piggyVoucherInfo = null


func _init(hintParent: Node, zOrder = null) -> void:
	_parent = hintParent
	_zOrder = zOrder
	_addHint()


func getHint() -> ItemHint:
	return _hint if is_instance_valid(_hint) else null


func _addHint() -> void:
	_hint = ItemHint.create()
	_hint._hintType = HINT_TYPE.ITEM
	_hint.visible = false
	if _zOrder != null:
		_hint.z_index = int(_zOrder)
	if is_instance_valid(_parent):
		_parent.add_child(_hint)


func _ensureHint() -> void:
	if getHint():
		return
	_addHint()


func _layoutHint(p: Vector2, offsetY: float) -> void:
	if not getHint():
		return
	_hint.position = p
	_hint.autoLayout(offsetY)


## itemID, autoHideTime (-1: no auto hide), position (Godot, hint parent space), offsetY
func showItemHint(itemID: int, autoHideTime: float, p: Vector2, offsetY: float = 0) -> void:
	if ItemsManager.getInstance().checkItemGroup(itemID, ItemConstants.GROUP.BLIND_BOX):
		showBlindBoxInfo(itemID)
		return
	_ensureHint()
	if itemID == _hint.getCurrentItemID():
		hideItemHint()
		return
	_hint.setPiggyVoucherInfo(_piggyVoucherInfo)
	_hint.position = p
	_hint.show_hint(itemID, autoHideTime)
	_layoutHint(p, offsetY)


func setPiggyVoucherHintInfo(info) -> void:
	_piggyVoucherInfo = info


## hint pointing at the centre of `node` (same item on another node shows again)
func showItemHintAtNode(itemId: int, autoHideSeconds: float, node: CanvasItem, offsetY: float = 0) -> void:
	_ensureHint()
	if node != _targetNode:
		_hint.resetItemID()
	var hp := _hint.get_parent() as CanvasItem
	var c: Vector2 = node.get_global_transform() * ((node as Control).size * 0.5 if node is Control else Vector2.ZERO)
	var p := hp.get_global_transform().affine_inverse() * c if hp else c
	showItemHint(itemId, autoHideSeconds, p, offsetY)
	_targetNode = node


## a blind box: its contents (JS ItemsManager.showBlindPopupInfoPopup, on the running scene)
func showBlindBoxInfo(boxId: int) -> void:
	BlindBoxManager.getInstance().showBlindBoxInfoPopup(boxId)


func hideItemHint() -> void:
	if getHint():
		_hint.hide_hint()
