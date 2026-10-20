## Parity: OrbitConfig + FishMover vs original OrbitConfig.js / Fish.js (golden from gen_orbit_golden.js)
## Run: godot --headless --path . -s res://tests/parity/test_orbit.gd
extends SceneTree

const TOL_PX := 0.01
const TOL_DEG := 0.01

var _fail := 0

func _ok(cond: bool, msg: String) -> void:
	if not cond:
		_fail += 1
		print("FAIL ", msg)

func _v(d: Dictionary) -> Vector2:
	return Vector2(d["x"], d["y"])

func _initialize() -> void:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/parity/orbit_golden.json"))
	var size := Vector2(640, 1136)
	_ok(OrbitConfig.loadDefault(size, size), "load orbit")
	_ok(OrbitConfig.orbitList.size() == int(g["orbitCount"]), "orbit count %d vs %d" % [OrbitConfig.orbitList.size(), g["orbitCount"]])

	var max_err := 0.0
	for id in g["samples"]:
		var s: Dictionary = g["samples"][id]
		var pts := OrbitConfig.getOrbitById(int(id))
		_ok(pts.size() == int(s["len"]), "orbit %s len" % id)
		for pair in [[pts[0], s["first"]], [pts[pts.size() >> 1], s["mid"]], [OrbitConfig.orbitCenterList[int(id)], s["center"]]]:
			var e: float = (pair[0] as Vector2).distance_to(_v(pair[1]))
			max_err = maxf(max_err, e)
			_ok(e < TOL_PX, "orbit %s point err %f" % [id, e])

	var max_pos := 0.0
	var max_rot := 0.0
	for c in g["cases"]:
		var tr: Dictionary = c["tr"]
		var m := FishMover.new()
		m.setTransform({"transformType": int(tr["transformType"]), "angle": float(tr["angle"]), "translate": _v(tr["translate"]), "center": int(tr["center"])})
		var steps: Array = c["steps"]
		var now: float = steps[0][0]
		m.setPath(OrbitConfig.getOrbitById(int(c["orbit"])), float(c["moved"]), now)
		var si := 0
		var k := -1
		while si < steps.size():
			var st: Array = steps[si]
			if k >= 0:
				m.updateClock(now)
			if k < 0 or k % 7 == 0:
				var ep := m.pos.distance_to(Vector2(st[1], st[2]))
				var er := absf(angle_difference(deg_to_rad(m.rotation), deg_to_rad(st[3])))
				max_pos = maxf(max_pos, ep)
				max_rot = maxf(max_rot, rad_to_deg(er))
				_ok(ep < TOL_PX and rad_to_deg(er) < TOL_DEG, "orbit %s step %d pos err %f rot err %f" % [c["orbit"], si, ep, rad_to_deg(er)])
				si += 1
			k += 1
			now += (1.0 / 60.0) if k % 3 == 0 else ((1.0 / 45.0) if k % 3 == 1 else (1.0 / 90.0))
		_ok(m.isMovingDone == bool(c["done"]), "orbit %s done flag" % c["orbit"])

	print("max orbit point err=%.6f px, max fish pos err=%.6f px, max rot err=%.6f deg" % [max_err, max_pos, max_rot])
	print("RESULT ", "OK" if _fail == 0 else "%d FAILED" % _fail)
	quit(_fail)
