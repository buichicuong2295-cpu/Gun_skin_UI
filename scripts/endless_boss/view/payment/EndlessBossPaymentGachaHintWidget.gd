## EndlessBossPaymentGachaHintWidget — ported from src/game/endless-boss/view/payment/EndlessBossPaymentGachaHintWidget.js
## The hint above a random gear pool gift of the forge tab: "random {rarity} gear" + the gears of the pool (2 rows,
## tap = item hint); pops in above the target (kept inside the screen), a touch anywhere hides it.
## (The "point" type is a leftover of the prophecy copy: its layout is only toggled.)
class_name EndlessBossPaymentGachaHintWidget
extends BaseNode

enum Type { Item, EndlessBossPaymentPoint }

var _targetNode: Node = null
var _isShown := false
var _lastNodeID = null
var _itemsGear: Array = []
var _hideCallback: Callable = Callable()
var _hintDelegate: ItemHintDelegate = null
var _showTween: Tween = null


static func create() -> EndlessBossPaymentGachaHintWidget:
	var w := EndlessBossPaymentGachaHintWidget.new()
	w.syncAllChild(Ccs.EndlessBossPaymentGachaHintWidget)
	w.size = Vector2.ZERO
	LayoutUtils.freezeAnchors(w._rootNode)
	w._initWidget()
	return w


static func adoptFrom(placeholder: Control) -> EndlessBossPaymentGachaHintWidget:
	var w := EndlessBossPaymentGachaHintWidget.new()
	EventUiUtils.adopt(w, placeholder)
	w._initWidget()
	return w


func _initWidget() -> void:
	_hintDelegate = ItemHintDelegate.new(self)


func setHideCallback(cb: Callable) -> void: _hideCallback = cb
func getItemsGear() -> Array: return _itemsGear
func isShown() -> bool: return _isShown


## the gears of the random pool (EndlessBossGearItem previews), 2 rows
func setItemsByRandomItemID(randomItemID: int) -> void:
	for icon in _itemsGear:
		if is_instance_valid(icon):
			icon.queue_free()
	_itemsGear = []
	var inventory := EndlessBossManager.getInstance().getData().getInventory()
	var itemIds := EndlessBossManager.getInstance().getPaymentData().getRandomItemIds(randomItemID)
	if itemIds.is_empty():
		return
	var firstItemId := int(itemIds[0])
	if not EndlessBossUtils.isGearID(firstItemId):
		return
	var firstConfig = EndlessBossUtils.getGearAndRarityConfig(firstItemId)
	var rarityName: String = Localization.text(firstConfig.rarityConfig.txtName)
	EndlessBossUi._setText(ui("_txtBuffTips"), Localization.text("txt_random_rewards_endless_boss_payment") \
		.replace("{rarity}", rarityName))
	var layoutItems: Control = ui("_layoutItems")
	for id in itemIds:
		var itemId := int(id)
		if not EndlessBossUtils.isGearID(itemId):
			continue
		var c = EndlessBossUtils.getGearAndRarityConfig(itemId)
		var gearData := inventory.createPreviewGearData(c.gearConfig.type, c.rarityConfig.type)
		if not gearData:
			continue
		var icon := EndlessBossGearItem.create(gearData)
		layoutItems.add_child(icon)
		icon.setPressedCallback(func(it): _hintDelegate.showItemHintAtNode(itemId, 0, it, 30))
		_itemsGear.append(icon)
	var maxRow := 2
	var nCol := ceili(float(_itemsGear.size()) / maxRow)
	EventUiUtils.layoutGrid(_itemsGear, layoutItems.size * 0.5, 130, 150, maxi(nCol, 1))


## a touch anywhere hides the shown hint (not swallowed)
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _isShown and is_visible_in_tree():
		hide_hint()


func playAnimShow(autoHideTime: float = 0) -> void:
	modulate.a = 0
	scale = Vector2(0.7, 0.7)
	visible = true
	if _showTween:
		_showTween.kill()
	_showTween = create_tween()
	_showTween.tween_property(self, "scale", Vector2(1.15, 1.15), 0.15)
	_showTween.parallel().tween_property(self, "modulate:a", 1.0, 0.22)
	_showTween.tween_property(self, "scale", Vector2.ONE, 0.15)
	_showTween.tween_callback(func(): _isShown = true)
	if autoHideTime > 0:
		_showTween.tween_interval(autoHideTime)
		_showTween.tween_callback(hide_hint)


## hide(): returns the fade duration
func hide_hint() -> float:
	_hintDelegate.hideItemHint()
	if _showTween:
		_showTween.kill()
	_showTween = create_tween()
	_showTween.tween_property(self, "modulate:a", 0.0, 0.3)
	_showTween.parallel().tween_property(self, "scale", Vector2(1.1, 1.1), 0.15)
	_showTween.parallel().tween_property(self, "scale", Vector2(0.7, 0.7), 0.15).set_delay(0.15)
	_showTween.tween_callback(func():
		_isShown = false
		_targetNode = null
		if _hideCallback.is_valid():
			_hideCallback.call()
		visible = false)
	return 0.3


## above the target (an ItemCell of a random pool), kept inside the screen for the item type
func showAtTarget(node: Node, type: int) -> void:
	if _targetNode == node:
		return
	var nodeID = node.getID() if node.has_method("getID") else null
	if _lastNodeID != nodeID and nodeID != null:
		setItemsByRandomItemID(int(nodeID))
	_lastNodeID = nodeID
	_targetNode = node
	_hintDelegate.hideItemHint()
	var worldPos := GameUtils.getWorldPosition(node)
	if type == Type.Item:
		var items: Control = ui("_layoutRandomItems")
		var itemsX := EventUiUtils.getPos(items).x
		worldPos.x = minf(worldPos.x, GameUtils.getWinSize(self).x - items.size.x * 0.5 - itemsX)
	var p := GameUtils.toNodeSpace(get_parent(), worldPos)
	EventUiUtils.setPos(self, Vector2(p.x, p.y + 20))
	setType(type)
	playAnimShow()


func getTargetNode() -> Node: return _targetNode


func setType(type: int) -> void:
	(ui("_layoutRandomItems") as Control).visible = type == Type.Item
	(ui("_layoutEndlessBossPaymentPoint") as Control).visible = type == Type.EndlessBossPaymentPoint
