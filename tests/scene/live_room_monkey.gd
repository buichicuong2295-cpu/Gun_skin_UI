## Freemode monkey test on the sandbox server (fixed seed, repeatable): log in (user 32), then for each room type the
## account can enter (normal, aquarium, dragon palace, VIP gold / platinum when allowed): enter, shoot (hold on a
## fish and follow it, taps at random spots), change guns / super mode from the gun list, tap every HUD button (item
## bar, buff items, feature column, offer / event / quest icons, chat, other seats -> interact popup), close what they
## open, wait through waves (bosses are aimed first), leave and re-enter, then switch to the next room.
## Real input only (Viewport.push_input: clicks / holds / Esc); inside popups the test only presses a close button
## (or Esc), plus the chat / interact popup's own buttons: nothing is bought, no cheat.
## After every action the invariants are checked:
##   - no new ERROR_LOG entry (tests/tools/error_logger.gd, env ERROR_LOG)
##   - the scene is RoomScene (or the lobby when the test left)
##   - no popup / overlay stuck open (on screen STUCK_S seconds, or still there after a close button / Esc), none
##     transparent but still taking the input (a "ghost")
##   - my gold: label == my seat's gold, and after a quiet moment my gold == the last server gold (OPEN_FIRE / FIRE)
##   - bullets / fish / layers / node counts bounded (pools), node / orphan counts back in the lobby do not grow
##   - no visible HUD button outside the viewport
##   - a hold on the board fires (when I can fire)
##   - FPS sampled every 0.5 s (Engine.get_frames_per_second) + frames over 50 ms, per room type
## Writes <shot_dir>/monkey_<seed>.log (actions with timestamps, failures) and fail_<seed>_<n>_<kind>.png on a failure.
## Needs network + config_env.json (sandbox). Skipped (OK) when config_env.json is missing or points to live.
## Run (with a window for the screenshots):
##   ERROR_LOG=<file.jsonl> godot --path . res://tests/runner.tscn -- res://tests/scene/live_room_monkey.gd \
##       [seed=1] [minutes=10] [shot_dir] [rooms=1,4,5,2,3]
## The result counts the invariant failures (RESULT OK = none).
extends Node

const STUCK_S := 20.0  # an overlay the test did not open, on screen longer than this
const CLOSE_WAIT_S := 3.0  # after a close button / Esc, the overlay must be gone by then
const MAX_SHOTS := 60
const MAX_BULLETS := 200
const MAX_FISH := 260
const MAX_LAYER_CHILDREN := 1500
const STUTTER_MS := 50.0
const MAP_NAMES := {1: "normal", 2: "vip_gold", 3: "vip_platinum", 4: "aquarium", 5: "dragon_palace"}

var _rng := RandomNumberGenerator.new()
var _seed := 1
var _shots := ""
var _log: FileAccess = null
var _t0 := 0
var _mapId := 0
var _action := ""
var _room: RoomScene = null
var _inRoom := false  # the test expects RoomScene
var _failures: Array = []  # {t, kind, detail, room, action}
var _failKeys := {}  # kind|detail -> count (one screenshot per key)
var _nShots := 0
# error log
var _errPath := ""
var _errOffset := 0
var _errTotal := 0
# overlays: instance id -> {node, name, first, byTest, closeTried}
var _overlays := {}
var _lastUiClickMs := -100000
var _baseline := {}  # the scene's children when the room settled (HUD), instance ids
# gold
var _serverGold := -1.0
var _serverGoldMs := 0
var _goldPackets := 0
# waves / bosses
var _waves := 0
var _bossesSeen := {}
# fps / counts per map
var _fps := {}  # mapId -> {samples: [], stutter: 0, frames: 0, maxBullets, maxFish, maxNodes}
var _lastProcessMs := 0
var _lobbyNodes: Array = []  # [mapId, nodes, orphans] after each leave
var _offscreenSeen := {}
var _hudSeen := {}  # HUD control path -> times clicked
var _popupsSeen := {}  # overlay class/name -> count


func run() -> int:
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev/sandbox")
		return 0
	var args := OS.get_cmdline_user_args()
	_seed = int(args[1]) if args.size() > 1 and args[1].is_valid_int() else 1
	var minutes := float(args[2]) if args.size() > 2 and args[2].is_valid_float() else 10.0
	_shots = args[3] if args.size() > 3 else ""
	var rooms: Array = [1, 4, 5, 2, 3]
	if args.size() > 4 and args[4] != "":
		rooms = Array(args[4].split(",")).map(func(s): return int(s))
	_rng.seed = _seed
	_t0 = Time.get_ticks_msec()
	if _shots != "":
		DirAccess.make_dir_recursive_absolute(_shots)
		_log = FileAccess.open(_shots.path_join("monkey_%d.log" % _seed), FileAccess.WRITE)
	if DisplayServer.get_name() == "headless":
		_shots = _shots if _log else ""  # the log still goes there; screenshots need a window
	_errPath = OS.get_environment("ERROR_LOG")
	if _errPath != "" and FileAccess.file_exists(_errPath):
		var f := FileAccess.open(_errPath, FileAccess.READ)
		_errOffset = f.get_length()
	_say("start seed=%d minutes=%.1f rooms=%s" % [_seed, minutes, rooms])
	set_process(true)
	if not await _login():
		_fail("login", "no lobby")
		return _finish()
	RoomModule.getInstance().addDelegate(self)
	var total_ms := int(minutes * 60000)
	var joinable: Array = []
	for id in rooms:
		var map := MapSagaModule.getInstance().getMapData(id)
		var ok := map != null and map.isEnabled() and map.canJoinNow() and map.isEnoughGold()
		_say("map %d %s enabled=%s canJoin=%s gold=%s" % [id, MAP_NAMES.get(id, "?"), map.isEnabled() if map else null,
			map.canJoinNow() if map else null, map.isEnoughGold() if map else null])
		if ok:
			joinable.append(id)
	if joinable.is_empty():
		joinable = [RoomConstants.ROOM_TYPE.NORMAL]
	var per_room := maxi(60000, total_ms / joinable.size())
	var visit := 0
	while _elapsed() < total_ms:
		var id: int = joinable[visit % joinable.size()]
		visit += 1
		var budget := mini(per_room, total_ms - _elapsed())
		await _playRoom(id, budget, visit <= joinable.size())
		if not get_tree().current_scene is LobbyLayer:
			await _backToLobby()
	RoomModule.getInstance().removeDelegate(self)
	Net.disconnectServer()
	return _finish()


