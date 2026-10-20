## RewardActions — ActionUtils.scaleIn / scaleOut / scaleFadeOut (src/utils/ActionUtils.js) and
## GameUtils.collectItem (src/utils/GameUtils.js), used by the reward / event layers.
## (kept apart from ActionUtils / GameUtils, which another port owns; can be merged later)
class_name RewardActions
extends RefCounted

const COLLECTING_ANIM_PREFIX := "COLLECTING_ANIM_PREFIX"  # REWARD_ITEM_CONSTANT
const ICON_DESIGN_SIZE := Vector2(70, 70)  # REWARD_ITEM_CONSTANT.getIconDesignSize


static func _scaleOf(node: CanvasItem) -> float:
	if node is Control:
		return (node as Control).scale.x
	if node is Node2D:
		return (node as Node2D).scale.x
	return 1.0


static func _tw(node: CanvasItem) -> Tween:
	if node.has_meta(&"_reward_tween"):
		var old: Tween = node.get_meta(&"_reward_tween")
		if old and old.is_valid():
			old.kill()
	var t := node.create_tween()
	node.set_meta(&"_reward_tween", t)
	return t


## node.stopAllActions() for tweens started here
static func stop(node: CanvasItem) -> void:
	if is_instance_valid(node) and node.has_meta(&"_reward_tween"):
		var old: Tween = node.get_meta(&"_reward_tween")
		if old and old.is_valid():
			old.kill()


## scale 0 -> (scale + dscale) -> scale
static func scaleIn(node: CanvasItem, duration: float = 0.2, delay: float = 0.0, dscale: float = 0.2,
		callback: Callable = Callable()) -> void:
	if not is_instance_valid(node):
		return
	var s := _scaleOf(node)
	node.set(&"scale", Vector2.ZERO)
	var t := _tw(node)
	t.tween_interval(delay)
	t.tween_property(node, "scale", Vector2.ONE * (s + dscale), duration * 0.8)
	t.tween_property(node, "scale", Vector2.ONE * s, duration * 0.2)
	if callback.is_valid():
		t.tween_callback(callback)


static func scaleOut(node: CanvasItem, duration: float = 0.2, delay: float = 0.0, dscale: float = 0.2,
		callback: Callable = Callable()) -> void:
	if not is_instance_valid(node):
		return
	var s := _scaleOf(node)
	var t := _tw(node)
	t.tween_interval(delay)
	t.tween_property(node, "scale", Vector2.ONE * (s + dscale), duration * 0.2)
	t.tween_property(node, "scale", Vector2.ZERO, duration * 0.8)
	if callback.is_valid():
		t.tween_callback(callback)


static func scaleFadeOut(node: CanvasItem, duration: float = 0.1, delay: float = 0.0, dscale: float = 0.2) -> void:
	if not is_instance_valid(node):
		return
	var s := _scaleOf(node)
	var t := _tw(node)
	t.tween_interval(delay)
	t.tween_property(node, "scale", Vector2.ONE * (s + dscale), duration)
	t.parallel().tween_property(node, "modulate:a", 0.0, duration)


static func fadeTo(node: CanvasItem, duration: float, alpha: float) -> void:
	if is_instance_valid(node):
		node.create_tween().tween_property(node, "modulate:a", alpha, duration)


## GameUtils.collectItem(itemID, amount, fromPos, desNode, parent, delay, callback, maxCharacters):
## icons fly from fromPos (Cocos world) to desNode; desNode pulses on each arrival; "+amount" pops at the end
static func collectItem(itemID: int, itemAmount: float, fromPos, desNode: CanvasItem, parent: Node,
		delay: float = 0.0, callback: Callable = Callable(), maxCharacters: int = 7) -> void:
	if not is_instance_valid(parent) or not is_instance_valid(desNode):
		return
	var win := GameUtils.getWinSize(parent)
	var from: Vector2 = GameUtils.toNodeSpace(parent, fromPos if fromPos != null else win * 0.5)
	var toPos := GameUtils.toNodeSpace(parent, GameUtils.getWorldPosition(desNode))
	var frames := GameUtils.getAnimFrames(itemID)
	var amount := GameUtils._getItemAmountForCollectingAmin(itemID, itemAmount)
	var itemCallback := func():
		if not is_instance_valid(desNode) or desNode.get_meta(&"_isHighlightingCollecting", false):
			return
		desNode.set_meta(&"_isHighlightingCollecting", true)
		var s := _scaleOf(desNode)
		var t := desNode.create_tween()
		t.tween_property(desNode, "scale", Vector2.ONE * (s + 0.15), 0.05)
		t.tween_property(desNode, "scale", Vector2.ONE * s, 0.05)
		t.tween_callback(func(): desNode.set_meta(&"_isHighlightingCollecting", false))
	var onFinish := func():
		GameUtils.animEarnItem(itemID, itemAmount, parent, toPos, 0, 0, 4, true, maxCharacters)
		if callback.is_valid():
			callback.call()
	ActionUtils.collectItems(parent, COLLECTING_ANIM_PREFIX + str(itemID), frames, amount, from, toPos, itemCallback,
		1.0, ICON_DESIGN_SIZE, null, onFinish, Callable(), delay)
