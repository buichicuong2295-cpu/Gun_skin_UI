## RoomScene — ported CORE of src/game/room/ui/RoomScene.js (RoomLayer, layout Res.RmScreen). Replaces the GĐ0 room POC.
## Done: background, layout, 4 seats (GuiUserInRoom) with move in / out, my seat + board rotation for top seats,
## zone info / join / leave, gun change, touch fire (attack speed, canFire, recoil, gun turn), other players' bullets,
## fish waves (FishManager / orbit), collision -> FIRE, fish death + gold, leave confirm -> lobby.
## Logic runs in Cocos space (640 x 1136, y up) inside imageInGame; nodes are placed with toView.
## TODO(GĐ2): reward / exp / coin effects, skills, buffs, jackpot, item collect, chat, offers, feature icons, auto fire,
##            fish target lock, freeze, tutorial, bot freemode, end-game result popup, tall-screen board size.
class_name RoomScene
extends BaseNode

const WIN := RoomUtil.WIN_SIZE
const CHAIR := RoomUtil.CHAIR
const Z_ORDER_PLAYER := 101

static var instance: RoomScene = null

var imageBgr: Control
var imageInGame: Control
var imageFullBgr: Control
var btnQuit: BaseButton
var btnChat: BaseButton
var btnScreenshot: BaseButton
var firstBackground: RoomBackground
var player1: GuiUserInRoom
var player2: GuiUserInRoom
var player3: GuiUserInRoom
var player4: GuiUserInRoom
var listPlayers: Array = []
var myGun: GuiUserInRoom = null
var myRotation := 0
var attackSpeed := RoomUtil.BASE_ATTACK_SPEED

var fishManager := FishManager.new()
var bullets: Array[Bullet] = []
var users: Dictionary = {}  # userId -> UserInRoom dict (the seat's userInfo)
var myUserId := 0
var _fishLayer: Node2D
var _bulletLayer: Node2D
var _effectLayer: Node2D
var _skillEffectLayer: Node2D
var _trailLayer: Node2D
var _bulletIdCounter := 0
var _timeCurrToFire := 0.0
var _room: RoomModule
var _stats := {"fire": 0, "hit": 0, "dead": 0, "rewardSum": 0}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	name = "RoomLayer"
	instance = self
	OrbitConfig.loadDefault(WIN, WIN)
	Fish.loadConfig()
	initBackgrounds()
	syncAllChild(Res.RmScreen)
	updateChild()
	Utility.scaleBgrToFull(imageFullBgr)
	Utility.scaleBgrToFull(imageInGame)
	_fullBgrPos = imageFullBgr.position
	_initLayers()
	initPlayers()
	initBtnsAddPlayers()
	textTimePhoenixSkillInit()
	_addItemCollecter()
	Sound.playSoundEffect(SoundEffects.vao_game)  # _playEnterSound
	_room = RoomModule.getInstance()
	_room.addDelegate(self)
	fishManager.fish_due.connect(addFishToWave)
	myUserId = LobbyModule.getInstance().getMyUserInfo()["userId"]
	_room.myUserId = myUserId


func _exit_tree() -> void:
	_room.removeDelegate(self)
	if instance == self:
		instance = null


func initBackgrounds() -> void:
	firstBackground = RoomBackground.new(getDefaultBgrIndex())
	firstBackground.name = "firstBackground"
	add_child(firstBackground)
	move_child(firstBackground, 0)


func getDefaultBgrIndex() -> int:
	return 0


func updateChild() -> void:
	imageBgr = ui("imageBgr")
	imageInGame = ui("imageInGame")
	imageFullBgr = ui("imageFullBgr")
	btnQuit = ui("btnQuit")
	btnChat = ui("btnChat")
	btnScreenshot = ui("btnScreenshot")
	ui("imageStarLevelBg").visible = false
	Utility.reloadImageTexture(ui("imageStarLevelBg"), "room_star_level_bg.png")
	for b in [btnQuit, btnChat, btnScreenshot]:
		b.z_index = 1  # setLocalZOrder(zOrderPlayer + 1)


## fish + bullets live in imageInGame under the seats (zOrderBullet 50 < zOrderPlayer 101)
func _initLayers() -> void:
	_fishLayer = Node2D.new()
	_fishLayer.name = "fishLayer"
	imageInGame.add_child(_fishLayer)
	_trailLayer = Node2D.new()  # VIP trails under the bullets (zOrder 0 < zOrderBullet)
	_trailLayer.name = "trailLayer"
	imageInGame.add_child(_trailLayer)
	_bulletLayer = Node2D.new()
	_bulletLayer.name = "bulletLayer"
	imageInGame.add_child(_bulletLayer)
	# reward / exp labels: RoomUtil.getLocalZOrderByFishType(FISH_COC) - 1, above the fish, under the seats
	_effectLayer = Node2D.new()
	_effectLayer.name = "effectLayer"
	imageInGame.add_child(_effectLayer)


func textTimePhoenixSkillInit() -> void:
	for n in ["textTimePhoenixSkill", "imageBgPhoenixSkill", "imageBgPegasusSkill", "imageBgTimeOverlapMamTom"]:
		if hasUi(n):
			ui(n).visible = false


func initPlayers() -> void:
	player1 = GuiUserInRoom.new(CHAIR.BOTTOM_LEFT)
	player2 = GuiUserInRoom.new(CHAIR.TOP_LEFT)
	player3 = GuiUserInRoom.new(CHAIR.TOP_RIGHT)
	player4 = GuiUserInRoom.new(CHAIR.BOTTOM_RIGHT)
	listPlayers = [player1, player2, player3, player4]
	for i in listPlayers.size():
		var p: GuiUserInRoom = listPlayers[i]
		p.name = "player%d" % (i + 1)
		p.myParent = imageInGame
		imageInGame.add_child(p)
		p._setCocosPos(p.pointWait)
		p.setElementScale(getMapElementScale())
	# boss skill effects (zOderFoxEffect 103 / zOrderBgPhoenixSkill 105): above the seats
	_skillEffectLayer = Node2D.new()
	_skillEffectLayer.name = "skillEffectLayer"
	imageInGame.add_child(_skillEffectLayer)
	# the item bar: anchor (0.5, 1) at (imageBgr.width / 2, 95 % up), above the board (zOrderPlayer in imageBgr)
	guiSkillItemList = GuiSkillItemList.new()
	imageBgr.add_child(guiSkillItemList)
	imageBgr.move_child(guiSkillItemList, imageInGame.get_index() + 1)
	guiSkillItemList.position = Vector2(imageBgr.size.x * 0.5 - guiSkillItemList.size.x * 0.5, imageBgr.size.y * 0.05)
	guiSkillItemList.visible = false


func addSkillEffect(e: Node) -> void:
	_skillEffectLayer.add_child(e)


## Invite-to-board buttons: hidden until InviteFriendToBoardModule is ported (feature locked)
func initBtnsAddPlayers() -> void:
	for i in range(1, 5):
		ui("btnAddPlayer%d" % i).visible = false


func getMapElementScale() -> float:
	return 0.8


func getUserHudScale() -> float:
	return 0.9


func getRoomType() -> int:
	return RoomConstants.ROOM_TYPE.NORMAL


func getUserInRoomBySeat(seat: int) -> GuiUserInRoom:
	match seat:
		CHAIR.BOTTOM_LEFT: return player1
		CHAIR.TOP_LEFT: return player2
		CHAIR.TOP_RIGHT: return player3
		CHAIR.BOTTOM_RIGHT: return player4
	return null


func getUserById(userId: int) -> GuiUserInRoom:
	for p in listPlayers:
		if p.userInfo and p.userInfo["userId"] == userId:
			return p
	return null


func updateZoneInfo(playerList: Array) -> void:
	for u in playerList:
		if u["userId"] == myUserId:
			setMyRotation(u)
			break
	for u in playerList:
		if u["userId"] == myUserId:
			setMySeat(u)
		else:
			updateUserInRoom(u)


func updateUserInRoom(info: Dictionary) -> void:
	if getUserById(info["userId"]) != null:
		return
	var user := getUserInRoomBySeat(info["seat"])
	if user != null and (myGun == null or user._chair != myGun._chair):
		user.updateUserInRoom(info)
		user.setGunMine(false)


## gc.rotationSeatTop: the top seats see the board turned 180 degrees
func setMyRotation(info: Dictionary) -> void:
	myRotation = 180 if info["seat"] == CHAIR.TOP_LEFT or info["seat"] == CHAIR.TOP_RIGHT else 0


func setMySeat(info: Dictionary) -> void:
	setMyRotation(info)
	imageInGame.pivot_offset = imageInGame.size * 0.5
	imageInGame.rotation_degrees = myRotation
	for p in listPlayers:
		p.updateMyRotation(myRotation)
		p.setElementScale(getMapElementScale())
	var user := getUserInRoomBySeat(info["seat"])
	if user != null:
		myGun = user
		user.updateUserInRoom(info)
		user.setAvatar(str(LobbyModule.getInstance().getMyUserInfo().get("avatar", "")))
		user.setGunMine(true)
		user.setElementScale(getUserHudScale())
		resetPegasusBuffGold()


func changeGun(gunId: int) -> void:
	if myGun == null:
		return
	myGun.changeGun(gunId)
	myGun.updateGunItemListAfterChangeGun()


func initGunItemList(gunItemList: Array, modeList: Array) -> void:
	if myGun:
		myGun.initGunItemList(gunItemList, modeList)


## the gun list is open: hide the quit / chat / camera buttons
func UpdateChangGun(isOpen: bool) -> void:
	for b in [btnQuit, btnChat, btnScreenshot]:
		b.visible = not isOpen


## toastNotifyMess(mess, pos, delaytime): a white label (blue outline) that floats up 30 px and goes away
func toastNotifyMess(mess: String, pos = null, delaytime: float = 0.65) -> void:
	var label := Utility.createText(mess, 30)
	Utility.setTextColor(label, Color8(255, 255, 255))
	Utility.setOutline(label, Color8(4, 43, 117), 3)
	label.name = "label"
	label.z_index = 2
	add_child(label)
	var p: Vector2 = pos if pos != null else Vector2(size.x * 0.5, size.y * 0.55)
	Utility.setCenter(label, p, size.y)
	TextUtils.fitTextWidth(label, size.x - 20)  # smallerTextWidth
	var t := label.create_tween()
	t.tween_property(label, "position", label.position + Vector2(0, -30), delaytime)  # cc.MoveBy(0, 30), y up
	t.tween_callback(label.queue_free)


# ──────────────────────── Boss skills ────────────────────────

func activePhoenixSkill(userId: int, remainTime: float, freeTimeAdd: float) -> void:
	var user := getUserById(userId)
	if user:
		user.toActiveEffPhoenix(remainTime, freeTimeAdd)


func activeBossSkill(skillID: int, userId: int, time: float) -> void:
	var user := getUserById(userId)
	if user:
		user.activeSkill(skillID, time)


## TODO(GĐ2): lion leaves the board, buff items unlock
func deactiveBossSkill(skillID: int, userId: int, _param: int = -1) -> void:
	var user := getUserById(userId)
	if user:
		user.deactiveSkill(skillID)


func setElectricSkillInfo(userId: int, info: SkillInfo) -> void:
	var user := getUserById(userId)
	if user:
		user.setElectricSkillInfo(info)


func setPegasusSkillInfo(userId: int, info: SkillInfo) -> void:
	var user := getUserById(userId)
	if user:
		user.setPegasusSkillInfo(info)