# ──────────────────────── Room session ────────────────────────

func _playRoom(mapId: int, budget_ms: int, reenter: bool) -> void:
	_mapId = mapId
	if not await _enterRoom(mapId):
		return
	var start := _elapsed()
	var reentered := false
	while _elapsed() - start < budget_ms:
		if not _sceneOk():
			_inRoom = false
			if get_tree().current_scene is LobbyLayer:
				await get_tree().create_timer(2.0).timeout
				await _closeAllOverlays("lobby")
				if not await _enterRoom(mapId):
					return
				continue
			return
		# leave and re-enter the same room once, in the middle of the first visit
		if reenter and not reentered and _elapsed() - start > budget_ms / 2:
			reentered = true
			_act("leave_reenter")
			await _leaveRoom()
			await get_tree().create_timer(1.0).timeout
			if not await _enterRoom(mapId):
				return
			continue
		await _randomAction()
		await _afterAction()
	_act("leave")
	await _leaveRoom()


func _enterRoom(mapId: int) -> bool:
	_act("enter %d %s" % [mapId, MAP_NAMES.get(mapId, "?")])
	if get_tree().current_scene is LoginScene:  # disconnected: log in again
		await get_tree().create_timer(2.0).timeout
		await _closeAllOverlays("login")
		_say("  login again (#%d)" % (_logins + 1))
		if not await _login():
			_fail("login", "no lobby after a disconnect")
			return false
	if not get_tree().current_scene is LobbyLayer:
		await _backToLobby()
	await _closeAllOverlays("lobby")
	var lobby = get_tree().current_scene
	if not lobby is LobbyLayer:
		_fail("enter", "not in the lobby")
		return false
	var map := MapSagaModule.getInstance().getMapData(mapId)
	if map == null or not map.canJoinNow() or not map.isEnoughGold():
		_say("  skip map %d (cannot join)" % mapId)
		return false
	lobby._onBtnMapClicked(mapId)
	await get_tree().create_timer(0.8).timeout
	lobby._onBtnPlayClicked()
	if not await _waitFor(func(): return get_tree().current_scene is RoomScene, 15.0):
		_fail("enter", "no RoomScene for map %d (scene %s)" % [mapId, _sceneName()])
		await _closeAllOverlays("lobby")
		return false
	_room = get_tree().current_scene
	_inRoom = true
	if not await _waitFor(func(): return is_instance_valid(_room) and _room.myGun != null and _room.myGun.isReady, 20.0):
		_fail("enter", "my seat not ready")
	await get_tree().create_timer(2.5).timeout
	_baseline.clear()
	for c in _room.get_children():
		if not _isOverlay(c):
			_baseline[c.get_instance_id()] = true
	_overlays.clear()
	_serverGold = -1.0
	if not _fps.has(mapId):
		_fps[mapId] = {"samples": [], "stutter": 0, "frames": 0, "maxBullets": 0, "maxFish": 0, "maxNodes": 0,
			"maxLayer": 0, "visits": 0}
	_fps[mapId]["visits"] += 1
	_say("  in room screen=%d gun=%d gold=%s fish=%d" % [_room.screenId, _room.myGun.getPower() if _room.myGun else -1,
		_room.myGun.userInfo.get("gold", -1) if _room.myGun and _room.myGun.userInfo else -1, _room.fishManager.liveFish.size()])
	return true


## the quit button (real click) -> the confirm popup's yes -> the session summary -> its close -> lobby
func _leaveRoom() -> void:
	if not _sceneOk():
		return
	await _closeAllOverlays("before leave")
	_inRoom = false
	var room := _room
	if room.btnQuit.is_visible_in_tree():
		await _clickControl(room.btnQuit)
	else:
		room.onBtnQuitClicked()
	await get_tree().create_timer(0.8).timeout
	var confirm: Array = room.get_children().filter(func(c): return c is PopupConfirmWithEmo)
	if confirm.is_empty():
		_fail("leave", "no leave confirm popup")
		room.onBtnQuitClicked()
		await get_tree().create_timer(0.8).timeout
		confirm = room.get_children().filter(func(c): return c is PopupConfirmWithEmo)
	if not confirm.is_empty():
		await _clickControl(confirm[-1].btnYes)
	if await _waitFor(func(): return is_instance_valid(room) and room.has_node("guiResultEndGame"), 8.0):
		await get_tree().create_timer(1.0).timeout
		var summary = room.get_node_or_null("guiResultEndGame")
		var btn = _findCloseButton(summary) if summary else null
		if btn:
			await _clickControl(btn)
		elif summary:
			summary.onBtnCloseClicked()
	if not await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 12.0):
		_fail("leave", "not back in the lobby (scene %s)" % _sceneName())
		return
	await get_tree().create_timer(3.0).timeout
	_checkErrors()
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_lobbyNodes.append([_mapId, nodes, orphans])
	_say("  lobby nodes=%d orphans=%d pooled=%s" % [nodes, orphans, PoolIngame.countPooled()])
	if _lobbyNodes.size() >= 3:
		var first: Array = _lobbyNodes[1]  # the second visit: the lobby has built its own lazy parts by then
		if nodes - first[1] > 2000:
			_fail("leak", "lobby node count %d -> %d after %d rooms" % [first[1], nodes, _lobbyNodes.size()])
		if orphans - first[2] > 500:
			_fail("leak", "orphan nodes %d -> %d after %d rooms" % [first[2], orphans, _lobbyNodes.size()])


