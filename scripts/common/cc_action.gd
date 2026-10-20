## CCAction — replays cc actions recorded by tools/pipeline/cc_sandbox.js (sequence / spawn / repeat / repeatForever,
## moveTo/By, rotateTo/By, scaleTo/By, fadeTo, tintTo/By, delay, animate frames, show / hide / remove) on a node built
## by CCNodeTree, with Tweens. Positions are Cocos points in the parent (converted with the node's "cc_parent" meta).
## The start values of *To actions are simulated while building (Cocos reads them when each step starts), so
## RotateTo keeps its shortest-path rule.
class_name CCAction
extends RefCounted


## run(node, action): starts the action now (like node.runAction)
static func run(node: Node, action: Dictionary) -> Tween:
	var t := node.create_tween()
	t.tween_interval(0)  # a tween without steps is an error
	var state := _readState(node)
	_add(t, node, action, state)
	return t


static func _readState(node: Node) -> Dictionary:
	var n := node as Node2D
	return {"pos": CCNodeTree.toCocos(node, n.position) if n else Vector2.ZERO, "rot": n.rotation_degrees if n else 0.0,
		"scale": n.scale if n else Vector2.ONE}


## appends `a` as the next step of tween `t`; `state` tracks the values for the *To starts
static func _add(t: Tween, node: Node, a: Dictionary, state: Dictionary) -> void:
	var n := node as CanvasItem
	match str(a.get("type", "")):
		"sequence":
			var sub := node.create_tween()
			for c in a.get("actions", []):
				_add(sub, node, c, state)
			_sub(t, sub)
		"spawn":
			var sub := node.create_tween().set_parallel(true)
			var end := state.duplicate()
			for c in a.get("actions", []):
				var s := state.duplicate()
				var one := node.create_tween()
				_add(one, node, c, s)
				sub.tween_subtween(one)
				for k in s:
					if s[k] != state[k]:
						end[k] = s[k]
			state.merge(end, true)
			_sub(t, sub)
		"repeat", "repeatForever":
			var sub := node.create_tween()
			_add(sub, node, a.get("action", {}), state)
			sub.set_loops(0 if a["type"] == "repeatForever" else maxi(int(a.get("times", 1)), 1))
			_sub(t, sub)
		"delay":
			t.tween_interval(maxf(a.get("d", 0.0), 0.0))
		"moveTo", "moveBy":
			var p := Vector2(a.get("x", 0.0), a.get("y", 0.0))
			var dst: Vector2 = p if a["type"] == "moveTo" else state["pos"] + p
			state["pos"] = dst
			_ease(t.tween_property(node, "position", CCNodeTree.toLocal(node, dst), _d(a)), a)
		"rotateTo":
			var start: float = state["rot"]
			start = fmod(start, 360.0)
			var diff: float = a.get("angle", 0.0) - start
			if diff > 180:
				diff -= 360
			elif diff < -180:
				diff += 360
			state["rot"] = start + diff
			_ease(t.tween_property(node, "rotation_degrees", start + diff, _d(a)).from(start), a)
		"rotateBy":
			state["rot"] = state["rot"] + a.get("angle", 0.0)
			_ease(t.tween_property(node, "rotation_degrees", float(a.get("angle", 0.0)), _d(a)).as_relative(), a)
		"scaleTo", "scaleBy":
			var sc := Vector2(a.get("sx", 1.0), a.get("sy", a.get("sx", 1.0)))
			var dst: Vector2 = sc if a["type"] == "scaleTo" else state["scale"] * sc
			state["scale"] = dst
			_ease(t.tween_property(node, "scale", dst, _d(a)), a)
		"fadeTo":
			if n:
				_ease(t.tween_property(n, "modulate:a", float(a.get("opacity", 255)) / 255.0, _d(a)), a)
		"tintTo":
			if n:
				_ease(t.tween_property(n, "self_modulate", Color8(a.get("r", 255), a.get("g", 255), a.get("b", 255), int(n.self_modulate.a * 255)), _d(a)), a)
		"tintBy":
			if n:
				var dc := Color(a.get("r", 0) / 255.0, a.get("g", 0) / 255.0, a.get("b", 0) / 255.0, 0)
				_ease(t.tween_property(n, "self_modulate", dc, _d(a)).as_relative(), a)
		"animate":
			var frames: Array = a.get("frames", [])
			var tex: Array[Texture2D] = []
			for f in frames:
				var tx := ResMgr.getFrame(f)
				if tx:
					tex.append(tx)
			var s2 := node as Sprite2D
			if s2 and not tex.is_empty():
				var delay: float = maxf(a.get("delay", 0.05), 0.001)
				var loops := maxi(int(a.get("loops", 1)), 1)
				for k in loops:
					for tx in tex:
						t.tween_callback(func(): s2.texture = tx)
						t.tween_interval(delay)
		"show":
			if n:
				t.tween_callback(func(): n.visible = true)
		"hide":
			if n:
				t.tween_callback(func(): n.visible = false)
		"remove":
			t.tween_callback(node.queue_free)
		"call", _:
			pass


static func _sub(t: Tween, sub: Tween) -> void:
	sub.tween_interval(0)  # keeps an empty sequence valid
	sub.stop()
	t.tween_subtween(sub)


static func _d(a: Dictionary) -> float:
	return maxf(float(a.get("d", 0.0)), 0.0001)


## cc easing -> Godot transition / ease ({name, rate})
static func _ease(p: PropertyTweener, a: Dictionary) -> void:
	var e = a.get("ease")
	if not (e is Dictionary):
		return
	var name: String = e.get("name", "")
	var trans := Tween.TRANS_LINEAR
	if name.begins_with("sine"):
		trans = Tween.TRANS_SINE
	elif name.begins_with("exponential"):
		trans = Tween.TRANS_EXPO
	elif name.begins_with("back"):
		trans = Tween.TRANS_BACK
	elif name.begins_with("bounce"):
		trans = Tween.TRANS_BOUNCE
	elif name.begins_with("elastic"):
		trans = Tween.TRANS_ELASTIC
	elif name.begins_with("quadratic"):
		trans = Tween.TRANS_QUAD
	elif name.begins_with("cubic"):
		trans = Tween.TRANS_CUBIC
	elif name in ["in", "out", "inOut"]:
		var rate: float = e.get("rate", 2.0) if e.get("rate") != null else 2.0
		trans = Tween.TRANS_QUAD if rate <= 2.5 else (Tween.TRANS_CUBIC if rate <= 3.5 else Tween.TRANS_QUART)
	p.set_trans(trans)
	if name.ends_with("InOut") or name == "inOut":
		p.set_ease(Tween.EASE_IN_OUT)
	elif name.ends_with("In") or name == "in":
		p.set_ease(Tween.EASE_IN)
	else:
		p.set_ease(Tween.EASE_OUT)