## attackSpeed = BASE / (1 + bonus); the pegasus skill adds its bonus (item bonuses come with ItemsManager)
func updateAttackSpeed() -> void:
	var bonus := 0.0
	var pegasus := SkillInfo.getPegasusInfo(myUserId)
	if pegasus:
		bonus += pegasus.bonusAttackSpeed / 100.0
	attackSpeed = (1.0 / (1.0 + bonus)) * RoomUtil.BASE_ATTACK_SPEED


## ElectricEel.getEffectedFishes: the hit fish + every live fish within radius x board width
## TODO(GĐ2): jackpot, electric lines / electrocuted fish effects
func getEffectedFishes(hordeId: int, pos: Vector2, info: SkillInfo) -> Array:
	if info == null:
		return []
	var ids := [hordeId]
	var radius := info.radius * WIN.x
	for f in fishManager.liveFish:
		if f.hordeId != hordeId and PhysBody.collision2Circle(f.body, pos, radius):
			ids.append(f.hordeId)
	return ids


# ──────────────────────── Buff gold board (phoenix / fox / piranha / eel) ────────────────────────

var totalBuffGold := 0.0
var currBuffGold := 0.0
var _buffGoldTween: Tween = null


func setPannelBuffGoldVisible(v: bool) -> void:
	ui("imageBgPhoenixSkill").visible = v


## resetPannelBuffGold: the board goes next to my seat, a third / half of its size away from pointReact
func resetPannelBuffGold() -> void:
	var board: Control = ui("imageBgPhoenixSkill")
	if myGun == null:
		return
	var react := myGun.pointReact
	var dx := board.size.x / 3
	var dy := board.size.y / 2
	var x := react.x + dx if react.x < WIN.x / 2 else react.x - dx
	var y := react.y + dy if react.y < WIN.y / 2 else react.y - dy
	UIUtils.setCocosPosition(board, RoomUtil.convertPosForMyView(Vector2(x, y), myRotation))
	board.modulate.a = 1
	board.scale = Vector2.ONE
	board.visible = false
	ui("imageBgPhoenixSkill2").visible = false
	updateTextGoldAccu()


## addBuffGold(reward): + counts up in 15 steps, - takes from the board first, then from the seat
func addBuffGold(reward: float) -> void:
	if myGun == null:
		return
	if myGun.hasSkill(RoomConstants.BuffId.PEGASUS):
		updateGoldPegasus(reward)
		return
	if reward <= 0:
		totalBuffGold += reward
		if totalBuffGold < 0:
			myGun.updateGold(totalBuffGold)
			totalBuffGold = 0
		currBuffGold = totalBuffGold
		updateTextGoldAccu()
		myGun.totalBuffGold = totalBuffGold
		myGun.goldBk += reward
		return
	if myGun.inEffectGold:
		return
	var repeatTimes := 15
	var step := floorf(reward / repeatTimes)
	currBuffGold = totalBuffGold
	totalBuffGold = maxf(totalBuffGold + reward, 0)
	myGun.totalBuffGold = totalBuffGold
	if _buffGoldTween and _buffGoldTween.is_valid():
		_buffGoldTween.kill()
	updateTextGoldAccu()
	_buffGoldTween = create_tween()
	for i in repeatTimes:
		_buffGoldTween.tween_callback(func():
			currBuffGold = minf(currBuffGold + step, totalBuffGold)
			updateTextGoldAccu())
		_buffGoldTween.tween_interval(0.03)
	_buffGoldTween.tween_callback(func():
		currBuffGold = totalBuffGold
		updateTextGoldAccu())


func resetBuffGold() -> void:
	totalBuffGold = 0
	currBuffGold = 0
	if myGun:
		myGun.totalBuffGold = 0
	updateTextGoldAccu()


## TEXT_CONSTANT.RICH_TEXT.TXT_AMOUNT_ICON_01
func updateTextGoldAccu() -> void:
	var t = ui("textGoldAccu")
	if t is CustomRichText:
		(t as CustomRichText).setString("<stroke = 1;#1A1A1A>@num@</stroke>  <scale = @scale@><image = @path@></image></scale>" \
			.replace("@num@", RoomUtil.numberToStr(currBuffGold)).replace("@scale@", "0.72").replace("@path@", "common_small_gold.png"))


## playEffectTakeBuffGold: the board goes to the middle, pulses, then flies into my gold label; the gold is mine
func playEffectTakeBuffGold(callback: Callable = Callable()) -> void:
	var board: Control = ui("imageBgPhoenixSkill")
	if myGun == null or not board.visible:
		if callback.is_valid():
			callback.call()
		return
	ui("textTimePhoenixSkill").visible = false
	var glow: Control = ui("imageBgPhoenixSkill2")
	var center := get_viewport_rect().size * 0.5
	var t := board.create_tween()
	t.tween_property(board, "scale", Vector2(0.95, 0.95), 0.5)
	t.parallel().tween_property(board, "global_position", center - board.pivot_offset, 0.5)
	t.tween_callback(func():  # updateBgPhoenixSkill(true)
		glow.visible = true
		glow.modulate.a = 0
		glow.create_tween().tween_property(glow, "modulate:a", 1.0, 0.5))
	t.tween_property(board, "scale", Vector2(1.3, 1.3), 0.35)
	t.tween_interval(1.0)
	t.tween_callback(func(): glow.create_tween().tween_property(glow, "modulate:a", 0.0, 0.5))
	t.tween_property(board, "scale", Vector2.ONE, 0.35)
	t.tween_property(board, "scale", Vector2(0.1, 0.1), 0.35)
	t.parallel().tween_property(board, "global_position", myGun.getPointGoldLb() - board.pivot_offset, 0.35)
	t.tween_callback(func():
		if myGun:
			myGun.updateGold(totalBuffGold)
			setPannelBuffGoldVisible(false)
			resetBuffGold()
		if callback.is_valid():
			callback.call())


# ──────────────────────── Pegasus gold board ────────────────────────

var _pegasusAccuFrom := 0.0
var _pegasusAccuTo := 0.0
var _pegasusAccuTween: Tween = null


## resetPegasusBuffGold: the board goes next to my seat (80 / 160 px from pointReact), hidden, counter at 0
func resetPegasusBuffGold() -> void:
	var board: Control = ui("imageBgPegasusSkill")
	if myGun == null:
		return
	var react := myGun.pointReact
	var x := react.x + 80 if react.x < WIN.x / 2 else react.x - 80
	var y := react.y + 160 if react.y < WIN.y / 2 else react.y - 160
	_killBoardTween(board)
	UIUtils.setCocosPosition(board, RoomUtil.convertPosForMyView(Vector2(x, y), myRotation))
	board.modulate.a = 1
	board.scale = Vector2.ONE
	board.visible = false
	_pegasusAccuFrom = 0
	_pegasusAccuTo = 0
	myGun.resetPegasusBuffGold()
	updateTextGoldPegasusAccu()


func setPannelPegasusBuffGold(v: bool) -> void:
	ui("imageBgPegasusSkill").visible = v


func updateGoldPegasus(gold: float) -> void:
	if is_instance_valid(myGun):
		myGun.updateGoldPegasus(gold)
		updateTextGoldPegasusAccu()


static func _amountIcon(num: String) -> String:
	return "<stroke = 1;#1A1A1A>@num@</stroke>  <scale = @scale@><image = @path@></image></scale>" \
		.replace("@num@", num).replace("@scale@", "0.72").replace("@path@", "common_small_gold.png")


## ActionUtils.runActionsPlus(label, from, pegasusGold, 17, 20): counts up in 20 steps of 1/45 s
func updateTextGoldPegasusAccu() -> void:
	if not is_instance_valid(myGun):
		return
	var label = ui("textGoldPegasusAccu")
	if not (label is CustomRichText):
		return
	var to := myGun.getPegasusGold()
	var from := _pegasusAccuFrom
	if to - from <= 0:
		return
	if _pegasusAccuTo != 0 and _pegasusAccuTween and _pegasusAccuTween.is_valid():
		_pegasusAccuTween.kill()
	if from == 0:
		from = _minValue(to)
	_pegasusAccuFrom = from
	_pegasusAccuTo = to
	label.setString(_amountIcon(MeowUtils.formatNumber(from, 17, true)))
	var step := (to - from) / 20.0
	_pegasusAccuTween = create_tween()
	for i in 20:
		_pegasusAccuTween.tween_interval(1 / 45.0)
		_pegasusAccuTween.tween_callback(func():
			_pegasusAccuFrom = ceilf(minf(_pegasusAccuFrom + step, _pegasusAccuTo))
			label.setString(_amountIcon(MeowUtils.formatNumber(_pegasusAccuFrom, 17, true))))
	_pegasusAccuTween.tween_callback(func(): label.setString(_amountIcon(RoomUtil.numberToStr(to))))


## ActionUtils.getMinValue: 10^(digits - 1)
static func _minValue(v: float) -> float:
	if v <= 0:
		return v
	return pow(10, str(int(floorf(v))).length() - 1)


## the pegasus skill ended: the board goes to the middle and fades
func playEffectTakePegasusGold() -> void:
	var board: Control = ui("imageBgPegasusSkill")
	if not board.visible:
		return
	_killBoardTween(board)
	var t := board.create_tween()
	t.tween_property(board, "global_position", get_viewport_rect().size * 0.5 - board.pivot_offset, 0.25)
	t.tween_property(board, "modulate:a", 0.0, 0.15)
	board.set_meta(&"tween", t)
	ui("textPegasusRemainTime").visible = false
	if myGun:
		myGun.resetPegasusBuffGold()
	_pegasusAccuFrom = 0
	_pegasusAccuTo = 0


func _killBoardTween(board: Node) -> void:
	var t = board.get_meta(&"tween") if board.has_meta(&"tween") else null
	if t is Tween and (t as Tween).is_valid():
		(t as Tween).kill()


# ──────────────────────── Buff countdown / phoenix shake ────────────────────────

var _countdownTweens := {}  # label name -> Tween


## countdownBuff(isPegasus): the "00:0s" label pulses red every second while a buff has <= 7 s left
func countdownBuff(isPegasus: bool = false) -> void:
	var key := "textPegasusRemainTime" if isPegasus else "textTimePhoenixSkill"
	if not hasUi(key):
		return
	var label: CanvasItem = ui(key)
	if label.visible:
		return
	_stopCountdown(key)
	label.scale = Vector2.ONE
	label.visible = true
	var t := label.create_tween().set_loops()
	t.tween_callback(func():
		if myGun:
			var remain := myGun.getRemainBuffTimePegasus() if isPegasus else myGun.getRemainBuffTime()
			var seconds := int(remain)
			var text := ("00:0" if seconds < 10 else "00:") + str(seconds)
			if label is CustomRichText:
				(label as CustomRichText).setString(text)
			elif label is Label:
				(label as Label).text = text)
	# TintBy(0.3, 0, -255, 0) + ScaleTo 1.5, then back, delay 0.4
	t.tween_property(label, "self_modulate:g", 0.0, 0.3)
	t.parallel().tween_property(label, "scale", Vector2.ONE * 1.5, 0.3)
	t.tween_property(label, "self_modulate:g", 1.0, 0.3)
	t.parallel().tween_property(label, "scale", Vector2.ONE, 0.3)
	t.tween_interval(0.4)
	_countdownTweens[key] = t


