## Frame-time profiling harness (needs a window: the real renderer). Records every frame of a scenario: the frame time
## (Time.get_ticks_usec delta), process / physics time, render CPU time of the root viewport, draw calls, objects,
## node count, texture memory delta and the nodes added that frame (script / scene names) -> avg, p50, p95, p99, max,
## frames over 16.7 / 33 ms, the worst frames with what happened in them.
## Scenarios (env PERF_SCENARIO, comma list, default "boot,lobby,scroll,room"):
##   boot   main.tscn -> loading screen (first load) -> LOGIN
##   lobby  LobbyLayer behind the loading screen, idle, then opens the main popups twice each (first / second open)
##   scroll a ScrollList of 80 real rows dragged / flung up and down
##   room   an offline room (4 guns) with ~60 fish and 4 guns firing (cadence 0.1 s) for 8 s
##   wrap:<res://tests/scene/test_x.gd>  another test's run() under the recorder (its popups with fake data)
## Env PERF_VSYNC=1 keeps vsync (default off + max_fps 0, so a frame's time is its work, not the vsync wait).
## Env PERF_OUT=<file.json>: the summaries appended as JSON lines (before / after comparisons).
## Run: godot --path . --resolution 640x1136 res://tests/runner.tscn -- res://tests/scene/test_perf.gd
## Headless runs return OK at once (no renderer).
extends Node

const FRAME_60 := 16667
const FRAME_30 := 33333
const WORST := 5

var _rec := false
var _name := ""
var _last := 0
var _frames: Array = []  # [dt_us, process_ms, physics_ms, render_cpu_ms, draws, objects, nodes, tex_mem_delta, added, mark]
var _added: Dictionary = {}  # name -> count, this frame
var _addedCount := 0
var _mark := ""
var _texMem := 0.0
var _vp: RID
var _summaries: Array = []
## PERF_BEFORE=1: the fixes off where the harness can turn them off (layout cache, ccs layouts preloaded)
var _before := OS.get_environment("PERF_BEFORE") == "1"


func run() -> int:
	if DisplayServer.get_name() == "headless":
		print("test_perf: needs a window")
		return 0
	process_priority = -1000
	if OS.get_environment("PERF_VSYNC") != "1":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	_vp = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp, true)
	get_tree().node_added.connect(_onNodeAdded)
	get_tree().process_frame.connect(_onProcessFrame)
	RenderingServer.frame_pre_draw.connect(_onPreDraw)
	RenderingServer.frame_post_draw.connect(_onPostDraw)
	_endMark = _EndMark.new()
	_endMark.process_priority = 1 << 30
	get_tree().root.add_child.call_deferred(_endMark)
	await get_tree().process_frame
	await get_tree().process_frame
	var list := OS.get_environment("PERF_SCENARIO")
	if list == "":
		list = "boot,lobby,scroll,room"
	for sc in list.split(","):
		sc = sc.strip_edges()
		if sc == "boot":
			await _scBoot()
		elif sc == "lobby":
			await _scLobby()
		elif sc == "scroll":
			await _scScroll()
		elif sc == "room":
			await _scRoom()
		elif sc == "layouts":
			await _scLayouts()
		elif sc == "lobbysteps":
			await _scLobbySteps()
		elif sc.begins_with("wrap:"):
			await _scWrap(sc.substr(5))
	var out := OS.get_environment("PERF_OUT")
	if out != "":
		var f := FileAccess.open(out, FileAccess.READ_WRITE if FileAccess.file_exists(out) else FileAccess.WRITE)
		f.seek_end()
		for s in _summaries:
			f.store_line(JSON.stringify(s))
		f.close()
	return 0


# ──────────────────────── recorder ────────────────────────
## per frame: A = post_draw(prev) -> process_frame (physics, input, OS wait), B = process_frame -> after every node's
## _process (the scenario's coroutines + scripts), C = -> frame_pre_draw (deferred calls, timers, tweens, transforms,
## deletes), D = pre_draw -> post_draw (canvas render + swap)

