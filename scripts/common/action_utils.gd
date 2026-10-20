## ActionUtils — ported subset of src/utils/ActionUtils.js: collectItems (icons burst out then fly to a target),
## earnItem (text pops up 50 px and back), notifyToast. Positions are Cocos points (y up) in the parent's space.
## frameByFrame / spriteFramesAnim live in FrameAnim.
## TODO(GĐ3): wing items (Wings.create, rotation -90, scale 0.4) in createItemForActionCollect
class_name ActionUtils
extends RefCounted


## collectItems(parent, name, frames, amount, fromPos, toPos, itemCallback, duration, itemSize, targetSize, onFinish,
##              firstItemCallBack, firstDelay, zOrder, itemId)
## Each icon waits dt * i, jumps (easeOut 3) to a random point around fromPos (one quadrant after another), then
## moves (easeInOut 2, scaling to targetSize) to toPos (a point, or an Array -> toPos[i % size]) and fades out.
## onFinish / firstItemCallBack run when the last / first icon arrives.
static func collectItems(parent: Node, _name: String, frames: Array, amount: int, fromPos = null, toPos = null,
		itemCallback: Callable = Callable(), duration: float = 1.0, itemSize = null, targetSize = null,
		onFinish: Callable = Callable(), firstItemCallBack: Callable = Callable(), firstDelay: float = 0.0,
		zOrder: int = 0, _itemId: int = 0) -> void:
	if not is_instance_valid(parent) or frames.is_empty() or frames[0] == null or str(frames[0]) == "":
		return
	var win := GameUtils.getWinSize(parent)
	var center := win * 0.5
	if duration <= 0:
		duration = 1.0
	var from: Vector2 = fromPos if fromPos != null else center
	var to: Variant = toPos if toPos != null else center
	var dist := 200 if amount >= 20 else 150
	var high := dist * 0.5
	var firstTex := ResMgr.getFrame(str(frames[0]))
	var part := 0
	var dt := 0.02 if amount >= 10 else 0.05
	var tree := parent.get_tree()
	for i in amount:
		var randX := randi_range(0, dist)
		var randY := randi_range(0, dist)
		var x: float = -randX if part == 0 or part == 3 else randX
		var y: float = randY if part == 0 or part == 1 else -randY
		x = from.x + 100 if amount == 1 else from.x + x
		y = from.y if amount == 1 else from.y + y
		var wait := dt * i + firstDelay
		var item := Sprite2D.new()
		item.name = "collect_item"
		if firstTex:
			item.texture = firstTex
		var texSize := firstTex.get_size() if firstTex else Vector2.ONE
		if itemSize != null:  # UIUtils.fitMax
			var s: float = minf(itemSize.x / texSize.x, itemSize.y / texSize.y)
			item.scale = Vector2(s, s)
		var targetScale := -1.0
		if targetSize != null:
			targetScale = maxf(targetSize.x / texSize.x, targetSize.y / texSize.y)
		item.z_index = zOrder
		parent.add_child(item)
		item.position = UIUtils.cocosToLocal(parent, from)
		item.modulate.a = 0.0
		var posJumpTo: Vector2
		if to is Array:
			var arr: Array = to
			posJumpTo = arr[i % arr.size()] if arr.size() > 0 and arr[i % arr.size()] != null else center
		else:
			posJumpTo = to
		var jumpFrom := item.position
		var jumpTo := UIUtils.cocosToLocal(parent, Vector2(x, y))
		var moveTo := UIUtils.cocosToLocal(parent, posJumpTo)
		var t := item.create_tween()
		t.tween_interval(wait)
		t.tween_property(item, "modulate:a", 1.0, 0.0)
		# cc.EaseOut(cc.jumpTo(duration / 2, p, high, 1), 3)
		t.tween_method(func(k: float):
			var e := pow(k, 1.0 / 3.0)
			item.position = jumpFrom.lerp(jumpTo, e) + Vector2(0, -high * 4.0 * e * (1.0 - e)), 0.0, 1.0, duration * 0.5)
		t.tween_property(item, "position", moveTo, duration * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		if targetScale > 0:
			t.parallel().tween_property(item, "scale", Vector2(targetScale, targetScale), duration * 0.5) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		if itemCallback.is_valid():
			t.tween_callback(itemCallback)
		t.tween_property(item, "modulate:a", 0.0, 0.15)
		t.tween_callback(item.queue_free)
		if frames.size() > 1:
			var delay := duration * 0.5 / frames.size()
			tree.create_timer(firstDelay).timeout.connect(func():
				if is_instance_valid(item):
					FrameAnim.play(item, frames, delay, 2))
		part = (part + 1) % 4
		if i == amount - 1 and onFinish.is_valid():
			_runAfter(parent, duration + wait, onFinish)
		if i == 0 and firstItemCallBack.is_valid():
			_runAfter(parent, duration + wait, firstItemCallBack)


## parent.runAction(sequence(delayTime(d), callFunc(cb))): dropped if the parent is gone
static func _runAfter(node: Node, delay: float, cb: Callable) -> void:
	var t := node.create_tween()
	t.tween_interval(delay)
	t.tween_callback(cb)


## earnItem(node, delay): hidden, then after delay moves up 50 (easeOut 3) and back down (easeIn 3),
## visible 0.9 s, then removed
static func earnItem(node: CanvasItem, delay: float) -> void:
	if not is_instance_valid(node):
		return
	node.modulate.a = 0.0
	var p0: Vector2 = node.position
	var t := node.create_tween()
	t.tween_interval(delay)
	t.tween_method(func(k: float): node.position = p0 + Vector2(0, -50 * pow(k, 1.0 / 3.0)), 0.0, 1.0, 0.5)
	t.tween_method(func(k: float): node.position = p0 + Vector2(0, -50 * (1.0 - pow(k, 3.0))), 0.0, 1.0, 0.5)
	var f := node.create_tween()
	f.tween_interval(delay)
	f.tween_property(node, "modulate:a", 1.0, 0.05)
	f.tween_interval(0.85)
	f.tween_property(node, "modulate:a", 0.0, 0.05)
	f.tween_callback(node.queue_free)


## notifyToast(parent, zOrder, mess, size, pos, delayTime, callback): a default-font label moving up 35 px
static func notifyToast(parent: Node, zOrder: int, mess: String, fontSize: int, pos: Vector2, delayTime: float = 0.1,
		callback: Callable = Callable()) -> Label:
	if not is_instance_valid(parent):
		return null
	var label := Utility.createText(mess, fontSize)
	label.z_index = zOrder
	parent.add_child(label)
	label.size = label.get_combined_minimum_size()
	label.position = UIUtils.cocosToLocal(parent, pos) - label.size * 0.5
	var t := label.create_tween()
	t.tween_property(label, "position:y", label.position.y - 35, 0.9)
	t.tween_interval(delayTime)
	t.tween_property(label, "modulate:a", 0.0, 0.3)
	t.tween_callback(label.queue_free)
	if callback.is_valid():
		t.tween_callback(callback)
	return label
