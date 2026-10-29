## EffectTakeItemLayer — ported from src/game/effect/EffectTakeItemLayer.js (game.EffectTakeItemLayer)
## Bought-item effect over the medal shop: the screen dims, the container (the inventory icon) fades in; one item:
## its icon grows at the item and flies into the container, which squashes; several: icons burst from the screen
## (Cocos y 0.4) and fly into it, "+amount" at the end. A tap hides it (touches are not swallowed).
## Positions are Cocos points (y up) of this full-screen layer (= Cocos world: the shop sits at the origin).
class_name EffectTakeItemLayer
extends Control

const BLACK_OPACITY := 150 / 255.0

var _iconContainer: Sprite2D
var _iconItem: Sprite2D
var _blackLayer: ColorRect
var _scaleContainer := 0.85


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_addBlackLayer()
	_addItem()
	_addContainer()


## the parent's full rect: call once added
func fitParent() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if size == Vector2.ZERO:
		size = GameUtils.getWinSize(self)
	_iconItem.position = size * 0.5


## the touch listener: a release hides the layer while it is shown (swallowTouches false: the tap goes on)
func _input(e: InputEvent) -> void:
	if visible and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		visible = false


func _cc(p: Vector2) -> Vector2:
	return Vector2(p.x, size.y - p.y)


func _addBlackLayer() -> void:
	_blackLayer = ColorRect.new()
	_blackLayer.color = Color.BLACK
	_blackLayer.modulate.a = BLACK_OPACITY
	_blackLayer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blackLayer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blackLayer.z_index = -1
	add_child(_blackLayer)


func _addItem() -> void:
	_iconItem = Sprite2D.new()
	_iconItem.texture = ResMgr.getTexture("icon_dragon_wings.png")
	_iconItem.z_index = 2
	add_child(_iconItem)


func _addContainer() -> void:
	_iconContainer = Sprite2D.new()
	_iconContainer.texture = ResMgr.getTexture("icon_medal_shop.png")
	_iconContainer.scale = Vector2.ONE * _scaleContainer
	_iconContainer.z_index = 1
	add_child(_iconContainer)


func setItem(fileName: String) -> void:
	var tex := ResMgr.getTexture(fileName)
	if tex:
		_iconItem.texture = tex


func setContainer(fileName: String) -> void:
	var tex := ResMgr.getTexture(fileName)
	if tex:
		_iconContainer.texture = tex


## setContainerPosition(x, y): Cocos point
func setContainerPosition(x: float, y: float) -> void:
	_iconContainer.position = _cc(Vector2(x, y))


## stopAllActions
func _killTweens(node: Node) -> void:
	for key in [&"_tween", &"_scaleTween"]:
		_killTween(node, key)


func _killTween(node: Node, key: StringName) -> void:
	if node.has_meta(key):
		var t = node.get_meta(key)
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()
		node.remove_meta(key)


## node.runAction(...): the fade / move action of a node (key) replaces its previous one, the scale ones
## (_scaleTween) run beside it
func _tween(node: Node, key: StringName = &"_tween") -> Tween:
	_killTween(node, key)
	var t := node.create_tween()
	node.set_meta(key, t)
	return t


func reset() -> void:
	for n in [_iconItem, _iconContainer, _blackLayer, self]:
		_killTweens(n)
	_iconItem.scale = Vector2.ONE
	_iconContainer.scale = Vector2.ONE * _scaleContainer
	_iconContainer.modulate.a = 0.0
	_iconItem.modulate.a = 0.0
	_blackLayer.modulate.a = 0.0
	_iconItem.position = size * 0.5


## play(itemPosition, itemId, amount, callback): itemPosition = the bought item's icon (Cocos)
func play(itemPosition, itemId: int, amount: int, callback: Callable = Callable()) -> void:
	if amount == 1:
		playEffectBuyOnlyOne(itemPosition, callback)
	elif amount > 1:
		playEffectBuyMany(itemId, amount, callback)