func hideCountDownBuff(isPegasus: bool = false) -> void:
	var key := "textPegasusRemainTime" if isPegasus else "textTimePhoenixSkill"
	if not hasUi(key):
		return
	var label: CanvasItem = ui(key)
	if not label.visible and not _countdownTweens.has(key):
		return
	_stopCountdown(key)
	label.scale = Vector2.ONE
	label.self_modulate = Color.WHITE
	label.visible = false


func _stopCountdown(key: String) -> void:
	var t = _countdownTweens.get(key)
	if t is Tween and (t as Tween).is_valid():
		(t as Tween).kill()
	_countdownTweens.erase(key)


var _shakeTimer: Timer = null
var _shakingTimePhoenix := 0.0
var _fullBgrPos := Vector2.ZERO


## shakedByPhoenix: for 1 s the full background jumps to a random +-20 px offset every 0.1 s (moveTo 0.05 s)
func shakedByPhoenix() -> void:
	if _shakeTimer == null:
		_shakeTimer = Timer.new()
		_shakeTimer.name = "shakeTimer"
		_shakeTimer.wait_time = 0.1
		add_child(_shakeTimer)
		_shakeTimer.timeout.connect(_updateShakedByPhoenix)
	_shakingTimePhoenix = 0
	_shakeTimer.start()


func _updateShakedByPhoenix() -> void:
	_shakingTimePhoenix += _shakeTimer.wait_time
	_killBoardTween(imageFullBgr)
	if _shakingTimePhoenix >= 1.0:
		_shakeTimer.stop()
		imageFullBgr.position = _fullBgrPos
		return
	var off := Vector2(randi_range(-20, 20), -randi_range(-20, 20))
	var t := imageFullBgr.create_tween()
	t.tween_property(imageFullBgr, "position", _fullBgrPos + off, 0.05)
	imageFullBgr.set_meta(&"tween", t)


# ──────────────────────── Items (skill bar, freeze) ────────────────────────

var guiSkillItemList: GuiSkillItemList = null
var _isAutoUseTracker := false


## resetNewGame part for items: the bar is rebuilt from the inventory, freeze cleared
func resetItemsNewGame() -> void:
	isFreeze = false
	timeFreeze = 0
	totalTimeFreeze = 0
	initItemSkillListInRoom()
	guiSkillItemList.visible = true  # checkHideDistraction (no tutorial yet)


## FREEMODE items of the inventory -> the item bar
## TODO(GĐ3): auto shoot (ItemAutoShootData)
func initItemSkillListInRoom() -> void:
	guiSkillItemList.initItemSkillListInRoom(ItemsManager.getInstance().getItemsInventoryByCategory(ItemConstants.CATEGORY.FREEMODE, true))


func updateItemSkillAfterUsed(itemId: int) -> void:
	guiSkillItemList.updateItemSkillAfterUsed(itemId)


func updateItemsIngame() -> void:
	guiSkillItemList.updateItems()


## activeItem(userId, itemId): the item runs on the seat (my bar starts its ring and greys the conflicting ones)
func activeItem(userId: int, itemID: int) -> void:
	var isMe := userId == myUserId
	if isMe:
		guiSkillItemList.startUsingItem(itemID)
	var user := getUserById(userId)
	if user == null:
		return
	user.ItemActive = itemID
	if isMe:
		guiSkillItemList.disableListItem(ItemFreemode.getListItemNotUseSimutaneously(itemID))
	ItemFreemode.showEffectWhenUsing(itemID, userId, self)


## deactiveItem: the item ended (only mine run whenFinishUsing, freeze for everyone; buff gold ends via BUFF_GOLD)
func deactiveItem(userId: int, itemID: int) -> void:
	var user := getUserById(userId)
	if user == null:
		return
	user.ItemActive = -1
	if not ItemsManager.getInstance().checkFreemodeBuffGoldItem(itemID):
		if userId == myUserId or itemID == ItemConstants.ITEM_ID.FREEZE:
			ItemFreemode.whenFinishUsing(itemID, userId, self)


## buff items are locked while a boss skill or a gold buff runs
## TODO(GĐ2): GuiBuffItemList.setAllItemEnabled
func checkToUnlockBuffItems() -> void:
	if myGun == null:
		return
	setBuffItemEnabled(not (myGun.haveBuff() or myGun.haveBuffGold))


func setBuffItemEnabled(enabled: bool) -> void:
	guiSkillItemList.setEnableAllSkillBuff(enabled)


func setIsAutoUseTracker(b: bool) -> void:
	_isAutoUseTracker = b


## updateGold(userId, gold): the server total, mine only when no skill keeps a buff board
func updateGold(userId: int, gold: float) -> void:
	var user := getUserById(userId)
	if user and (userId != myUserId or not user.haveBuff()):
		user.setGoldTotal(gold)


var isFreeze := false
var timeFreeze := 0.0
var beginFreeze := 0
var dtimeFreeze := 0.0
var totalTimeFreeze := 0.0
var backgroundFreeze: TextureRect = null


## freeze(time): fish stop for `time` s under an icy layer (fades to 90)
## TODO(GĐ2): JackpotInfo.freeze
func freeze(time: float) -> void:
	JackpotInfo.getInstance().freeze(time)
	guiSkillItemList.EnableItem(ItemConstants.ITEM_ID.FREEZE, false)
	isFreeze = true
	beginFreeze = Time.get_ticks_msec()
	timeFreeze += time
	totalTimeFreeze += time
	if backgroundFreeze == null:
		backgroundFreeze = TextureRect.new()
		backgroundFreeze.name = "backgroundFreeze"
		backgroundFreeze.texture = load(Res.background_freeze)
		backgroundFreeze.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ts := backgroundFreeze.texture.get_size()
		var sc := maxf(imageBgr.size.x / ts.x, imageBgr.size.y / ts.y)
		backgroundFreeze.size = ts
		backgroundFreeze.pivot_offset = ts * 0.5
		backgroundFreeze.scale = Vector2.ONE * sc
		backgroundFreeze.position = imageBgr.size * 0.5 - ts * 0.5
		imageBgr.add_child(backgroundFreeze)
		imageBgr.move_child(backgroundFreeze, imageInGame.get_index() + 1)  # zOrderPlayer - 1
	_killBoardTween(backgroundFreeze)
	backgroundFreeze.visible = true
	backgroundFreeze.modulate.a = 0
	var t := backgroundFreeze.create_tween()
	t.tween_property(backgroundFreeze, "modulate:a", 90 / 255.0, 0.5)
	backgroundFreeze.set_meta(&"tween", t)
	guiSkillItemList.blockItem(ItemConstants.ITEM_ID.SUMMON_BOSS, false)


## the frozen time already over when the freeze ends early (added back to the fish clock)
func setDTimeFreeze() -> void:
	dtimeFreeze = 0
	var time := timeFreeze - (Time.get_ticks_msec() - beginFreeze) / 1000.0
	if time <= 0:
		dtimeFreeze = -time


func unFreeze() -> void:
	removeEmoFreeze()
	isFreeze = false
	timeFreeze = 0
	_fadeOutFreeze(0.5)


func _fadeOutFreeze(d: float) -> void:
	if backgroundFreeze and backgroundFreeze.visible:
		_killBoardTween(backgroundFreeze)
		var t := backgroundFreeze.create_tween()
		t.tween_property(backgroundFreeze, "modulate:a", 0.0, d)
		t.tween_callback(func(): backgroundFreeze.visible = false)
		backgroundFreeze.set_meta(&"tween", t)


## defrost(userId): the freeze ends now; a fire wall bursts from the user's corner and the defrost emoticon pops
func defrost(userId: int) -> void:
	removeEmoFreeze()
	isFreeze = false
	var time := timeFreeze - (Time.get_ticks_msec() - beginFreeze) / 1000.0
	if time > 0:
		totalTimeFreeze -= time
		JackpotInfo.getInstance().freeze(-time)
	timeFreeze = 0
	if backgroundFreeze and backgroundFreeze.visible:
		_fadeOutFreeze(2.0)
		var normalizePos := Vector2.ZERO
		var rot := 0.0
		var user := getUserById(userId)
		if user:
			var turned := myRotation != 0
			match user._chair:
				CHAIR.BOTTOM_LEFT:
					normalizePos = Vector2(1, 1) if turned else Vector2(0, 0)
					rot = 180.0 if turned else 0.0
				CHAIR.TOP_RIGHT:
					normalizePos = Vector2(0, 0) if turned else Vector2(1, 1)
					rot = 0.0 if turned else 180.0
				CHAIR.TOP_LEFT:
					normalizePos = Vector2(1, 0) if turned else Vector2(0, 1)
					rot = -90.0 if turned else 90.0
				CHAIR.BOTTOM_RIGHT:
					normalizePos = Vector2(0, 1) if turned else Vector2(1, 0)
					rot = 90.0 if turned else -90.0
		var p := CCParticleSystem.create(Res.particle_fire_wall)
		p.name = "particle_open"
		p.setAutoRemoveOnFinish(true)
		p.duration = 2
		p.rotation_degrees = rot
		imageBgr.add_child(p)
		p.position = Vector2(normalizePos.x * imageBgr.size.x, (1 - normalizePos.y) * imageBgr.size.y)
		addEmoDefrost(userId)


## a Cocos screen point (convertPosForMyView already applied, as the JS does for imageBgr) -> imageBgr local
func _bgrPos(p: Vector2) -> Vector2:
	return Vector2(p.x, imageBgr.size.y - p.y)


func _emoSprite(frame: String) -> TextureRect:
	var emo := TextureRect.new()
	emo.texture = ResMgr.getFrame(frame)
	if emo.texture == null:
		return null
	emo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emo.size = emo.texture.get_size()
	emo.pivot_offset = emo.size * 0.5
	return emo


## addEmoFreeze(userId): the frozen emoticon bobs near the user's seat
func addEmoFreeze(userId: int) -> void:
	var user := getUserById(userId)
	var emo := _emoSprite("emo_Frozen.png")
	if user == null or emo == null:
		return
	emo.scale = Vector2.ONE * (150 / emo.size.x)
	var ux := user._getCocosPos().x
	var turned := myRotation != 0
	var p := Vector2.ZERO
	var deltaY := 150.0
	var offsetY := -10.0
	match user._chair:
		CHAIR.BOTTOM_LEFT:
			p = Vector2(ux + 100, 100)
			deltaY = -120.0 if turned else 120.0
		CHAIR.TOP_LEFT:
			p = Vector2(ux + 100, WIN.y - 80)
			deltaY = 120.0 if turned else -120.0
			offsetY = 10
		CHAIR.TOP_RIGHT:
			p = Vector2(ux - 40, WIN.y - 80)
			deltaY = 120.0 if turned else -120.0
			offsetY = 10
		CHAIR.BOTTOM_RIGHT:
			p = Vector2(ux - 40, 100)
			deltaY = -120.0 if turned else 120.0
	p = RoomUtil.convertPosForMyView(p, myRotation)
	emo.name = "emo_freeze_%d" % user._chair
	imageBgr.add_child(emo)
	emo.position = _bgrPos(p) - emo.pivot_offset
	var up := _bgrPos(p + Vector2(0, deltaY + offsetY)) - emo.pivot_offset
	var down := _bgrPos(p + Vector2(0, deltaY - offsetY)) - emo.pivot_offset
	var t := emo.create_tween().set_loops()
	t.tween_property(emo, "position", up, 0.5)
	t.tween_property(emo, "position", down, 0.5)