class _EndMark extends Node:
	var t := 0
	func _process(_d: float) -> void:
		t = Time.get_ticks_usec()


var _endMark: _EndMark
var _tFrame := 0
var _tPre := 0
var _tPost := 0


func _onNodeAdded(n: Node) -> void:
	if not _rec:
		return
	_addedCount += 1
	if _added.size() > 40:
		return
	var key := ""
	var s: Script = n.get_script()
	if s:
		key = s.get_global_name()
		if key == "":
			key = s.resource_path.get_file()
	elif n.scene_file_path != "":
		key = n.scene_file_path.get_file()
	if key != "":
		_added[key] = _added.get(key, 0) + 1


func _onProcessFrame() -> void:
	var now := Time.get_ticks_usec()
	if _before:  # PERF_BEFORE=1: as without the layout cache (BaseNode.loadLayout)
		BaseNode._layoutCache.clear()
	if _rec and _last > 0 and _tPost > 0:
		var top := []
		for k in _added:
			top.append("%s x%d" % [k, _added[k]] if _added[k] > 1 else k)
		var tex := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
		var b := maxi(0, _endMark.t - _tFrame)
		var c := maxi(0, _tPre - _endMark.t)
		var d := maxi(0, _tPost - _tPre)
		_frames.append([now - _last, b / 1000.0, (now - _tPost) / 1000.0, d / 1000.0,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			(tex - _texMem) / 1048576.0, "+%d %s" % [_addedCount, ", ".join(top.slice(0, 6))] if _addedCount > 0 else "",
			_mark, c / 1000.0, RenderingServer.viewport_get_measured_render_time_gpu(_vp)])
		_texMem = tex
	elif _rec:
		_texMem = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	_last = now
	_tFrame = now
	_added.clear()
	_addedCount = 0
	if _rec:
		_mark = ""


func _onPreDraw() -> void:
	_tPre = Time.get_ticks_usec()


func _onPostDraw() -> void:
	_tPost = Time.get_ticks_usec()


func _begin(name: String) -> void:
	_name = name
	_frames.clear()
	_last = 0
	_rec = true
	_mark = "begin"
	_tPost = 0


## a label on the current frame (what the scenario did in it)
func _note(m: String) -> void:
	_mark = m if _mark == "" else _mark + "; " + m


