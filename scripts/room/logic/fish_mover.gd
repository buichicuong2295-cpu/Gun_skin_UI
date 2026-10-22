## FishMover — path logic ported from Fish.js (setPath / updateClock / transformPoint), no rendering.
## Cocos space (y up, rotation = clockwise degrees).
## - updateClock(): original behaviour, snaps to the nearest orbit point (30 points/s). Use for gameplay/collision.
## - getSmoothPose(): same path, interpolated between points for rendering at the display refresh rate.
class_name FishMover
extends RefCounted

const LOOP_PER_SECOND := 30.0  # gc.LOOP_PER_SECOND

const TRANSFORM_NONE := 0
const TRANSFORM_TRANSLATE := 1
const TRANSFORM_FLIP_X := 2
const TRANSFORM_FLIP_Y := 4
const TRANSFORM_ROTATE := 8
const OFFSCREEN := Vector2(-2000, -2000)

var transformType: int = 0
var angle: float = 0.0
var translate := Vector2.ZERO
var center: int = 0
var centerPoint := Vector2.ZERO

var listPoints := PackedVector2Array()
var movingTime: float = 0.0
var movingTimeEst: float = 0.0
var appearTime: float = 0.0
var isMovingDone := false
var isDead := false
var blockMove := false

var pos := Vector2.ZERO
var rotation: float = 0.0
var flipDirection: float = 0.0


func setTransform(t: Dictionary) -> void:
	transformType = t.get("transformType", 0)
	angle = t.get("angle", 0.0)
	translate = t.get("translate", Vector2.ZERO)
	center = t.get("center", 0)


## Fish.setPath(path, movedTime); currentTime = FishManager.currentTime
func setPath(path: PackedVector2Array, moved_time: float, current_time: float) -> void:
	if path.is_empty():
		isMovingDone = true
		return
	centerPoint = OrbitConfig.getOrbitCenter(path) if center < 0 else path[center]
	listPoints = path
	movingTimeEst = listPoints.size() / LOOP_PER_SECOND
	movingTime = moved_time
	appearTime = current_time - moved_time
	var n := listPoints.size()
	var idx := _round((movingTime * n) / movingTimeEst)
	if idx >= 0 and idx < n - 1:
		var cur := transformPoint(listPoints[idx])
		var nxt := transformPoint(listPoints[idx + 1])
		pos = cur
		var a := atan2(nxt.y - cur.y, nxt.x - cur.x)
		flipDirection = nxt.x - cur.x
		rotation = 90.0 - rad_to_deg(a)
	else:
		pos = OFFSCREEN  # setPositionAfterDone
	isMovingDone = idx >= n - 1


## Fish.updateClock — returns false when the fish just finished its path
func updateClock(current_time: float) -> bool:
	if isDead:
		return true
	if isMovingDone:  # JS RoomScene removes every isMovingDone fish (an empty path / one already done too)
		return false
	movingTime = current_time - appearTime
	if movingTime < movingTimeEst:
		var n := listPoints.size()
		var idx := _round((movingTime * n) / movingTimeEst)
		if idx > 0 and idx < n:
			var np := transformPoint(listPoints[idx])
			if not blockMove and np != pos:
				var a := atan2(np.y - pos.y, np.x - pos.x)
				flipDirection = np.x - pos.x
				rotation = 90.0 - rad_to_deg(a)
				pos = np
		return true
	isMovingDone = true
	pos = OFFSCREEN  # setPositionAfterDone(true)
	return false


## Interpolated pose for rendering: fractional index between orbit points, heading along the segment.
func getSmoothPose(current_time: float) -> Array:
	var n := listPoints.size()
	if n < 2 or isMovingDone:
		return [pos, rotation]
	var t := clampf((current_time - appearTime) * LOOP_PER_SECOND, 0.0, n - 1.001)
	var i := int(t)
	var a := transformPoint(listPoints[i])
	var b := transformPoint(listPoints[i + 1])
	var p := a.lerp(b, t - i)
	var d := b - a
	if d.length_squared() < 1e-8:
		return [p, rotation]
	return [p, 90.0 - rad_to_deg(atan2(d.y, d.x))]


func transformPoint(point: Vector2) -> Vector2:
	if transformType == TRANSFORM_NONE:
		return point
	var result := point
	if transformType & TRANSFORM_ROTATE:
		result = _rotateByAngle(result, centerPoint, deg_to_rad(-angle))
	if transformType & TRANSFORM_TRANSLATE:
		result += translate
	var flip := Vector2(-1 if transformType & TRANSFORM_FLIP_X else 1, -1 if transformType & TRANSFORM_FLIP_Y else 1)
	var delta := result - centerPoint
	return centerPoint + Vector2(delta.x * flip.x, delta.y * flip.y)


## cc.pRotateByAngle
static func _rotateByAngle(v: Vector2, pivot: Vector2, ang: float) -> Vector2:
	var r := v - pivot
	var c := cos(ang)
	var s := sin(ang)
	return Vector2(r.x * c - r.y * s + pivot.x, r.x * s + r.y * c + pivot.y)


## Math.round (rounds .5 up, unlike GDScript round() which rounds half away from zero)
static func _round(x: float) -> int:
	return int(floor(x + 0.5))
