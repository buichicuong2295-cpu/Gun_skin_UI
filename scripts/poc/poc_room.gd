## RoomPoc — GĐ0 room POC: login by ID -> game funcs -> join room/zone -> hordes -> shoot -> FIRE -> reward.
## Ported pieces: RoomScene.update/checkCollision/fire/genBullet/receiveOpenFire/receiveFireMsg (minimal, no UI/effects).
## Gun seats are placeholders (real positions come from the room .csd in GĐ2).
## Keys: D = toggle collision bodies, L / Esc / Android back = leave zone.
## Screen mode (ScreenMgr ROOM_NORMAL after login from the lobby): no own login, leave -> lobby.
## Standalone (run scenes/poc/poc_main.tscn directly): logs in with config_env.json UserId and joins a room itself.
## Headless check: godot --headless --path . -- --autofire --quit-after=40
extends Node2D

# ──────────────────────── Constants ────────────────────────
var WIN: Vector2:
	get:
		return RoomPackets.WIN_SIZE
const MAP_ELEMENT_SCALE := 0.8  # RoomScene.getMapElementScale
const BASE_ATTACK_SPEED := 0.222  # RoomScene.BASE_ATTACK_SPEED
const GUN_LENGTH := 70.0  # placeholder for imageGun width in getHeadPoint
## PhysicConstant.CHAIR: 0 BOTTOM_LEFT, 1 TOP_LEFT, 2 TOP_RIGHT, 3 BOTTOM_RIGHT -> placeholder pointFrom (Cocos space)
const CHAIR_POS := {0: Vector2(160, 40), 1: Vector2(160, 1096), 2: Vector2(480, 1096), 3: Vector2(480, 40)}
const FISH_TYPE_COLOR := Color(0.3, 1, 0.4, 0.8)

# ──────────────────────── State ────────────────────────
var fishManager := FishManager.new()
var bullets: Array[Bullet] = []
var users: Dictionary = {}  # userId -> user dict (UserInRoom)
var myUserId := 0
var myRotation := 0
var _bulletIdCounter := 0
var _timeCurrToFire := 0.0
var _touching := false
var _target := Vector2.ZERO
var _drawBodies := false
var _status := "starting"
var _lastReward := ""
var _stats := {"fire": 0, "hit": 0, "dead": 0, "rewardSum": 0}
var _autofire := false
var _standalone := true
var _quitAfter := 0.0
var _elapsed := 0.0
var _screenshotAt := 0.0
var _screenshotPath := ""

var imageInGame: Node2D
var _debugLayer: Node2D
var _hud: Label

var _login: LoginNetworkManager
var _room: RoomModule
var _system: SystemModule


# ──────────────────────── Lifecycle ────────────────────────

func _ready() -> void:
	OrbitConfig.loadDefault(WIN, WIN)
	Fish.loadConfig()
	_buildView()
	fishManager.fish_due.connect(addFishToWave)

	_login = LoginNetworkManager.getInstance()
	_system = SystemModule.getInstance()
	_room = RoomModule.getInstance()
	_standalone = not Net.getIsLoggedIn()
	for h in [_login, _system, _room]:
		Net.addHandler(h)
		h.addDelegate(self)
	for a in OS.get_cmdline_user_args():
		if a == "--autofire":
			_autofire = true
		elif a.begins_with("--screenshot="):  # --screenshot=<seconds>:<path>
			_screenshotAt = float(a.get_slice("=", 1).get_slice(":", 0))
			_screenshotPath = a.get_slice("=", 1).substr(a.get_slice("=", 1).find(":") + 1)
		elif a.begins_with("--quit-after="):
			_quitAfter = float(a.get_slice("=", 1))
	if not _standalone:
		myUserId = LobbyModule.getInstance().getMyUserInfo()["userId"]
		_room.myUserId = myUserId
		_status = "joining zone"  # RoomModule sends JOIN_ZONE once this screen has entered
		return
	myUserId = GC.LOGIN_USER_ID if GC.LOGIN_USER_ID > 0 else 1
	_room.myUserId = myUserId
	_status = "login id=%d server=%d" % [myUserId, GC.SERVER_ID]
	_login.loginWithID(myUserId)


func _exit_tree() -> void:
	for h in [_login, _system, _room]:
		if _standalone:
			Net.removeHandler(h)
		h.removeDelegate(self)


