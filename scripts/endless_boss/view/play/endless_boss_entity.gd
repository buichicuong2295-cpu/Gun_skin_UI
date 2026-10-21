## EndlessBossEntity — ported from src/game/endless-boss/view/play/EndlessBossEntityBehavior.js
## Base of the play entities (player, monsters, bullets, orbs): circle bodies from the body config, collisions
## (circle / circle, all scaled by the play scale), inside the screen.
## The play keeps the Cocos space (origin bottom-left, y up, the size of the visible screen): getPosition /
## setPosition are in it, the node is placed at (x, screen height - y) in its full-screen layout. Rotations are
## Cocos degrees (clockwise), the same as Godot's on screen.
class_name EndlessBossEntity
extends BaseNode

const LOGTAG := "[EndlessBossEntity]"

## [{pos: {x, y}, radius}]
var _body: Array = []
var _cpos := Vector2.ZERO


## Cocos (play space) -> the layout's local position
static func toView(p: Vector2) -> Vector2:
	return Vector2(p.x, EndlessBossUtils.visibleSize().y - p.y)


static func fromView(p: Vector2) -> Vector2:
	return Vector2(p.x, EndlessBossUtils.visibleSize().y - p.y)


func setBodyId(bodyId: int) -> void:
	var b = EndlessBossConfig.EBBody.getBodyById(bodyId)
	_body = b if b != null else []


func getPosition():
	return _cpos


func setPosition(p: Vector2) -> void:
	_cpos = p
	position = toView(p)


## Cocos rotation (degrees)
func getRotation() -> float:
	return rotation_degrees


func setRotation(r: float) -> void:
	rotation_degrees = r


func getScale() -> float:
	return scale.x


func setScale(s: float) -> void:
	scale = Vector2(s, s)


func getScreenRotation() -> float:
	push_warning(LOGTAG + " <getScreenRotation> OVERRIDE ME!!!")
	return 0


func getOrbitRotation() -> float:
	return getScreenRotation()


func isInCollisionWith(other: EndlessBossEntity) -> bool:
	var s := EndlessBossUtils.getPlayElementsScale()
	for i in _body.size():
		var posA = _getBodyPos(i)
		if posA == null:
			continue
		var radiusA: float = float(_body[i].radius) * s
		for j in other._body.size():
			var posB = other._getBodyPos(j)
			if posB == null:
				continue
			var radiusB: float = float(other._body[j].radius) * s
			if (posA as Vector2).distance_to(posB) <= radiusA + radiusB:
				return true
	return false


func isInCollisionWithPosAndRadius(pos: Vector2, radius: float) -> bool:
	var s := EndlessBossUtils.getPlayElementsScale()
	for i in _body.size():
		var posA = _getBodyPos(i)
		if posA == null:
			continue
		if (posA as Vector2).distance_to(pos) <= float(_body[i].radius) * s + radius:
			return true
	return false


## meow.math.haveIntersectionRectCircle(0, 0, winWidth, winHeight, x, y, r)
func isInsideScreen() -> bool:
	var win := EndlessBossUtils.visibleSize()
	var s := EndlessBossUtils.getPlayElementsScale()
	for i in _body.size():
		var pos = _getBodyPos(i)
		if pos == null:
			continue
		var radius: float = float(_body[i].radius) * s
		if pos.x <= win.x + radius and pos.x >= -radius and pos.y <= win.y + radius and pos.y >= -radius:
			return true
	return false


func _getBodyPos(idx: int):
	return _convertBodyPos(idx)


func _convertBodyPos(idx: int):
	if idx < 0 or idx >= _body.size():
		return null
	var center = getPosition()
	if center == null:
		return null
	var circle = _body[idx]
	var p := Vector2(float(circle.pos.x), float(circle.pos.y))
	return EndlessBossUtils.getPosWithOffset(center, p, getOrbitRotation(), EndlessBossUtils.getPlayElementsScale())


## (debug circles: EndlessBossUtils.getUseDebugCircles is off)
func _updateDebugCircles() -> void:
	pass


func _removeDebugCircles() -> void:
	pass
