## Memory on screen changes (ResourceManager.unloadUnusedResource + the static caches): boot Main (ResourceManager on)
## -> LOGIN -> LOBBY -> ROOM_NORMAL (offline zone info, createPool, fish spawned) -> BAUCUA (offline enter packet)
## -> LOBBY, twice. After each step (the screen up, the loader done, a few frames) the Performance monitors are printed
## (texture / video memory, static memory, objects, resources, nodes, orphan nodes); after leaving the room, the room's
## own files (not shared with the login / lobby / baucua groups) still in Godot's resource cache are listed: something
## outside the scene tree still holds them. A windowed run (real renderer) gives the texture numbers.
## Run: godot --path . --resolution 640x1136 res://tests/runner.tscn -- res://tests/scene/test_memory_unload.gd [shot_dir]
extends Node

const S := ScreenMgr.SCREEN_ID
const MB := 1024.0 * 1024.0

var _fail := 0
var _shots := ""
var _horde := 9000
var _rows: Array = []  # [label, snapshot]


var _allPngs: Array = []
var _lobbyPngs: Dictionary = {}


## every png of the build (assets/**) loaded right now -> its size in MB (RGBA8, as imported: lossless)
func _loadedPngs() -> Dictionary:
	if _allPngs.is_empty():
		_scanPngs("res://assets")
	var out := {}
	for p in _allPngs:
		if ResourceLoader.has_cached(p):
			var t: Texture2D = load(p)
			out[p] = t.get_width() * t.get_height() * 4 / MB if t else 0.0
	return out


func _scanPngs(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		_scanPngs(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".png"):
			_allPngs.append(dir.path_join(f))


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < timeout * 1000.0:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func _snapshot(label: String) -> Dictionary:
	await _frames(10)
	await RenderingServer.frame_post_draw
	var s := {
		"tex": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / MB,
		"video": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / MB,
		"static": Performance.get_monitor(Performance.MEMORY_STATIC) / MB,
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"rmCache": ResourceManager.getInstance()._cache.size(),
		"spineData": SpineUtils._dataCache.size(),
		"particleTex": CCParticleSystem._texCache.size(),
		"sound": Sound._streams.size(),
		"fishTex": Fish._textures.size(),
		"bus": EventBus._listeners.values().reduce(func(a, l): return a + (l as Array).size(), 0),
		"loop": ScreenMgr._loop.size(),
		"layouts": BaseNode._layoutCache.size(),
	}
	_rows.append([label, s])
	print("MEM %-10s tex %7.1f MB  video %7.1f MB  static %7.1f MB  objects %6d  resources %6d  nodes %5d  orphans %4d  | rmCache %d spineData %d particleTex %d sound %d fishTex %d bus %d loop %d layoutLRU %d" % [
		label, s.tex, s.video, s.static, s.objects, s.resources, s.nodes, s.orphans, s.rmCache, s.spineData,
		s.particleTex, s.sound, s.fishTex, s.bus, s.loop, s.layouts])
	return s


## a screen through ScreenMgr (loader included): true once `cls_check` holds for the current scene
func _switch(id: int, cls_check: Callable) -> bool:
	ScreenMgr.viewScreenById(id)
	return await _waitFor(func(): return cls_check.call(get_tree().current_scene), 60.0)


func _enterRoom() -> bool:
	if not await _switch(S.ROOM_NORMAL, func(n): return n is RoomScene):
		return false
	var room: RoomScene = get_tree().current_scene
	await _frames(2)
	var z := RoomPackets.CmdReceiveIngameZoneInfoNew.new()
	z.userList = [{"userId": 1, "seat": RoomUtil.CHAIR.BOTTOM_LEFT, "gold": 5000000, "gunPower": 1, "level": 12},
		{"userId": 2, "seat": RoomUtil.CHAIR.TOP_RIGHT, "gold": 9000, "gunPower": 1, "level": 3}]
	room.onZoneInfo(z)
	PoolIngame.createPool(RoomConstants.ROOM_TYPE.NORMAL)
	var orbit := _orbitAcrossTable()
	for type in [RoomConstants.FishType.FISH_NEMO, RoomConstants.FishType.FISH_CAXANH, RoomConstants.FishType.FISH_CADUOI]:
		for i in 3:
			room.addFishToWave(_fishData(type, orbit, 0.2 + 0.1 * i))
	for i in 5:
		room.genBullet(room.myGun, Vector2(320, 900), true)
	await get_tree().create_timer(1.5).timeout
	return true


func _orbitAcrossTable() -> int:
	for id in OrbitConfig.orbitList:
		var pts: PackedVector2Array = OrbitConfig.orbitList[id]
		if pts.size() > 300:
			var m := pts[pts.size() / 2]
			if m.x > 150 and m.x < 490 and m.y > 300 and m.y < 800:
				return id
	return 107


func _fishData(fishId: int, orbitId: int, along: float) -> Dictionary:
	_horde += 1
	var n := OrbitConfig.getOrbitById(orbitId).size()
	var now: float = RoomScene.instance.fishManager.currentTime if RoomScene.instance else 0.0
	return {"hordeId": _horde, "fishId": fishId, "orbitId": orbitId, "appearSecond": now - n / FishMover.LOOP_PER_SECOND * along,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}}