## RoomScene.update: wave clock -> fish paths -> bullets -> collisions
func _process(dt: float) -> void:
	fishManager.updateCurrentTime(dt)
	var i := fishManager.liveFish.size() - 1
	while i >= 0:
		var fish := fishManager.liveFish[i]
		if not fish.updateClock(fishManager.currentTime):
			_removeFish(fish)
		i -= 1

	_timeCurrToFire += dt
	_elapsed += dt
	if _autofire and not fishManager.liveFish.is_empty():
		_touching = true
		_target = fishManager.liveFish[0].getPos()
	if _screenshotAt > 0 and _elapsed >= _screenshotAt:
		_screenshotAt = 0
		_drawBodies = true
		_debugLayer.queue_redraw()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_screenshotPath)
		print("[RoomPoc] screenshot ", _screenshotPath)
	if _quitAfter > 0 and _elapsed >= _quitAfter:
		_quitAfter = 0
		print("[RoomPoc] RESULT ", _hud.text.replace("\n", " | "), " stats=", _stats)
		_room.sendIngameLeaveZone()
		get_tree().create_timer(1.0).timeout.connect(get_tree().quit)
	if _touching and _timeCurrToFire >= BASE_ATTACK_SPEED and users.has(myUserId):
		_timeCurrToFire = 0.0
		fire(_target)

	i = bullets.size() - 1
	while i >= 0:
		var b := bullets[i]
		if not b.moveBullet(dt, WIN):
			_removeBullet(b)
		i -= 1

	for fish in fishManager.liveFish.duplicate():
		checkCollision(fish)

	for fish in fishManager.liveFish:
		fish.updateView(fishManager.currentTime, toView)
	for b in bullets:
		b.updateView(toView)
	if _drawBodies:
		_debugLayer.queue_redraw()
	_updateHud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_touching = event.pressed
		_target = _toLogic(event.position)
	elif event is InputEventMouseMotion and _touching:
		_target = _toLogic(event.position)
	elif event is InputEventScreenTouch:
		_touching = event.pressed
		_target = _toLogic(event.position)
	elif event is InputEventScreenDrag:
		_target = _toLogic(event.position)
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_D:
			_drawBodies = not _drawBodies
			_debugLayer.queue_redraw()
		elif event.keycode == KEY_L:
			_room.sendIngameLeaveZone()
	if event.is_action_pressed("ui_cancel") and users.has(myUserId):
		get_viewport().set_input_as_handled()
		_room.sendIngameLeaveZone()


# ──────────────────────── Network delegates ────────────────────────

func onLoginResponse(_r: InPacket) -> void:
	_status = "logged in, game funcs"
	_system.sendGetTimeServer()  # requestAfterLogin: PoolFunction.SYSTEM_SEND_SERVER_TIME
	_system.sendGameFunctionsRequest()


func onLoginFailed(msg: String) -> void:
	_status = "LOGIN FAILED: " + msg


func onGameFunctionsResponse(_r) -> void:
	if _system.timeServer > 0:
		print("[RoomPoc] server time %d ms, server - local = %d ms" % [_system.getTimeServer(), _system.getTimeServer() - Time.get_unix_time_from_system() * 1000.0])
	if _room.zoneID >= 0:
		return
	_status = "join room"
	_room.sendIngameJoinRoom()


func onJoinRoom(cmd: RoomPackets.CmdReceiveIngameJoinRoom) -> void:
	_status = "join room result=%d zone=%d type=%d" % [cmd.result, cmd.zoneID, cmd.zoneType]
	print("[RoomPoc] ", _status)


func onZoneInfo(cmd: RoomPackets.CmdReceiveIngameZoneInfoNew) -> void:
	users.clear()
	for u in cmd.userList:
		users[u["userId"]] = u
	print("[RoomPoc] zone info guns=%s users=%s" % [cmd.gunList.map(func(g): return g["gunPower"]), cmd.userIds])
	_setMySeat()


func onJoinZone(cmd: RoomPackets.CmdReceiveIngameJoinZone) -> void:
	if cmd.result != RoomModule.RETURN_CODE_SUCCESS:
		_status = "join zone failed %d" % cmd.result
		return
	users[cmd.newUser["userId"]] = cmd.newUser
	print("[RoomPoc] join zone user=%d seat=%d" % [cmd.newUser["userId"], cmd.newUser["seat"]])
	_setMySeat()


