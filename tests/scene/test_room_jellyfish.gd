## Jellyfish appearance offline: where the VIP room's JELLY_FISH (29, SmallSpineFish.js JellyFish) and the Megalot
## jelly boss (74, MegalotBoss.js) show on their first frames, against the JS math worked out here for the same orbit
## data. Both seats (my seat on top: the board turned 180), a transformed orbit, a pooled jellyfish reused after its
## last life ended elsewhere. Records the fish node and spine global positions at frame 0 (right after the spawn, what
## the first draw shows), 1, 5 and after 0.5 s.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_room_jellyfish.gd [shot_dir]
## (RUNNER_WINDOW=360x780 for a tall screen)
extends Node

const T := RoomConstants.FishType
const S := ScreenMgr.SCREEN_ID
var _fail := 0
var _horde := 2900
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 50000, "avatar": "", "level": 12}
	print("window ", get_window().size, " WIN_SIZE ", RoomUtil.WIN_SIZE)
	for seat in [RoomUtil.CHAIR.BOTTOM_LEFT, RoomUtil.CHAIR.TOP_LEFT]:
		var room := RoomScene.createForScreen(S.ROOM_VIP)
		add_child(room)
		var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
		z.userList = [{"userId": 1, "seat": seat, "gold": 50000, "gunPower": 1, "level": 12}]
		room.onZoneInfo(z)
		await get_tree().create_timer(0.3).timeout
		var tag := "top" if room.myRotation == 180 else "bottom"
		var orbitId := _orbitAcrossTable()
		var tr := {"transformType": FishMover.TRANSFORM_TRANSLATE | FishMover.TRANSFORM_ROTATE | FishMover.TRANSFORM_FLIP_X,
			"angle": 30.0, "translate": Vector2(20, -40), "center": -1, "params": []}
		for when in ["packet", "late"]:
			await _jelly(room, tag, orbitId, _plain(), 0.25, "plain", when)
			await _jelly(room, tag, orbitId, tr, 0.4, "transformed", when)
			await _megalot(room, tag, orbitId, when)
		room.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	return _fail


func _plain() -> Dictionary:
	return {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}


func _fishData(fishId: int, orbitId: int, along: float, tr: Dictionary) -> Dictionary:
	_horde += 1
	var n := OrbitConfig.getOrbitById(orbitId).size()
	var now: float = RoomScene.instance.fishManager.currentTime
	return {"hordeId": _horde, "fishId": fishId, "orbitId": orbitId, "appearSecond": now - n / 30.0 * along, "transform": tr}


# ──────────────────────── the JS math ────────────────────────

## Fish.transformPoint (Fish.js:812-840): rotate about centerPoint by -angle, translate, flip about centerPoint;
## centerPoint = OrbitConfig.getOrbitCenter(path) when transform.center < 0, else path[center] (Fish.setPath:470)
func _jsTransform(p: Vector2, tr: Dictionary, path: PackedVector2Array) -> Vector2:
	var t: int = tr["transformType"]
	if t == 0:
		return p
	var c: Vector2 = OrbitConfig.getOrbitCenter(path) if int(tr["center"]) < 0 else path[int(tr["center"])]
	var r := p
	if t & FishMover.TRANSFORM_ROTATE:  # cc.pRotateByAngle(result, centerPoint, degreesToRadians(-angle))
		var a := deg_to_rad(-float(tr["angle"]))
		var d := r - c
		r = c + Vector2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a))
	if t & FishMover.TRANSFORM_TRANSLATE:
		r += tr["translate"]
	var f := Vector2(-1 if t & FishMover.TRANSFORM_FLIP_X else 1, -1 if t & FishMover.TRANSFORM_FLIP_Y else 1)
	return c + (r - c) * f