func _end() -> void:
	_rec = false
	_census()
	await get_tree().process_frame
	var n := _frames.size()
	if n == 0:
		print("PERF %s: no frames" % _name)
		return
	var dts: Array = _frames.map(func(f): return f[0])
	dts.sort()
	var sum := 0.0
	var seg := [0.0, 0.0, 0.0, 0.0, 0.0]  # A B C D gpu
	var drawSum := 0.0
	var objSum := 0.0
	var over60 := 0
	var over30 := 0
	var bcs: Array = _frames.map(func(f): return f[1] + f[10])  # main-thread script + deferred work (no render)
	bcs.sort()
	for f in _frames:
		sum += f[0]
		seg[0] += f[2]
		seg[1] += f[1]
		seg[2] += f[10]
		seg[3] += f[3]
		seg[4] += f[11]
		drawSum += f[4]
		objSum += f[5]
		if f[0] > FRAME_60:
			over60 += 1
		if f[0] > FRAME_30:
			over30 += 1
	var s := {"scenario": _name, "frames": n, "avg_ms": sum / n / 1000.0, "p50_ms": dts[n / 2] / 1000.0,
		"p95_ms": dts[mini(n - 1, int(n * 0.95))] / 1000.0, "p99_ms": dts[mini(n - 1, int(n * 0.99))] / 1000.0,
		"max_ms": dts[n - 1] / 1000.0, "over16": over60, "over33": over30, "A_ms": seg[0] / n, "B_ms": seg[1] / n,
		"C_ms": seg[2] / n, "D_ms": seg[3] / n, "gpu_ms": seg[4] / n, "draws_avg": drawSum / n, "objects_avg": objSum / n,
		"nodes_end": _frames[n - 1][6], "total_s": sum / 1000000.0,
		"bc_p99_ms": bcs[mini(n - 1, int(n * 0.99))], "bc_max_ms": bcs[n - 1], "bc_sum_ms": bcs.reduce(func(a, b): return a + b, 0.0)}
	print("PERF %-30s n %5d avg %6.2f p50 %6.2f p95 %6.2f p99 %6.2f max %7.1f ms >16.7 %4d >33 %3d | A %5.2f B %5.2f C %5.2f D %5.2f gpu %5.2f | B+C p99 %.1f max %.1f sum %.0f | draws %4.0f objs %4.0f nodes %d" % [
		_name, n, s.avg_ms, s.p50_ms, s.p95_ms, s.p99_ms, s.max_ms, over60, over30, s.A_ms, s.B_ms, s.C_ms, s.D_ms, s.gpu_ms, s.bc_p99_ms, s.bc_max_ms, s.bc_sum_ms,
		s.draws_avg, s.objects_avg, s.nodes_end])
	var idx := range(n)
	idx.sort_custom(func(a, b): return _frames[a][0] > _frames[b][0])
	var worst := []
	for i in idx.slice(0, WORST):
		var f: Array = _frames[i]
		var line := "    #%d %7.1f ms (A %.1f B %.1f C %.1f D %.1f) draws %d nodes %d tex %+.1fMB %s %s" % [i, f[0] / 1000.0,
			f[2], f[1], f[10], f[3], f[4], f[6], f[7], ("[" + f[9] + "]") if f[9] != "" else "", f[8]]
		print(line)
		worst.append(line.strip_edges())
	s["worst"] = worst
	_summaries.append(s)


## nodes with _process / _physics_process on, by script, and the running tweens (the per-frame work at the end)
func _census() -> void:
	var by := {}
	var total := 0
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n == self or n == _endMark:
			continue
		if (n.is_processing() or n.is_physics_processing()) and n.get_script() != null:
			total += 1
			var s: Script = n.get_script()
			var k: String = s.get_global_name() if s.get_global_name() != "" else s.resource_path.get_file()
			by[k] = by.get(k, 0) + 1
	var keys := by.keys()
	keys.sort_custom(func(a, b): return by[a] > by[b])
	print("    processing nodes %d: %s | tweens %d" % [total, ", ".join(keys.slice(0, 12).map(func(k): return "%s %d" % [k, by[k]])),
		get_tree().get_processed_tweens().size()])


func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		await get_tree().process_frame


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < timeout * 1000.0:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


# ──────────────────────── scenarios ────────────────────────

var _main: Node = null


func _scBoot() -> void:
	if _before:
		var mgr := ResourceManager.getInstance()
		for id in ScreenMgr.SCREEN_ID.values():
			var info := mgr.getResourcesForScene(id)
			info.setResource(ResourceInfo.CCS_JSON, info.getResources(ResourceInfo.CCS_JSON).filter(
				func(p): return not str(p).begins_with("res://scenes/ccs/")))
	_begin("boot+loading->login")
	_main = load("res://scenes/main.tscn").instantiate()
	add_child(_main)
	_note("main.tscn added")
	await _waitFor(func(): return get_tree().current_scene is LoginScene, 40.0)
	_note("login shown")
	await _wait(1.0)
	await _end()


func _lobbyUser() -> void:
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = 786000 + randi() % 1000
	lm.getMyUserInfo()["level"] = 30
	lm.getMyUserInfo()["gold"] = 1500000
	lm.getData()["timesEnterMenu"] = 1