## removeEmoFreeze: the first frozen emoticon found goes
func removeEmoFreeze() -> void:
	for i in 4:
		var e := imageBgr.get_node_or_null("emo_freeze_%d" % i)
		if e:
			e.name = "_removed"
			e.queue_free()
			return


## addEmoDefrost(userId): the defrost emoticon (mirrored per side) bobs 3 times then shrinks away
func addEmoDefrost(userId: int) -> void:
	var user := getUserById(userId)
	var emo := _emoSprite("emo_Defrost.png")
	if user == null or emo == null:
		return
	var sc := 250 / emo.size.x
	var scaleX := sc
	var ux := user._getCocosPos().x
	var turned := myRotation != 0
	var p := Vector2.ZERO
	var deltaY := 120.0
	var offsetY := -10.0
	match user._chair:
		CHAIR.BOTTOM_LEFT:
			p = Vector2(ux + 120, 100)
			if turned:
				deltaY = -120
				scaleX = -scaleX
		CHAIR.TOP_LEFT:
			p = Vector2(ux + 120, WIN.y - 80)
			deltaY = -120
			if turned:
				deltaY = 120
				scaleX = -scaleX
			offsetY = -offsetY
		CHAIR.TOP_RIGHT:
			p = Vector2(ux - 60, WIN.y - 80)
			deltaY = -120
			scaleX = -scaleX
			if turned:
				deltaY = 120
				scaleX = -scaleX
			offsetY = -offsetY
		CHAIR.BOTTOM_RIGHT:
			p = Vector2(ux - 60, 100)
			scaleX = -scaleX
			if turned:
				deltaY = -120
				scaleX = -scaleX
	p = RoomUtil.convertPosForMyView(p, myRotation)
	emo.name = "emo_defrost_%d" % user._chair
	imageBgr.add_child(emo)
	emo.scale = Vector2(scaleX, sc)
	emo.position = _bgrPos(p) - emo.pivot_offset
	var up := _bgrPos(p + Vector2(0, deltaY + offsetY)) - emo.pivot_offset
	var down := _bgrPos(p + Vector2(0, deltaY - offsetY)) - emo.pivot_offset
	var t := emo.create_tween()
	for i in 3:
		t.tween_property(emo, "position", up, 0.5)
		t.tween_property(emo, "position", down, 0.5)
	t.tween_property(emo, "scale", Vector2.ZERO, 0.2)
	t.tween_callback(emo.queue_free)


# ──────────────────────── Bombs ────────────────────────

## OpenEffectBomb(userId, itemId): the bomb(s) fly; bomb x5 = five bombs at random points (0 .. 1.5 s)
func OpenEffectBomb(userId: int, itemID: int) -> void:
	var user := getUserById(userId)
	if user == null or myGun == null:
		return
	var e := EffectBomb.new(self, userId == myUserId, itemID)
	e.show_()
	if itemID == ItemConstants.ITEM_ID.BOMB_5:
		user.isPlayBombX5 = true
		for d in [0.0, 0.3, 0.9, 1.2, 1.5]:
			e.playFireEffectX5(user, Vector2(randf_range(50, WIN.x), randf_range(250, WIN.y)), d)
	else:
		e.playFireEffect(user)


## receiveBombExplodeMsg: the board shakes, the bomb board shows the total, the dead fish fly to the cannon one by one
## TODO(GĐ2): anti-bomb fish shields (_shieldUpAntiBombFishes)
func receiveBombExplodeMsg(userId: int, deadFishList: Array, _exp: int) -> void:
	var user := getUserById(userId)
	if user == null or myGun == null:
		return
	if userId == myUserId:
		ItemFreemode.whenFinishUsing(ItemConstants.ITEM_ID.BOMB_5 if user.isPlayBombX5 else ItemConstants.ITEM_ID.BOMB, userId, self)
	_horizontalShake(imageBgr, 2, 0.1, 0.1, 7)
	var rewardTotal := 0.0
	for d in deadFishList:
		rewardTotal += d["reward"]
		var f := fishManager.getFishByHordeId(d["hordeId"])
		if f:
			f.set_meta(&"isDeadInBomb", true)
	if user.isPlayBombX5:
		get_tree().create_timer(1.3).timeout.connect(func():
			if is_instance_valid(user):
				ShareBoardUtils.showBombBoard(user, ItemConstants.ITEM_ID.BOMB_5, rewardTotal)
				user.isPlayBombX5 = false)
	else:
		ShareBoardUtils.showBombBoard(user, ItemConstants.ITEM_ID.BOMB, rewardTotal)
	get_tree().create_timer(0.5).timeout.connect(func():
		if myGun == null or not is_instance_valid(user):
			return
		var dt := 2.2 / maxi(deadFishList.size(), 1)
		for i in deadFishList.size():
			var f := fishManager.getFishByHordeId(deadFishList[i]["hordeId"])
			if f:
				doCatchFishByBomb(f, user, deadFishList[i]["reward"], dt * (i + 1))
		if userId == myUserId:
			guiSkillItemList.blockAllSkillBomb(true))


## doCatchFishByBomb(fish, user, reward, delay): later, the fish flies to the cannon and the gold goes up
func doCatchFishByBomb(fish: Fish, user: GuiUserInRoom, reward: float, delay: float) -> void:
	get_tree().create_timer(delay).timeout.connect(func():
		if not is_instance_valid(fish) or not is_instance_valid(user):
			return
		fishManager.removeFish(fish)
		fish.z_index = 3
		fish.performEffectCatch(user.pointFrom, reward, toView, fish.queue_free)
		user.updateGold(reward))


## onReceiveBombExploreBlocked: anti-bomb shields stopped it (the protect animation from the user's corner)
## TODO(GĐ2): EffectAntiBombLayer (ccs_effect_anti_bomb timeline + plane smoke)
func onReceiveBombExploreBlocked(userId: int) -> void:
	var user := getUserById(userId)
	if user == null:
		return
	if userId == myUserId:
		ItemFreemode.whenFinishUsing(ItemConstants.ITEM_ID.BOMB_5 if user.isPlayBombX5 else ItemConstants.ITEM_ID.BOMB, userId, self)
		guiSkillItemList.blockAllSkillBomb(true)
	user.isPlayBombX5 = false


## shakedByBoomX1: the full background pulses (scale +2 % / -1 % / back) unless it is already moving
func shakedByBoomX1() -> void:
	if imageFullBgr.has_meta(&"boomX1"):
		return
	imageFullBgr.set_meta(&"boomX1", true)
	imageFullBgr.pivot_offset = imageFullBgr.size * 0.5
	var base := imageFullBgr.scale
	var t := imageFullBgr.create_tween()
	t.tween_property(imageFullBgr, "scale", base * 1.02, 2 / 60.0)
	t.tween_property(imageFullBgr, "scale", base * 0.99, 3 / 60.0)
	t.tween_property(imageFullBgr, "scale", base, 2 / 60.0)
	t.tween_callback(func(): imageFullBgr.remove_meta(&"boomX1"))


var _shakeBoomTimer: Timer = null
var _shakingTimeBombX1 := 0.0


## shakedByBoomX5: like the phoenix shake, +-10 px for 1 s
func shakedByBoomX5() -> void:
	if _shakeBoomTimer == null:
		_shakeBoomTimer = Timer.new()
		_shakeBoomTimer.name = "shakeBoomTimer"
		_shakeBoomTimer.wait_time = 0.1
		add_child(_shakeBoomTimer)
		_shakeBoomTimer.timeout.connect(func():
			_shakingTimeBombX1 += 0.1
			_killBoardTween(imageFullBgr)
			if _shakingTimeBombX1 >= 1.0:
				_shakeBoomTimer.stop()
				imageFullBgr.position = _fullBgrPos
				return
			var t := imageFullBgr.create_tween()
			t.tween_property(imageFullBgr, "position", _fullBgrPos + Vector2(randi_range(-10, 10), -randi_range(-10, 10)), 0.05)
			imageFullBgr.set_meta(&"tween", t))
	_shakingTimeBombX1 = 0
	_shakeBoomTimer.start()


## ActionUtils.createHorizontalShake(ntimes, delay, duration, dx): right, left, left, right, wait
func _horizontalShake(n: Control, times: int, delay: float, duration: float, dx: float) -> void:
	if n.has_meta(&"hshake"):
		return
	n.set_meta(&"hshake", true)
	var base := n.position
	var t := n.create_tween()
	for k in times:
		for d in [dx, -dx, -dx, dx]:
			t.tween_property(n, "position:x", float(d), duration).as_relative()
		t.tween_interval(delay)
	t.tween_callback(func():
		n.position = base
		n.remove_meta(&"hshake"))


## equipments(userId, items): gun skin / wings / HUD / trail / gems / shield of a seat
## Done: wings, bullet trails, gun skins, HUD, gems. TODO(GĐ2): showIconShield (DailyModule shield support), guild medal
func equipments(userId: int, listItem: Array) -> void:
	var user := getUserById(userId)
	if user == null:
		return
	var im := ItemsManager.getInstance()
	var C := ItemConstants.CATEGORY
	var wing := -1
	var trail := -1
	var gunSkin := -1
	var hud := -1
	var gems := []
	for itemId in listItem:
		match im.getItemCategory(itemId):
			C.HUD:
				hud = itemId
			C.GEM:
				gems.append(itemId)
			C.WING:
				wing = itemId
			C.TRAIL:
				trail = itemId
			C.GUN_SKIN:
				gunSkin = itemId
	if gunSkin != user.typeGunSkin:
		user.setTypeGunSkin(gunSkin)
	user.updateHud(hud)
	user.setGems(gems)
	if wing != user.typeWing:
		user.setWingType(wing)
	user.updateBulletTrailVIP(trail)


## ReceiveSuperModeChange(userId, gunMode): the seat switches mode; mine refreshes item costs (+ the x25 effect)
func ReceiveSuperModeChange(userID: int, gunMode: int) -> void:
	var g := getUserById(userID)
	if g:
		g.updateSuperMode(gunMode)
	if userID == myUserId:
		EventBus.dispatchCustomEvent(CustomEvent.ON_SUPER_MODE_CHANGED)
		mySuperModeChange()
		if gunMode > 1:
			playEffectChangSuperMode()


func mySuperModeChange() -> void:
	guiSkillItemList.updateItemFactor()


## EffectSuperMode: the super mode background fades in, "Bản năng vô cực" pops, it fades out (1.35 s)
func playEffectChangSuperMode() -> void:
	var bg := TextureRect.new()
	bg.name = "EffectSuperMode"
	bg.texture = load(Res.background_super_mode)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bg.texture == null:
		return
	var ts := bg.texture.get_size()
	bg.size = ts
	bg.pivot_offset = ts * 0.5
	bg.scale = Vector2.ONE * maxf(size.x / ts.x, size.y / ts.y)
	bg.position = size * 0.5 - ts * 0.5
	bg.modulate.a = 0
	bg.z_index = 1
	add_child(bg)
	var text := TextureRect.new()
	text.texture = ResMgr.getFrame("BanNangVoCuc.png")
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if text.texture:
		text.size = text.texture.get_size()
	text.pivot_offset = text.size * 0.5
	text.position = ts * 0.5 - text.size * 0.5
	text.scale = Vector2.ONE * 2.89 * 0.5
	text.visible = false
	bg.add_child(text)
	var t := bg.create_tween()
	t.tween_property(bg, "modulate:a", 1.0, 0.35)
	t.tween_callback(func():
		text.visible = true
		var s := text.create_tween()
		s.tween_property(text, "scale", Vector2.ONE * 0.7 * 0.5, 0.2)
		s.tween_property(text, "scale", Vector2.ONE * 1.1 * 0.5, 0.1)
		s.tween_property(text, "scale", Vector2.ONE * 0.5, 0.1))
	t.tween_interval(0.7)
	t.tween_property(bg, "modulate:a", 0.0, 0.3)
	t.tween_callback(bg.queue_free)


