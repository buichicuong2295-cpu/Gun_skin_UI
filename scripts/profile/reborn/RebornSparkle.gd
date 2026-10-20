## RebornSparkle — ported from src/game/profile/reborn/view/RebornSparkle.js (layout Res.REBORN_SPARKLE_CCS)
## Five light wheels turning both ways behind the new badge (wheel 2 also blinks). Origin = wheel centre.
class_name RebornSparkle
extends BaseNode

var _tweens: Array = []


func _init() -> void:
	super()
	syncAllChild(Res.REBORN_SPARKLE_CCS)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func doAction() -> void:
	stopAction()
	_tweens.append(ActionUtils.fadeIdle(ui("_spriteWheel2"), 0.6))
	for i in 5:
		var w: Node2D = ui("_spriteWheel%d" % (i + 1))
		var t := w.create_tween().set_loops()
		t.tween_property(w, "rotation_degrees", 360.0 if i % 2 == 1 else -360.0, 4.5).as_relative()
		_tweens.append(t)
	for i in [1, 3, 4]:
		(ui("_spriteWheel%d" % i) as Node2D).scale = Vector2(1.35, 1.35)


func stopAction() -> void:
	for t in _tweens:
		if t:
			t.kill()
	_tweens.clear()
