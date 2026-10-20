## OrbitConfig — ported from src/config/OrbitConfig.js
## orbit_new.bin: repeated [orbitId:u8][byteLen:u16 LE][points: (x:f32 LE, y:f32 LE)*] in a 1536x2048 space
## centred at 0; points are mapped to the visible rect (Cocos coords, y up) exactly like the original.
class_name OrbitConfig
extends RefCounted

const ORBIT_WIDTH := 1536.0
const ORBIT_HEIGHT := 2048.0
const ORBIT_BIN := "res://assets/common/config/common/orbit_new.bin"

const ORBIT_CENTER_ID := 1000
const ORBIT_HORIZONTAL_OSCILLATION_ID := 1001

## orbitId -> PackedVector2Array (Cocos space)
static var orbitList: Dictionary = {}
static var orbitCenterList: Dictionary = {}


static func getOrbitById(orbit_id: int) -> PackedVector2Array:
	if orbit_id < 1:
		orbit_id = 107
	return orbitList.get(orbit_id, PackedVector2Array())


## visible_size: cc.visibleRect size; win_size: cc.winSize (design size after policy)
static func loadOrbitBinary(data: PackedByteArray, visible_size: Vector2, win_size: Vector2) -> bool:
	orbitList.clear()
	orbitCenterList.clear()
	var offset_x := ORBIT_WIDTH * 0.5
	var offset_y := ORBIT_HEIGHT * 0.5
	var scale_x := visible_size.x / ORBIT_WIDTH
	var scale_y := visible_size.y / ORBIT_HEIGHT
	var off := 0
	var n := data.size()
	while off < n:
		var orbit_id := data.decode_u8(off)
		var orbit_len := data.decode_u16(off + 1)  # little endian
		if orbit_len % 4 != 0:
			push_error("OrbitConfig: corrupt orbit %d at %d" % [orbit_id, off])
			return false
		off += 3
		var pts := PackedVector2Array()
		pts.resize(orbit_len / 8)
		var end := off + orbit_len
		var i := 0
		while off < end:
			# f32 -> f64 like DataView.getFloat32, then same arithmetic order as JS
			var px := data.decode_float(off)
			var py := data.decode_float(off + 4)
			pts[i] = Vector2((px + offset_x) * scale_x, (py + offset_y) * scale_y)
			i += 1
			off += 8
		orbitList[orbit_id] = pts
		orbitCenterList[orbit_id] = getOrbitCenter(pts)
	_generateOrbitHorizontalOscillation(win_size)
	return true


static func loadDefault(visible_size: Vector2, win_size: Vector2) -> bool:
	return loadOrbitBinary(FileAccess.get_file_as_bytes(ORBIT_BIN), visible_size, win_size)


static func getOrbitCenter(orbit: PackedVector2Array) -> Vector2:
	var OUT := 10000.0
	var left := OUT
	var top := -OUT
	var right := -OUT
	var bottom := OUT
	for p in orbit:
		if p.x < left: left = p.x
		if p.x > right: right = p.x
		if p.y < bottom: bottom = p.y
		if p.y > top: top = p.y
	return Vector2(left + (right - left) * 0.5, bottom + (top - bottom) * 0.5)


static func _generateOrbitHorizontalOscillation(win_size: Vector2) -> void:
	var center := Vector2(win_size.x * 0.5, win_size.y * 0.5)
	var points := PackedVector2Array([center])
	var margin_x := 0.15
	var per_side := 175
	var per_half := per_side / 2
	var unit_x := win_size.x * (1 - margin_x * 2) / per_side
	var amplitude := unit_x * 25
	for i in 100:
		points.append(center)
	for i in range(1, per_half + 1):
		points.append(Vector2(center.x - unit_x * i, center.y + sin(float(i) / per_side * PI * 2) * amplitude))
	for _l in 5:
		for j in range(1, per_side + 1):
			points.append(Vector2(center.x - unit_x * per_half + unit_x * j, center.y + sin(float(j) / per_side * PI * 2) * amplitude))
		for j in range(1, per_side + 1):
			points.append(Vector2(center.x + unit_x * per_half - unit_x * j, center.y + sin(float(j) / per_side * PI * 2) * amplitude))
	orbitList[ORBIT_HORIZONTAL_OSCILLATION_ID] = points
	orbitCenterList[ORBIT_HORIZONTAL_OSCILLATION_ID] = getOrbitCenter(points)