## RoomScene.onUserChangeGun
func onUserChangeGun(cmd: RoomPackets.CmdReceiveIngameChangeGun) -> void:
	if users.has(cmd.userId):
		users[cmd.userId]["gunPower"] = cmd.gunPower
	print("[RoomPoc] change gun user=%d power=%d" % [cmd.userId, cmd.gunPower])


func onLeaveZone(cmd: RoomPackets.CmdReceiveIngameLeaveZone) -> void:
	if cmd.type == cmd.LEAVE_MSG_TO_ME:
		# myCurrInfo.gold/exp = what this session earned (GuiResultEndGame), not the balance
		_status = "left zone, earned gold=%d" % cmd.myCurrInfo["gold"]
		if not _standalone and users.has(myUserId):
			LobbyModule.getInstance().getMyUserInfo()["gold"] = users[myUserId]["gold"]
		users.clear()
		_room.zoneID = -1
		if not _standalone:
			ScreenMgr.goToLobby()
	else:
		users.erase(cmd.userId)


## RoomModule.cmdReceiveIngameGetHordes
func onHordes(cmd: RoomPackets.CmdReceiveIngameGetHordes) -> void:
	print("[RoomPoc] hordes err=%d newWave=%s waveDt=%.0f fish=%d t=%.1f" % [cmd.getError(), cmd.isNewWave, cmd.waveDt, cmd.fishList.size(), fishManager.currentTime])
	if cmd.getError() != 0:
		return
	if cmd.isNewWave:
		fishManager.removeAllTempFishNewWave()
		for f in fishManager.resetAllLiveFishToNewGame():
			f.queue_free()
		var waveDt := cmd.waveDt / 1000.0
		# freeze / extendedTime handling (RoomModule.getRemainFreeze) not in POC: log it
		if cmd.extendedTime > 0:
			print("[RoomPoc] TODO freeze extendedTime=%d beginFreeze=%f" % [cmd.extendedTime, cmd.beginFreeze])
		fishManager.startCountTime(waveDt)
	for fd in cmd.fishList:
		if fd["appearSecond"] <= fishManager.currentTime:
			addFishToWave(fd)
		else:
			fishManager.addFishDataToTemp(fd)
	_status = "playing"


## RoomScene.receiveOpenFire — other players' bullets
func onOpenFire(cmd: RoomPackets.CmdReceiveIngameOpenFire) -> void:
	_stats["openfire"] = _stats.get("openfire", 0) + 1
	if cmd.getError() != 0: print("[RoomPoc] OPEN_FIRE error ", cmd.getError())
	var user: Dictionary = users.get(cmd.userId, {})
	if user.is_empty():
		return
	user["gold"] = cmd.gold
	if cmd.userId == myUserId:
		return
	_genBullet(user, cmd.target, false)


## RoomScene.receiveFireMsg (core: fish death + gold)
func onResponseFire(res: Dictionary) -> void:
	var fish := fishManager.getFishByHordeId(res["hordeId"])
	var is_me: bool = res["userId"] == myUserId
	if is_me:
		_stats["hit"] += 1
		if users.has(myUserId) and res["gold"] > 0:
			users[myUserId]["gold"] = res["gold"]
	if fish == null:
		return
	if res["amountDead"] <= 0:
		if res["prize"] > 0 and res["hitRate"] > 0:
			fish.setScaleFactor(res["prize"], res["hitRate"])
		return
	if is_me:
		_stats["dead"] += 1
		_stats["rewardSum"] += res["reward"]
		_lastReward = "+%d (%s)" % [res["reward"], fish.meta.get("name", str(fish.type))]
	fish.mover.isDead = true
	_removeFish(fish)


# ──────────────────────── Gameplay ────────────────────────

## RoomModule.addFishToWave -> FishManager.addFishByType
func addFishToWave(fish_data: Dictionary) -> void:
	var fish := Fish.new()
	imageInGame.add_child(fish)
	fish.setup(fish_data, MAP_ELEMENT_SCALE, fishManager.currentTime)
	fish.z_index = 1
	fishManager.addToLiveFish(fish)


