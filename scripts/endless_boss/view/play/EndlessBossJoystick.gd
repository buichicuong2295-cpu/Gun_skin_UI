## EndlessBossJoystick — ported from src/game/endless-boss/view/play/EndlessBossJoystickV2.js (EndlessBossJoystick =
## EndlessBossJoystickV2; the V1 drag joystick is not used: USE_TOUCH_MOVE_V1 is off)
## Shows the player's move direction: the stick pushed 40 px that way, the arrow turned to it (static when still).
class_name EndlessBossJoystick
extends BaseNode

const MOVEMENT_RADIUS := 40.0

var _center := Vector2.ZERO
var _stickOrigin := Vector2.ZERO


static func adoptFrom(placeholder: Control) -> EndlessBossJoystick:
	var j := EndlessBossJoystick.new()
	EventUiUtils.adopt(j, placeholder)
	j.mouse_filter = Control.MOUSE_FILTER_IGNORE
	j._center = EventUiUtils.getPos(j.ui("_imgStick"))
	return j


## direction: Cocos (y up)
func setDirection(direction: Vector2) -> void:
	var d := direction.normalized() * MOVEMENT_RADIUS if direction.length() > 0 else Vector2.ZERO
	EventUiUtils.setPos(ui("_imgStick"), _center + d)
	(ui("_imgBgr") as Control).rotation_degrees = EndlessBossUtils.getRotationByDirection(d)
	var still := d == Vector2.ZERO
	(ui("_imgBgr") as Control).visible = not still
	(ui("_imgBgrStatic") as Control).visible = still


func getDirection() -> Vector2:
	var d := EventUiUtils.getPos(ui("_imgStick")) - _center
	return d.normalized() if d.length() > 0 else Vector2.ZERO