func _scLobby() -> void:
	_lobbyUser()
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return _TimedLobby.new())
	_begin("lobby enter")
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	_note("viewScreenById(LOBBY)")
	await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 30.0)
	_note("lobby current")
	await _wait(1.5)
	await _end()
	var lobby := get_tree().current_scene as LobbyLayer
	if lobby == null:
		print("PERF lobby: no lobby")
		return
	if lobby is _TimedLobby:
		print("    lobby _ready steps: ", ", ".join((lobby as _TimedLobby).steps.map(func(st): return "%s %.1f" % st)))
	_begin("lobby idle 4s")
	await _wait(4.0)
	await _end()
	var openers := [
		["mail", func(): lobby.onBtnMailboxClicked()],
		["inventory", func(): InventoryLayer.showInventoryUI()],
		["quest", func(): lobby.onBtnQuestClicked()],
		["profile", func(): ProfileLayer.showLayer()],
		["medal shop", func(): MedalShopModule.getInstance().showMedalShop()],
		["guild (search)", func(): GuildManager.getInstance().showPopupFeature()],
		["settings", func(): lobby.showMenuSettingLayer()],
	]
	for pass_i in 2:
		for o in openers:
			var label: String = "open %s (%s)" % [o[0], "1st" if pass_i == 0 else "2nd"]
			var before := _popupNodes()
			_begin(label)
			_note(label)
			_call(o[1])
			await _wait(1.2)
			await _end()
			for c in _popupNodes():
				if not before.has(c) and is_instance_valid(c):
					c.queue_free()
			await _wait(0.3)


func _call(fn: Callable) -> void:
	fn.call()


func _popupNodes() -> Array:
	var out := []
	for p in [get_tree().root, get_tree().current_scene, PopupManager.getParentForPopup()]:
		if p:
			for c in p.get_children():
				if c != self and c != _main and not out.has(c) and c.get_parent() != null:
					out.append(c)
	return out


