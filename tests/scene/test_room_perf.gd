## Room frame cost offline: the room of test_room_begin with 4 seats, 60 mixed fish from the pools (PoolIngame: small /
## medium / big, spine and frame fish, kept at 60 as they swim out) and the 4 guns firing at the table, then for
## PERF_FRAMES frames: the wall time of each frame, the process / render time,
## Performance.TIME_PHYSICS_PROCESS (max of the last second), the draw calls of
## the frame (RenderingServer.get_rendering_info), the object / node counts. "process ms" is the time from the first
## to the last node processed in the frame (two stamp nodes at the lowest / highest process_priority: scripts + the
## SpineSprite updates); "render ms" the rest of the wall time (drawing, swap); "render cpu / gpu ms" the root
## viewport's measured render time (RenderingServer.viewport_get_measured_render_time_cpu / _gpu). Prints a table (avg, p50, p95, max).
## The run is repeatable: fixed seed, fixed frame step (--fixed-fps 60 is passed by the caller, or the frame step is
## whatever the engine gives), vsync off. The screenshot is taken at frame SHOT_FRAME (perf_room.png in shot_dir).
## Needs a window (draw calls need a renderer); headless prints the frame times only.
## Env: PERF_FRAMES (default 600), PERF_SEED (1), PERF_HIDE_SPINE=1 (hide the fish spines: the cost of the rest),
##      PERF_SHOT=<name> (screenshot file name, default perf_room.png),
##      PERF_FREEZE_SPINE=1 (the fish spines stop updating: drawn, no animation / mesh rebuild: the cost of drawing),
##      PERF_OUTLINE=1 (every fish has the buffed outline, Fish.setIsBuffedEnabled),
##      PERF_LOW_END=1 (GC.isLowEndDevice: every plain fish spine at half rate, as on a weak phone),
##      PERF_NO_CULL=1 (Fish.cullOffscreen off: the offscreen spines update too),
##      PERF_FULL_RATE=1 (Fish.halfRateSmallSpines off: the small fish spines pose every frame),
##      PERF_SPLIT=1 (also the time of RoomScene._process alone: the room runs at process_priority -1, a stamp after it).
## Run: godot --fixed-fps 60 --path . res://tests/runner.tscn -- res://tests/scene/test_room_perf.gd [shot_dir]
extends Node

const T := RoomConstants.FishType
const FISH_COUNT := 60
const WARMUP_FRAMES := 60
const SHOT_FRAME := 120
const FIRE_EVERY := 9  # frames between two shots of a gun (0.15 s at 60 fps)
## the wave mix: small fish many times, medium, big / frame fish, bosses once
const MIX := [
	T.FISH_NEMO, T.FISH_NEMO, T.FISH_NEMO, T.FISH_NEMO, T.FISH_CAXANH, T.FISH_CAXANH, T.FISH_CAXANH, T.FISH_CAXANH,
	T.FISH_CABACHTUOC, T.FISH_CABACHTUOC, T.FISH_CABACHTUOC, T.FISH_CABACHTUOC, T.FISH_CACHIM, T.FISH_CACHIM,
	T.FISH_CACHIM, T.FISH_CACHIM, T.FISH_CADENLONG, T.FISH_CADENLONG, T.FISH_CADENLONG, T.FISH_CADENLONG,
	T.FISH_CAXANHDAI, T.FISH_CAXANHDAI, T.FISH_CAXANHDAI, T.FISH_RUA, T.FISH_RUA, T.FISH_RUA, T.FISH_STARFISH,
	T.FISH_STARFISH, T.FISH_STARFISH, T.FISH_CAXANHTENLUA, T.FISH_CAXANHTENLUA, T.FISH_CAXANHTENLUA, T.FISH_CADUOI,
	T.FISH_CADUOI, T.FISH_CADUOI, T.FISH_TIENCADO, T.FISH_TIENCADO, T.FISH_TIENCAHONG, T.FISH_TIENCAHONG,
	T.FISH_TIENCAHOCSINH, T.FISH_TIENCAHOCSINH, T.FISH_CADENPIN, T.FISH_CADENPIN, T.FISH_TIENCAVANG, T.FISH_TIENCAVANG,
	T.FISH_CATHANTAI, T.FISH_CATHANTAI, T.FISH_COC, T.FISH_COC, T.FISH_GA, T.FISH_GA, T.FISH_FOX, T.FISH_FOX, T.DRAGON,
	T.SEA_HORSE, T.HERMIT_CRAB, T.GUPPY, T.GOLDFISH, T.KOI_FISH, T.SWORDFISH]

