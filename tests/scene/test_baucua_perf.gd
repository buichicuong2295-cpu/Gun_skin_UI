## Frame time profile of Bầu Cua around my bets (bug #12: the frame rate drops after a bet, gem and gold modes).
## Fake server packets: enter -> round start -> 3 s idle sample -> 10 bets of mine + 10 of a player -> 3 s sample.
## Prints avg / max frame delta, the time of each bet packet, TIME_PROCESS, draw calls, canvas items, node count per phase.
## Run (windowed, the render counts): godot --path . res://tests/runner.tscn -- res://tests/scene/test_baucua_perf.gd [gem]
extends Node

var _samples: Array = []
var _sampling := false
var _vp: RID


func _process(dt: float) -> void:
	if not _sampling:
		return
	_samples.append([dt, Performance.get_monitor(Performance.TIME_PROCESS),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		RenderingServer.viewport_get_measured_render_time_cpu(_vp) + RenderingServer.get_frame_setup_time_cpu(),
		RenderingServer.viewport_get_measured_render_time_gpu(_vp)])


func _sample(label: String, t: float) -> Dictionary:
	_samples = []
	_sampling = true
	await get_tree().create_timer(t).timeout
	_sampling = false
	var n := maxi(_samples.size(), 1)
	var sum := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var mx := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	for s in _samples:
		for i in 7:
			sum[i] += s[i]
			mx[i] = maxf(mx[i], s[i])
	var r := {"frames": _samples.size(), "dt_ms": sum[0] / n * 1000, "dt_max_ms": mx[0] * 1000,
		"process_ms": sum[1] / n * 1000, "process_max_ms": mx[1] * 1000, "draw_calls": sum[2] / n, "draw_calls_max": mx[2],
		"objects": sum[3] / n, "nodes": mx[4], "render_cpu_ms": sum[5] / n, "render_gpu_ms": sum[6] / n}
	print("PERF %-14s frames %4d  dt %.2f ms (max %.2f)  process %.2f ms (max %.2f)  draw calls %.0f (max %.0f)  objects %.0f  nodes %d  render cpu %.2f gpu %.2f ms" % [
		label, r.frames, r.dt_ms, r.dt_max_ms, r.process_ms, r.process_max_ms, r.draw_calls, r.draw_calls_max, r.objects, r.nodes,
		r.render_cpu_ms, r.render_gpu_ms])
	return r


func _packet(cmd: int, fn: Callable) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_8(0)
	b.put_16(cmd)
	b.put_8(0)
	fn.call(b)
	return b.data_array


func _proto(cmd: int, type: String, msg: Dictionary) -> PackedByteArray:
	var body := Proto.encode(type, msg)
	return _packet(cmd, func(b: StreamPeerBuffer):
		b.big_endian = false
		b.put_32(body.size())
		b.put_data(body))


## MINIGAME2_BET (gem): ints, MINIGAME2_BET_GOLD: doubles
func _num(b: StreamPeerBuffer, gem: bool, v: float) -> void:
	if gem:
		b.put_32(int(v))
	else:
		b.put_double(v)


func _send(cmd: int, data: PackedByteArray) -> void:
	BCModule.getInstance().onGameMessage(cmd, data)


func run() -> int:
	var gem := OS.get_cmdline_user_args().has("gem")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_vp = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp, true)
	var me := LobbyModule.getInstance().getMyUserInfo()
	me["userId"] = 41
	me["userName"] = "Me"
	me["gold"] = 50000000.0
	me["ticket"] = 5000
	me["level"] = 20
	me["exp"] = 10
	UserData.currentUserId = 41
	LevelInfo.getInstance().setListLevelData([{"level": 20, "exp": 100.0}, {"level": 21, "exp": 200.0}])
	UserData.setBoolFromKey(BCModule.CACHED_KEY_BC_TUTORIAL + "41", true)
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.BAUCUA, func(): return BCScene.new())
	var T: Dictionary = ProtoEnum.minigame02.Minigame02Type
	_send(ProtoCmd.MINIGAME2_ENTER_NEW, _proto(ProtoCmd.MINIGAME2_ENTER_NEW, "minigame02.ResponseMinigame02Enter",
		{"type": T.TICKET if gem else T.GOLD, "currencyValue": 5000 if gem else 50000000, "betChannels": [1, 5, 10] if gem else [1000, 5000, 10000],
		"giftCnt": 1, "players": [{"userId": 77, "userName": "Bob", "avatar": "", "currency": 90000, "avatarCountry": 0, "exp": 0, "level": 5}]}))
	var t := 0.0
	while not is_instance_valid(BCScene.instance) and t < 3.0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	if not is_instance_valid(BCScene.instance):
		print("FAIL scene")
		return 1
	var data := BCModule.getInstance().getData()
	_send(PacketId.MINIGAME2_STATUS, _packet(PacketId.MINIGAME2_STATUS, func(b): b.put_32(1); b.put_32(BCModule.STATUS_STARTED); b.put_32(60)))
	t = 0.0
	while not data.flagCanBet and t < 8.0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	await get_tree().create_timer(1.0).timeout
	print("mode ", "gem" if gem else "gold")
	await _sample("before bet", 3.0)
	var unit := 10.0 if gem else 10000.0
	var cur := 5000.0 if gem else 50000000.0
	var worst := 0.0
	for i in 10:
		cur -= unit
		var c := i % 6
		var cmd := PacketId.MINIGAME2_BET if gem else PacketId.MINIGAME2_BET_GOLD
		var mine := cur
		var t0 := Time.get_ticks_usec()
		_send(cmd, _packet(cmd, func(b):
			b.put_8(1); b.put_32(41); b.put_8(c); _num(b, gem, unit); _num(b, gem, mine)))
		var t1 := Time.get_ticks_usec()
		_send(cmd, _packet(cmd, func(b):
			b.put_8(1); b.put_32(77); b.put_8((c + 2) % 6); _num(b, gem, unit); _num(b, gem, 90000 - unit * (i + 1))))
		var t2 := Time.get_ticks_usec()
		print("bet %d: mine %.2f ms, player %.2f ms" % [i, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0])
		worst = maxf(worst, (maxi(t1 - t0, t2 - t1)) / 1000.0)
		await get_tree().create_timer(0.15).timeout
	await _sample("after bet", 3.0)
	await _sample("after bet +3s", 3.0)
	_dumpProcessing()
	# a bet used to reload the item-0 atlas per gold icon (1.0..2.0 s a bet in gold mode)
	var ok := worst < 50.0
	print(("PASS" if ok else "FAIL") + " bet handling under 50 ms (worst %.2f ms)" % worst)
	return 0 if ok else 1


## nodes processing every frame (and tweens) in the scene after the bets
func _dumpProcessing() -> void:
	var counts := {}
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.is_processing() or n.is_physics_processing():
			var k := str(n.get_script().resource_path.get_file() if n.get_script() else n.get_class())
			counts[k] = counts.get(k, 0) + 1
		stack.append_array(n.get_children())
	print("processing nodes: ", counts)
	print("tweens: ", get_tree().get_processed_tweens().size())
	var byParent := {}
	for n in get_tree().root.find_children("*", "", true, false):
		if n.get_parent():
			var k := str(n.get_parent().name) + "/" + n.get_class()
			byParent[k] = byParent.get(k, 0) + 1
	for k in byParent:
		if byParent[k] >= 20:
			print("  ", k, " ", byParent[k])