func _scScroll() -> void:
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(host)
	var list := ScrollList.new()
	list.position = Vector2(40, 150)
	list.size = Vector2(560, 800)
	host.add_child(list)
	_begin("scroll build 80 rows")
	var t0 := Time.get_ticks_usec()
	for i in 80:
		var row := BaseNode.new()
		row.syncAllChild(Ccs.MailSlot)
		var l := Label.new()
		l.text = "Row %d — lorem ipsum %d" % [i, i * 37]
		row.add_child(l)
		if row.size.y <= 0:
			row.custom_minimum_size = Vector2(540, 110)
			row.size = Vector2(540, 110)
		list.add_item(row)
	_note("80 rows built %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	await _wait(0.5)
	await _end()
	_begin("scroll drag + fling")
	for k in 6:
		var down := k % 2 == 0
		var y0 := 900.0 if down else 300.0
		_mouse(list, Vector2(300, y0), true)
		for s in 20:
			await get_tree().process_frame
			_motion(list, Vector2(300, y0 + (-30.0 if down else 30.0) * (s + 1)))
		_mouse(list, Vector2(300, y0 + (-600.0 if down else 600.0)), false)
		await _wait(1.0)
	await _end()
	host.queue_free()
	await get_tree().process_frame


func _mouse(c: Control, gpos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = gpos
	e.global_position = gpos
	c.gui_input.emit(e)


func _motion(c: Control, gpos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = gpos
	e.global_position = gpos
	c.gui_input.emit(e)


const FT := RoomConstants.FishType
var _horde := 9000


func _scRoom() -> void:
	LobbyModule.getInstance().myUserInfo = {"userId": 1, "gold": 50000000, "avatar": "", "level": 40}
	_begin("room enter")
	var room := RoomScene.new()
	get_tree().root.add_child(room)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 50000000, "gunPower": 1, "level": 40},
		{"userId": 2, "seat": RoomUtil.CHAIR.TOP_RIGHT, "gold": 900000, "gunPower": 1, "level": 3},
		{"userId": 3, "seat": RoomUtil.CHAIR.TOP_LEFT, "gold": 900000, "gunPower": 1, "level": 3},
		{"userId": 4, "seat": RoomUtil.CHAIR.BOTTOM_RIGHT, "gold": 900000, "gunPower": 1, "level": 3}]
	room.onZoneInfo(z)
	room.myGun.isMine = true
	_note("onZoneInfo")
	await _wait(1.0)
	await _end()
	for round_i in 2:
		await _roomRun(room, 8.0, true, "room 60 fish + 4 guns (%s)" % ("1st" if round_i == 0 else "2nd"))
	if OS.get_environment("PERF_ROOM_SPLIT") == "1":
		await _roomRun(room, 4.0, false, "room 60 fish, no bullets")
		var fishes: Array = room.fishManager.liveFish.duplicate()
		await _roomRun(room, 4.0, true, "room fish+bullets, Fish._process off", func():
			for f in room.fishManager.liveFish:
				f.set_process(false))
		await _roomRun(room, 4.0, true, "room fish+bullets, shadows hidden", func():
			for f in room.fishManager.liveFish:
				f.set_process(true)
				if f.spriteShadow:
					f.spriteShadow.visible = false)
		await _roomRun(room, 4.0, true, "room fish+bullets, spine update manual", func():
			for f in room.fishManager.liveFish:
				if f.spineSkin and f.spineSkin is SpineSprite:
					(f.spineSkin as SpineSprite).update_mode = SpineConstant.UpdateMode_Manual)
		await _roomRun(room, 4.0, true, "room fish+bullets, spine hidden", func():
			for f in room.fishManager.liveFish:
				if f.spineSkin:
					f.spineSkin.visible = false)
		var f0: Node = room.fishManager.liveFish[0] if not room.fishManager.liveFish.is_empty() else null
		if f0:
			print("    a fish's subtree: ", _subtree(f0))
	room.queue_free()
	await _wait(0.3)


func _subtree(n: Node, depth := 0) -> String:
	var out := "%s(%s%s)" % [n.name, n.get_class(), ", mat" if n is CanvasItem and (n as CanvasItem).material else ""]
	if depth < 3 and n.get_child_count() > 0:
		out += "[" + ", ".join(n.get_children().map(func(c): return _subtree(c, depth + 1))) + "]"
	return out


func _roomRun(room: RoomScene, sec: float, fire: bool, label: String, each := Callable()) -> void:
	_begin(label)
	var types := [FT.FISH_NEMO, FT.FISH_CAXANH, FT.FISH_CACHIM, FT.FISH_RUA, FT.FISH_CADUOI]
	var orbits: Array = []
	for id in OrbitConfig.orbitList:
		if (OrbitConfig.orbitList[id] as PackedVector2Array).size() > 300:
			orbits.append(id)
		if orbits.size() >= 12:
			break
	var guns := [room.getUserById(1), room.getUserById(2), room.getUserById(3), room.getUserById(4)]
	var t0 := Time.get_ticks_msec()
	var lastShot := 0
	var bulletsSum := 0
	var frames := 0
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		var live: int = room.fishManager.liveFish.size()
		if live < 60:
			for i in mini(6, 60 - live):
				_spawned += 1
				room.addFishToWave(_fishData(room, types[_spawned % types.size()], orbits[_spawned % orbits.size()], randf_range(0.05, 0.6)))
		var now := Time.get_ticks_msec()
		if fire and now - lastShot >= 100:
			lastShot = now
			for gi in guns.size():
				var g = guns[gi]
				if g:
					room.genBullet(g, Vector2(randf_range(80, 560), randf_range(250, 900)), gi == 0)
		if each.is_valid():
			each.call()
		bulletsSum += room.bullets.size()
		frames += 1
		await get_tree().process_frame
	_note("fish %d, bullets avg %.0f" % [room.fishManager.liveFish.size(), float(bulletsSum) / maxi(1, frames)])
	print("    %s: live fish %d, bullets avg %.0f" % [label, room.fishManager.liveFish.size(), float(bulletsSum) / maxi(1, frames)])
	await _end()


var _spawned := 0


func _fishData(room: RoomScene, fishId: int, orbitId: int, along: float) -> Dictionary:
	_horde += 1
	var n := OrbitConfig.getOrbitById(orbitId).size()
	var now: float = room.fishManager.currentTime
	return {"hordeId": _horde, "fishId": fishId, "orbitId": orbitId, "appearSecond": now - n / FishMover.LOOP_PER_SECOND * along,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}}


