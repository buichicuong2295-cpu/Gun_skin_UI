## Loading (LoaderScene / ResourceManager) offline: boot Main -> the loading screen (first load) progresses -> LOGIN;
## LOBBY / ROOM_NORMAL / a mini-game (BAUCUA) behind the loading screen with their resource groups; the second switch to
## a loaded screen goes straight to it (cache); ResourceManager off -> no loading screen (the old path).
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_loading.gd [shot_dir]
extends Node

const S := ScreenMgr.SCREEN_ID

var _fail := 0
var _shots := ""
var _lastLoader: LoaderScene = null


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()


## the files / spines of a group not in the cache (printed when a "cached" check fails)
func _cachedCheck(label: String, info: ResourceInfo) -> void:
	var mgr := ResourceManager.getInstance()
	var ok := mgr.isLoaded(info)
	_check(label, ok)
	if not ok:
		var files := Array(info.getFiles()).filter(func(p): return not mgr.isCached(p))
		var spines := Array(info.getSpines()).filter(func(a): return not mgr._spineKeys.has(a))
		print("  missing %d files %s, %d spines %s" % [files.size(), files.slice(0, 8), spines.size(), spines.slice(0, 8)])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## the screen switch: true when the loading screen showed up first; then waits for the screen
func _switch(id: int, cls_check: Callable, label: String, shot := "") -> bool:
	_lastLoader = null
	ScreenMgr.viewScreenById(id)
	await _waitFor(func(): return _lastLoader != null or cls_check.call(get_tree().current_scene), 5.0)
	var loader := _lastLoader
	var shown := loader != null
	if shown and shot != "":
		var ref: WeakRef = weakref(loader)
		await _waitFor(func(): return ref.get_ref() == null or ref.get_ref().getPercent() >= 30.0, 20.0)
		if is_instance_valid(loader) and not loader.isFinished():
			await _shot(shot)
	var worst := 0
	var last := Time.get_ticks_msec()
	var frames := 0
	var t0 := last
	while not cls_check.call(get_tree().current_scene) and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		worst = maxi(worst, now - last)
		last = now
		frames += 1
	_check(label + " reached", cls_check.call(get_tree().current_scene))
	if shown:
		print("%s: %d frames in %d ms, longest frame %d ms" % [label, frames, Time.get_ticks_msec() - t0, worst])
	return shown


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var mgr := ResourceManager.getInstance()
	get_tree().node_added.connect(func(n): if n is LoaderScene: _lastLoader = n)

	# ── resource groups (JS ResourceManager.getResourcesForScene) ──
	var login := mgr.getResourcesForScene(S.LOGIN)
	_check("LOGIN = first load sheets (button, popup, text-0)", login.getSheets().has(Res.sheet_button)
		and login.getSheets().has(Res.sheet_popup) and login.getSheets().has(Res.sheet_text_0))
	_check("LOGIN sounds: button_click + first load", login.getSounds().has(SoundEffects.button_click)
		and login.getSounds().has(SoundEffects.vao_game))
	var lobby := mgr.getResourcesForScene(S.LOBBY)
	_check("LOBBY = res_menu + sound_menu", lobby.getSheets().has(Res.sheet_menu)
		and lobby.getSounds().has(SoundEffects.soundMusic_bgm_ocean))
	var room := mgr.getResourcesForScene(S.ROOM_NORMAL)
	_check("ROOM_NORMAL = res_freemode (fish sheets) + spines", room.getSheets().has(Res.sheet_big_fish_1)
		and room.getSheets().has(Res.sheet_small_fish_1) and not room.getSpines().is_empty())
	var vip := mgr.getResourcesForScene(S.ROOM_VIP)
	_check("ROOM_VIP = res_freemode + lion", vip.getSheets().has(Res.sheet_big_fish_1) and vip.getSheets().has(Res.sheet_lion_swim))
	_check("ROOM_DRAGON_PALACE = dragon boards", mgr.getResourcesForScene(S.ROOM_DRAGON_PALACE).getSheets().has(Res.sheet_board_dragon_0))
	_check("ENDLESS_BOSS = endless boss sheets", mgr.getResourcesForScene(S.ENDLESS_BOSS).getSheets().has(Res.sheet_endless_boss))
	_check("BAUCUA = gachanimal", mgr.getResourcesForScene(S.BAUCUA).getSheets().has(Res.sheet_gachanimal))
	_check("BINGO vn: number voices", mgr.getResourcesForScene(S.BINGO).getSounds().size() > 20)
	_check("room files are res:// files", room.getFiles().size() > 50 and Array(room.getFiles()).all(func(p): return p.begins_with("res://")))
	_check("no loading while ResourceManager is off", not mgr.needLoading(lobby))
	print("files: login %d, lobby %d (%d spines), room %d (%d spines)" % [login.getFiles().size(),
		lobby.getFiles().size(), lobby.getSpines().size(), room.getFiles().size(), room.getSpines().size()])

	# ── boot: Main -> LoaderScene (first load) -> LOGIN ──
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_lastLoader = null
	add_child(main)
	_check("ResourceManager on in the game", ResourceManager.enabled)
	await _waitFor(func(): return _lastLoader != null, 5.0)
	var loader := _lastLoader
	_check("boot shows the loading screen", loader != null)
	if loader:
		_check("loading bar + hint + version", loader._loadingBar.texture_progress != null and loader._hint.text != ""
			and loader._version.text.begins_with(str(GC.CLIENT_VERSION)))
		var seen := {}
		loader.percent_changed.connect(func(pc): seen[int(pc / 10)] = Time.get_ticks_msec())
		var ref: WeakRef = weakref(loader)
		await _waitFor(func(): return ref.get_ref() == null or ref.get_ref().getPercent() >= 40.0, 20.0)
		if is_instance_valid(loader) and not loader.isFinished():
			await _shot("1_boot_loading")
		await _waitFor(func(): return ref.get_ref() == null, 30.0)
		print("boot progress steps: ", seen)
		_check("boot progress goes through several steps (%d)" % seen.size(), seen.size() >= 3)
	_check("LOGIN after the boot loading", await _waitFor(func(): return get_tree().current_scene is LoginScene, 30.0))
	_check("first load cached", mgr.isLoaded(login))
	_check("first load texture in Godot's cache", ResourceLoader.has_cached(ResourceManager.localizeSheet(Res.sheet_button)))
	await _frames(5)
	await _shot("2_login")

	# ── LOBBY (preloaded in the background on the login screen) ──
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = 786000 + randi() % 1000
	lm.getMyUserInfo()["level"] = 30
	lm.getData()["timesEnterMenu"] = 1
	await get_tree().create_timer(1.0).timeout  # the lobby's background loading runs meanwhile
	var t0 := Time.get_ticks_msec()
	var shown := await _switch(S.LOBBY, func(n): return n is LobbyLayer, "LOBBY", "3_lobby_loading")
	_check("LOBBY behind the loading screen", shown)
	_cachedCheck("LOBBY group cached", lobby)
	print("lobby in %d ms" % (Time.get_ticks_msec() - t0))
	await get_tree().create_timer(0.5).timeout
	await _shot("4_lobby")

	# ── ROOM_NORMAL ──
	t0 = Time.get_ticks_msec()
	shown = await _switch(S.ROOM_NORMAL, func(n): return n is RoomScene, "ROOM_NORMAL", "5_room_loading")
	_check("ROOM_NORMAL behind the loading screen", shown)
	_cachedCheck("ROOM_NORMAL group cached (sheets + spines)", room)
	print("room in %d ms" % (Time.get_ticks_msec() - t0))
	var spine: String = room.getSpines()[0]
	_check("room spine data shared with SpineUtils", SpineUtils._dataCache.has(spine + "|" + ResourceManager.spineSkeletonOf(spine)))
	await get_tree().create_timer(0.5).timeout
	await _shot("6_room")

	# ── back to LOBBY, ROOM again: cached, no loading screen ──
	shown = await _switch(S.LOBBY, func(n): return n is LobbyLayer, "LOBBY again")
	_check("LOBBY again: no loading screen (cache)", not shown)
	shown = await _switch(S.ROOM_NORMAL, func(n): return n is RoomScene, "ROOM_NORMAL again")
	_check("ROOM_NORMAL again: no loading screen (cache)", not shown)
	shown = await _switch(S.LOBBY, func(n): return n is LobbyLayer, "LOBBY 3")

	# ── a mini-game (Bau Cua; the scene itself is a stub here, its packets are not faked) ──
	ScreenMgr.registerScreen(S.BAUCUA, func():
		var c := Control.new()
		c.name = "BauCuaStub"
		return c)
	var bc := mgr.getResourcesForScene(S.BAUCUA)
	shown = await _switch(S.BAUCUA, func(n): return n is Control and n.name == "BauCuaStub", "BAUCUA", "7_minigame_loading")
	_check("BAUCUA behind the loading screen", shown)
	_cachedCheck("BAUCUA group cached", bc)
	_check("room group left the cache (not current / next)", not mgr.isLoaded(room))
	_check("first load still cached", mgr.isLoaded(login))
	shown = await _switch(S.LOBBY, func(n): return n is LobbyLayer, "LOBBY from BAUCUA")
	_check("LOBBY from BAUCUA: no loading screen", not shown)
	shown = await _switch(S.BAUCUA, func(n): return n is Control and n.name == "BauCuaStub", "BAUCUA again")
	_check("BAUCUA again: no loading screen (cache)", not shown)

	# ── duplicate calls while loading are ignored; off -> the old direct path ──
	mgr.clearCache()
	ScreenMgr.viewScreenById(S.LOBBY)
	ScreenMgr.viewScreenById(S.LOBBY)
	await get_tree().process_frame
	_check("duplicate viewScreenById: one loading screen", get_tree().current_scene is LoaderScene
		and get_tree().root.get_children().filter(func(n): return n is LoaderScene).size() == 1)
	await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 30.0)
	ResourceManager.enabled = false
	mgr.clearCache()
	ScreenMgr.viewScreenById(S.BAUCUA)
	await _frames(2)
	_check("ResourceManager off: the screen without loading", get_tree().current_scene is Control
		and get_tree().current_scene.name == "BauCuaStub")
	ResourceManager.enabled = true
	ScreenMgr.viewScreenById(S.LOBBY, Callable(), Callable(), true)
	await _frames(2)
	_check("skipLoadRes: the screen without loading", get_tree().current_scene is LobbyLayer)
	return _fail
