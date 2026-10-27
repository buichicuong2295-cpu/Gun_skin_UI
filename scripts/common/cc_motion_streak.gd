## CCMotionStreak — cc.MotionStreak (cocos2d-x CCMotionStreak / ccVertexLineToPolygon): a textured ribbon that follows
## `setStreakPosition`; points are added every `minSeg` px, each fades out over `fade` s; the texture runs along the
## ribbon (v = index / points), across it u = 0 / 1. Fast mode (only new points get vertices) like the game uses.
## Positions are local to this node (Godot space, y down).
class_name CCMotionStreak
extends Node2D

var texture: Texture2D
var color := Color.WHITE
var _fadeDelta := 1.0
var _minSeg := 0.0  # squared
var _stroke := 0.0
var _maxPoints := 2
var _nuPoints := 0
var _pointState := PackedFloat32Array()
var _points := PackedVector2Array()
var _vertices := PackedVector2Array()
var _positionR := Vector2.ZERO
var _started := false


static func create(fade: float, minSeg: float, stroke: float, p_color: Color, tex: Texture2D) -> CCMotionStreak:
	var s := CCMotionStreak.new()
	s.name = "trail"
	s.texture = tex
	s.color = p_color
	s._minSeg = (stroke / 5.0) if minSeg == -1.0 else minSeg
	s._minSeg *= s._minSeg
	s._stroke = stroke
	s._fadeDelta = 1.0 / fade if fade > 0 else 1.0
	s._maxPoints = int(fade * 60) + 2
	s._pointState.resize(s._maxPoints)
	s._points.resize(s._maxPoints)
	s._vertices.resize(s._maxPoints * 2)
	return s


## MotionStreak.setPosition: moves the head (the node itself stays put)
func setStreakPosition(p: Vector2) -> void:
	_started = true
	_positionR = p


func reset() -> void:
	_nuPoints = 0


func _process(delta: float) -> void:
	if not _started:
		return
	delta *= _fadeDelta
	var mov := 0
	for i in _nuPoints:
		_pointState[i] -= delta
		if _pointState[i] <= 0:
			mov += 1
		elif mov > 0:
			var ni := i - mov
			_pointState[ni] = _pointState[i]
			_points[ni] = _points[i]
			_vertices[ni * 2] = _vertices[i * 2]
			_vertices[ni * 2 + 1] = _vertices[i * 2 + 1]
	_nuPoints -= mov
	var append := true
	if _nuPoints >= _maxPoints:
		append = false
	elif _nuPoints > 0:
		var a1 := _points[_nuPoints - 1].distance_squared_to(_positionR) < _minSeg
		var a2 := false if _nuPoints == 1 else _points[_nuPoints - 2].distance_squared_to(_positionR) < _minSeg * 2.0
		if a1 or a2:
			append = false
	if append:
		_points[_nuPoints] = _positionR
		_pointState[_nuPoints] = 1.0
		if _nuPoints > 0:
			if _nuPoints > 1:
				_lineToPolygon(_nuPoints, 1)
			else:
				_lineToPolygon(0, 2)
		_nuPoints += 1
	queue_redraw()


## ccVertexLineToPolygon(points, stroke, vertices, offset, nuPoints)
func _lineToPolygon(offset: int, nu: int) -> void:
	nu += offset
	if nu <= 1:
		return
	var st := _stroke * 0.5
	var last := nu - 1
	for i in range(offset, nu):
		var p1 := _points[i]
		var perp: Vector2
		if i == 0:
			perp = _perp((p1 - _points[i + 1]).normalized())
		elif i == last:
			perp = _perp((_points[i - 1] - p1).normalized())
		else:
			var p2p1 := (_points[i + 1] - p1).normalized()
			var p0p1 := (_points[i - 1] - p1).normalized()
			var ang := acos(clampf(p2p1.dot(p0p1), -1.0, 1.0))
			if ang < deg_to_rad(70):
				perp = _perp(((p2p1 + p0p1) * 0.5).normalized())
			elif ang < deg_to_rad(170):
				perp = ((p2p1 + p0p1) * 0.5).normalized()
			else:
				perp = _perp((_points[i + 1] - _points[i - 1]).normalized())
		perp *= st
		_vertices[i * 2] = p1 + perp
		_vertices[i * 2 + 1] = p1 - perp
	# validate: untwist the quads whose edges cross
	var start := 0 if offset == 0 else offset - 1
	for i in range(start, last):
		var idx := i * 2
		var idx1 := idx + 2
		var v1 := _vertices[idx]
		var v2 := _vertices[idx + 1]
		var v3 := _vertices[idx1]
		var v4 := _vertices[idx1 + 1]
		var r := _lineIntersect(v1, v4, v2, v3)
		var fix: bool = not r[0]
		if not fix and (r[1] < 0.0 or r[1] > 1.0):
			fix = true
		if fix:
			_vertices[idx1] = v4
			_vertices[idx1 + 1] = v3


## cocos perp: (-y, x) in its y-up space; the same handedness works here since both sides are drawn
static func _perp(v: Vector2) -> Vector2:
	return Vector2(-v.y, v.x)


## ccVertexLineIntersect(A, B, C, D) -> [intersects, t along AB]
static func _lineIntersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> Array:
	if (a.x == b.x and a.y == b.y) or (c.x == d.x and c.y == d.y):
		return [false, 0.0]
	var bx := b.x - a.x
	var by := b.y - a.y
	var cx := c.x - a.x
	var cy := c.y - a.y
	var dx := d.x - a.x
	var dy := d.y - a.y
	var distAB := sqrt(bx * bx + by * by)
	var theCos := bx / distAB
	var theSin := by / distAB
	var newX := cx * theCos + cy * theSin
	cy = cy * theCos - cx * theSin
	cx = newX
	newX = dx * theCos + dy * theSin
	dy = dy * theCos - dx * theSin
	dx = newX
	if cy == dy:
		return [false, 0.0]
	var t := (dx + (cx - dx) * dy / (dy - cy)) / distAB
	return [true, t]


## one triangle array for the whole streak (as the Cocos GL_TRIANGLE_STRIP): a draw_polygon per segment was a
## polygon (its own GL buffers) per segment per frame
func _draw() -> void:
	if texture == null or _nuPoints < 2:
		return
	var n := _nuPoints
	var texDelta := 1.0 / n
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	pts.resize(n * 2)
	cols.resize(n * 2)
	uvs.resize(n * 2)
	for i in n:
		var c := color
		c.a = clampf(_pointState[i], 0, 1) * color.a
		pts[i * 2] = _vertices[i * 2]
		pts[i * 2 + 1] = _vertices[i * 2 + 1]
		cols[i * 2] = c
		cols[i * 2 + 1] = c
		uvs[i * 2] = Vector2(0, texDelta * i)
		uvs[i * 2 + 1] = Vector2(1, texDelta * i)
	var idx := PackedInt32Array()
	idx.resize((n * 2 - 2) * 3)
	for k in n * 2 - 2:  # strip triangle k = (k, k + 1, k + 2)
		idx[k * 3] = k
		idx[k * 3 + 1] = k + 1
		idx[k * 3 + 2] = k + 2
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols, uvs, PackedInt32Array(),
		PackedFloat32Array(), texture.get_rid())