var _fail := 0
var _rng := RandomNumberGenerator.new()
var _horde := 9000
var _orbits: Array = []
var _room: RoomScene = null
var _freezeSpine := false
var _outline := false


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var frames := int(OS.get_environment("PERF_FRAMES")) if OS.get_environment("PERF_FRAMES").is_valid_int() else 600
	var seed := int(OS.get_environment("PERF_SEED")) if OS.get_environment("PERF_SEED").is_valid_int() else 1
	var hideSpine := OS.get_environment("PERF_HIDE_SPINE") == "1"
	_freezeSpine = OS.get_environment("PERF_FREEZE_SPINE") == "1"
	var shotName := OS.get_environment("PERF_SHOT") if OS.get_environment("PERF_SHOT") != "" else "perf_room.png"
	_rng.seed = seed
	Fish.cullOffscreen = OS.get_environment("PERF_NO_CULL") != "1"
	Fish.halfRateSmallSpines = OS.get_environment("PERF_FULL_RATE") != "1"
	GC.lowEndOverride = 1 if OS.get_environment("PERF_LOW_END") == "1" else -1
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 900000000, "avatar": "", "level": 12}
	_room = RoomScene.new()
	add_child(_room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 900000000, "gunPower": 1, "level": 12},
		{"userId": 2, "seat": RoomUtil.CHAIR.BOTTOM_RIGHT, "gold": 900000000, "gunPower": 1, "level": 30},
		{"userId": 3, "seat": RoomUtil.CHAIR.TOP_LEFT, "gold": 900000000, "gunPower": 1, "level": 50},
		{"userId": 4, "seat": RoomUtil.CHAIR.TOP_RIGHT, "gold": 900000000, "gunPower": 1, "level": 70}]
	_room.onZoneInfo(z)
	_room.myGun.isMine = true
	PoolIngame.clearAll()
	PoolIngame.createPool(RoomConstants.ROOM_TYPE.NORMAL)
	for id in OrbitConfig.orbitList:
		if (OrbitConfig.orbitList[id] as PackedVector2Array).size() > 200:
			_orbits.append(id)
	_orbits.sort()
	await get_tree().create_timer(1.5).timeout  # the seats move in (GuiUserInRoom.moveIn: 1 s)
	# the wave: 60 fish along their paths
	for i in FISH_COUNT:
		_spawn(MIX[i % MIX.size()], _rng.randf_range(0.05, 0.85))
	_check("60 fish on the table", _room.fishManager.liveFish.size() == FISH_COUNT)
	var spineFish := _room.fishManager.liveFish.filter(func(f): return f.spineSkin != null).size()
	print("fish: %d (spine %d, frame %d)" % [FISH_COUNT, spineFish, FISH_COUNT - spineFish])
	if hideSpine:
		print("PERF_HIDE_SPINE: fish spines hidden")
	_outline = OS.get_environment("PERF_OUTLINE") == "1"
	var guns: Array = _room.listPlayers.filter(func(p): return p.isReady)
	_check("4 guns ready", guns.size() == 4)
	var wall := PackedFloat64Array()
	var proc := PackedFloat64Array()
	var phys := PackedFloat64Array()
	var draws := PackedFloat64Array()
	var objs := PackedFloat64Array()
	var nodes := PackedFloat64Array()
	var bulletsN := PackedFloat64Array()
	var culledN := PackedFloat64Array()
	var first := _Stamp.new()
	first.process_priority = -1000000
	var lastStamp := _Stamp.new()
	lastStamp.process_priority = 1000000
	add_child(first)
	add_child(lastStamp)
	var rend := PackedFloat64Array()
	var rcpu := PackedFloat64Array()
	var rgpu := PackedFloat64Array()
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var roomMs := PackedFloat64Array()
	var afterRoom: _Stamp = null
	if OS.get_environment("PERF_SPLIT") == "1":
		_room.process_priority = -1
		afterRoom = _Stamp.new()
		afterRoom.process_priority = -1
		add_child(afterRoom)
	var last := Time.get_ticks_usec()
	var culledChecked := 0
	var culledWrong := 0
	for f in WARMUP_FRAMES + frames:
		_tick(f, guns, hideSpine)
		await get_tree().process_frame
		if f % 30 == 15 and not hideSpine:  # every culled spine is really off the screen (posed again to see it)
			var r := _culledOnScreen()
			culledChecked += r[0]
			culledWrong += r[1]
			last = Time.get_ticks_usec()
			continue
		if f == SHOT_FRAME and shots != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shots.path_join(shotName))
			last = Time.get_ticks_usec()
			continue
		var now := Time.get_ticks_usec()
		if f >= WARMUP_FRAMES:
			wall.append((now - last) / 1000.0)
			var p := (lastStamp.t - first.t) / 1000.0
			proc.append(p)
			rend.append((now - last) / 1000.0 - p)
			rcpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
			rgpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
			if afterRoom:
				roomMs.append((afterRoom.t - first.t) / 1000.0)
			phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
			draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			objs.append(Performance.get_monitor(Performance.OBJECT_COUNT))
			nodes.append(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			bulletsN.append(_room.bullets.size())
			culledN.append(_room.fishManager.liveFish.filter(func(x): return x.has_method(&"isCulled") and x.isCulled()).size())
		last = now
	print("")
	print("frames %d (after %d warm-up), seed %d, renderer %s, step %s" % [frames, WARMUP_FRAMES, seed,
		RenderingServer.get_current_rendering_driver_name(), "fixed" if Engine.physics_ticks_per_second > 0 else "?"])
	print("%-22s %10s %10s %10s %10s" % ["metric", "avg", "p50", "p95", "max"])
	_row("wall ms / frame", wall)
	_row("process ms", proc)
	_row("render ms (rest)", rend)
	_row("render cpu ms", rcpu)
	_row("render gpu ms", rgpu)
	_row("RoomScene._process ms", roomMs)
	_row("physics ms (max/s)", phys)
	_row("draw calls", draws)
	_row("objects", objs)
	_row("nodes", nodes)
	_row("bullets", bulletsN)
	_row("culled spines", culledN)
	print("fish alive at the end: %d" % _room.fishManager.liveFish.size())
	_check("bullets flying", bulletsN.size() > 0 and _avg(bulletsN) > 0.5)
	print("culled spines checked: %d, on screen: %d" % [culledChecked, culledWrong])
	_check("culled spines all off the screen", culledWrong == 0)
	_room.queue_free()
	await get_tree().process_frame
	Fish.cullOffscreen = true
	Fish.halfRateSmallSpines = true
	return _fail


## one frame of play: the wave kept at 60 fish, each gun fires every FIRE_EVERY frames (shots spread over the seats)
func _tick(f: int, guns: Array, hideSpine: bool) -> void:
	var live := _room.fishManager.liveFish
	var missing := FISH_COUNT - live.size()
	for k in missing:
		_spawn(MIX[_rng.randi() % MIX.size()], 0.0)
	for fish in live:
		if _outline and not fish.isBuffedOutlined():
			fish.setIsBuffedEnabled(true)
		if fish.spineSkin:
			if hideSpine:
				fish.spineSkin.visible = false
			if _freezeSpine and f > 2:
				fish.spineSkin.update_mode = SpineConstant.UpdateMode_Manual
	for g in guns.size():
		if (f + g * 2) % FIRE_EVERY != 0:
			continue
		var gun: GuiUserInRoom = guns[g]
		var target := Vector2(_rng.randf_range(80, _room.WIN.x - 80), _rng.randf_range(200, _room.WIN.y - 200))
		if gun == _room.myGun:
			_room.fire(target)
		else:
			gun.rotateGun(target)
			_room.genBullet(gun, target, false)


## [culled spines, those whose posed bounds touch the visible rect]: each one shown, posed (update_skeleton(0)),
## its bounds in the fish layer's space tested, hidden again
func _culledOnScreen() -> Array:
	var n := 0
	var wrong := 0
	var view: Rect2 = _room._fishViewRect()
	for fish in _room.fishManager.liveFish:
		if not fish.isCulled():
			continue
		n += 1
		var sp := fish.spineSkin as SpineSprite
		sp.visible = true
		sp.update_skeleton(0.0)
		var b: Rect2 = sp.get_skeleton().get_bounds()
		var xf: Transform2D = fish.transform * sp.transform
		var r := Rect2(xf * b.position, Vector2.ZERO)
		for c in [b.end, Vector2(b.position.x, b.end.y), Vector2(b.end.x, b.position.y)]:
			r = r.expand(xf * c)
		if r.intersects(view):
			wrong += 1
			print("culled fish on screen: type %d at %s, bounds %s, view %s" % [fish.type, fish.position, r, view])
		sp.visible = false
	return [n, wrong]


func _spawn(type: int, along: float) -> void:
	_horde += 1
	var orbitId: int = _orbits[_rng.randi() % _orbits.size()]
	var n := OrbitConfig.getOrbitById(orbitId).size()
	var now: float = _room.fishManager.currentTime
	_room.addFishToWave({"hordeId": _horde, "fishId": type, "orbitId": orbitId,
		"appearSecond": now - n / FishMover.LOOP_PER_SECOND * along,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}})


func _avg(a: PackedFloat64Array) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxi(a.size(), 1)


func _row(name: String, a: PackedFloat64Array) -> void:
	if a.is_empty():
		return
	var s := a.duplicate()
	s.sort()
	print("%-22s %10.2f %10.2f %10.2f %10.2f" % [name, _avg(a), s[s.size() / 2], s[mini(int(s.size() * 0.95), s.size() - 1)], s[-1]])


## stamps the time it is processed (the first / last node of the frame)
class _Stamp:
	extends Node
	var t := 0

	func _process(_dt: float) -> void:
		t = Time.get_ticks_usec()