## Fish.setPath (Fish.js:461-497) / updateClock (543-560): movingTimeEst = n / gc.LOOP_PER_SECOND (30), so the point
## index is Math.round(movingTime * 30); the node sits on that orbit point (setPos, no interpolation) and turns
## setRotation(90 - deg(atan2(next - cur))). Returns [Cocos point, rotation, index]
func _jsPose(path: PackedVector2Array, tr: Dictionary, movingTime: float) -> Array:
	var est := path.size() / 30.0  # movingTimeEst = listPoints.length / gc.LOOP_PER_SECOND
	var i := int(floor((movingTime * path.size()) / est + 0.5))  # Math.round((movingTime * n) / movingTimeEst)
	i = clampi(i, 0, path.size() - 2)
	var cur := _jsTransform(path[i], tr, path)
	var nxt := _jsTransform(path[i + 1], tr, path)
	return [cur, 90.0 - rad_to_deg(atan2(nxt.y - cur.y, nxt.x - cur.x)), i]


## the JS node is a child of imageInGame at the Cocos point (FishManager / RoomModule.addFishToWave:
## room.imageInGame.addChild(fish)); imageInGame turns 180 for a top seat. Its Godot place: toView (y down) in the
## same imageInGame, so the screen point is imageInGame's global transform of it
func _jsScreen(room: RoomScene, p: Vector2) -> Vector2:
	return room.imageInGame.get_global_transform_with_canvas() * Vector2(p.x, room.imageInGame.size.y - p.y)


## one segment of the orbit around index i (the port draws between orbit points, the JS snaps to them)
func _seg(path: PackedVector2Array, tr: Dictionary, i: int) -> float:
	var a := _jsTransform(path[maxi(i - 1, 0)], tr, path)
	var b := _jsTransform(path[mini(i + 1, path.size() - 1)], tr, path)
	return a.distance_to(b) * 0.5 + 0.5


func _globalOf(n: Node2D) -> Vector2:
	return n.get_global_transform_with_canvas().origin


# ──────────────────────── spawn moment / samples ────────────────────────

## "packet": in the frame's process before RoomScene._process (the Net autoload polls first, process_frame is emitted
## before the nodes); "late": after RoomScene._process (a timer / tween callback), so the frame is drawn before the
## room updates the fish
func _waitSpawnMoment(when: String) -> void:
	if when == "packet":
		await get_tree().process_frame
	else:
		await get_tree().create_timer(0.0).timeout  # timers run after the nodes' _process


## frame k = the k-th frame drawn after the spawn (0 = the first draw), "0.5s" = the first draw after 0.5 s
func _waitSample(f: int, done: int) -> int:
	if f < 0:
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		return done
	while done <= f:
		await RenderingServer.frame_post_draw
		done += 1
	return done


# ──────────────────────── JELLY_FISH ────────────────────────

