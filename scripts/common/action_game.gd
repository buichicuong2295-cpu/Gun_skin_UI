## ActionGame — ported from src/gamemgr/ActionGame.js + meow.cc.actionMaker.showPopup/hidePopup (libs/meow/utils/utils.js)
## Same durations and easing curves as the cc.Action versions. Works on Control (scales around the centre,
## like a Cocos node with anchor 0.5,0.5) and Node2D. Opacity = modulate.a (Cocos cascade opacity).
class_name ActionGame
extends RefCounted


## ActionGame.doZoomIn: scale 0 -> 1 with easeBackOut + fadeIn, 0.3s, after `delay`
static func doZoomIn(node: CanvasItem, delay: float = 0.0, callback: Callable = Callable()) -> Tween:
	var t := _start(node)
	_center_pivot(node)
	_set_scale(node, 0.0)
	node.modulate.a = 0.0
	if delay > 0:
		t.tween_interval(delay)
	t.tween_method(func(v: float): _set_scale(node, v), 0.0, 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(node, "modulate:a", 1.0, 0.3)
	if callback.is_valid():
		t.tween_callback(callback)
	return t


## meow.cc.actionMaker.showPopup: scale 0 -> current (EaseOut rate 15 over 0.25s) + fadeIn 0.2s
static func showPopup(node: CanvasItem, callback: Callable = Callable(), delay: float = 0.0) -> Tween:
	var ds := _get_scale(node)
	if ds <= 0:
		ds = 1.0
	var t := _start(node)
	_center_pivot(node)
	_set_scale(node, 0.0)
	node.modulate.a = 0.0
	if delay > 0:
		t.tween_interval(delay)
	t.tween_method(func(v: float): _set_scale(node, ds * pow(v, 1.0 / 15.0)), 0.0, 1.0, 0.25)
	t.parallel().tween_property(node, "modulate:a", 1.0, 0.2)
	if callback.is_valid():
		t.tween_callback(callback)
	return t


## meow.cc.actionMaker.hidePopup: fadeOut + scaleTo 1.05 over 0.25s, then callback
static func hidePopup(node: CanvasItem, callback: Callable = Callable()) -> Tween:
	var t := _start(node)
	_center_pivot(node)
	var from := _get_scale(node)
	t.tween_property(node, "modulate:a", 0.0, 0.25)
	t.parallel().tween_method(func(v: float): _set_scale(node, v), from, 1.05, 0.25)
	if callback.is_valid():
		t.tween_callback(callback)
	return t


## meow.cc.actionMaker.scaleOut: scaleTo 0 + fadeOut over 0.2s, then callback
static func scaleOut(node: CanvasItem, callback: Callable = Callable()) -> Tween:
	var t := _start(node)
	_center_pivot(node)
	t.tween_method(func(v: float): _set_scale(node, v), _get_scale(node), 0.0, 0.2)
	t.parallel().tween_property(node, "modulate:a", 0.0, 0.2)
	if callback.is_valid():
		t.tween_callback(callback)
	return t


## ActionGame.windowAppear: fadeIn 0.24 with scale +delta then back
static func windowAppear(node: CanvasItem, delta_scale: float = 0.12) -> Tween:
	var t := _start(node)
	_center_pivot(node)
	var s := _get_scale(node)
	node.modulate.a = 0.0
	node.visible = true
	t.tween_property(node, "modulate:a", 1.0, 0.24)
	t.parallel().tween_method(func(v: float): _set_scale(node, v), s, s + delta_scale, 0.12)
	t.parallel().tween_method(func(v: float): _set_scale(node, v), s + delta_scale, s, 0.12).set_delay(0.12)
	return t


## ActionGame.windowDisappear
static func windowDisappear(node: CanvasItem, remove_from_parent: bool = false, delta_scale: float = 0.2) -> Tween:
	var t := _start(node)
	_center_pivot(node)
	var s := _get_scale(node)
	t.tween_property(node, "modulate:a", 0.0, 0.1)
	t.parallel().tween_method(func(v: float): _set_scale(node, v), s, s + delta_scale, 0.1)
	t.tween_callback(func():
		node.visible = false
		_set_scale(node, s)
		if remove_from_parent:
			node.queue_free())
	return t


# ──────────────────────── Helpers ────────────────────────

## stopAllActions + new sequence: one running ActionGame tween per node
static func _start(node: CanvasItem) -> Tween:
	var old = node.get_meta(&"_action_game_tween") if node.has_meta(&"_action_game_tween") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	var t := node.create_tween()
	node.set_meta(&"_action_game_tween", t)
	return t


static func _center_pivot(node: CanvasItem) -> void:
	if node is Control:
		(node as Control).pivot_offset = (node as Control).size * 0.5


static func _get_scale(node: CanvasItem) -> float:
	return (node as Control).scale.x if node is Control else (node as Node2D).scale.x


static func _set_scale(node: CanvasItem, s: float) -> void:
	if node is Control:
		(node as Control).scale = Vector2(s, s)
	elif node is Node2D:
		(node as Node2D).scale = Vector2(s, s)