func setLevelUpByUserId(userId: int, newLevel: int) -> void:
	var user := getUserById(userId)
	if user:
		user.setLevel(newLevel)


func leaveRoom(userId: int) -> void:
	var user := getUserById(userId)
	if user:
		user.updateUserInRoom(null)


# ──────────────────────── Touch / fire ────────────────────────

func onTouchEndEvent(sender: Control) -> void:
	if sender == btnQuit:
		onBtnQuitClicked()
	elif sender == btnChat or sender == btnScreenshot:
		PopupManager.showPopupUnavailable()  # TODO: GuiChat / ShareImageModule


func onBtnQuitClicked() -> void:
	PopupManager.showPopupConfirm("leave_zone", Localization.text("notice_confirm_leave_zone"), "emo_6.png", func():
		_room.sendIngameLeaveZone())


func onBackKeyPressed() -> void:
	onBtnQuitClicked()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		onBackKeyPressed()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _onTouchBegan(event.position):
				get_viewport().set_input_as_handled()
		else:
			_onTouchEnded()
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_onTouchMoved(event.position)


# ──────────────────────── Touch / auto fire (RoomScene.js) ────────────────────────

const AUTO_FIRE_TYPE := {"NULL": -1, "TOUCH_MOVE": 1, "AUTO_AIM": 2}

var typeAutoFire: int = AUTO_FIRE_TYPE.NULL
var targetAutoFire = null  # Vector2 (board) or null
var _rect := Rect2(30, 30, WIN.x - 30, WIN.y - 30)  # cc.rect(30, 30, w - 30, h - 30): used as left/bottom + right/top
var _lastTrackingFishId := -1
var lineTarget: Array = []  # TargetLine per chair
var spriteHongTam: Dictionary = {}  # chair -> the free crosshair (no fish under the touch)

## kept for tests / tools: holding a touch = TOUCH_MOVE fire at _target
var _touching: bool:
	get: return typeAutoFire == AUTO_FIRE_TYPE.TOUCH_MOVE
	set(v): typeAutoFire = AUTO_FIRE_TYPE.TOUCH_MOVE if v else AUTO_FIRE_TYPE.NULL
var _target: Vector2:
	get: return targetAutoFire if targetAutoFire != null else Vector2.ZERO
	set(v): targetAutoFire = v


## _onTouchBegan: with the tracker a touch picks the fish under it (or frees the aim); else hold-to-fire
## TODO(GĐ2): out-of-gold flow (cheaper gun, daily support, bankrupt popup, super mode cancel), touch bubble, chat
func _onTouchBegan(screen: Vector2) -> bool:
	if myGun == null:
		return false
	var location := _toLogic(screen)
	if myGun.isShowSelectGun:
		myGun.setShowSelectGun(false)
	if myGun.useHongTam:
		var fish := selectFishTarget(location)
		var oldFish := myGun.getFishTarget()
		if fish:
			showFishSpriteHongTam(oldFish, false)
			resetAutoFire(AUTO_FIRE_TYPE.AUTO_AIM)
			myGun.setFishTarget(fish)
			showFishSpriteHongTam(fish, true, location)
			showSpriteHongTam(myGun, location, false)
			myGun.rotateGun(location)
			return true
		showFishSpriteHongTam(oldFish, false)
		myGun.setFishTarget(null)
		resetAutoFire(AUTO_FIRE_TYPE.NULL)
		showSpriteHongTam(myGun, location, true)
	if myGun.pointFrom.distance_to(location) < myGun.pointFrom.distance_to(myGun.getHeadPoint(location)):
		return false
	if not _checkGoldBeforeFire(true):
		return false
	myGun.rotateGun(location)
	resetAutoFire(AUTO_FIRE_TYPE.TOUCH_MOVE)
	targetAutoFire = location
	return true


func _onTouchMoved(screen: Vector2) -> void:
	if myGun and typeAutoFire != AUTO_FIRE_TYPE.AUTO_AIM and typeAutoFire != AUTO_FIRE_TYPE.NULL:
		targetAutoFire = _toLogic(screen)
		myGun.rotateGun(targetAutoFire)


func _onTouchEnded() -> void:
	if myGun and typeAutoFire != AUTO_FIRE_TYPE.AUTO_AIM:
		resetAutoFire(AUTO_FIRE_TYPE.NULL)


func resetAutoFire(type: int) -> void:
	typeAutoFire = type


## selectFishTarget(pos): the highest-priority fish within 20 px of the touch
func selectFishTarget(pos: Vector2) -> Fish:
	var found: Fish = null
	for i in range(fishManager.liveFish.size() - 1, -1, -1):
		var f: Fish = fishManager.liveFish[i]
		if f and not f.isMovingDone and not f.mover.isMovingDone and PhysBody.collision2Circle(f.body, pos, 20):
			if found == null or fishManager.getFishPriorityValue(f.type) < fishManager.getFishPriorityValue(found.type):
				found = f
	return found


## autoSelectFishTarget: the tracker picks the best fish on the table (the last one again on auto re-use)
## TODO(GĐ2): auto shoot priorities, jackpot
func autoSelectFishTarget() -> void:
	var fish: Fish = null
	if _isAutoUseTracker and _lastTrackingFishId >= 0:
		fish = fishManager.getFishByHordeId(_lastTrackingFishId)
		_lastTrackingFishId = -1
	if fish == null:
		fish = fishManager.getFishTarget(_rect, [], true, isFreeze)
	if fish:
		myGun.setFishTarget(fish)
		typeAutoFire = AUTO_FIRE_TYPE.AUTO_AIM
		var p = fish.getPosAutoFire2(_rect, isFreeze)
		if p != null:
			targetAutoFire = p
			showFishSpriteHongTam(fish, true)
			showSpriteHongTam(myGun, targetAutoFire, false)
			return
	showSpriteHongTam(myGun, targetAutoFire, true)
	targetAutoFire = null


## autoFire(dt): every attackSpeed while a touch is held or a fish is locked
func autoFire(dt: float) -> void:
	if _timeCurrToFire < attackSpeed:
		_timeCurrToFire += dt
	if typeAutoFire == AUTO_FIRE_TYPE.NULL:
		return
	if myGun and myGun.useHongTam:
		var fish := myGun.getFishTarget()
		if fish and fish.isValid(_rect) and fish.canTarget(isFreeze):
			var p = fish.getPosAutoFire2(_rect, isFreeze)
			if p != null:
				targetAutoFire = Vector2(clampf(p.x, _rect.position.x, _rect.size.x), clampf(p.y, _rect.position.y, _rect.size.y))
			else:
				myGun.setFishTarget(null)
				showFishSpriteHongTam(fish, false)
				showSpriteHongTam(myGun, targetAutoFire, true)
				autoSelectFishTarget()
		elif typeAutoFire == AUTO_FIRE_TYPE.AUTO_AIM:
			myGun.setFishTarget(null)
			showFishSpriteHongTam(fish, false)
			autoSelectFishTarget()
	if targetAutoFire == null:
		return
	if _timeCurrToFire >= attackSpeed:
		_timeCurrToFire = 0
		if myGun and not myGun.canFire() and typeAutoFire == AUTO_FIRE_TYPE.AUTO_AIM:
			_checkGoldBeforeFire(false)
			return
		fire(targetAutoFire)


## RoomScene.fire(target): my gun turns, recoils and shoots when allowed; the locked fish goes with the shot
## TODO(GĐ2): out-of-gold gun change / daily support, auto shoot item, stun notice
func fire(target: Vector2) -> void:
	if myGun == null or not myGun.canFire():
		return
	if typeAutoFire == AUTO_FIRE_TYPE.AUTO_AIM:
		myGun.rotateGun(target)
	myGun.runEffectFire(target)
	var b := genBullet(myGun, target, true)
	_stats["fire"] += 1
	var spentGold := myGun.getPower()
	if myGun.isUsingItem(ItemConstants.ITEM_ID.SPEED_UP):
		spentGold *= 2
	var hordeId := -1
	if myGun.getFishTarget():
		hordeId = myGun.getFishTarget().hordeId
	if myGun.havePhoenixBuff():
		_room.cmdSendIngameOpenFire(myGun.getPowerOri(), b.id, target, hordeId)  # the phoenix shoots for free
		return
	if myGun.userInfo["gold"] < spentGold:
		addBuffGold(-spentGold)
	else:
		myGun.updateGold(-spentGold)
	_room.cmdSendIngameOpenFire(myGun.getPowerOri(), b.id, target, hordeId)
	if myGun.getCurrentTotalUserGold() < spentGold:
		var tempGunId := getGunIdEnoughCurrGold(2 if myGun.isUsingItem(ItemConstants.ITEM_ID.SPEED_UP) else 1)
		if tempGunId >= 0:
			_room.doChangeGun(tempGunId)


## genBullet(gun, target, isMine, hordeId): another player's shot at a fish locks it on their seat too
func genBullet(gun: GuiUserInRoom, target: Vector2, is_mine: bool, hordeId: int = -1) -> Bullet:
	var b := Bullet.new()
	_bulletLayer.add_child(b)
	var lockFish: Fish = null
	if is_mine:
		if gun.useHongTam:
			lockFish = gun.getFishTarget()
	else:
		if hordeId >= 0:
			if not gun.useHongTam:
				gun.activeItemHongTam()
			var fish := fishManager.getFishByHordeId(hordeId)
			if fish:
				showFishSpriteHongTam(gun.getFishTarget(), false)
				gun.setFishTarget(fish)
				lockFish = fish
				var p = fish.getPosAutoFire2(_rect, isFreeze)
				if p != null:
					target = p
				fish.idPosTarget = 0
				showFishSpriteHongTam(fish, true)
			else:
				deactiveHongTam(gun.userInfo["userId"])
		elif not gun.useHongTam:
			deactiveHongTam(gun.userInfo["userId"])
		gun.runEffectFire(target)
	b.setup(gun.gunId, gun.userInfo["userId"], gun.getHeadPoint(target), target, getMapElementScale())
	b.setFishTarget(lockFish)
	b.trailParent = _trailLayer
	b.toView = toView
	b.powerUp(gun._superModeId)
	b.updateTypeTrail(gun.bulletVIPType)
	b.createTrail()
	if gun.hasSkill(RoomConstants.BuffId.PIRANHA):
		b.activeSkillPiranha()
	elif gun.hasSkill(RoomConstants.BuffId.ELECTRIC_EEL):
		b.activeSkillElectricEel(gun.getElectricSkillInfo())
	elif gun.hasSkill(RoomConstants.BuffId.PEGASUS):
		b.activeSkillPegasus(gun.getPegasusSkillInfo())
	if gun.haveFoxBuff():
		b.createFoxTrail()
	if gun.isUsingItem(ItemConstants.ITEM_ID.SPEED_UP):
		b.xBullet()
	if is_mine:
		b.catchable = true
		b.id = _bulletIdCounter
		_bulletIdCounter += 1
		b.onSendHit = func(bullet: Bullet): _room.cmdSendIngamePiranhaSkill(bullet.id, bullet.hitIDs)
	bullets.append(b)
	return b