func _scWrap(path: String) -> void:
	var script := load(path) as GDScript
	if script == null:
		print("PERF wrap: cannot load ", path)
		return
	var t: Node = script.new()
	_begin("wrap " + path.get_file().get_basename())
	add_child(t)
	var fails: int = await t.run()
	_note("run done (%d fails)" % fails)
	await _end()


# ──────────────────────── lobby construction, step by step ────────────────────────

class _TimedLobby extends LobbyLayer:
	var steps: Array = []
	var _t := 0

	func _lap(n: String) -> void:
		var now := Time.get_ticks_usec()
		steps.append([n, (now - _t) / 1000.0])
		_t = now

	func _ready() -> void:
		_t = Time.get_ticks_usec()
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		syncAllChild(Ccs.MenuLayer)
		_lap("syncAllChild(MenuLayer)")
		name = "LobbyLayer"
		_localize()
		LobbyModule.getInstance().addDelegate(self)
		_lap("localize")
		var menuRes := getBackgroundRes(_getStartMapId())
		ResMgr.getTexture(menuRes["background"])
		_lap("_initBgr: background texture")
		var lobbyInfo := ResourceManager.getInstance().getResourcesForScene(ScreenMgr.SCREEN_ID.LOBBY)
		var atlas: String = getBackgroundRes()["mascot"]
		print("    mascot %s in LOBBY spines: %s, built: %s; background %s in LOBBY files: %s" % [atlas,
			lobbyInfo.getSpines().has(atlas), ResourceManager.getInstance()._spineKeys.has(atlas), menuRes["background"],
			lobbyInfo.getFiles().has(menuRes["background"])])
		_createSpine(atlas).free()
		_lap("_initBgr: mascot spine (1st create)")
		_initBgr()
		_lap("_initBgr (rest)")
		_initMapSaga()
		_lap("_initMapSaga")
		_initAvatar()
		_lap("_initAvatar")
		_initWheel()
		_lap("_initWheel")
		_initStreakIcon()
		_lap("_initStreakIcon")
		_initExtendInfo()
		_lap("_initExtendInfo")
		_initAssistant()
		_lap("_initAssistant")
		_initMedalTip()
		_checkPlayingTime()
		_lap("medalTip+playingTime")
		var me := LobbyModule.getInstance().getMyUserInfo()
		setId(me["userId"])
		setUserName(getDisplayName(me))
		setLevel(me["level"])
		setGold(me["gold"])
		setGem(me["ticket"])
		setMedal(me["medal"])
		_lap("refresh: labels")
		setAvatar(str(me.get("avatar", "")))
		_lap("refresh: setAvatar")
		_initReborn()
		_lap("refresh: _initReborn")
		NotifyUtil.globalClass("RankingCommonModule")
		_lap("refresh: globalClass(RankingCommonModule) 1st")
		NotifyUtil.globalClass("RankingCommonIcon")
		_lap("refresh: globalClass(RankingCommonIcon) 1st")
		_initRanking()
		_lap("refresh: _initRanking")
		_rankingCommonModule()
		_lap("refresh: RankingCommonModule.getInstance")
		_loadRankingCommonIcon()
		_lap("refresh: _loadRankingCommonIcon")
		_initSurveys()
		_initStreak()
		_syncWheelX()
		_lap("refresh: surveys/streak")
		_initOffersZLP()
		_lap("refresh: _initOffersZLP")
		_initFishyBank()
		_lap("refresh: _initFishyBank")
		_initOffer()
		_lap("refresh: _initOffer")
		refresh()
		_lap("refresh() again (warm)")
		_addBroadcastLayer()
		_lap("_addBroadcastLayer")
		refreshReddotInbox()
		refreshRedDotQuest()
		refreshReddotInventory()
		refreshRedDotMedalShop()
		refreshReddotFriend()
		_checkAndAddFriendMenu()
		refreshRedDotAvatar()
		_lap("red dots + friend menu")
		_initEventMenu()
		_lap("_initEventMenu")
		_initFeatureMenu()
		_lap("_initFeatureMenu")
		_initGuildButton()
		_lap("_initGuildButton")
		_onEnterTransitionDidFinishEvents()
		_lap("_onEnterTransitionDidFinishEvents")