func _enterBauCua() -> bool:
	var body := Proto.encode("minigame02.ResponseMinigame02Enter", {"type": ProtoEnum.minigame02.Minigame02Type.GOLD,
		"currencyValue": 500000, "betChannels": [1000, 5000, 10000], "giftCnt": 1, "players": []})
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_8(0)
	b.put_16(ProtoCmd.MINIGAME2_ENTER_NEW)
	b.put_8(0)
	b.big_endian = false
	b.put_32(body.size())
	b.put_data(body)
	BCModule.getInstance().onGameMessage(ProtoCmd.MINIGAME2_ENTER_NEW, b.data_array)
	var ok := await _waitFor(func(): return get_tree().current_scene is BCScene, 60.0)
	await get_tree().create_timer(1.0).timeout
	return ok


## the room's own files (not in the login / lobby / baucua groups) still in Godot's resource cache
func _heldRoomFiles() -> Array:
	var mgr := ResourceManager.getInstance()
	var other := {}
	for id in [S.LOGIN, S.LOBBY, S.BAUCUA]:
		for p in mgr.getResourcesForScene(id).getFiles():
			other[p] = true
	var held: Array = []
	for p in mgr.getResourcesForScene(S.ROOM_NORMAL).getFiles():
		if not other.has(p) and ResourceLoader.has_cached(p):
			held.append(p)
	return held


func _roomOnlyCount() -> int:
	var mgr := ResourceManager.getInstance()
	var other := {}
	for id in [S.LOGIN, S.LOBBY, S.BAUCUA]:
		for p in mgr.getResourcesForScene(id).getFiles():
			other[p] = true
	return Array(mgr.getResourcesForScene(S.ROOM_NORMAL).getFiles()).filter(func(p): return not other.has(p)).size()


func _reportHeld(label: String) -> Array:
	var held := _heldRoomFiles()
	print("HELD %s: %d of %d room-only files still loaded" % [label, held.size(), _roomOnlyCount()])
	var holders := _holders()
	for p in held.slice(0, 40):
		print("   ", p, "  <- ", holders.get(p, "?"))
	var extra: Array = []
	var known := {}
	for id in [S.LOGIN, S.LOBBY, S.BAUCUA, S.ROOM_NORMAL]:
		for a in ResourceManager.getInstance().getResourcesForScene(id).getSpines():
			known[a] = true
	for k in SpineUtils._dataCache:
		if not known.has(str(k).get_slice("|", 0)):
			extra.append(str(k).get_slice("|", 0))
	print("   spine data outside the screen groups (%d): %s" % [extra.size(), extra])
	return held