## RoomScene.update: freeze / wave clock -> fish paths + collisions + aim lines -> bullets -> auto fire -> views
func _process(dt: float) -> void:
	# freeze: the fish clock stops; when it ends the overshoot is added back (dtimeFreeze)
	if isFreeze:
		var time := timeFreeze - (Time.get_ticks_msec() - beginFreeze) / 1000.0
		if time <= 0:
			unFreeze()
			fishManager.updateCurrentTime(-time)
	elif dtimeFreeze != 0:
		fishManager.updateCurrentTime(dtimeFreeze)
		dtimeFreeze = 0
	else:
		fishManager.updateCurrentTime(dt)
	_checkJackpotCollision()
	var i := fishManager.liveFish.size() - 1
	while i >= 0:
		var fish := fishManager.liveFish[i]
		if not isFreeze and not fish.updateClock(fishManager.currentTime):
			_removeFish(fish)
		else:
			checkCollision(fish)
		i -= 1
	_updateLineTargets()
	i = bullets.size() - 1
	while i >= 0:
		var b := bullets[i]
		b.updateTarget()
		if not b.moveBullet(dt, WIN):
			_removeBullet(b)
		else:
			b.updateTrails()
		i -= 1
	if _selectFishTimer:
		_updateSelectFish()
	autoFire(dt)
	for fish in fishManager.liveFish:
		fish.updateView(fishManager.currentTime, toView)
	for b in bullets:
		b.updateView(toView)


## the dotted line from each tracking seat to its fish
func _updateLineTargets() -> void:
	for p: GuiUserInRoom in listPlayers:
		if not p.isReady or not p.useHongTam:
			continue
		var line := _lineFor(p._chair)
		var fish := p.getFishTarget()
		if fish and fish.isValid(_rect):
			var pos = fish.getPosLineAutoFire(_rect)
			if pos == null:
				continue
			var posGun := p.getPosLine()
			line.visible = true
			line.position = toView(posGun)
			line.updateTarget(p.getRotateGun(pos), posGun.distance_to(pos))
		elif not p.isMine:
			line.visible = false


func _lineFor(chair: int) -> TargetLine:
	while lineTarget.size() <= chair:
		var l := TargetLine.new()
		l.visible = false
		_fishLayer.add_sibling(l)  # zOrderFishOnTarget - 1: between the fish and the bullets
		lineTarget.append(l)
	return lineTarget[chair]


func checkCollision(fish: Fish) -> void:
	if not fish.isAlive():
		return
	for b in bullets.duplicate():
		if not b.isValid:
			continue
		var bp := Vector2(b.posX, b.posY)
		var hit := false
		if b.haveTarget():
			if fish == b.getFishTarget():
				hit = PhysBody.collision3Circle(fish.body, fish.idPosTarget, bp, b.radius)
			elif b.fromPiranha:
				hit = PhysBody.collision2Circle(fish.body, bp, b.radius)
		else:
			hit = PhysBody.collision2Circle(fish.body, bp, b.radius)
		if hit:
			var has_hit := false
			if b.fromPiranha:
				has_hit = b.canHit(fish.hordeId)  # once per fish, reported on the next bounce (sendHit)
			elif b.fromElectricEel:
				has_hit = true
				var fishIds := getEffectedFishes(fish.hordeId, fish.getPos(), b.electricSkillInfo)
				if b.userId == myUserId and myGun and myGun.hasSkill(RoomConstants.BuffId.ELECTRIC_EEL):
					_room.cmdSendIngameShockwaveSkill(b.id, fishIds)
			else:
				has_hit = true
				if b.catchable:
					b.catchable = false
					_room.cmdSendIngameFire(fish.hordeId, 1, b.id)
					Sound.playSoundEffect(SoundEffects.hit)
			if has_hit:
				fish.takeHit(b.userId)
				if b.fromElectricEel:
					spawnElectricNet(b, fish)
				else:
					spawnNet(b, fish)
				if not b.fromPiranha:
					_removeBullet(b)


# ──────────────────────── Tracker (hồng tâm) ────────────────────────

## activeHongTam(userId, time): the seat's tracker ring; mine auto-selects a fish (or shows the free crosshair)
func activeHongTam(userId: int, _remainTime: float) -> void:
	var user := getUserById(userId)
	if user == null:
		return
	user.activeItemHongTam()
	if userId == myUserId:
		autoSelectFishTarget()
		if targetAutoFire == null:
			resetAutoFire(AUTO_FIRE_TYPE.NULL)
			showSpriteHongTam(myGun, WIN * 0.5, true)
			_selectFishTimer = true


var _selectFishTimer := false


## updateSelectFish (every frame until a fish is found)
func _updateSelectFish() -> void:
	if myGun == null or not myGun.useHongTam:
		_selectFishTimer = false
		return
	autoSelectFishTarget()
	if targetAutoFire != null:
		_selectFishTimer = false


func deactiveHongTam(userId: int) -> void:
	var user := getUserById(userId)
	if user:
		user.deactiveItemHongTam()
	if user == null or myGun == null:
		return
	if userId == myUserId:
		if typeAutoFire == AUTO_FIRE_TYPE.AUTO_AIM:
			typeAutoFire = AUTO_FIRE_TYPE.NULL
		showSpriteHongTam(myGun, WIN * 0.5, false)
		_lineFor(myGun._chair).visible = false
		var fish := myGun.getFishTarget()
		if fish:
			_lastTrackingFishId = fish.hordeId  # re-used tracker aims at the same fish
			showFishSpriteHongTam(fish, false)
		myGun.setFishTarget(null)
	else:
		_lineFor(user._chair).visible = false
		var mine := myGun.getFishTarget()
		var fish := user.getFishTarget()
		if fish and fish != mine:
			showFishSpriteHongTam(fish, false)


## showFishSpriteHongTam(fish, show, location): the marker on the fish (location = touched board point)
func showFishSpriteHongTam(fish: Fish, b: bool, location = null) -> void:
	if fish == null or not is_instance_valid(fish):
		return
	fish.showSpriteHongTam(b, location)
	fish.z_index = 2 if b else 0  # zOrderFishOnTarget


## showSpriteHongTam(gun, pos, show): the free crosshair of a seat (no fish locked), spinning and pulsing
func showSpriteHongTam(gun: GuiUserInRoom, pos, b: bool) -> void:
	var s: Sprite2D = spriteHongTam.get(gun._chair)
	if b:
		if s == null:
			s = Sprite2D.new()
			s.name = "sprite"
			s.texture = ResMgr.getFrame("common_icon_HongTam.png")
			s.z_index = 2
			_skillEffectLayer.add_sibling(s)
			var spin := s.create_tween().set_loops()
			spin.tween_property(s, "rotation_degrees", 180.0, 2.0).as_relative()
			var pulse := s.create_tween().set_loops()
			pulse.tween_property(s, "scale", Vector2.ONE * 1.2, 1.0)
			pulse.tween_property(s, "scale", Vector2.ONE * 0.8, 1.0)
			spriteHongTam[gun._chair] = s
		if pos != null:
			s.position = toView(pos)
		s.visible = true
		if gun._chair < lineTarget.size():
			lineTarget[gun._chair].visible = false
	elif s:
		s.visible = false


# ──────────────────────── RoomModule delegates ────────────────────────

func onZoneInfo(cmd: RoomPackets.CmdReceiveIngameZoneInfoNew) -> void:
	resetItemsNewGame()
	users.clear()
	for u in cmd.userList:
		users[u["userId"]] = u
	updateZoneInfo(cmd.userList)


func onJoinZone(cmd: RoomPackets.CmdReceiveIngameJoinZone) -> void:
	if cmd.result != RoomModule.RETURN_CODE_SUCCESS:
		return
	var u: Dictionary = cmd.newUser
	users[u["userId"]] = u
	if u["userId"] == myUserId:
		setMySeat(u)
	else:
		updateUserInRoom(u)


func onUserChangeGun(cmd: RoomPackets.CmdReceiveIngameChangeGun) -> void:
	var user := getUserById(cmd.userId)
	if user:
		user.userInfo["gunPower"] = cmd.gunPower
		user.changeGun(_room.getGunClientID(cmd.gunPower))


func onLeaveZone(cmd: RoomPackets.CmdReceiveIngameLeaveZone) -> void:
	if cmd.type == cmd.LEAVE_MSG_TO_ME:
		# myCurrInfo.gold = gold earned this session (GuiResultEndGame); the balance is the seat's gold
		if myGun and myGun.userInfo:
			LobbyModule.getInstance().getMyUserInfo()["gold"] = myGun.userInfo["gold"]
		users.clear()
		_room.zoneID = -1
		ScreenMgr.goToLobby()  # TODO(GĐ2): GuiResultEndGame
	else:
		users.erase(cmd.userId)
		leaveRoom(cmd.userId)


var jackpotData = null  # the jackpot horde of the wave


func onHordes(cmd: RoomPackets.CmdReceiveIngameGetHordes) -> void:
	if cmd.getError() != 0:
		return
	if cmd.isNewWave:
		JackpotInfo.getInstance().setId(-1)
		onNewWave()
	if cmd.jackpot != null:
		jackpotData = cmd.jackpot
		# appear time in wall-clock seconds (TODO(GĐ2): + remaining freeze of the wave)
		var info := JackpotInfo.getInstance()
		info.setId(cmd.jackpot["hordeId"])
		info.setAppearTime(cmd.jackpot["appearSecond"] - fishManager.currentTime + JackpotInfo.now())
		updateShowJackpot()
	if cmd.isNewWave:
		fishManager.removeAllTempFishNewWave()
		for f in fishManager.resetAllLiveFishToNewGame():
			f.queue_free()
		fishManager.startCountTime(cmd.waveDt / 1000.0)
	for fd in cmd.fishList:
		if fd["appearSecond"] <= fishManager.currentTime:
			addFishToWave(fd)
		else:
			fishManager.addFishDataToTemp(fd)


## receiveOpenFire: other players' bullets; everyone's gold
func onOpenFire(cmd: RoomPackets.CmdReceiveIngameOpenFire) -> void:
	var user := getUserById(cmd.userId)
	if user == null:
		return
	if cmd.userId == myUserId:
		user.setGoldTotal(cmd.gold)
		return
	user.setGoldTotal(cmd.gold)
	genBullet(user, cmd.target, false, cmd.hordeId)