func _backToLobby() -> void:
	if get_tree().current_scene is RoomScene:
		_room = get_tree().current_scene
		await _leaveRoom()
	await _waitFor(func(): return get_tree().current_scene is LobbyLayer or get_tree().current_scene is LoginScene, 10.0)


# ──────────────────────── Actions ────────────────────────

func _randomAction() -> void:
	var r := _rng.randf() * 100.0
	if r < 26:
		await _aShootFish()
	elif r < 38:
		await _aTapRandom()
	elif r < 60:
		await _aHudClick()
	elif r < 70:
		await _aGunList()
	elif r < 76:
		await _aOtherSeat()
	elif r < 81:
		await _aChat()
	elif r < 88:
		await _aItemBar()
	else:
		await _aQuiet()


## hold on a fish (a boss first) and follow it 1.5-4 s; the hold must fire when I can
func _aShootFish() -> void:
	var fish := _pickFish()
	var dur := _rng.randf_range(1.5, 4.0)
	_act("shoot_fish %s %.1fs" % [("type %d" % fish.type) if fish else "none", dur])
	var p: Vector2 = _fishScreen(fish) if fish else _randomBoardPoint()
	var fired0: int = _room._stats["fire"]
	var canFire := _canFireNow()
	_press(p)
	var t := 0.0
	while t < dur and _sceneOk():
		await get_tree().create_timer(0.1).timeout
		t += 0.1
		if fish and is_instance_valid(fish) and fish.is_inside_tree() and not fish.isMovingDone 				and _boardBand().has_point(_fishScreen(fish)):
			p = _fishScreen(fish)  # (a fish leaving the board is let go: the hold stays where it was)
		_motion(p, true)
	_release(p)
	if _sceneOk() and canFire and _canFireNow() and _room._stats["fire"] == fired0:
		var g := _room.myGun
		_fail("no_fire", "a %.1f s hold at %s fired nothing (hovered %s; autoFire %d target %s canFire %s power %d gold %d mode %d stun %s)" % [
			dur, p, _path(_hoveredAt(p)), _room.typeAutoFire, _room.targetAutoFire, g.canFire(), g.getPower(),
			g.getCurrentTotalUserGold(), g.getSuperModeId(), g.isStunTime])


func _aTapRandom() -> void:
	var n := _rng.randi_range(3, 8)
	_act("tap_random x%d" % n)
	for i in n:
		if not _sceneOk():
			return
		await _click(_randomBoardPoint(), _rng.randf_range(0.05, 0.25))
		await get_tree().create_timer(_rng.randf_range(0.05, 0.4)).timeout


## a random visible HUD button / touch area (not the quit button), the ones never pressed first
func _aHudClick() -> void:
	var list := _hudClickables()
	if list.is_empty():
		_act("hud_click none")
		return
	var fresh := list.filter(func(c): return not _hudSeen.has(_short(c)))
	var c: Control = fresh[_rng.randi() % fresh.size()] if not fresh.is_empty() and _rng.randf() < 0.7 \
		else list[_rng.randi() % list.size()]
	var key := _short(c)
	_hudSeen[key] = _hudSeen.get(key, 0) + 1
	_act("hud_click %s" % key)
	await _clickControl(c)
	await get_tree().create_timer(1.2).timeout


## my avatar opens the gun list: a gun or a super mode button, else close it again
func _aGunList() -> void:
	var g := _room.myGun
	if g == null or not g.hasUi("btnAvatar"):
		return
	if not g.isShowSelectGun:  # (a HUD click on my avatar may have opened it already: a tap would shut it)
		_act("gun_list open")
		await _clickControl(g.ui("btnAvatar"))
		await get_tree().create_timer(0.7).timeout
	if not g.isShowSelectGun:
		_act("gun_list did not open (buff %s, list rotation %.0f)" % [g.haveBuff(), g.imageBgGunList.rotation_degrees])
		return
	var choices: Array = []
	for it in g.gunItemDisplay:
		if is_instance_valid(it) and it.is_visible_in_tree() and it.btnBg and _onScreen(it.btnBg):
			choices.append(it.btnBg)
	if g.imageBgSuperMode and g.imageBgSuperMode.is_visible_in_tree():
		for b in _buttonsIn(g.imageBgSuperMode):
			choices.append(b)
	if choices.is_empty() or _rng.randf() < 0.15:
		_act("gun_list close")
		await _clickControl(g.ui("btnAvatar"))
		return
	var b: Control = choices[_rng.randi() % choices.size()]
	var power0 := g.getPower()
	var mode0 := g.getSuperModeId()
	_act("gun_list pick %s" % _short(b))
	await _clickControl(b)
	await get_tree().create_timer(1.5).timeout
	_say("    gun %d -> %d, mode %d -> %d, list open %s" % [power0, g.getPower(), mode0, g.getSuperModeId(), g.isShowSelectGun])


