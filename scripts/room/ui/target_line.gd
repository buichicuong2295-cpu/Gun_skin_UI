## TargetLine — src/game/room/logic/Line.js: the dotted aim line from a seat to its locked fish (a Dot every 60 px,
## shown up to the target distance). Lives in imageInGame; rotation is the Cocos gun rotation.
class_name TargetLine
extends Node2D

const MAX_LEN := 1400.0
const DISTANCE := 60.0

var listPoints: Array[Sprite2D] = []
var len_ := 0.0


func _init() -> void:
	name = "lineTarget"
	var tex := ResMgr.getFrame("Dot.png")
	var l := 0.0
	while l < MAX_LEN:
		var dot := Sprite2D.new()
		dot.name = "dot"
		dot.texture = tex
		dot.position = Vector2(l, 0)
		dot.visible = false
		add_child(dot)
		listPoints.append(dot)
		l += DISTANCE


## updateTarget(rotate, len): turn and show the dots up to len (only the changed range is touched, like the JS)
func updateTarget(rot: float, l: float) -> void:
	rotation_degrees = rot
	if l < 0:
		return
	var begin := ceili(len_ / DISTANCE)
	var end := ceili(l / DISTANCE)
	if begin == end:
		return
	if end > begin:
		if end > listPoints.size() - 1:
			end = listPoints.size() - 1
			len_ = end * DISTANCE
		else:
			len_ = l
		for i in range(begin, end):
			listPoints[i].visible = true
	else:
		if end < 0:
			end = 0
			len_ = 0
		else:
			len_ = l
		for i in range(mini(begin, listPoints.size() - 1), end - 1, -1):
			listPoints[i].visible = false
