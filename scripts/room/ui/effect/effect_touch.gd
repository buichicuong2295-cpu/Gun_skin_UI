## EffectTouch — src/game/room/ui/effect/EffectTouch.js: 6 small room_Bubble.png bubbles burst from the touch point
## (fade in, grow and fly 40 .. 60 px out in their own 60 degree sector, then fade); touchBubblePool reuses it
## (reset(pos) restarts the bubbles) and it goes back to the pool by itself after 0.65 s (toRemove).
## RoomScene.fire shows it while holding a touch (TOUCH_MOVE), native only in the JS.
class_name EffectTouch
extends Node2D

const N_BUBBLE := 6

var _bubbles: Array[Sprite2D] = []


func _init() -> void:
	name = "effect"
	for i in N_BUBBLE:
		var b := Sprite2D.new()
		b.name = "touchEff"
		b.texture = ResMgr.getFrame("room_Bubble.png")
		add_child(b)
		_bubbles.append(b)


## reset(pos): the bubbles back at pos (opacity 50, scale 0.01), their action again, removed after 0.65 s
func reset(pos: Vector2) -> void:
	for i in _bubbles.size():
		var b := _bubbles[i]
		PoolIngame.killTweens(b)
		b.position = pos
		b.rotation_degrees = randf() * 360
		b.modulate.a = 50 / 255.0
		b.scale = Vector2.ONE * (0.01 / 0.7)
		_gainAction(b, i)
	_toRemove()


## stopAllActions (touchBubblePool.put)
func stop() -> void:
	PoolIngame.killTweens(self)
	for b in _bubbles:
		PoolIngame.killTweens(b)


func _toRemove() -> void:
	PoolIngame.killTweens(self)
	var t := PoolIngame.trackTween(self, create_tween())
	t.tween_interval(0.65)
	t.tween_callback(func(): PoolIngame.putTouchBubble(self))


## spawn(fadeIn 0.3, scaleTo 0.35, moveBy 0.35 x 0.8), then spawn(fadeOut 0.1, moveBy 0.1 x 0.2) (Cocos y up)
func _gainAction(b: Sprite2D, i: int) -> void:
	var angle := deg_to_rad(randf_range(i * 60, i * 60 + 60))
	var r := randf_range(40, 60)
	var d := Vector2(r * cos(angle), -r * sin(angle))
	var s := randf_range(0.01, 0.05) / 0.7
	var t := PoolIngame.trackTween(b, b.create_tween())
	t.tween_property(b, "modulate:a", 1.0, 0.3)
	t.parallel().tween_property(b, "scale", Vector2.ONE * s, 0.35)
	t.parallel().tween_property(b, "position", b.position + d * 0.8, 0.35)
	t.tween_property(b, "modulate:a", 0.0, 0.1)
	t.parallel().tween_property(b, "position", b.position + d, 0.1)
