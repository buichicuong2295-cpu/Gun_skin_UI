## EffectCollectItemsBuilder — ported from src/game/effect/EffectCollectItemsBuider.js
## Builder around ActionUtils.collectItems; playEffectThrow drops an ItemReward with a jump first.
## Positions are Cocos world points (GameUtils.getWorldPosition), converted into the parent's space.
class_name EffectCollectItemsBuilder
extends RefCounted

var _size := Vector2(65, 65)
var _target_size := Vector2(45, 45)
var _zOrder := 1000
var _parent: Node = null
var _posFrom = null  # null -> centre of the screen
var _posTo = null
var _onFinish: Callable
var _firstItemCallback: Callable
var _itemCallback: Callable
var _duration := 1.0
var _firstDelayTime := 0.0
var _scale := 1.0
var _itemWidget: ItemReward = null
var _itemID := 0
var _amount: float = 0


static func create() -> EffectCollectItemsBuilder:
	return EffectCollectItemsBuilder.new()


static func createBuilder(parent: Node, itemID: int, amount: float) -> EffectCollectItemsBuilder:
	return EffectCollectItemsBuilder.new().setParent(parent).setItemInfo(itemID, amount).setZOrder(100)


func setItemInfo(itemID: int, amount: float) -> EffectCollectItemsBuilder:
	_itemID = itemID
	_amount = amount
	return self


func getItemID() -> int: return _itemID
func getItemAmount() -> float: return _amount
func setDuration(d: float) -> EffectCollectItemsBuilder: _duration = d; return self
func setFirstDelayTime(t: float) -> EffectCollectItemsBuilder: _firstDelayTime = t; return self
func setParent(p: Node) -> EffectCollectItemsBuilder: _parent = p; return self
func setSize(s: Vector2) -> EffectCollectItemsBuilder: _size = s; return self
func setTargetSize(s: Vector2) -> EffectCollectItemsBuilder: _target_size = s; return self
func setPositionFrom(p: Vector2) -> EffectCollectItemsBuilder: _posFrom = p; return self
func setPositionTo(p: Vector2) -> EffectCollectItemsBuilder: _posTo = p; return self
func setZOrder(z: int) -> EffectCollectItemsBuilder: _zOrder = z; return self
func setFinishCallback(cb: Callable) -> EffectCollectItemsBuilder: _onFinish = cb; return self
func setFirstItemCallback(cb: Callable) -> EffectCollectItemsBuilder: _firstItemCallback = cb; return self
func setItemCallback(cb: Callable) -> EffectCollectItemsBuilder: _itemCallback = cb; return self
func setScale(s: float) -> EffectCollectItemsBuilder: _scale = s; return self


func _parentOrScene() -> Node:
	if is_instance_valid(_parent):
		return _parent
	return Engine.get_main_loop().current_scene


func play() -> EffectCollectItemsBuilder:
	var parent := _parentOrScene()
	if not parent:
		return self
	var frames := GameUtils.getAnimFrames(_itemID)
	var amount := GameUtils._getItemAmountForCollectingAmin(_itemID, _amount)
	var from = GameUtils.toNodeSpace(parent, _posFrom) if _posFrom != null else null
	var to = GameUtils.toNodeSpace(parent, _posTo) if _posTo != null else null
	ActionUtils.collectItems(parent, "", frames, amount, from, to, _itemCallback, _duration, _size, _target_size,
		_onFinish, _firstItemCallback, _firstDelayTime, _zOrder, _itemID)
	return self


func playEffectThrow() -> void:
	var parent := _parentOrScene()
	if not parent:
		return
	var reward := ItemReward.create()
	reward.setID(_itemID)
	reward.setAmount(_amount)
	reward.scale = Vector2.ONE * _scale
	reward.setBgrVisible(false)
	parent.add_child(reward)
	if parent is Control:
		EventUiUtils.setLocalZOrder(reward, _zOrder)
	var from := GameUtils.toLocal(parent, _posFrom if _posFrom != null else GameUtils.getWinSize(parent) * 0.5)
	var to := GameUtils.toLocal(parent, _posTo if _posTo != null else GameUtils.getWinSize(parent) * 0.5)
	reward.position = from
	var t := reward.create_tween()
	t.tween_method(func(k: float):  # cc.jumpTo(0.45, posTo, 50, 1)
		reward.position = from.lerp(to, k) + Vector2(0, -50 * 4 * k * (1 - k)), 0.0, 1.0, 0.45)
	_itemWidget = reward


func clearItem(useFade: bool) -> void:
	if is_instance_valid(_itemWidget):
		if useFade:
			var w := _itemWidget
			var t := w.create_tween()
			t.tween_property(w, "modulate:a", 0.0, 0.25)
			t.tween_callback(w.queue_free)
		else:
			_itemWidget.queue_free()
	_itemWidget = null