## SmallSpineFish.js JellyFish: SpineFish, ctor _super(1, 1, 5) + _addFishSpine: the spine is added at (0, 0) of the
## fish (Fish is a cc.Sprite without a texture: content size 0, its children's origin is the fish position), scale 1,
## no flip (only spriteFish flips, and JellyFish is in neither FISH_NOT_ROTATE nor FISH_FLIP_X: RoomConstants.js:12-25);
## the fish node turns with the orbit. spriteFish (hidden) has spriteScale 0.75. No appear animation (Fish.appear:
## setVisible(true) + checkBuffedIcon). The JS draws it where setPath put it from its first frame (Fish.js:478-484).
func _jelly(room: RoomScene, tag: String, orbitId: int, tr: Dictionary, along: float, label: String, when: String) -> void:
	var path := OrbitConfig.getOrbitById(orbitId)
	label += "/" + when
	# a pooled jellyfish whose last life ended somewhere else (caught at a cannon: the catch flight moves it there)
	var prev := _fishData(T.JELLY_FISH, orbitId, 0.8, _plain())
	room.addFishToWave(prev)
	var old := room.fishManager.getFishByHordeId(prev["hordeId"])
	await get_tree().process_frame
	old.position = Vector2(30, 30)
	old.rotation_degrees = 123
	old.scale = Vector2.ONE * 0.3
	room.recycleFish(old)
	await _waitSpawnMoment(when)
	var fd := _fishData(T.JELLY_FISH, orbitId, along, tr)
	room.addFishToWave(fd)
	var fish := room.fishManager.getFishByHordeId(fd["hordeId"])
	_check("[%s/%s] jellyfish spawned (pooled one reused: %s)" % [tag, label, fish == old], fish != null and fish.spineSkin != null)
	if fish == null:
		return
	var spine: Node2D = fish.spineSkin
	_check("[%s/%s] jelly spine at the fish origin, scale 1, not flipped" % [tag, label],
		spine.position == Vector2.ZERO and spine.scale == Vector2.ONE and spine.rotation == 0)
	var done := 0
	for f in [0, 1, 5, -1]:
		done = await _waitSample(f, done)
		var fl := str(f) if f >= 0 else "0.5s"
		var mt: float = room.fishManager.currentTime - (fd["appearSecond"] as float)
		var js := _jsPose(path, tr, mt)
		var exp := _jsScreen(room, js[0])
		var got := _globalOf(fish)
		var sp := _globalOf(spine)
		# the turn on screen: Cocos clockwise rotation (= Godot rotation in y-down) + the board's turn
		var expRot := fposmod(float(js[1]) + room.myRotation, 360.0)
		var gotRot := fposmod(rad_to_deg(fish.get_global_transform_with_canvas().get_rotation()), 360.0)
		var dRot := absf(fposmod(gotRot - expRot + 180.0, 360.0) - 180.0)
		var tol := _seg(path, tr, js[2])
		print("[%s/%s] frame %s t=%.3f idx=%d JS %s rot %.1f | fish %s rot %.1f scale %.3f | spine %s | d=%.1f tol=%.1f" % [tag,
			label, fl, mt, js[2], exp, expRot, got, gotRot, fish.scale.x, sp, got.distance_to(exp), tol])
		_check("[%s/%s] frame %s: fish on the JS orbit point" % [tag, label, fl], got.distance_to(exp) <= tol)
		_check("[%s/%s] frame %s: spine on the fish" % [tag, label, fl], sp.distance_to(got) < 0.01)
		_check("[%s/%s] frame %s: heading like the JS" % [tag, label, fl], dRot < 25.0)
		_check("[%s/%s] frame %s: scale reset" % [tag, label, fl], absf(fish.scale.x - fish._scale) < 0.001)
		if f == 0 and _shots != "":
			get_viewport().get_texture().get_image().save_png(_shots.path_join("jelly_%s_%s_%s.png" % [label.replace("/", "_"), tag, _winTag()]))
	room.recycleFish(fish)


# ──────────────────────── MEGALOT ────────────────────────