## RoomScene.fire (my gun) — target in Cocos space
func fire(target: Vector2) -> void:
	var me: Dictionary = users[myUserId]
	var b := _genBullet(me, target, true)
	_stats["fire"] += 1
	_room.cmdSendIngameOpenFire(me["gunPower"], b.id, target, -1)


## RoomScene.checkCollision (normal bullets only)
func checkCollision(fish: Fish) -> void:
	if not fish.isAlive():
		return
	for b in bullets.duplicate():
		if not b.isValid:
			continue
		if PhysBody.collision2Circle(fish.body, Vector2(b.posX, b.posY), b.radius):
			if b.catchable:
				b.catchable = false
				_stats["send"] = _stats.get("send", 0) + 1
				_room.cmdSendIngameFire(fish.hordeId, 1, b.id)
			_removeBullet(b)


# ──────────────────────── Private ────────────────────────

func _genBullet(user: Dictionary, target: Vector2, is_mine: bool) -> Bullet:
	var b := Bullet.new()
	imageInGame.add_child(b)
	b.z_index = 2
	var from: Vector2 = CHAIR_POS.get(user["seat"], CHAIR_POS[0])
	var head := from + (target - from).normalized() * GUN_LENGTH
	b.setup(_room.getGunClientID(user["gunPower"]), user["userId"], head, target, MAP_ELEMENT_SCALE)
	if is_mine:
		b.catchable = true
		b.id = _bulletIdCounter
		_bulletIdCounter += 1
	bullets.append(b)
	return b


func _removeBullet(b: Bullet) -> void:
	b.isValid = false
	bullets.erase(b)
	b.queue_free()


func _removeFish(fish: Fish) -> void:
	fishManager.removeFish(fish)
	fish.queue_free()


## RoomScene.setMySeat: top seats rotate imageInGame 180 (gc.rotationSeatTop)
func _setMySeat() -> void:
	if not users.has(myUserId):
		return
	var seat: int = users[myUserId]["seat"]
	myRotation = 180 if seat == 1 or seat == 2 else 0
	imageInGame.rotation_degrees = myRotation
	imageInGame.position = WIN if myRotation == 180 else Vector2.ZERO


func _buildView() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.18, 0.32)
	bg.size = WIN
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	imageInGame = Node2D.new()
	add_child(imageInGame)
	_debugLayer = Node2D.new()
	_debugLayer.z_index = 10
	_debugLayer.draw.connect(_drawDebug)
	imageInGame.add_child(_debugLayer)
	_hud = Label.new()
	_hud.position = Vector2(8, 8)
	_hud.add_theme_font_size_override("font_size", 18)
	add_child(_hud)


func _drawDebug() -> void:
	if not _drawBodies:
		return
	for fish in fishManager.liveFish:
		for c in fish.body.getCircleBodyPhysic():
			_debugLayer.draw_arc(toView(c["pos"]), c["radius"] * fish.body.scale, 0, TAU, 24, FISH_TYPE_COLOR, 1.5)
	for b in bullets:
		_debugLayer.draw_arc(toView(Vector2(b.posX, b.posY)), b.radius, 0, TAU, 16, Color.YELLOW, 1.5)


func _updateHud() -> void:
	var me: Dictionary = users.get(myUserId, {})
	_hud.text = "%s\nFPS %d  fish %d  bullets %d  t=%.1f\nme %d seat %s gold %s\nfire %d send %d hit %d dead %d reward %d %s" % [
		_status, Engine.get_frames_per_second(), fishManager.liveFish.size(), bullets.size(), fishManager.currentTime,
		myUserId, me.get("seat", "-"), me.get("gold", "-"),
		_stats["fire"], _stats.get("send", 0), _stats["hit"], _stats["dead"], _stats["rewardSum"], _lastReward]


## Cocos (y up) -> Godot (y down), inside imageInGame
func toView(p: Vector2) -> Vector2:
	return Vector2(p.x, WIN.y - p.y)


## screen -> Cocos space, then RoomUtil.convertPosForMyView
func _toLogic(screen: Vector2) -> Vector2:
	var p := get_global_transform_with_canvas().affine_inverse() * screen
	var c := Vector2(p.x, WIN.y - p.y)
	return Vector2(WIN.x - c.x, WIN.y - c.y) if myRotation == 180 else c