func _aOtherSeat() -> void:
	var seats: Array = _room.listPlayers.filter(func(p): return is_instance_valid(p) and not p.isMe() and p.userInfo != null \
		and p.is_visible_in_tree() and p.hasUi("btnAvatar"))
	if seats.is_empty():
		_act("other_seat none")
		return
	var s: GuiUserInRoom = seats[_rng.randi() % seats.size()]
	_act("other_seat chair %d" % s.getChair())
	await _clickControl(s.ui("btnAvatar"))
	await get_tree().create_timer(1.2).timeout


func _aChat() -> void:
	if not _room.btnChat.is_visible_in_tree():
		return
	_act("chat open")
	await _clickControl(_room.btnChat)
	await get_tree().create_timer(1.0).timeout


func _aItemBar() -> void:
	var list := _hudClickables().filter(func(c): return c is ButtonItemSkill)
	if list.is_empty():
		_act("item_bar none")
		return
	var b: ButtonItemSkill = list[_rng.randi() % list.size()]
	var long := _rng.randf() < 0.2
	_act("item %d amount %d%s" % [b.itemId, b.getAmount() if b.has_method("getAmount") else -1, " (long press)" if long else ""])
	await _clickControl(b, 0.8 if long else 0.08)
	await get_tree().create_timer(1.5).timeout


## no input 3-6 s, then the gold must match the server
func _aQuiet() -> void:
	var d := _rng.randf_range(3.0, 6.0)
	_act("quiet %.1fs" % d)
	await get_tree().create_timer(d).timeout
	if _sceneOk():
		await _goldProbe()


# ──────────────────────── After each action: overlays + invariants ────────────────────────

func _afterAction() -> void:
	await get_tree().process_frame
	if not _sceneOk():
		if _inRoom:
			_fail("scene", "left the room (scene %s, connected %s) after %s" % [_sceneName(), Net.isConnected(), _action])
			_inRoom = false
		_checkErrors()
		return
	await _handleOverlays()
	_checkInvariants()


func _handleOverlays() -> void:
	var now := Time.get_ticks_msec()
	var current := _currentOverlays()
	for o in current:
		var id: int = o.get_instance_id()
		if not _overlays.has(id):
			var byTest := now - _lastUiClickMs < 2500
			_overlays[id] = {"node": o, "name": _ovName(o), "first": now, "byTest": byTest, "closeTried": 0}
			_popupsSeen[_ovName(o)] = _popupsSeen.get(_ovName(o), 0) + 1
			_say("    overlay %s %s" % [_ovName(o), "(opened by the test)" if byTest else "(auto)"])
	for id in _overlays.keys():
		var e: Dictionary = _overlays[id]
		if not is_instance_valid(e["node"]) or not e["node"].is_inside_tree() or not e["node"].is_visible_in_tree():
			_overlays.erase(id)
	# ghost: transparent / zero scale but still on screen and visible
	for o in current:
		if is_instance_valid(o) and _isGhost(o):
			_fail("ghost_overlay", "%s visible but alpha %.2f scale %s" % [_ovName(o), _alpha(o), _rootScale(o)])
	# the chat / interact popup: sometimes one of its own buttons first
	for o in current:
		if is_instance_valid(o) and (o is GuiChat or o is InteractPopup) and _rng.randf() < 0.5:
			var bs := _buttonsIn(o).filter(func(b): return _onScreen(b))
			if not bs.is_empty():
				var b: Control = bs[_rng.randi() % bs.size()]
				_act("inner %s %s" % [_ovName(o), _short(b)])
				await _clickControl(b)
				await get_tree().create_timer(1.0).timeout
	await get_tree().create_timer(0.5).timeout
	await _closeAllOverlays("after %s" % _action)


func _closeAllOverlays(why: String) -> void:
	for round_ in 6:
		var list := _currentOverlays()
		if list.is_empty():
			return
		var o: Control = list[-1]  # the top one first
		var id := o.get_instance_id()
		var e: Dictionary = _overlays.get(id, {"node": o, "name": _ovName(o), "first": Time.get_ticks_msec(), "byTest": false,
			"closeTried": 0})
		_overlays[id] = e
		var age := (Time.get_ticks_msec() - int(e["first"])) / 1000.0
		if not e["byTest"] and age > STUCK_S:
			_fail("stuck_overlay", "%s on screen %.0f s (not opened by the test)" % [e["name"], age])
		e["closeTried"] += 1
		var wr: WeakRef = weakref(o)
		var how := await _closeOverlay(o, e["closeTried"])
		if await _waitFor(func(): return _gone(wr), CLOSE_WAIT_S):
			_say("    closed %s by %s (%s)" % [e["name"], how, why])
			_overlays.erase(id)
			continue
		if e["closeTried"] >= 3:
			_fail("overlay_wont_close", "%s still open after %s (%s)" % [e["name"], how, why])
			if not _gone(wr):
				(wr.get_ref() as Node).queue_free()
			_overlays.erase(id)


func _gone(wr: WeakRef) -> bool:
	var o = wr.get_ref()
	return o == null or not is_instance_valid(o) or not (o as Node).is_inside_tree() or not (o as CanvasItem).is_visible_in_tree()