## receiveFireMsg (core): reward / exp labels, the fish flies to the shooter's cannon, gold
## TODO(GĐ2): jackpot, lion, boss boards (shareBoardUtils), skills (phoenix / fox / piranha / eel / pegasus),
##            event tokens, big reward particles, buff gold
func onResponseFire(res: Dictionary) -> void:
	if myGun == null:
		return
	if res.get("jackpotReward", 0) > 0:
		JackpotInfo.getInstance().setRewardFromServer(res["jackpotReward"])
	var isJackpot: bool = res["hordeId"] == JackpotInfo.getInstance().getId()
	var user := getUserById(res["userId"])
	if user == null:
		if res["amountDead"] >= 0 and isJackpot:
			catchJackpotByOtherRoom()
		return  # _catchFishByOtherRoom
	if isJackpot and res["amountDead"] > 0:
		_catchJackpotByUserInRoom(user, res["gold"], res["reward"])
		return
	var fish := fishManager.getFishByHordeId(res["hordeId"])
	if fish == null:
		return
	var isMe: bool = res["userId"] == myUserId
	if res["amountDead"] <= 0:
		if res["prize"] > 0 and res["hitRate"] > 0:
			fish.setScaleFactor(res["prize"], res["hitRate"])
		return
	var reward: float = res["reward"]
	showRewardEff(reward - res["goldBonus"], res["goldBonus"], fish.getPos())
	showExpEff(res["userId"], res["exp"], fish.getPos())
	catchFish(user, fish, reward)
	if not isMe:
		user.setGoldTotal(res["gold"])  # setUserGoldTotal
	else:
		_stats["dead"] += 1
		_stats["rewardSum"] += reward
		var numSkill := user.getNumSkill()
		var hasBuffNotLion := numSkill > 1 or (numSkill == 1 and not user.haveLionBuff())
		if hasBuffNotLion:
			addBuffGold(reward)
		user.updateGoldBK(res["gold"] - totalBuffGold)  # _getClientDisplayGold(gold)


## EffectUtils.catchFish: skill bosses play their "eat" effect and give the skill, boss fish show their reward board,
## the others fly to the shooter's cannon
## TODO(GĐ2): dragon share board cache (cacheShareBoardHordeId), thunder cat, lion, golden mermaid skin on the board
func catchFish(user: GuiUserInRoom, fish: Fish, reward: float) -> ShareBoard:
	if user == null or fish == null:
		return null
	var T := RoomConstants.FishType
	var B := RoomConstants.BuffId
	var board: ShareBoard = null
	fishManager.removeFish(fish)
	match fish.type:
		T.FISH_GA:
			EffectEatPhoenix.create(self, user, fish.getPos(), user.havePhoenixBuff())  # EffectUtils.showExplosion
			fish.disappear(true, fish.queue_free)
			user.activeSkill(B.PHOENIX, 0)
		T.FISH_FOX:
			Sound.playSoundEffect(SoundEffects.fox_dead)
			fish.dead(fish.queue_free)
			if not user.haveFoxBuff():
				EffectEatAura.fox(self, user)
			user.activeSkill(B.FOX, 0)
		T.PIRANHA:
			fish.disappear(true, fish.queue_free)
			if not user.hasSkill(B.PIRANHA):
				EffectEatAura.piranha(self, user)
			user.activeSkill(B.PIRANHA, 0)
			Sound.playSoundEffect(SoundEffects.an_ca_ho)
		T.ELECTRIC_EEL:
			fish.disappear(true, fish.queue_free)
			if not user.hasSkill(B.ELECTRIC_EEL):
				EffectEatElectricEel.create(self, user)
			user.activeSkill(B.ELECTRIC_EEL, 0)
		T.PEGASUS_WHITE, T.PEGASUS_SKY, T.PEGASUS_DIVINE:
			fish.disappear(true, fish.queue_free)
			if not user.hasSkill(B.PEGASUS):
				EffectEatPegasus.create(self, user, Callable(), fish.type)
			if user.isMe():
				resetPegasusBuffGold()
			user.activeSkill(B.PEGASUS, 0)
		T.DRAGON:
			fish.dead(fish.queue_free)
			Sound.playSoundEffect(SoundEffects.explosion_phoenix)
		T.FISH_TIENCAVANG, T.OCTOPUS_MERMAID, T.DRAGON_MERMAID, T.MERMAID_UNICORN, T.FESTIVAL_FISH, T.FISH_CATHANTAI, \
				T.GOLDEN_CARP, T.FISH_COC, T.KING_DRAGON, T.MINI_JACKPOT:
			board = ShareBoardUtils.showShareBoard(self, user, fish.type, reward, -1, fish.hordeId)
			_flyToCannon(user, fish, reward)
			var sounds := {T.FISH_TIENCAVANG: SoundEffects.an_tien_ca_vang, T.FESTIVAL_FISH: SoundEffects.an_tien_ca_vang,
				T.OCTOPUS_MERMAID: SoundEffects.octopus_mermaid_board, T.FISH_CATHANTAI: SoundEffects.coin_eat,
				T.FISH_COC: SoundEffects.coin_eat, T.GOLDEN_CARP: SoundEffects.golden_carp_board, T.KING_DRAGON: SoundEffects.dragon_king}
			if sounds.has(fish.type):  # mermaid unicorn / dragon mermaid / mini jackpot: no sound
				Sound.playSoundEffect(sounds[fish.type])
		T.METAL_DRAGON, T.WOOD_DRAGON, T.WATER_DRAGON, T.FIRE_DRAGON, T.EARTH_DRAGON:
			_flyToCannon(user, fish, reward)
			_playDragonBoardSound(fish.type)
		_:
			_flyToCannon(user, fish, reward)
			Sound.playSoundEffect(SoundEffects.an_ca)
	return board


## fish.performEffectCatch(user, user.pointFrom, 1, reward) + setLocalZOrder(user.getLocalZOrder() + 1)
func _flyToCannon(user: GuiUserInRoom, fish: Fish, reward: float) -> void:
	fish.z_index = 3
	fish.performEffectCatch(user.pointFrom, reward, toView, fish.queue_free)


## game.DragonBoard.playSoundBoard(fishId): by the dragon palace board size of the fish
func _playDragonBoardSound(fishId: int) -> void:
	var data = MapSagaModule.getInstance().getMapData(RoomConstants.ROOM_TYPE.DRAGON_PALACE)
	var boardType: int = data.getDragonBoardType(fishId) if data and data.has_method("getDragonBoardType") else MapDragon.BoardType.MEDIUM
	match boardType:
		MapDragon.BoardType.SMALL: Sound.playSoundEffect(SoundEffects.dragon_five_elements_1)
		MapDragon.BoardType.MEDIUM: Sound.playSoundEffect(SoundEffects.dragon_five_elements_2)
		MapDragon.BoardType.BIG: Sound.playSoundEffect(SoundEffects.dragon_five_elements_3)


## Cocos point of imageInGame -> global (screen) position, = convertPosForMyView + the layer's placement
func toGlobal(p: Vector2) -> Vector2:
	return imageInGame.get_global_transform() * toView(p)


## showRewardEff(goldReward, goldBuff, position): "+gold" in the reward font floats up 30 px (1 s, scale 0.5 -> 1),
## fades out (0.3 s); the buff part follows in green
func showRewardEff(goldReward: float, goldBuff: float, position_: Vector2) -> void:
	var textGold := _rewardLabel("+" + RoomUtil.numberToStr(goldReward))
	textGold.name = "textGold"
	_effectLayer.add_child(textGold)
	textGold.position = toView(position_)
	_floatUp(textGold, 225 / 255.0)
	if goldBuff > 0:
		var textGoldBuff := _rewardLabel("+" + RoomUtil.numberToStr(goldBuff))
		textGoldBuff.name = "textGoldBuff"
		textGoldBuff.modulate = Color.GREEN
		_effectLayer.add_child(textGoldBuff)
		var w0 := (textGold.get_child(0) as Label).get_minimum_size().x * textGold.scale.x
		var w1 := (textGoldBuff.get_child(0) as Label).get_minimum_size().x * textGoldBuff.scale.x
		textGoldBuff.position = textGold.position + Vector2(w0 * 0.5 + w1 * 0.5 + 5, 0)
		_floatUp(textGoldBuff, 210 / 255.0)


## showExpEff(userId, exp, position): "+exp" with the exp icon, 50 px under the fish, floats up
func showExpEff(_userId: int, exp: float, position_: Vector2) -> void:
	var textExp := TextWithIcon.createIconFirst("+" + RoomUtil.numberToStr(exp), "common_exp.png", 40)
	textExp.setColor(Color8(0, 255, 255))
	textExp.enableOutline(Color8(6, 69, 97), 3)
	textExp.setIconScale(0.5)
	textExp.name = "textExp"
	_effectLayer.add_child(textExp)
	textExp.position = toView(position_ + Vector2(0, -50 if myRotation == 0 else 50))
	_floatUp(textExp, 225 / 255.0)


## labelRewardBmPool.get(str): cc.LabelBMFont(str, res.font.reward_coin), scale 0.5
func _rewardLabel(text: String) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = load(Res.font_reward_coin)
	ls.font_size = 32  # the .fnt size
	l.label_settings = ls
	l.text = text
	holder.add_child(l)
	l.size = l.get_minimum_size()
	l.position = -l.size * 0.5
	return holder


## scaleTo(1.0, 1.0) + moveBy(1.0, (0, 30)) then fadeOut(0.3), removed; the board turn keeps it upright
func _floatUp(node: Control, alpha: float) -> void:
	node.scale = Vector2(0.5, 0.5)
	node.modulate.a = alpha
	node.rotation_degrees = myRotation
	var t := node.create_tween()
	t.tween_property(node, "scale", Vector2.ONE, 1.0)
	var dmove := 30.0 if myRotation == 0 else -30.0  # Cocos up; reversed on the turned board so it goes up on screen
	t.parallel().tween_property(node, "position", node.position + Vector2(0, -dmove), 1.0)
	t.tween_property(node, "modulate:a", 0.0, 0.3)
	t.tween_callback(node.queue_free)


func addFishToWave(fish_data: Dictionary) -> void:
	var fish := Fish.new()
	_fishLayer.add_child(fish)
	fish.setup(fish_data, getMapElementScale(), fishManager.currentTime)
	fishManager.addToLiveFish(fish)


## NetUtil.spawnNet: the net opens where the bullet hit; phoenix / fox (3 nets) / piranha pictures
## TODO(GĐ2): lion net, sun particle net (event trail), target-lock position (fish.getPosNet)
func spawnNet(b: Bullet, _fish: Fish) -> void:
	var bulletType := b.gunId
	var user := getUserInRoomBySeat(_seatOf(b.userId))
	if user and bulletType != RoomUtil.ID_LION_BULLET:
		if user.havePhoenixBuff():
			bulletType = RoomUtil.ID_PHOENIX_BULLET
		if b.haveFoxTrail():
			bulletType = RoomUtil.ID_FOX_BULLET
	var netScale := getMapElementScale()
	var p := Vector2(b.posX, b.posY)
	if b.haveTarget() and not b.fromPiranha and _fish:
		p = _fish.getPosNet()
	var nets: Array[Sprite2D] = []
	if bulletType == RoomUtil.ID_FOX_BULLET:
		for off in [Vector2(0, 30), Vector2(-30, -30), Vector2(30, -30)]:
			nets.append(_createNet(bulletType, p + off * netScale))
	else:
		var net := _createNet(bulletType, p)
		if b.fromPiranha:
			net.texture = ResMgr.getFrame("piranha_net.png")
		nets.append(net)
	for n in nets:
		n.scale = Vector2.ONE * netScale
		n.rotation_degrees = myRotation


## NetUtil.createNet: spawn(fadeOut(0.5), scale 1.4 -> 0.9 -> 1.1 (fox 1.2 -> 0.7 -> 0.9)) x Bullet.SCALE_VALUE * netScale
func _createNet(bulletType: int, p: Vector2) -> Sprite2D:
	var net := Sprite2D.new()
	net.texture = ResMgr.getTexture(RoomUtil.getNetImageResById(bulletType))
	net.position = toView(p)
	_effectLayer.add_child(net)
	var s := 0.8 * getMapElementScale()
	var steps := [1.2, 0.7, 0.9] if bulletType == RoomUtil.ID_FOX_BULLET else [1.4, 0.9, 1.1]
	var t := net.create_tween()
	for k in steps:
		t.tween_property(net, "scale", Vector2.ONE * k * s, 0.1 * s)
	var f := net.create_tween()
	f.tween_property(net, "modulate:a", 0.0, 0.5)
	f.tween_callback(net.queue_free)
	return net


