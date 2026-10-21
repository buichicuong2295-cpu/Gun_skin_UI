## EndlessBossDialogHand — ported from src/game/endless-boss/view/tutorial/EndlessBossDialogHand.js
## Highlights a node: moved over the tutorial dim (paused), with a tapping hand or not; with the hand it waits for the
## node's tap (ENDLESS_BOSS_HAND_TAP), else it is done at once. The nodes go back when the tutorial clears.
class_name EndlessBossDialogHand
extends EndlessBossDialogBehavior

## node -> {parent, index, processMode}
var _highlighted := {}
var _hand: Control = null


static func create(stageID: int, stepID: int) -> EndlessBossDialogHand:
	var d := EndlessBossDialogHand.new()
	d.syncAllChild(Ccs.EndlessBossDialogHand)
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(d.ui("_layoutPopup") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	d._setIds(stageID, stepID)
	return d


## vec2: the hand's offset (Cocos)
func flowNode(node: Node, addHand: bool, vec2 = null) -> void:
	if not is_instance_valid(node):
		return
	if vec2 == null:
		vec2 = Vector2(50, -50)
	var parent := node.get_parent()
	if parent:
		_highlighted[node] = {parent = parent, index = node.get_index(), processMode = node.process_mode}
	_reparentLater.call_deferred(node, addHand, vec2)


## once this dialog is in the tutorial layer
func _reparentLater(node: Node, addHand: bool, vec2: Vector2) -> void:
	if not is_instance_valid(node) or not is_inside_tree():
		return
	var popup: Control = ui("_layoutPopup")
	node.reparent(popup, true)
	# cc.director.getActionManager().pauseTarget(node): the play entities stop (a button keeps its input)
	# (only the flying orb: a disabled spine would not draw; the play is paused anyway)
	if node is EndlessBossOrb:
		node.process_mode = Node.PROCESS_MODE_DISABLED
	_hand = null
	if addHand:
		var center: Vector2 = (node as CanvasItem).get_global_transform() * ((node as Control).pivot_offset if node is Control else Vector2.ZERO)
		var pos: Vector2 = popup.get_global_transform().affine_inverse() * center
		_hand = _createHandTips(pos, vec2)
		popup.add_child(_hand)


## AnimationUtils.createHandTips: a glow bubbling at pos, the hand tapping toward it from dpos
func _createHandTips(pos: Vector2, dpos: Vector2) -> Control:
	var node := Control.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = pos
	var glow := TextureRect.new()
	glow.texture = ResMgr.getTexture("endless_boss_tut_glow.png")
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if glow.texture:
		glow.size = glow.texture.get_size()
	glow.pivot_offset = glow.size * 0.5
	glow.position = -glow.pivot_offset
	glow.scale = Vector2.ZERO
	node.add_child(glow)
	var gt := glow.create_tween().set_loops()
	gt.tween_interval(0.5)
	gt.tween_callback(func():
		glow.scale = Vector2.ZERO
		glow.modulate.a = 80 / 255.0)
	gt.tween_property(glow, "scale", Vector2.ONE, 0.5)
	gt.parallel().tween_property(glow, "modulate:a", 0.0, 0.5)
	var hand := TextureRect.new()
	hand.texture = ResMgr.getTexture("endless_boss_tut_hand.png")
	hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if hand.texture:
		hand.size = hand.texture.get_size()
	hand.scale = Vector2.ONE * 0.5
	# anchor (0.25, 0.85) at dpos (Cocos y up)
	hand.pivot_offset = Vector2(hand.size.x * 0.25, hand.size.y * 0.15)
	var handPos := Vector2(dpos.x, -dpos.y) - hand.pivot_offset
	hand.position = handPos
	hand.rotation_degrees = 90 - rad_to_deg(atan2(-dpos.y, -dpos.x))
	node.add_child(hand)
	var ht := hand.create_tween().set_loops()
	ht.tween_property(hand, "position", handPos + Vector2(-dpos.x, dpos.y), 0.5)
	ht.tween_property(hand, "position", handPos, 0.5)
	node.scale = Vector2.ZERO
	node.create_tween().tween_property(node, "scale", Vector2.ONE, 0.15)
	return node


func customPositionHand(dx: float = 0, dy: float = 0) -> void:
	if _hand:
		_hand.position += Vector2(dx, -dy)


func startShow() -> void:
	visible = true
	if _hand:
		EventBus.addListenerToNode(self, CustomEvent.ENDLESS_BOSS_HAND_TAP, func(_d): _onTap())
		callbackShow()
	else:
		finished()


func _onTap() -> void:
	finished()


func clearNodeHighLight() -> void:
	for node in _highlighted:
		var info: Dictionary = _highlighted[node]
		if is_instance_valid(node) and is_instance_valid(info.parent):
			node.reparent(info.parent, true)
			info.parent.move_child(node, mini(info.index, info.parent.get_child_count() - 1))
			node.process_mode = info.processMode
			if node.has_method("finishTutorial"):
				node.finishTutorial()
	_highlighted.clear()
	if is_instance_valid(_hand):
		_hand.queue_free()
