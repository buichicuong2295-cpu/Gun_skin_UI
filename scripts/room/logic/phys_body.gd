## Phys — ported from Physic.js (Phys.BodyPhysics + circle collision helpers used by RoomScene.checkCollision)
## Cocos space (y up, rotation = clockwise degrees). Formulas kept verbatim so hit results match the Cocos client.
class_name PhysBody
extends RefCounted

var rotation: float = 0.0
var position := Vector2.ZERO
var scale: float = 1.0
var radius: float = 0.0
var ofset := Vector2.ZERO

## [{pos: Vector2, radius: float}] in sprite space (fish_circle_body.json)
var circleBody: Array = []
var realCircleBody: Array = []
var needUpdate := false


func setCircleBody(circle_body: Array) -> void:
	circleBody = circle_body
	realCircleBody.resize(circle_body.size())
	needUpdate = true


func setPosition(p: Vector2) -> void:
	position = p
	needUpdate = true


func setScale(s: float) -> void:
	scale = s
	needUpdate = true


## Phys.BodyPhysics.setRotation stores 180 + rotation
func setRotation(r: float) -> void:
	rotation = 180.0 + r
	needUpdate = true


func setOfset(o: Vector2) -> void:
	ofset = o


func setRadius(r: float) -> void:
	radius = r


func updateBody() -> void:
	for cur in range(circleBody.size() - 1, -1, -1):
		var c: Dictionary = circleBody[cur]
		var point := Vector2(c["pos"].x * scale, c["pos"].y * scale)
		realCircleBody[cur] = {"pos": rotationByRootAndOffet(position, point, rotation, ofset), "radius": c["radius"]}
	needUpdate = false


func getCircleBodyPhysic() -> Array:
	if needUpdate:
		updateBody()
	return realCircleBody


static func rotationByRootAndOffet(root_pos: Vector2, pos: Vector2, rot: float, of: Vector2) -> Vector2:
	var x := pos.x - of.x
	var y := pos.y - of.y
	var distance := sqrt(x * x + y * y)
	var angle := -atan2(y, x) - rot / 180.0 * PI
	return Vector2(root_pos.x + cos(angle) * distance, root_pos.y + sin(angle) * distance)


## Phys.collision2Circle
static func collision2Circle(body: PhysBody, circle_pos: Vector2, circle_radius: float) -> bool:
	var body_radius := body.radius * body.scale
	var x := circle_pos.x - body.position.x
	var y := circle_pos.y - body.position.y
	if body_radius + circle_radius < sqrt(x * x + y * y):
		return false
	for c in body.getCircleBodyPhysic():
		var dr: float = circle_radius + c["radius"] * body.scale
		var dx: float = circle_pos.x - c["pos"].x
		var dy: float = circle_pos.y - c["pos"].y
		if dr * dr > dx * dx + dy * dy:
			return true
	return false


## Phys.collision3Circle(fish, pos, r): only the circle the bullet aims at (fish.idPosTarget)
static func collision3Circle(body: PhysBody, idPosTarget: int, circle_pos: Vector2, circle_radius: float) -> bool:
	var body_radius := body.radius * body.scale
	var x := circle_pos.x - body.position.x
	var y := circle_pos.y - body.position.y
	if body_radius + circle_radius < sqrt(x * x + y * y):
		return false
	var circles := body.getCircleBodyPhysic()
	if idPosTarget < 0 or idPosTarget >= circles.size():
		return false
	var c: Dictionary = circles[idPosTarget]
	var dr: float = circle_radius + c["radius"] * body.scale
	var dx: float = circle_pos.x - c["pos"].x
	var dy: float = circle_pos.y - c["pos"].y
	return dr * dr > dx * dx + dy * dy