## which static cache holds a texture file (by the png under the frames / textures it keeps)
func _holders() -> Dictionary:
	var out := {}
	var add := func(tex, who: String):
		var p := ""
		if tex is AtlasTexture and (tex as AtlasTexture).atlas:
			p = (tex as AtlasTexture).atlas.resource_path
		elif tex is Resource:
			p = (tex as Resource).resource_path
		if p != "" and not str(out.get(p, "")).contains(who):
			out[p] = str(out.get(p, "")) + who + " "
	for k in Fish._textures:
		add.call(Fish._textures[k], "Fish._textures")
	for k in CCParticleSystem._texCache:
		add.call(CCParticleSystem._texCache[k], "CCParticleSystem._texCache")
	for k in AsyncSprite._memory:
		add.call(AsyncSprite._memory[k], "AsyncSprite._memory")
	for k in ResourceManager.getInstance()._cache:
		add.call(ResourceManager.getInstance()._cache[k], "ResourceManager._cache")
	# BaseNode.loadLayout's PackedScene LRU (emptied on a screen change)
	for k in BaseNode._layoutCache:
		for sheet in ResourceManager.getInstance().layoutSheets(k):
			out[sheet] = str(out.get(sheet, "")) + "layoutLRU " + str(k).get_file() + " "
	# a layout kept in the ResourceManager cache that uses the sheet's frames (a dependency of a kept group)
	for p in ResourceManager.getInstance().getResourcesForScene(S.ROOM_NORMAL).getFiles():
		if not p.ends_with(".png"):
			continue
		var frames := p.get_base_dir() + "/frames/" + p.get_file().get_basename() + "/"
		for k in ResourceManager.getInstance()._cache:
			if str(k).ends_with(".tscn") and FileAccess.get_file_as_string(k).contains(frames):
				out[p] = str(out.get(p, "")) + "layout " + str(k).get_file() + " "
				break
	return out


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	# env MEM_ROOM_CACHES=1: the room's static caches registered the way their owner would (Fish._textures)
	if OS.get_environment("MEM_ROOM_CACHES") == "1":
		ResourceManager.addReleasableCache(Fish._textures)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_check("ResourceManager on", ResourceManager.enabled)
	_check("LOGIN after the boot loading", await _waitFor(func(): return get_tree().current_scene is LoginScene, 60.0))
	var me := lm.getMyUserInfo()
	me["userId"] = 1
	me["userName"] = "Me"
	me["gold"] = 5000000.0
	me["level"] = 30
	me["exp"] = 10
	UserData.currentUserId = 1
	lm.getData()["timesEnterMenu"] = 1
	lm._data["MINIGAME2_DAILY_GOLD_SEND"] = 5
	UserData.setBoolFromKey(BCModule.CACHED_KEY_BC_TUTORIAL + "1", true)
	await _snapshot("login")

	var lobbyTex := []
	for cycle in 2:
		_check("LOBBY reached (%d)" % cycle, await _switch(S.LOBBY, func(n): return n is LobbyLayer))
		await get_tree().create_timer(1.0).timeout
		lobbyTex.append(await _snapshot("lobby%d" % cycle))
		if cycle == 0:
			_lobbyPngs = _loadedPngs()
		await _shot("lobby%d" % cycle)
		_check("ROOM_NORMAL reached (%d)" % cycle, await _enterRoom())
		await _snapshot("room%d" % cycle)
		await _shot("room%d" % cycle)
		_check("BAUCUA reached (%d)" % cycle, await _enterBauCua())
		await _snapshot("baucua%d" % cycle)
		await _shot("baucua%d" % cycle)
		_reportHeld("in baucua %d" % cycle)
	_check("LOBBY reached (end)", await _switch(S.LOBBY, func(n): return n is LobbyLayer))
	await get_tree().create_timer(1.0).timeout
	var end := await _snapshot("lobbyEnd")
	var held := _reportHeld("lobby end")

	# ── verdicts
	var room0: Dictionary = _rows.filter(func(r): return r[0] == "room0")[0][1]
	var lobby0: Dictionary = lobbyTex[0]
	print("room0 - lobby0 texture: %+.1f MB, lobbyEnd - lobby0 texture: %+.1f MB, objects %+d, resources %+d, nodes %+d" % [
		room0.tex - lobby0.tex, end.tex - lobby0.tex, end.objects - lobby0.objects, end.resources - lobby0.resources,
		end.nodes - lobby0.nodes])
	# by design: ResourceLists.unload_res (JS unload_res: never unloaded) and a kept group's layout using it
	var holders := _holders()
	var leaked := held.filter(func(p): return not ResourceLists.unload_res().has(p))
	_check("room-only files freed after leaving the room (%d held: %s)" % [leaked.size(),
		leaked.map(func(p): return p.get_file() + " <- " + str(holders.get(p, "?")))], leaked.is_empty())
	_check("first load layouts don't pin the room boards", not ResourceLoader.has_cached(Res.sheet_board_0))
	# the previous screen's group (BAUCUA) is kept until the next change (current + next): its share of the memory
	ResourceManager.getInstance().unloadUnusedResource(S.LOBBY, S.LOBBY)
	var only := await _snapshot("lobbyOnly")
	print("previous screen (BAUCUA) group kept in the lobby: %.1f MB of textures" % (end.tex - only.tex))
	var now := _loadedPngs()
	var extra := 0.0
	for p in now:
		if not _lobbyPngs.has(p):
			extra += now[p]
			var atlas: String = p.get_basename() + ".atlas"
			print("   loaded now, not in the first lobby: %s (%.1f MB) <- %s%s" % [p, now[p], _holders().get(p, "?"),
				(" (its atlas still loaded)" if ResourceLoader.has_cached(atlas) else " (atlas freed)") if ResourceLoader.exists(atlas) else ""])
	var gone := 0.0
	for p in _lobbyPngs:
		if not now.has(p):
			gone += _lobbyPngs[p]
	print("pngs vs the first lobby: +%.1f MB loaded since, -%.1f MB released since" % [extra, gone])
	var roomSpines := {}
	for a in ResourceManager.getInstance().getResourcesForScene(S.ROOM_NORMAL).getSpines():
		roomSpines[a] = true
	for id in [S.LOGIN, S.LOBBY, S.BAUCUA]:
		for a in ResourceManager.getInstance().getResourcesForScene(id).getSpines():
			roomSpines.erase(a)
	var leftSpines: Array = []
	for k in SpineUtils._dataCache:
		if roomSpines.has(str(k).get_slice("|", 0)):
			leftSpines.append(k)
	_check("no room-only spine data left (%d)" % leftSpines.size(), leftSpines.is_empty())
	var lobby1: Dictionary = lobbyTex[1]
	_check("texture memory back near the first lobby (%.1f vs %.1f MB)" % [end.tex, lobby0.tex], end.tex <= lobby0.tex * 1.15 + 8.0)
	_check("no growth from cycle to cycle: objects %d -> %d" % [lobby1.objects, end.objects], end.objects <= lobby1.objects * 1.05 + 500)
	_check("orphan nodes in the lobby (%d)" % end.orphans, end.orphans < 50)
	if end.orphans > 0 and OS.is_debug_build():
		print("── orphan nodes:")
		Node.print_orphan_nodes()
	return _fail
