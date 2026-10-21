## EndlessBossLaserBullet — ported from src/game/endless-boss/view/play/player-skills/laser/EndlessBossLaserBullet.js
## The laser beam (drawn: a pulsing outer segment, a bright core, 3 rings running along it) and its segment /
## circle hits. Positions in the Cocos play space, drawn in its full-screen layout.
class_name EndlessBossLaserBullet
extends Node2D

var _startPos = null
var _endPos = null
## beam width (px)
var _height := 20.0
var _outerColor := Color8(255, 50, 30, 180)
var _innerColor := Color8(255, 210, 200, 255)
var _pulseTime := 0.0
const RING_COUNT := 3
const RING_SPEED := 1.5
const PULSE_AMPLITUDE := 0.4
const PULSE_FREQUENCY := 6.0


func _init(height: float = 20) -> void:
	_height = height if height else 20.0


## refreshBeam(start, end, dt): Cocos positions
func refreshBeam(startPos: Vector2, endPos: Vector2, dt: float = 0) -> void:
	_startPos = startPos
	_endPos = endPos
	_pulseTime += dt if dt else 0.016
	queue_redraw()


func _draw() -> void:
	if _startPos == null or _endPos == null:
		return
	var a := EndlessBossEntity.toView(_startPos)
	var b := EndlessBossEntity.toView(_endPos)
	var pulseRatio := 1 + PULSE_AMPLITUDE * sin(_pulseTime * PULSE_FREQUENCY * 2 * PI)
	var outerRadius := (_height / 2) * 1.1 * pulseRatio
	var innerRadius := _height / 4
	# cc.DrawNode.drawSegment(radius): a line of width 2 x radius with round caps
	draw_line(a, b, _outerColor, outerRadius * 2)
	draw_circle(a, outerRadius, _outerColor)
	draw_circle(b, outerRadius, _outerColor)
	draw_line(a, b, _innerColor, innerRadius * 2)
	var ringColor := Color8(mini(255, _innerColor.r8 + 30), mini(255, _innerColor.g8 + 30), mini(255, _innerColor.b8 + 30), 220)
	for i in RING_COUNT:
		var t := fmod(_pulseTime * RING_SPEED + float(i) / RING_COUNT, 1.0)
		draw_circle(a.lerp(b, t), outerRadius * 0.7, ringColor)


func isHittingEntity(entity) -> bool:
	if _startPos == null or _endPos == null:
		return false
	var s := EndlessBossUtils.getPlayElementsScale()
	for i in entity._body.size():
		var circlePos = entity._getBodyPos(i)
		if circlePos == null:
			continue
		if _isSegmentHittingCircle(_startPos, _endPos, circlePos, float(entity._body[i].radius) * s):
			return true
	return false


static func _closest(a: Vector2, b: Vector2, p: Vector2) -> Vector2:
	var ab := b - a
	var lenSq := ab.dot(ab)
	if lenSq == 0:
		return a
	return a + ab * clampf((p - a).dot(ab) / lenSq, 0, 1)


func _isSegmentHittingCircle(a: Vector2, b: Vector2, p: Vector2, radius: float) -> bool:
	return _closest(a, b, p).distance_to(p) <= radius


## the monster's position when the beam touches one of its circles, else null
func _getHitPointWithMonster(entity):
	if _startPos == null or _endPos == null:
		return null
	var s := EndlessBossUtils.getPlayElementsScale()
	for i in entity._body.size():
		var circlePos = entity._getBodyPos(i)
		if circlePos == null:
			continue
		if _closest(_startPos, _endPos, circlePos).distance_to(circlePos) <= float(entity._body[i].radius) * s:
			return entity.getPosition()
	return null


func setColorPurple() -> void:
	_outerColor = Color8(180, 30, 255, 180)
	_innerColor = Color8(230, 200, 255, 255)


func resetColor() -> void:
	_outerColor = Color8(255, 50, 30, 180)
	_innerColor = Color8(255, 210, 200, 255)


func clearBeam() -> void:
	_startPos = null
	_endPos = null
	_pulseTime = 0
	queue_redraw()


func remove() -> void:
	queue_free()