func _containerIdle() -> void:
	var s := _scaleContainer
	var t := _tween(_iconContainer, &"_scaleTween")
	t.tween_property(_iconContainer, "scale", Vector2(s + 0.2, s - 0.2), 0.2)
	t.tween_property(_iconContainer, "scale", Vector2(s - 0.2, s + 0.2), 0.2)
	t.tween_property(_iconContainer, "scale", Vector2(s, s), 0.1)


func playEffectBuyOnlyOne(itemPosition = null, callback: Callable = Callable()) -> void:
	var pos: Vector2 = _cc(itemPosition) if itemPosition != null else size * 0.5
	reset()
	_iconItem.visible = true
	_iconItem.position = pos
	var duration := 0.4
	_tween(_iconContainer).tween_property(_iconContainer, "modulate:a", 1.0, duration)
	_tween(_blackLayer).tween_property(_blackLayer, "modulate:a", BLACK_OPACITY, duration)
	var t := _tween(_iconItem)
	# spawn(fadeIn 0.4, scaleTo 0.6 -> 1.5)
	t.tween_property(_iconItem, "modulate:a", 1.0, duration)
	t.parallel().tween_property(_iconItem, "scale", Vector2(1.5, 1.5), duration * 1.5)
	t.tween_interval(0.03)
	# spawn(moveTo container 0.6, scaleTo 0.6 -> 0.5)
	duration = 0.6
	t.tween_property(_iconItem, "position", _iconContainer.position, duration)
	t.parallel().tween_property(_iconItem, "scale", Vector2(0.5, 0.5), duration)
	# spawn(containerIdle, fadeOut 0.5)
	t.tween_callback(_containerIdle)
	t.tween_property(_iconItem, "modulate:a", 0.0, 0.5)
	t.tween_interval(0.1)
	t.tween_callback(func():
		_tween(_blackLayer).tween_property(_blackLayer, "modulate:a", 0.0, 0.2)
		_tween(_iconContainer).tween_property(_iconContainer, "modulate:a", 0.0, 0.2)
		var h := _tween(self)
		h.tween_interval(0.2)
		h.tween_callback(func(): visible = false)
		if callback.is_valid():
			callback.call())


func playEffectBuyMany(itemId: int, amount: int, callback: Callable = Callable()) -> void:
	reset()
	_iconItem.visible = false
	_tween(_iconContainer).tween_property(_iconContainer, "modulate:a", 1.0, 0.4)
	_tween(_blackLayer).tween_property(_blackLayer, "modulate:a", BLACK_OPACITY, 0.4)
	spawnItem(itemId, amount, callback)


func spawnItem(itemId: int, itemAmount: int, callback: Callable = Callable()) -> void:
	var toPos := Vector2(_iconContainer.position.x, size.y - _iconContainer.position.y)  # Cocos
	var frames := GameUtils.getAnimFrames(itemId)
	var amount := GameUtils._getItemAmountForCollectingAmin(itemId, itemAmount)
	var itemCallback := func():
		_iconContainer.scale = Vector2.ONE * _scaleContainer
		_containerIdle()
	var onFinish := func():
		GameUtils.animEarnItem(itemId, itemAmount, self, Vector2(toPos.x + 20, toPos.y - 30), 0, 2)
		_tween(_blackLayer).tween_property(_blackLayer, "modulate:a", 0.0, 0.2)
		var t := _tween(_iconContainer)
		t.tween_interval(1)
		t.tween_property(_iconContainer, "modulate:a", 0.0, 0.2)
		if callback.is_valid():
			callback.call()
	ActionUtils.collectItems(self, "", frames, amount, Vector2(size.x * 0.5, size.y * 0.4), toPos, Callable(), 1,
		null, Vector2(75, 75), onFinish, itemCallback, 0, 2, itemId)


func setContainerScale(s: float) -> void:
	_scaleContainer = s
	_iconContainer.scale = Vector2.ONE * s