## NetUtil.spawnElectricNet: ElecHit frames (additive, level colour, 150 alpha, x1.75) for 0.5 s, the board shakes
func spawnElectricNet(b: Bullet, _fish: Fish) -> void:
	var net := Sprite2D.new()
	net.name = "electricNet"
	var p := Vector2(b.posX, b.posY)
	if b.haveTarget() and not b.fromPiranha and _fish:
		p = _fish.getPosNet()
	net.position = toView(p)
	net.scale = Vector2.ONE * 1.75
	net.rotation_degrees = myRotation
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	net.material = m
	net.modulate = SkillInfo.getElectricColor(SkillInfo.getElectricLevel(b.userId))
	net.modulate.a = 150 / 255.0
	_effectLayer.add_child(net)
	var frames := FrameAnim.names("ElecHit_", 56, 2, 5, 2)
	FrameAnim.play(net, frames, 0.5 / maxi(frames.size(), 1), 0)
	var t := net.create_tween()
	t.tween_interval(0.5)
	t.tween_callback(net.queue_free)
	# ActionUtils.createHorizontalShake(1, 0.1, 0.01, 2) on imageBgr
	if not imageBgr.has_meta(&"shaking"):
		imageBgr.set_meta(&"shaking", true)
		var base := imageBgr.position
		var s := imageBgr.create_tween()
		for dx in [2, -2, -2, 2]:
			s.tween_property(imageBgr, "position:x", float(dx), 0.01).as_relative()
		s.tween_interval(0.1)
		s.tween_callback(func():
			imageBgr.position = base
			imageBgr.remove_meta(&"shaking"))
	Sound.playSoundEffect(SoundEffects.electric_hit)


func _seatOf(userId: int) -> int:
	var u := getUserById(userId)
	return u._chair if u else -1


func _removeBullet(b: Bullet) -> void:
	b.removeTrail()
	b.isValid = false
	bullets.erase(b)
	b.queue_free()


func _removeFish(fish: Fish) -> void:
	fishManager.removeFish(fish)
	fish.queue_free()


# ──────────────────────── Helpers ────────────────────────

## Cocos (y up) -> imageInGame local (y down)
func toView(p: Vector2) -> Vector2:
	return Vector2(p.x, imageInGame.size.y - p.y)


## screen -> imageInGame local (its 180 degree turn included, = RoomUtil.convertPosForMyView) -> Cocos
func _toLogic(screen: Vector2) -> Vector2:
	var p := imageInGame.get_global_transform_with_canvas().affine_inverse() * screen
	return Vector2(p.x, imageInGame.size.y - p.y)


# ──────────────────────── Jackpot ────────────────────────

var _jackpot: JackpotCrab = null
var _jackpotWatch := 0  # 1 = waiting to show, 2 = shown (hide when its time is over)


func jackpotIsAvailableHit() -> bool:
	return _jackpot != null and _jackpot.isAlive() and _jackpot.isAvailableHit()


## showJackpot: the skin of the room (crab for now), reward from JackpotInfo
## TODO(GĐ2): Jackpot.TYPE_SMALL / BIG by channel, dragon / turtle / lion skins
func showJackpot() -> void:
	if _jackpot == null:
		_jackpot = JackpotCrab.new(myRotation)
		imageInGame.add_child(_jackpot)
		imageInGame.move_child(_jackpot, _fishLayer.get_index() + 1)  # zOrder 49: over the fish
		JackpotInfo.getInstance().view = _jackpot
	_jackpot.setReward(JackpotInfo.getInstance().getReward(), true)
	_jackpot.show_()
	_jackpotWatch = 2


func updateShowJackpot() -> void:
	_jackpotWatch = 1


## scheduleShowJackpot / scheduleHideJackpot (called every frame from _process)
func _updateJackpotWatch() -> void:
	var data := JackpotInfo.getInstance()
	var now := JackpotInfo.now()
	if _jackpotWatch == 1:
		if data.getId() <= 0:
			_jackpotWatch = 0
		elif data.getAppearTime() <= now and data.getDisappearTime() > now:
			showJackpot()
	elif _jackpotWatch == 2:
		if data.getId() <= 0 or data.getDisappearTime() <= now:
			hideJackpot()


func hideJackpot() -> void:
	JackpotInfo.getInstance().setId(-1)
	_jackpotWatch = 0
	if _jackpot and _jackpot.visible:
		_jackpot.hide_()


func onNewWave() -> void:
	if _jackpot:
		hideJackpot()
	totalTimeFreeze = 0


func catchJackpotByOtherRoom() -> void:
	JackpotInfo.getInstance().setId(-1)
	Sound.playSoundEffect(SoundEffects.an_ca)
	if _jackpot:
		_jackpot.beCaughtByOtherRoom()
	_jackpotWatch = 0


## the jackpot dies in the bubble and flies to the winner; the jackpot board; gold
func _catchJackpotByUserInRoom(user: GuiUserInRoom, gold: float, reward: float) -> void:
	var hordeId := JackpotInfo.getInstance().getId()
	JackpotInfo.getInstance().setId(-1)
	if _jackpot:
		_jackpot.beCaught(user.get_global_transform_with_canvas().origin)
	_jackpotWatch = 0
	ShareBoardUtils.showShareBoard(self, user, RoomConstants.FishType.JACKPOT, reward, -1, hordeId)
	var isMe := user.isMe()
	if isMe and user.haveBuff():
		user.updateGoldBK(gold - totalBuffGold)
		addBuffGold(reward)
	elif isMe:
		user.updateGold(reward)
	else:
		user.setGoldTotal(gold)
	if isMe:
		user.gun.onCaughtBoss()


## updateFishes jackpot part: bullets (no target) hit the crab circle; mine send FIRE on the jackpot horde
func _checkJackpotCollision() -> void:
	_updateJackpotWatch()
	if not jackpotIsAvailableHit():
		return
	var jp := _jackpot.getPos()
	var jr := _jackpot.getRadius()
	var jid := JackpotInfo.getInstance().getId()
	for b in bullets.duplicate():
		if not b.isValid or b.haveTarget():
			continue
		var bp := Vector2(b.posX, b.posY)
		if bp.distance_to(jp) > b.radius + jr:
			continue
		var hit := true
		if b.fromPiranha:
			hit = b.canHit(jid)
		elif b.fromElectricEel:
			var fishIds := getEffectedFishes(jid, jp, b.electricSkillInfo)
			if b.userId == myUserId and myGun and myGun.hasSkill(RoomConstants.BuffId.ELECTRIC_EEL):
				_room.cmdSendIngameShockwaveSkill(b.id, fishIds)
		elif b.catchable:
			b.catchable = false
			_room.cmdSendIngameFire(jid, 1, b.id)
		if hit:
			_jackpot.beHit(_room.getGunPowerByClientID(b.gunId))
			Sound.playSoundEffect(SoundEffects.hit)
			if b.fromElectricEel:
				spawnElectricNet(b, null)
			else:
				spawnNet(b, null)
			if not b.fromPiranha:
				_removeBullet(b)


# ──────────────────────── Out of gold ────────────────────────

## the gold check of _onTouchBegan / fire (AUTO_AIM): super mode is cancelled first, else a gun the gold allows,
## else the bankrupt flow. Returns false when the touch must not fire.
## TODO(GĐ3): PopupRuleManager.popupBankrupt (offers / daily support gold / shop), tutorial daily support
func _checkGoldBeforeFire(fromTouch: bool) -> bool:
	if myGun == null or myGun.userInfo == null:
		return false
	var x := 2 if myGun.isUsingItem(ItemConstants.ITEM_ID.SPEED_UP) else 1
	var spentGold := myGun.getPower() * x
	if myGun.getCurrentTotalUserGold() >= spentGold:
		return true
	if myGun.getSuperModeId() >= 1:
		_room.cmdSendSuperModeChange(0)
		return false
	var tempGunId := getGunIdEnoughCurrGold(x)
	if tempGunId >= 0:
		if _room.doChangeGun(tempGunId):
			return false
		return fromTouch
	var my := LobbyModule.getInstance().getMyUserInfo()
	my["gold"] = myGun.getCurrentTotalUserGold()
	PopupManager.showPopupOutOfGold()
	typeAutoFire = AUTO_FIRE_TYPE.NULL
	return false


## getGunIdEnoughCurrGold(x): the biggest active gun of the zone the gold covers (x2 with speed up), -1 = none
func getGunIdEnoughCurrGold(x: int = 1) -> int:
	if myGun == null:
		return -1
	var list: Array = myGun.gunItemList
	for i in range(list.size() - 1, -1, -1):
		if list[i]["gunPower"] * x <= myGun.getCurrentTotalUserGold() and list[i].get("isActive", true):
			return _room.getGunClientID(list[i]["gunPower"])
	return -1


# ──────────────────────── Item collecter (accumulated gold milestones) ────────────────────────

var _itemCollecter: ItemCollecter = null


## _addItemCollecter: on top of the scene at (50 %, 97 %) Cocos, scale 0.75
func _addItemCollecter() -> void:
	_itemCollecter = ItemCollecter.new()
	add_child(_itemCollecter)
	var sz := size if size.x > 0 else WIN
	_itemCollecter.position = Vector2(sz.x * 0.5, sz.y * (1 - 0.97))
	_itemCollecter.scale = Vector2.ONE * 0.75
	_itemCollecter.initMilestones(FreemodeData.getInstance().getMilestones())
	_itemCollecter.initScore(FreemodeData.getInstance().getMilestoneScore())
	_itemCollecter.setDelegate(self)


func getItemCollecter() -> ItemCollecter:
	return _itemCollecter


func onGemMilestoneResponse(cmd: RoomPackets.GemMilestoneInfoResponse) -> void:
	_itemCollecter.addMilestone(ItemConstants.ITEM_ID.GEM, cmd.scores)
	_itemCollecter.initScore(cmd.score)


func addItemCollectMilestones(itemId: int, scores: Array) -> void:
	_itemCollecter.addMilestone(itemId, scores)


func removeItemCollectMilestone(itemId: int) -> void:
	if _itemCollecter:
		_itemCollecter.removeMilestone(itemId)


func resetMilestone(score: float) -> void:
	_itemCollecter.reset()
	_itemCollecter.setScore(score)


func setMilestoneScore(score: float) -> void:
	_itemCollecter.setScore(score)


## ItemCollecterDelegate
## TODO(GĐ2): SystemModule notify layer notifyItemCollected (toast with the item icon)
func onItemCollected(itemID: int, itemAmount: float) -> void:
	FreemodeData.getInstance().collectItem(itemID, itemAmount)


func setItemCollecterVisible(v: bool) -> void:
	if _itemCollecter:
		_itemCollecter.visible = v


func setGuiSkillItemListVisible(v: bool) -> void:
	if guiSkillItemList:
		guiSkillItemList.visible = v


## JACKPOT_INFO: the accumulated gold moves the milestones (reset = a new round)
func onJackpotInfoResponse(r) -> void:
	if r == null or r.accGold <= 0:
		return
	if r.isAccReset:
		resetMilestone(r.accGold)
	else:
		setMilestoneScore(r.accGold)