## MegalotBoss.js: SpineFish, the "spine" (res.spine.Megalot) at (0, 0) of the fish (_addFishSpine), the CCS board
## at (0, 189) above it; scale 1.15 (initScaleFactor). Spawned by MegalotBossModule.spawnMegalotFish (on the
## MEGALOTT_GACHA_CHECK_VALID packet): addFishByType (setPath puts it on the orbit point of its moved time,
## Fish.js:478-480) then onFishAppear -> appear (blockMove = true, "intro" once, then idle and blockMove = false:
## MegalotBoss.js:74-98). While blockMove, updateClock keeps the position (Fish.js:549 `if (!this.blockMove)`), the
## clock goes on: after the intro it jumps to round(t * 30). setRotation is always gc.myRotation (MegalotBoss.js:63-73):
## upright on screen.
func _megalot(room: RoomScene, tag: String, orbitId: int, when: String) -> void:
	var rm := RoomModule.getInstance()
	var path := OrbitConfig.getOrbitById(orbitId)
	tag += "/" + when
	var fd := _fishData(T.MEGALOT, orbitId, 0.25, _plain())
	room.addFishToWave(fd)
	await _waitSpawnMoment(when)
	rm.onMegalotCheckJellyResponse({"hasJelly": true})
	var boss := rm.getCurrentMegalotBoss()
	_check("[%s] megalot spawned" % tag, boss != null and boss.spine != null and boss.blockMove)
	if boss == null:
		return
	var t0: float = room.fishManager.currentTime - (fd["appearSecond"] as float)
	var jsStart := _jsPose(path, _plain(), t0)
	var introLen: float = boss.spine.get_skeleton().get_data().find_animation("intro").get_duration()
	print("[%s] megalot intro %.2f s, setPath t=%.3f index %d" % [tag, introLen, t0, jsStart[2]])
	_check("[%s] megalot spine at the fish origin" % tag, boss.spine.position == Vector2.ZERO)
	var done := 0
	for f in [0, 1, 5, -1]:
		done = await _waitSample(f, done)
		var exp := _jsScreen(room, jsStart[0])  # held on the setPath point during the intro
		var got := _globalOf(boss)
		var sp := _globalOf(boss.spine)
		var gotRot := fposmod(rad_to_deg(boss.get_global_transform_with_canvas().get_rotation()), 360.0)
		var fl := str(f) if f >= 0 else "0.5s"
		print("[%s] megalot frame %s JS %s | fish %s rot %.1f scale %.3f | spine %s | d=%.1f" % [tag, fl, exp, got, gotRot,
			boss.scale.x, sp, got.distance_to(exp)])
		_check("[%s] megalot frame %s: held on the setPath point" % [tag, fl], got.distance_to(exp) < 0.5)
		_check("[%s] megalot frame %s: spine on the fish, upright" % [tag, fl], sp.distance_to(got) < 0.01
			and (gotRot < 0.5 or gotRot > 359.5))
		_check("[%s] megalot frame %s: scale 1.15 x room" % [tag, fl], is_equal_approx(boss.scale.x, 1.15 * room.getMapElementScale()))
		if f in [0, -1] and _shots != "":  # the intro fades it in: the 0.5 s shot shows where it plays
			get_viewport().get_texture().get_image().save_png(_shots.path_join("megalot_appear_%s_%s_%s.png" % [tag.replace("/", "_"),
				fl, _winTag()]))
	# after the intro: on the orbit point of its clock
	await get_tree().create_timer(introLen + 0.2).timeout
	_check("[%s] megalot intro done" % tag, not boss.blockMove)
	await RenderingServer.frame_post_draw
	var mt: float = room.fishManager.currentTime - (fd["appearSecond"] as float)
	var js := _jsPose(path, _plain(), mt)
	var exp2 := _jsScreen(room, js[0])
	var got2 := _globalOf(boss)
	print("[%s] megalot after intro t=%.3f idx=%d JS %s | fish %s | d=%.1f" % [tag, mt, js[2], exp2, got2, got2.distance_to(exp2)])
	_check("[%s] megalot after the intro: on its orbit clock" % tag, got2.distance_to(exp2) <= _seg(path, _plain(), js[2]))
	if _shots != "" and when == "packet":
		get_viewport().get_texture().get_image().save_png(_shots.path_join("megalot_after_intro_%s_%s.png" % [tag.replace("/", "_"), _winTag()]))
	room.recycleFish(boss)
	await get_tree().process_frame


func _winTag() -> String:
	var s := get_window().size
	return "%dx%d" % [s.x, s.y]


func _orbitAcrossTable() -> int:
	for id in OrbitConfig.orbitList:
		var pts: PackedVector2Array = OrbitConfig.orbitList[id]
		if pts.size() > 300:
			var m := pts[pts.size() / 2]
			if m.x > 150 and m.x < 490 and m.y > 300 and m.y < 800:
				return id
	return 107