func _scLobbySteps() -> void:
	_lobbyUser()
	for i in 2:
		var t0 := Time.get_ticks_usec()
		var l := _TimedLobby.new()
		var tNew := Time.get_ticks_usec()
		get_tree().root.add_child(l)
		var tAdd := Time.get_ticks_usec()
		print("PERF lobby steps (%s): new %.1f ms, add_child %.1f ms" % ["1st" if i == 0 else "2nd", (tNew - t0) / 1000.0, (tAdd - tNew) / 1000.0])
		for st in l.steps:
			print("    %-40s %7.1f ms" % st)
		await _wait(1.0)
		l.queue_free()
		await _wait(0.3)


# ──────────────────────── layout build cost (BaseNode.syncAllChild split) ────────────────────────

class _TimedNode extends BaseNode:
	var laps := {}
	var counts := {}

	func timedSync(path: String) -> void:
		var t := Time.get_ticks_usec()
		var ps := BaseNode.loadLayout(path) if OS.get_environment("PERF_NOCACHE") != "1" else load(path) as PackedScene
		laps["load"] = (Time.get_ticks_usec() - t) / 1000.0
		t = Time.get_ticks_usec()
		_rootNode = ps.instantiate() as Control
		laps["instantiate"] = (Time.get_ticks_usec() - t) / 1000.0
		t = Time.get_ticks_usec()
		add_child(_rootNode)
		laps["add_child"] = (Time.get_ticks_usec() - t) / 1000.0
		var stack: Array[Node] = [_rootNode]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			stack.append_array(n.get_children())
			var k := n.get_class()
			if n is Label and n.has_meta(&"html_text"):
				k = "Label->HtmlText"
			elif n is Label and (String(n.name).contains("text_") or String(n.name).begins_with("_text")):
				k = "Label->CustomRichText"
			counts[k] = counts.get(k, 0) + 1
		t = Time.get_ticks_usec()
		_nodes.clear()
		_collect(_rootNode)
		laps["_collect"] = (Time.get_ticks_usec() - t) / 1000.0
		t = Time.get_ticks_usec()
		_initLocalizedImages()
		laps["localizedImages"] = (Time.get_ticks_usec() - t) / 1000.0


func _scLayouts() -> void:
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(host)
	for path in [Ccs.MenuLayer, Res.MailPopup_CCS, Res.MailSlot_CCS, Res.QstLayer, Ccs.QuestItemWidget, Ccs.InventoryLayer,
			Ccs.InventoryItemUI, Ccs.ProfileLayer]:
		for i in 3:
			var n := _TimedNode.new()
			host.add_child(n)
			n.timedSync(path)
			var t := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var frame := (Time.get_ticks_usec() - t) / 1000.0
			print("PERF layout %s #%d: %s | first frame after %.1f ms" % [path.get_file(), i + 1,
				", ".join(n.laps.keys().map(func(k): return "%s %.1f" % [k, n.laps[k]])), frame])
			if i == 0:
				var keys := n.counts.keys()
				keys.sort_custom(func(a, b): return n.counts[a] > n.counts[b])
				print("    nodes: ", ", ".join(keys.map(func(k): return "%s %d" % [k, n.counts[k]])))
			n.queue_free()
			await get_tree().process_frame
	host.queue_free()