## the close button (real click), else Esc (the back key), else the overlay's own close
func _closeOverlay(o: Control, tries: int = 1) -> String:
	var oid := o.get_instance_id()
	var oname := _ovName(o)
	var isConfirm := o is PopupConfirmWithEmo
	var isChat := o is GuiChat
	var btn := _findCloseButton(o)
	var isPopup := o is PopupBehavior
	if btn and _onScreen(btn) and (tries == 1 or _rng.randf() < 0.75):
		var bname := str(btn.name)
		await _clickControl(btn)
		return "button " + bname
	if isChat:
		if _room and _room.btnChat.is_visible_in_tree():
			await _clickControl(_room.btnChat)
			return "btnChat"
	if btn == null and (tries < 3 or _rng.randf() < 0.5):  # no close button: a tap outside its panel (tap to close)
		_lastUiClickMs = Time.get_ticks_msec()
		await _click(get_viewport().get_visible_rect().size * Vector2(0.5, 0.03))
		return "tap outside"
	_key(KEY_ESCAPE)
	await get_tree().create_timer(0.3).timeout
	# Esc on a popup must not reach the room (its leave confirm)
	if _room and is_instance_valid(_room) and _room.is_inside_tree() and isPopup and not isConfirm:
		for c in _room.get_children():
			if c is PopupConfirmWithEmo and c.get_instance_id() != oid and not _overlays.has(c.get_instance_id()):
				_fail("esc_leaks", "Esc on %s opened %s" % [oname, c.name])
				await _clickControl(c.btnNo)
	return "Esc"


func _checkInvariants() -> void:
	_checkErrors()
	if not _sceneOk():
		return
	var room := _room
	var d: Dictionary = _fps[_mapId]
	var nb: int = room.bullets.size()
	var nf: int = room.fishManager.liveFish.size()
	var nl: int = maxi(room._bulletLayer.get_child_count(), maxi(room._effectLayer.get_child_count(), room._fishLayer.get_child_count()))
	d["maxBullets"] = maxi(d["maxBullets"], nb)
	d["maxFish"] = maxi(d["maxFish"], nf)
	d["maxLayer"] = maxi(d["maxLayer"], nl)
	d["maxNodes"] = maxi(d["maxNodes"], int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	if nb > MAX_BULLETS:
		_fail("bullets", "%d bullets alive" % nb)
	if nf > MAX_FISH:
		_fail("fish", "%d live fish" % nf)
	if nl > MAX_LAYER_CHILDREN:
		_fail("layers", "bullet %d / effect %d / fish %d children" % [room._bulletLayer.get_child_count(),
			room._effectLayer.get_child_count(), room._fishLayer.get_child_count()])
	for c in _hudClickables(true):
		if not _onScreen(c) and _shouldBeOnScreen(c):
			var k := _short(c)
			if not _offscreenSeen.has(k):
				_offscreenSeen[k] = true
				_fail("offscreen", "%s at %s (viewport %s)" % [k, _screenRect(c), get_viewport().get_visible_rect().size])
	_checkGold(false)


## the gun list / super mode panels hide by turning off screen (like the JS), empty seats wait off screen
func _shouldBeOnScreen(c: Control) -> bool:
	for p in _room.listPlayers:
		if not is_instance_valid(p) or not p.is_ancestor_of(c):
			continue
		if p.userInfo == null or not p.isReady:
			return false
		if not p.isShowSelectGun and ((p.imageBgGunList and p.imageBgGunList.is_ancestor_of(c))
				or (p.imageBgSuperMode and p.imageBgSuperMode.is_ancestor_of(c))):
			return false
	return true


func _checkGold(_strict: bool) -> void:
	var g := _room.myGun
	if g == null or g.userInfo == null:
		return
	if not g.inEffectGold and g.labelGold.text != RoomUtil.numberToStr(float(g.userInfo["gold"])):
		_fail("gold_label", "label %s != seat gold %s" % [g.labelGold.text, RoomUtil.numberToStr(float(g.userInfo["gold"]))])


## after a quiet moment: one shot; when its OPEN_FIRE comes (before RoomScene takes it: this delegate is older), my
## seat's gold must be the server's (minus the gacha gold still to come and the shots sent after this one)
var _probe := {}


func _goldProbe() -> void:
	var g := _room.myGun
	if g == null or g.userInfo == null or g.haveBuff() or g.inEffectGold or not _canFireNow():
		return
	if _room.bullets.any(func(b): return is_instance_valid(b) and b.userId == _room.myUserId):
		return
	_probe = {"fire0": _room._stats["fire"], "cost": g.getPower() * (2 if g.isUsingItem(ItemConstants.ITEM_ID.SPEED_UP) else 1)}
	_act("gold_probe (seat %d, last server %d)" % [g.getCurrentTotalUserGold(), _serverGold])
	await _click(_randomBoardPoint(), 0.05)
	await _waitFor(func(): return _probe.has("diff"), 3.0)
	if _probe.has("diff") and absf(_probe["diff"]) > 0.5:
		_fail("gold", "seat %d != server %d - gacha %d (shots after it %d): drift %d" % [_probe["client"], _probe["server"],
			_probe["pending"], _probe["after"], _probe["diff"]])
	elif not _probe.has("diff"):
		_say("    gold probe: no OPEN_FIRE (fired %d)" % (_room._stats["fire"] - int(_probe["fire0"])))
	else:
		_say("    gold probe ok %d" % _probe["server"])
	_probe = {}


func _checkErrors() -> void:
	if _errPath == "" or not FileAccess.file_exists(_errPath):
		return
	var f := FileAccess.open(_errPath, FileAccess.READ)
	if f == null or f.get_length() <= _errOffset:
		return
	f.seek(_errOffset)
	while not f.eof_reached():
		var line := f.get_line()
		if line.strip_edges() == "":
			continue
		var e = JSON.parse_string(line)
		if e is Dictionary:
			_errTotal += 1
			var bt: Array = e.get("backtrace", [])
			var at: String = bt[0] if not bt.is_empty() else str(e.get("at", ""))
			if str(e.get("type", "")) == "warning" and str(e.get("message", "")).contains("sprite frame not found") 					or str(e.get("message", "")).contains("balancer failed"):
				_say("    warning %s: %s" % [at, e.get("message", "")])
				continue
			_fail("error", "%s %s: %s" % [e.get("type", ""), at, str(e.get("message", "")).left(200)])
	_errOffset = f.get_position()


# ──────────────────────── Server packets (RoomModule delegate) ────────────────────────

func onOpenFire(cmd) -> void:
	if _sceneOk() and cmd.userId == _room.myUserId and not _probe.is_empty() and not _probe.has("diff") and _room.myGun:
		var after: int = maxi(0, _room._stats["fire"] - int(_probe["fire0"]) - 1)
		var client := _room.myGun.getCurrentTotalUserGold() + after * float(_probe["cost"])
		var pending := _room.getGoldPendingFromGacha()
		_probe.merge({"client": client, "server": cmd.gold, "pending": pending, "after": after,
			"diff": client - maxf(0, cmd.gold - pending)})
	if _room and cmd.userId == _room.myUserId:
		_serverGold = cmd.gold
		_serverGoldMs = Time.get_ticks_msec()
		_goldPackets += 1


func onResponseFire(res) -> void:
	if _sceneOk() and int(res.get("userId", 0)) == _room.myUserId and int(res.get("amountDead", 0)) > 0:
		var fish := _room.fishManager.getFishByHordeId(int(res.get("hordeId", -1)))
		if fish == null and int(res.get("hordeId", -1)) != JackpotInfo.getInstance().getId():
			_say("    FIRE: my catch of horde %d (reward %d) is not on the board: its gold waits for the next shot" % [
				int(res.get("hordeId", -1)), float(res.get("reward", 0))])
		elif fish and fish.type in RoomConstants.COUNTED_BOSSES:
			_say("    caught boss type %d reward %d" % [fish.type, float(res.get("reward", 0))])
	if _room and int(res.get("userId", 0)) == _room.myUserId and res.has("gold") and int(res.get("amountDead", 0)) > 0:
		_serverGold = float(res["gold"])
		_serverGoldMs = Time.get_ticks_msec()
		_goldPackets += 1


func onHordes(cmd) -> void:
	if cmd.getError() == 0 and cmd.isNewWave:
		_waves += 1
		_say("    new wave #%d (fish %d)" % [_waves, cmd.fishList.size()])
	for fd in cmd.fishList:
		var t := int(fd.get("fishId", -1))
		if t in RoomConstants.COUNTED_BOSSES:
			_bossesSeen[t] = _bossesSeen.get(t, 0) + 1


# ──────────────────────── Sampler (every frame) ────────────────────────

var _sampleT := 0.0


func _process(delta: float) -> void:
	if not _inRoom or not _fps.has(_mapId) or not _sceneOk():
		return
	var d: Dictionary = _fps[_mapId]
	d["frames"] += 1
	if delta * 1000.0 > STUTTER_MS:
		d["stutter"] += 1
		var k := _action.get_slice(" ", 0)
		var by: Dictionary = d.get_or_add("stutterBy", {})
		by[k] = by.get(k, 0) + 1
		d["worstMs"] = maxf(d.get("worstMs", 0.0), delta * 1000.0)
		if delta * 1000.0 > 250.0:
			_say("    hitch %.0f ms during %s (fish %d)" % [delta * 1000.0, _action, _room.fishManager.liveFish.size()])
	_sampleT += delta
	if _sampleT >= 0.5:
		_sampleT = 0.0
		d["samples"].append(Engine.get_frames_per_second())


# ──────────────────────── Overlays / HUD discovery ────────────────────────

func _isOverlay(c: Node) -> bool:
	if not c is Control or not (c as Control).is_visible_in_tree():
		return false
	if c is ShareBoard or c is BroadcastLayer:
		return false
	if c is PopupBehavior or c is GuiChat or c is InteractPopup or c is GuiResultEndGame or c is PopupConfirmWithEmo \
			or c is PopupInformWithEmo:
		return true
	return false


func _currentOverlays() -> Array:
	var scene := get_tree().current_scene
	var out: Array = []
	if scene == null:
		return out
	for c in scene.get_children():
		if _isOverlay(c):
			out.append(c)
		elif c is Control and (c as Control).is_visible_in_tree() and not _baseline.has(c.get_instance_id()) \
				and not c is ShareBoard and not c is BroadcastLayer and _coversScreen(c) and (c as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			out.append(c)  # a new full-screen layer that takes the input
	# the chat / interact popup may live deeper
	if _room and is_instance_valid(_room):
		var m := RoomModule.getInstance()
		for o in [m.guiChat, m.guiUseItem]:
			if o and is_instance_valid(o) and o.is_inside_tree() and o.is_visible_in_tree() and not out.has(o):
				out.append(o)
	return out


func _hudClickables(all_: bool = false) -> Array:
	var out: Array = []
	if not _sceneOk():
		return out
	var skip := {}
	for o in _currentOverlays():
		skip[o.get_instance_id()] = true
	for n in [_room._fishLayer, _room._bulletLayer, _room._effectLayer, _room._skillEffectLayer, _room._trailLayer]:
		if n:
			skip[n.get_instance_id()] = true
	_collectClickables(_room, skip, out)
	if not all_:
		out = out.filter(func(c): return c != _room.btnQuit and _onScreen(c))
	return out


func _collectClickables(n: Node, skip: Dictionary, out: Array) -> void:
	for c in n.get_children():
		if skip.has(c.get_instance_id()) or c is ShareBoard or c is BroadcastLayer:
			continue
		if c is CanvasItem and not (c as CanvasItem).visible:
			continue
		if c is Control:
			var ctl := c as Control
			if c is BaseButton and not (c as BaseButton).disabled and ctl.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				if _alpha(ctl) > 0.05 and ctl.size.x > 4:
					out.append(ctl)
			elif ctl.mouse_filter == Control.MOUSE_FILTER_STOP and not ctl.get_signal_connection_list("gui_input").is_empty() \
					and ctl != _room and not _coversScreen(ctl) and _alpha(ctl) > 0.05:
				out.append(ctl)
		_collectClickables(c, skip, out)


func _findCloseButton(o: Node) -> Control:
	if o == null:
		return null
	if "_btnClose" in o and o._btnClose is BaseButton and o._btnClose.is_visible_in_tree():
		return o._btnClose
	var best: Control = null
	for b in _buttonsIn(o, true):
		var nm := str(b.name).to_lower()
		if nm.contains("close") or nm.contains("exit") or nm == "btnno" or nm == "_btnno" or nm.contains("btnback") \
				or nm == "btncancel" or nm == "_btncancel":
			if best == null or nm.contains("close"):
				best = b
	return best


## the buttons under n (with touchable: also the panels that take a press, e.g. a ccui.Layout close "button")
func _buttonsIn(n: Node, touchable: bool = false) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is CanvasItem and not (c as CanvasItem).visible:
			continue
		if c is BaseButton and not (c as BaseButton).disabled and (c as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			out.append(c)
		elif touchable and c is Control and (c as Control).mouse_filter == Control.MOUSE_FILTER_STOP 				and not c.get_signal_connection_list("gui_input").is_empty() and str(c.name).to_lower().contains("close"):
			out.append(c)
		out.append_array(_buttonsIn(c, touchable))
	return out


func _isGhost(o: Control) -> bool:
	return _alpha(o) < 0.02 or _rootScale(o).x < 0.02


func _alpha(c: CanvasItem) -> float:
	var a := 1.0
	var n: Node = c
	while n and n is CanvasItem:
		a *= (n as CanvasItem).modulate.a * (n as CanvasItem).self_modulate.a if n == c else (n as CanvasItem).modulate.a
		n = n.get_parent()
	return a


func _rootScale(o: Control) -> Vector2:
	var r = o.get("_rootNode")
	if r is Control:
		return (r as Control).get_global_transform_with_canvas().get_scale()
	return o.get_global_transform_with_canvas().get_scale()


func _ovName(o: Node) -> String:
	var s = o.get_script()
	var cls: String = s.get_global_name() if s and s.get_global_name() != "" else o.get_class()
	return "%s(%s)" % [o.name, cls]


func _screenRect(c: Control) -> Rect2:
	var xf := c.get_global_transform_with_canvas()
	var r := Rect2(xf * Vector2.ZERO, Vector2.ZERO)
	for p in [Vector2(c.size.x, 0), Vector2(0, c.size.y), c.size]:
		r = r.expand(xf * p)
	return r


func _onScreen(c: Control) -> bool:
	var vr := get_viewport().get_visible_rect()
	var r := _screenRect(c)
	return vr.has_point(r.get_center())


func _coversScreen(c: Control) -> bool:
	var vr := get_viewport().get_visible_rect()
	var r := _screenRect(c).intersection(vr)
	return r.get_area() > vr.get_area() * 0.6


# ──────────────────────── Input ────────────────────────

func _press(p: Vector2) -> void:
	_motion(p, false)
	var d := InputEventMouseButton.new()
	d.button_index = MOUSE_BUTTON_LEFT
	d.button_mask = MOUSE_BUTTON_MASK_LEFT
	d.pressed = true
	d.position = p
	d.global_position = p
	get_viewport().push_input(d, true)


func _release(p: Vector2) -> void:
	var u := InputEventMouseButton.new()
	u.button_index = MOUSE_BUTTON_LEFT
	u.pressed = false
	u.position = p
	u.global_position = p
	get_viewport().push_input(u, true)


func _motion(p: Vector2, held: bool) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	get_viewport().push_input(m, true)


func _click(p: Vector2, hold: float = 0.08) -> void:
	_press(p)
	await get_tree().create_timer(hold).timeout
	_release(p)


func _clickControl(c: Control, hold: float = 0.08) -> void:
	if c == null or not is_instance_valid(c):
		return
	_lastUiClickMs = Time.get_ticks_msec()
	var p := _screenRect(c).get_center()
	_motion(p, false)
	await get_tree().process_frame
	var hov := get_viewport().gui_get_hovered_control()
	if hov != c and not (hov and (c.is_ancestor_of(hov) or hov.is_ancestor_of(c))):
		_say("    note: %s is under %s at %s" % [_short(c), _path(hov), p])
	await _click(p, hold)
	_lastUiClickMs = Time.get_ticks_msec()


func _key(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	Input.parse_input_event(e)
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)


func _hoveredAt(p: Vector2) -> Control:
	_motion(p, false)
	return get_viewport().gui_get_hovered_control()


# ──────────────────────── Board helpers ────────────────────────

func _pickFish() -> Fish:
	var live: Array = _room.fishManager.liveFish.filter(func(f): return is_instance_valid(f) and not f.isMovingDone \
		and f.isValid(_room._rect) and _boardBand().has_point(_fishScreen(f)))
	if live.is_empty():
		return null
	for f in live:
		if f.type in RoomConstants.COUNTED_BOSSES:
			return f
	return live[_rng.randi() % live.size()]


func _fishScreen(f: Fish) -> Vector2:
	return _room.imageInGame.get_global_transform_with_canvas() * _room.toView(f.getPos())


## the board without the seat rows (a touch next to my cannon does not fire, like the JS)
func _boardBand() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(vs.x * 0.05, vs.y * 0.18, vs.x * 0.9, vs.y * 0.6)


## somewhere in the middle of the screen (not on the seats / the HUD rows)
func _randomBoardPoint() -> Vector2:
	var vs := get_viewport().get_visible_rect().size
	return Vector2(_rng.randf_range(0.12, 0.88) * vs.x, _rng.randf_range(0.25, 0.72) * vs.y)


func _canFireNow() -> bool:
	if not _sceneOk() or not _currentOverlays().is_empty():
		return false
	var g := _room.myGun
	return g != null and g.isReady and not g.isStunTime and not g.isShowSelectGun and g.canFire() \
		and g.getCurrentTotalUserGold() >= g.getPower() and not g.haveBuff() and not g.useHongTam and not _room.isFreeze


# ──────────────────────── Bookkeeping ────────────────────────

func _sceneOk() -> bool:
	return _room != null and is_instance_valid(_room) and _room.is_inside_tree() and get_tree().current_scene == _room


func _sceneName() -> String:
	var s := get_tree().current_scene
	return _ovName(s) if s else "<none>"


func _elapsed() -> int:
	return Time.get_ticks_msec() - _t0


func _stamp() -> String:
	return "%7.1f" % (_elapsed() / 1000.0)


func _say(s: String) -> void:
	var line := "MONKEY [%s] %s" % [_stamp(), s]
	print(line)
	if _log:
		_log.store_line(line)
		_log.flush()


func _act(s: String) -> void:
	_action = s
	_say("map %d: %s" % [_mapId, s])


func _fail(kind: String, detail: String) -> void:
	var key := kind + "|" + detail.left(120)
	_failKeys[key] = _failKeys.get(key, 0) + 1
	_failures.append({"t": _elapsed() / 1000.0, "kind": kind, "detail": detail, "map": _mapId, "action": _action})
	_say("FAIL %s: %s (action %s)" % [kind, detail, _action])
	if _failKeys[key] == 1 and _shots != "" and _nShots < MAX_SHOTS and DisplayServer.get_name() != "headless":
		_nShots += 1
		var file := _shots.path_join("fail_%d_%02d_%s.png" % [_seed, _nShots, kind])
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_png(file)
			_say("  screenshot " + file)


func _short(c: Node) -> String:
	if c == null:
		return "<none>"
	var parts: Array = []
	var n := c
	while n and n != _room and parts.size() < 4:
		parts.push_front(str(n.name))
		n = n.get_parent()
	return "/".join(parts)


func _path(c: Node) -> String:
	if c == null:
		return "<none>"
	return str(c.get_path()).replace("/root/", "") + " (%s)" % c.get_class()


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return cond.call()


var _logins := 0


func _login() -> bool:
	if _logins == 0:
		add_child(load("res://scenes/main.tscn").instantiate())
	_logins += 1
	if not await _waitFor(func(): return get_tree().current_scene is LoginScene, 20.0):
		return false
	var login: LoginScene = get_tree().current_scene
	login._popupIDLogin()
	await get_tree().create_timer(0.3).timeout
	login._idLoginLayer._editbox.text = "32"
	login._idLoginLayer._onBtnLoginClicked()
	if not await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 20.0):
		return false
	await get_tree().create_timer(3.0).timeout
	_checkErrors()
	return true


func _finish() -> int:
	_say("──── summary seed=%d, %.0f s, %d error log entries, %d failures" % [_seed, _elapsed() / 1000.0, _errTotal, _failures.size()])
	var kinds := {}
	for f in _failures:
		kinds[f["kind"]] = kinds.get(f["kind"], 0) + 1
	_say("failures by kind: %s" % kinds)
	for k in _failKeys:
		_say("  x%d %s" % [_failKeys[k], k])
	for id in _fps:
		var d: Dictionary = _fps[id]
		var s: Array = d["samples"].duplicate()
		s.sort()
		var avg := 0.0
		for v in s:
			avg += v
		avg = avg / s.size() if not s.is_empty() else 0.0
		_say("  stutter frames by action %s, worst %.0f ms" % [d.get("stutterBy", {}), d.get("worstMs", 0.0)])
		_say("FPS map %d %s: visits %d avg %.1f min %s p5 %s, %d/%d frames > %d ms; max bullets %d fish %d layer %d nodes %d" % [
			id, MAP_NAMES.get(id, "?"), d["visits"], avg, s[0] if s else "-", s[int(s.size() * 0.05)] if s else "-",
			d["stutter"], d["frames"], STUTTER_MS, d["maxBullets"], d["maxFish"], d["maxLayer"], d["maxNodes"]])
	_say("waves %d, bosses in the hordes %s, gold packets %d, max_fps %d" % [_waves, _bossesSeen, _goldPackets, Engine.max_fps])
	_say("lobby nodes after each room [map, nodes, orphans]: %s" % [_lobbyNodes])
	_say("overlays seen: %s" % _popupsSeen)
	_say("HUD clicked: %s" % _hudSeen)
	if _log:
		_log.close()
	return _failures.size()
