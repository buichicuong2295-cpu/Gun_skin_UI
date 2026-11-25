## RoomScene — ported CORE of src/game/room/ui/RoomScene.js (RoomLayer, layout Res.RmScreen). Replaces the GĐ0 room POC.
## Done: background, layout, 4 seats (GuiUserInRoom) with move in / out, my seat + board rotation for top seats,
## zone info / join / leave, gun change, touch fire (attack speed, canFire, recoil, gun turn), other players' bullets,
## fish waves (FishManager / orbit), collision -> FIRE, fish death + gold, leave confirm -> lobby.
## Logic runs in Cocos space (640 x 1136, y up) inside imageInGame; nodes are placed with toView.
## Also: rewards / exp / coins, boss skills + buff gold, jackpot, item collect, items / buff items, chat / emo / titles,
## interact items, megalot / lion / thunder cat / turtle / dragon gacha, tracker, freeze, session summary, feature column.
## Guild: the seats keep the guild of their user (GuildManager.getUserFreemodeInfo / EVENT_USERS_INFO_UPDATE, shown in
## the interact profile tab), league tokens fly to my avatar (EVENT_LEAGUE_SCORE_EARNED), the guild quest icon in the
## column. Tutorial hooks: setDistractionVisible (TutorialRoom), the battery saver frame rate (FPS.applyFreemodeFPS).
## The freemode offers' icons (one per group) head the column (_initOffer).
## TODO: the other event icons in the column (their modules), auto shoot item (GĐ3), bots (off in the JS).
class_name RoomScene
extends BaseNode

## cc.winSize (the visible screen)
var WIN: Vector2:
	get:
		return RoomUtil.WIN_SIZE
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
	OfferData.getInstance().setCurrType(OfferConstant.TYPE.FREEMODE)
	UnlockFeatureData.getInstance().saveCurrentLevel()  # the lobby's feature unlock popup compares with this level
	PopupRuleManager.startSession()  # the bankrupt count starts over (onEnter)
	OrbitConfig.loadDefault(WIN, WIN)
	Fish.loadConfig()
	initBackgrounds()
	syncAllChild(Res.RmScreen)
	getRootNode().mouse_filter = Control.MOUSE_FILTER_IGNORE  # the layout root (no filter = STOP) ate every click
	getRootNode().z_index = Z_LAYER  # RoomLayer's band, under the scene's broadcast / popups (see Z_LAYER)
	updateChild()
	Utility.scaleBgrToFull(imageFullBgr)
	Utility.scaleBgrToFull(imageInGame)
	_fullBgrPos = imageFullBgr.position
	_initLayers()
	initPlayers()
	initBtnsAddPlayers()
	textTimePhoenixSkillInit()
	_addItemCollecter()
	_initFeatureLayout()
	# the title I show off pops on my seat a little after entering
	get_tree().create_timer(1.75).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree():
			PersonalRecordNetworkHandler.getInstance().checkAndShowTitleDefault(ScreenMgr.SCREEN_ID.ROOM_NORMAL))
	get_tree().create_timer(1.75).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree():
			checkUnlockGuns())
	var broadcast := BroadcastLayer.new()  # RoomScene._addBroadcastLayer (on top of the room layer, under popups)
	broadcast.name = "broadcastLayer"
	broadcast.z_index = Z_BROADCAST
	add_child(broadcast)
	Sound.playSoundEffect(SoundEffects.vao_game)  # _playEnterSound
	PegasusBroadcast.broadcast()
	_playMusic()
	_room = RoomModule.getInstance()
	if PrototypeQA.enabled():
		btnChat.hide()
		btnScreenshot.hide()
	_room.addDelegate(self)
	fishManager.fish_due.connect(addFishToWave)
	myUserId = LobbyModule.getInstance().getMyUserInfo()["userId"]
	_room.myUserId = myUserId
	# onEnter: the free item trial popup (now, deferred: the screen may still be added, and on every update)
	EventBus.addListenerToNode(self, RoomModule.FREE_ITEM_TRIAL_UPDATED, func(_r): _showFreeItemTrialPopupIfPending())
	_showFreeItemTrialPopupIfPending.call_deferred()
	# GuildNetworkHandler.onGetUserFreemodeInfoResponse / onEarnScoreLeagueResponse (the room parts)
	EventBus.addListenerToNode(self, GuildConstants.EVENT_USERS_INFO_UPDATE, onGuildUsersInfoUpdate)
	EventBus.addListenerToNode(self, GuildConstants.EVENT_LEAGUE_SCORE_EARNED, onGuildLeagueScoreEarned)
	FPS.applyFreemodeFPS()  # onEnterTransitionDidFinish: the battery saver frame rate


var _skin_pearl_room_key := "%s-%s" % [str(Time.get_unix_time_from_system()), str(get_instance_id())]
var _closing := false  # _exit_tree runs: the room goes (its bots leave)


func _exit_tree() -> void:
	# the trial never resumes in another room: popup / countdown / effect go with the scene, also on a disconnect
	# or a forced leave
	if _room:
		_room.clearFreeItemTrialRuntime()
	if screenId == ScreenMgr.SCREEN_ID.ROOM_DRAGON_PALACE:
		PersonalRecordNetworkHandler.getInstance().sendPersonalRecordInfoRequest()  # DragonPalaceRoomLayer.onExit
	for c in _touchCirclePool:
		if is_instance_valid(c):
			PoolIngame.freeOrphan(c)  # out of the tree: now, not after the tree on an app kill
	_touchCirclePool.clear()
	PoolIngame.clearAll()  # the pooled fish / bullets / nets / labels... go with the room (the JS kept them app-long)
	# the bots' leave packets still reach this room: no "X vừa rời phòng" card for them (the JS notify layer went with
	# the room scene; this one is the game's, the cards showed in the lobby after leaving)
	_closing = true
	BotFreemodeManager.getInstance().removeAllBot()
	BotFreemodeManager.getInstance().clear()
	FPS.restoreFPS()  # onExit: setAnimationInterval(1 / GAME_CONFIG.MAX_FPS)
	GuildManager.POS_SPAWN_TOKEN_LEAGUE = []
	_room.removeDelegate(self)
	OfferNetworkManager.getInstance().removeDelegate(self)
	if instance == self:
		instance = null


# ──────────────────────── Free item trial (feat(free-item-trial)) ────────────────────────

## _showFreeItemTrialPopupIfPending: the choice popup while the trial is PENDING, else both trial popups go
func _showFreeItemTrialPopupIfPending() -> void:
	if not is_inside_tree():
		return
	var trial = _room.freeItemTrial if _room else null
	if trial == null or int(trial.get("state", 0)) != ProtoEnum.ingame.FreeItemTrialState.FREE_ITEM_TRIAL_STATE_PENDING:
		PopupManager.hidePopup(FreeItemTrialChoicePopup.POPUP_NAME)
		PopupManager.hidePopup(FreeItemTrialConfirmPopup.POPUP_NAME)
		return
	var options: Array = trial.get("options", [])
	if options.size() < 1:
		return
	FreeItemTrialChoicePopup.showPopup(trial)


## playFreeItemTrialGunEffect(effectData, onFinish): the selected gun flies from the popup to my gun HUD
func playFreeItemTrialGunEffect(effectData, onFinish: Callable) -> bool:
	if effectData == null or myGun == null or myGun.gun == null or not is_instance_valid(myGun.imageGun):
		return false
	var gunInfo := _room.gunPowerToGunInfo(effectData["gunPower"])
	var effectNode := Control.new()  # 180 x 140, anchor (0.5, 0.5): a zero-size node at its centre here
	effectNode.name = "freeItemTrialGunEffect"
	effectNode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var auraImageName := RoomUtil.getGunAuraBySupermode(gunInfo["gunModeId"])
	if auraImageName != "":
		var aura := Sprite2D.new()
		aura.texture = ResMgr.getFrame(auraImageName)
		aura.centered = false
		var asz := aura.texture.get_size() if aura.texture else Vector2.ZERO
		aura.offset = -Vector2(0.2 * asz.x, 0.5 * asz.y)  # anchor (0.2, 0.5)
		aura.position = Vector2(180 * 0.2 - 90, 0)
		aura.scale = Vector2.ONE * 0.7
		aura.modulate.a = 0.8
		effectNode.add_child(aura)
		var at := aura.create_tween()
		at.tween_interval(0.22)
		at.tween_property(aura, "scale", Vector2.ONE, 0.45)
		FrameAnim.play(aura, FrameAnim.names("Gun_Buff_" + str(gunInfo["gunModeId"] - 1) + "_", 3, 1, 1), 1.0 / 15, 0)
	var gunImage := TextureRect.new()  # z 1: over the aura
	gunImage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Utility.reloadImageTexture(gunImage, RoomUtil.GUN_NAME + str(_room.getGunIdImage(int(gunInfo["normalizeGunPower"]))) + ".png")
	gunImage.size = gunImage.texture.get_size() if gunImage.texture else Vector2.ZERO
	gunImage.position = -gunImage.size * 0.5
	effectNode.add_child(gunImage)
	return _playFreeItemTrialFlyEffect(effectNode, effectData["gunWorldPos"], _getFreeItemTrialGunHudWorldPos(), onFinish,
		{"targetRotation": myGun.imageGun.rotation_degrees, "targetScale": 1.0, "startScale": 0.4, "popScale": 0.55})


## the middle of the visible gun (imageGun's pivot is the cannon base at the screen edge), Cocos world
func _getFreeItemTrialGunHudWorldPos() -> Vector2:
	if myGun == null or myGun.gun == null or not is_instance_valid(myGun.imageGun):
		return Vector2.ZERO
	return GameUtils.toWorld(myGun.imageGun, Vector2(myGun.gun.getGunWidth() * 0.5, myGun.imageGun.size.y * 0.5))


## the item starts just past the muzzle so it does not cover the gun HUD
func _getFreeItemTrialItemStartWorldPos() -> Vector2:
	if myGun == null or myGun.gun == null or not is_instance_valid(myGun.imageGun):
		return Vector2.ZERO
	return GameUtils.toWorld(myGun.imageGun, Vector2(myGun.gun.getGunWidth() + 30, myGun.imageGun.size.y * 0.5))


## playFreeItemTrialItemEffect(effectData, onFinish): the free item flies into its item bar slot once the gun is on
func playFreeItemTrialItemEffect(effectData, onFinish: Callable) -> bool:
	if effectData == null or int(effectData["itemId"]) == 0 or guiSkillItemList == null or myGun == null \
			or myGun.gun == null or not is_instance_valid(myGun.imageGun):
		return false
	var itemId: int = effectData["itemId"]
	var itemNode := FreeItemTrialItemNode.create()
	itemNode.setItem(itemId)
	var trial = _room.freeItemTrial
	var expireAt: float = float(trial.get("expireAt", 0)) if trial else 0.0
	itemNode.setCountdownSeconds(maxf(0, (expireAt - RoomModule.nowMs()) / 1000.0))
	var target := guiSkillItemList.getSkillById(itemId)
	var targetWorldPos := GameUtils.getWorldPosition(target) if target else guiSkillItemList.getImageBgWorldPos()
	return _playFreeItemTrialFlyEffect(itemNode.node, _getFreeItemTrialItemStartWorldPos(), targetWorldPos, func():
			if guiSkillItemList:
				guiSkillItemList.completeFreeItemTrialReveal(itemId, true)
			if onFinish.is_valid():
				onFinish.call(),
		{"targetScale": 0.28, "startDelay": effectData.get("itemStartDelay", 0.0), "startScale": 0.5, "popScale": 0.7})


## _playFreeItemTrialFlyEffect(node, from, to (Cocos world), onFinish, options): pops with a small jump, flies in
## (0.45 s ease in-out) to the target scale / rotation, onFinish, fades out. node: a zero-size node at its centre
func _playFreeItemTrialFlyEffect(effectNode: Control, fromWorldPos: Vector2, toWorldPos: Vector2, onFinish: Callable,
		options: Dictionary = {}) -> bool:
	if not is_instance_valid(imageBgr) or effectNode == null:
		return false
	var fromPos := GameUtils.toLocal(imageBgr, fromWorldPos)
	var toPos := GameUtils.toLocal(imageBgr, toWorldPos)
	var targetScale: float = options.get("targetScale", 0.55) if options.get("targetScale", 0) else 0.55
	var startDelay: float = options.get("startDelay", 0.0)
	var startScale: float = options.get("startScale", 0.85) if options.get("startScale", 0) else 0.85
	var popScale: float = options.get("popScale", 1.15) if options.get("popScale", 0) else 1.15
	var targetRotation: float = options.get("targetRotation", 0.0)
	CCZOrder.addChild(imageBgr, effectNode, 202)  # zOrderPopup (201) + 1 in imageBgr
	effectNode.position = fromPos
	effectNode.scale = Vector2.ONE * startScale
	effectNode.modulate.a = 0.0 if startDelay > 0 else 1.0
	var t := effectNode.create_tween()
	if startDelay > 0:
		t.tween_interval(startDelay)
	t.tween_callback(func(): effectNode.modulate.a = 1.0)
	# cc.jumpBy(0.22, (35, 15), 45, 1).easing(cc.easeOut(2)) with cc.scaleTo(0.22, popScale)
	t.tween_property(effectNode, "scale", Vector2.ONE * popScale, 0.22)
	t.parallel().tween_method(func(p: float):
		var e := sqrt(p)  # easeOut(2): t^(1/2)
		effectNode.position = fromPos + Vector2(35, -15) * e + Vector2(0, -45 * 4 * e * (1 - e)), 0.0, 1.0, 0.22)
	t.tween_property(effectNode, "position", toPos, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(effectNode, "scale", Vector2.ONE * targetScale, 0.45)
	t.parallel().tween_property(effectNode, "rotation_degrees", targetRotation, 0.45)
	t.tween_callback(func():
		if onFinish.is_valid():
			onFinish.call())
	t.tween_property(effectNode, "modulate:a", 0.0, 0.08)
	t.tween_callback(effectNode.queue_free)
	return true


## the room's background, or the background skin I own and wear (fish skin of type BACKGROUND)
## Draw order (Cocos localZOrder -> Godot). z_index adds up down the tree and sorts across the whole canvas.
## The JS scene (RoomScene: cc.Scene) holds RoomLayer (z 0), then the broadcast layer (z 0, added next), then the
## popups (PopupManager.getParentForPopup = the running scene, z 0 / POPUP_ZODER...): all of RoomLayer stays under
## them. Here this node is both RoomLayer and the scene (the popups are its children at z_index >= 0), so RoomLayer
## lives in a band under 0: its layout root is at Z_LAYER and its own children at layerZ(their Cocos z) — over the
## whole layout (its HUD children keep z_index < Z_HUD_SPAN) and in the Cocos order among themselves (same z: added
## later = drawn later, like Cocos). The game frame (imageInGame: fish, bullets, seats) sits at Z_GAME in the layout
## and orders its insides with small z only (they stay under the HUD of imageBgr at 0).
const Z_LAYER := -3300  # RoomLayer's z 0: the layout root (max layerZ(2999) + its insides stays under -1)
const Z_HUD_SPAN := 200  # the layout's children (HUD, imageBgr items at 111...) stay under RoomLayer's children
const Z_BACKGROUND := Z_LAYER - 200  # firstBackground (-1): under the layout and its game frame
const Z_GAME := -100
const Z_STAR_BG := -150  # imageBgr's "n star" board, under the fish (an earlier sibling of imageInGame)
const Z_GAME_BULLETS := 3  # bullets (50) over the fish on target (49)
const Z_GAME_SEAT := 5  # seats (101)
const Z_GAME_MY_SEAT := 6  # my seat (103)
const Z_GAME_CAUGHT := 7  # caught / flying fish (102 in imageInGame)
const Z_GAME_TOP := 9  # crosshair, touch bubbles, flights: over the game, under the HUD
const Z_GAME_MEGALOT := 10  # the megalot boss on gacha (setLocalZOrder(1000) in imageInGame): over the game frame
const Z_SKILL_FX := Z_HUD_SPAN + 103 - Z_GAME  # fox / summon / eat effects (RoomLayer 103), from imageInGame
const Z_TOAST := Z_LAYER + Z_HUD_SPAN + 101  # toastNotifyMess (zOrderPlayer)
const Z_CHAT := Z_LAYER + Z_HUD_SPAN + 102  # GuiChat
const Z_FISH_BOARD := Z_LAYER + Z_HUD_SPAN + 198  # zOrderFishBoard
const Z_MY_BOARD := Z_LAYER + Z_HUD_SPAN + 199  # zOrderMyBoard
const Z_POPUP := Z_LAYER + Z_HUD_SPAN + 201  # zOrderPopup (the unlock gun popup)
const Z_HINT := Z_LAYER + Z_HUD_SPAN  # the fish hint call-out (_addHint: addChild, z 0)
const Z_RESULT := Z_LAYER + Z_HUD_SPAN + 2999  # GuiResultEndGame (GameTuning.POPUP_ZODER in RoomLayer)
const Z_BROADCAST := -1  # BroadcastLayer: a scene child after RoomLayer, under the popups


## the z_index of a RoomLayer child added with addChild(node, cocosZ) (cocosZ >= 0)
static func layerZ(cocosZ: int) -> int:
	return Z_LAYER + Z_HUD_SPAN + cocosZ


func initBackgrounds() -> void:
	var backgroundIndex := getDefaultBgrIndex()
	var skinId := ItemSet.getMine().getFishSkinByType(RoomConstants.FishType.BACKGROUND)
	if skinId >= 0:
		var config := ItemsManager.getInstance().getItemConfig(skinId)
		if ItemsManager.getInstance().getItemInventory(skinId) and config and config.getBackgroundIndex() > 0:
			backgroundIndex = config.getBackgroundIndex() - 1
	firstBackground = RoomBackground.new(backgroundIndex)
	firstBackground.name = "firstBackground"
	firstBackground.z_index = Z_BACKGROUND
	add_child(firstBackground)
	move_child(firstBackground, 0)


# ──────────────────────── Room types (map-saga/view/room: VipGold / VipPlatinum / Aquarium / DragonPalace) ────────────────────────

## per screen: the background, the music, the fish / seat scales and the room type (VipPlatinumRoomLayer extends
## VipGoldRoomLayer and keeps its getRoomType, like the JS); vip = the room the server can close (KICK_ROOM_VIP)
const ROOM_VARIANTS := {
	ScreenMgr.SCREEN_ID.ROOM_VIP: {"bgr": 5, "music": SoundEffects.soundMusic_vipmode, "map": 0.8, "hud": 0.9,
		"type": RoomConstants.ROOM_TYPE.VIP_GOLD, "vip": true},
	ScreenMgr.SCREEN_ID.ROOM_VIP_ROYAL: {"bgr": 8, "music": SoundEffects.soundMusic_vipmode, "map": 0.8, "hud": 0.9,
		"type": RoomConstants.ROOM_TYPE.VIP_GOLD, "vip": true},
	ScreenMgr.SCREEN_ID.ROOM_AQUARIUM: {"bgr": 6, "music": SoundEffects.soundMusic_aquarium, "map": 0.8, "hud": 0.8,
		"type": RoomConstants.ROOM_TYPE.AQUARIUM},
	ScreenMgr.SCREEN_ID.ROOM_DRAGON_PALACE: {"bgr": 7, "music": SoundEffects.soundMusic_dragon_palace, "map": 0.9, "hud": 0.9,
		"type": RoomConstants.ROOM_TYPE.DRAGON_PALACE},
}

var screenId: int = ScreenMgr.SCREEN_ID.ROOM_NORMAL
var _variant: Dictionary = {}


## ScreenMgr: RoomScene / VipGoldRoomScene / VipPlatinumRoomScene / AquariumRoomScene / DragonPalaceRoomScene
static func createForScreen(id: int) -> RoomScene:
	var r := RoomScene.new()
	r.screenId = id
	r._variant = ROOM_VARIANTS.get(id, {})
	return r


func getDefaultBgrIndex() -> int:
	return int(_variant.get("bgr", 0))


## _playMusic: freemode / vip / aquarium / dragon palace
func _playMusic() -> void:
	Sound.playMusic(_variant.get("music", SoundEffects.soundMusic_freemode), true)


## setLeaveTime(seconds): the VIP room closes then (KICK_ROOM_VIP) — I leave like the quit button
var _leaveTime := 0.0


func setLeaveTime(seconds: float) -> void:
	if not _variant.get("vip", false) or seconds - Time.get_unix_time_from_system() <= 0:
		return
	_leaveTime = seconds
	var t := get_tree().create_timer(seconds - Time.get_unix_time_from_system())
	t.timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree() and _leaveTime == seconds:
			onLeaveRoom())


func onLeaveRoom() -> void:
	onBtnQuitClicked()


func updateChild() -> void:
	imageBgr = ui("imageBgr")
	imageInGame = ui("imageInGame")
	imageInGame.z_index = Z_GAME
	imageFullBgr = ui("imageFullBgr")
	btnQuit = ui("btnQuit")
	btnChat = ui("btnChat")
	btnScreenshot = ui("btnScreenshot")
	ui("imageStarLevelBg").visible = false
	(ui("imageStarLevelBg") as CanvasItem).z_index = Z_STAR_BG
	Utility.reloadImageTexture(ui("imageStarLevelBg"), "room_star_level_bg.png")
	for b in [btnQuit, btnChat, btnScreenshot]:
		b.z_index = 1  # setLocalZOrder(zOrderPlayer + 1)
	checkAndSetBtnCameraVisible(true)


## fish + bullets live in imageInGame under the seats (zOrderBullet 50 < zOrderPlayer 101)
func _initLayers() -> void:
	_trailLayer = Node2D.new()  # VIP trails (zOrder 0) under the fish and the bullets
	_trailLayer.name = "trailLayer"
	imageInGame.add_child(_trailLayer)
	_fishLayer = Node2D.new()
	_fishLayer.name = "fishLayer"
	imageInGame.add_child(_fishLayer)
	_bulletLayer = Node2D.new()
	_bulletLayer.name = "bulletLayer"
	_bulletLayer.z_index = Z_GAME_BULLETS
	imageInGame.add_child(_bulletLayer)
	# reward / exp labels: RoomUtil.getLocalZOrderByFishType(FISH_COC) - 1, above the fish, under the seats
	_effectLayer = Node2D.new()
	_effectLayer.name = "effectLayer"
	# nets (NetUtil: imageInGame z 50, as the bullets) over every fish, also the one on target (z 2, zOrderFishOnTarget
	# 49): at z 0 the net of the fish I shot was drawn under it
	_effectLayer.z_index = Z_GAME_BULLETS
	imageInGame.add_child(_effectLayer)


func textTimePhoenixSkillInit() -> void:
	for n in ["textTimePhoenixSkill", "imageBgPhoenixSkill", "imageBgPegasusSkill", "imageBgTimeOverlapMamTom"]:
		if hasUi(n):
			ui(n).visible = false
	# setDefaultFont(Utility.getNumberFont()): the buff countdowns and the accumulated gold in the number font (the
	# layout's default font drew them thin)
	for n in ["textPegasusRemainTime", "textTimePhoenixSkill", "textGoldAccu"]:
		if hasUi(n) and ui(n).has_method(&"setDefaultFont"):
			ui(n).setDefaultFont(Utility.getNumberFont())
			(ui(n) as Control).clip_contents = false  # a ccui Text never clips: the taller number font was cut
			if ui(n).has_method(&"reformat"):
				ui(n).reformat()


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
		p.z_index = Z_GAME_SEAT
		imageInGame.add_child(p)
		p._setCocosPos(p.pointWait)
		p.setElementScale(getMapElementScale())
	# boss skill effects (zOderFoxEffect 103 / zOrderBgPhoenixSkill 105): above the seats
	_skillEffectLayer = Node2D.new()
	_skillEffectLayer.name = "skillEffectLayer"
	_skillEffectLayer.z_index = Z_SKILL_FX  # over the HUD (RoomLayer 103), under the boards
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
	return float(_variant.get("map", 0.8))


func getUserHudScale() -> float:
	return float(_variant.get("hud", 0.9))


func getRoomType() -> int:
	return int(_variant.get("type", RoomConstants.ROOM_TYPE.NORMAL))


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
		var botId := user.getBotId()
		if botId < 0:  # a real player takes a bot's seat
			BotFreemodeManager.getInstance().removeBot(botId)
		user.updateUserInRoom(info)
		user.setGunMine(false)
	if getNumberRealUser() > 1:
		BotFreemodeManager.getInstance().onNewUserJoinRoom()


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
		updateAttackSpeed()
		# _checkTutorial: after the 2.4 s flight intro, the tutorial (TutorialRoom) or the next feature icon
		if TutorialData.getInstance().inTutorial():
			get_tree().create_timer(2.4).timeout.connect(func():
				if is_instance_valid(self) and TutorialRoom.checkTutorial(self):
					BotFreemodeManager.getInstance().checkAddBotForTut())
		elif _iconUnlockFeature == null:
			get_tree().create_timer(2.4).timeout.connect(func():
				if is_instance_valid(self) and _iconUnlockFeature == null and myGun:
					addIconUnlockFeature())


func changeGun(gunId: int) -> void:
	if myGun == null:
		return
	myGun.changeGun(gunId)
	myGun.updateGunItemListAfterChangeGun()


func initGunItemList(gunItemList: Array, modeList: Array) -> void:
	if myGun:
		myGun.initGunItemList(gunItemList, modeList)


## the gun list is open: hide the quit / chat / camera buttons
## canShowBtnScreenshot: sharing (ShareImageModule) is not ported -> no camera button
func canShowBtnScreenshot() -> bool:
	return false


## checkAndSetBtnCameraVisible(v): the camera button when sharing works; the bottom buttons 70 apart around the centre
func checkAndSetBtnCameraVisible(v: bool) -> void:
	v = v and canShowBtnScreenshot()
	btnScreenshot.visible = v
	var btns: Array = [btnQuit] if PrototypeQA.enabled() else ([btnChat, btnQuit, btnScreenshot] if v else [btnChat, btnQuit])
	var cx := imageBgr.size.x * 0.5
	for i in btns.size():
		var b: Control = btns[i]
		var x := cx + (i - (btns.size() - 1) * 0.5) * 70.0
		b.position.x = x - b.size.x * 0.5


func UpdateChangGun(isOpen: bool) -> void:
	var visible_: bool = not isOpen and not _lockDistraction
	for b in [btnQuit, btnChat]:
		b.visible = visible_
	if PrototypeQA.enabled():
		btnChat.hide()
	checkAndSetBtnCameraVisible(visible_)
	if _iconUnlockFeature and is_instance_valid(_iconUnlockFeature):
		_iconUnlockFeature.visible = visible_


var _lockDistraction := false


## setDistractionVisible(visible): the tutorial hides the item bar, the chat / quit / camera buttons, the next feature
## icon, the item collector and the "add player" buttons; the seats can't be tapped (my avatar comes back with
## TUT_VERSION_2_CAN_CHANGE_GUN)
func setDistractionVisible(visible_: bool) -> void:
	_lockDistraction = not visible_
	if guiSkillItemList:
		guiSkillItemList.visible = visible_ and not PrototypeQA.enabled()
	btnChat.visible = visible_ and not PrototypeQA.enabled()
	checkAndSetBtnCameraVisible(visible_)
	btnQuit.visible = visible_
	for p in listPlayers:
		p.setTouchEnabled(visible_)
	if _iconUnlockFeature and is_instance_valid(_iconUnlockFeature):
		_iconUnlockFeature.visible = visible_
	if _itemCollecter:
		_itemCollecter.visible = visible_
	_setBtnAddPlayersVisible(visible_)


## _setBtnAddPlayersVisible: the invite-to-board buttons stay hidden in the port (initBtnsAddPlayers); hiding them is
## all the tutorial needs
func _setBtnAddPlayersVisible(visible_: bool) -> void:
	if visible_:
		return
	for i in range(1, 5):
		if hasUi("btnAddPlayer%d" % i):
			ui("btnAddPlayer%d" % i).visible = false


func checkHideDistraction() -> void:
	setDistractionVisible(not TutorialData.getInstance().inTutorial())


## toastNotifyMess(mess, pos, delaytime): a white label (blue outline) that floats up 30 px and goes away
func toastNotifyMess(mess: String, pos = null, delaytime: float = 0.65) -> void:
	var label := Utility.createText(mess, 30)
	Utility.setTextColor(label, Color8(255, 255, 255))
	Utility.setOutline(label, Color8(4, 43, 117), 3)
	label.name = "label"
	label.z_index = Z_TOAST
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
		if userId == myUserId:
			setBuffItemEnabled(false)


func activeBossSkill(skillID: int, userId: int, time: float) -> void:
	var user := getUserById(userId)
	if user:
		user.activeSkill(skillID, time)
		if userId == myUserId:
			setBuffItemEnabled(false)


## the lion leaves with LION_AOE; my buff items unlock (and auto use again) when no buff is left
func deactiveBossSkill(skillID: int, userId: int, _param: int = -1) -> void:
	var user := getUserById(userId)
	if user == null:
		return
	user.deactiveSkill(skillID)
	if skillID == RoomConstants.BuffId.LION_AOE:
		var lion := getLionActiveByUserId(userId)
		if lion:
			lion.disappear()
	if userId == myUserId:
		checkToUnlockBuffItems()
		if guiSkillItemList:
			guiSkillItemList.checkAutoUseAllSkillBuff()
		if _buffItemLayout:
			_buffItemLayout.checkAutoUse()
		if not user.haveBuff():
			TutorialManager.getInstance().checkPlayTipsChangeGun()


func setElectricSkillInfo(userId: int, info: SkillInfo) -> void:
	var user := getUserById(userId)
	if user:
		user.setElectricSkillInfo(info)


func setPegasusSkillInfo(userId: int, info: SkillInfo) -> void:
	var user := getUserById(userId)
	if user:
		user.setPegasusSkillInfo(info)


## attackSpeed = BASE / (1 + bonus): owned items with BONUS_ATTACKS_SPEED + the pegasus skill
func updateAttackSpeed() -> void:
	var bonus := ItemsManager.getInstance().getItemsBuffWithAttributeType(ItemConstants.ATTRIBUTE_TYPE.BONUS_ATTACKS_SPEED) / 100.0
	var pegasus := SkillInfo.getPegasusInfo(myUserId)
	if pegasus:
		bonus += pegasus.bonusAttackSpeed / 100.0
	attackSpeed = (1.0 / (1.0 + bonus)) * RoomUtil.BASE_ATTACK_SPEED


## ElectricEel.getEffectedFishes: the hit fish + every live fish (and the jackpot) within radius x board width;
## each one gets an electric line from the hit point and is electrocuted (level colour)
func getEffectedFishes(hordeId: int, pos: Vector2, info: SkillInfo) -> Array:
	if info == null:
		return []
	var ids := [hordeId]
	var radius := info.radius * WIN.x
	var lineColor := SkillInfo.getElectricColor(info.level)
	var jackpotId := JackpotInfo.getInstance().getId()
	if _jackpot and is_instance_valid(_jackpot) and jackpotId != hordeId:
		var jp := _jackpot.getPos()
		if pos.distance_to(jp) <= radius + _jackpot.getRadius():  # meow.math.collisionCircleCircle
			ids.append(jackpotId)
			_jackpot.electrocuted(lineColor)
	if hordeId == jackpotId:
		radius = WIN.x * 0.3
	for f in fishManager.liveFish:
		if f.hordeId != hordeId and PhysBody.collision2Circle(f.body, pos, radius):
			ids.append(f.hordeId)
			createElectricLine(pos, f.getPos(), lineColor)
			f.electrocuted(lineColor)
	return ids


## ElectricEel.createElectricLine: Electric2_Fx_1..4 (0.3 s loop, additive, 150 alpha) from pos stretched to the fish
func createElectricLine(pos: Vector2, fishPos: Vector2, color: Color) -> Sprite2D:
	var line := Sprite2D.new()
	line.name = "line"
	line.texture = ResMgr.getFrame("Electric2_Fx_1.png")
	if line.texture == null:
		return null
	var h := line.texture.get_size().y
	line.centered = false
	line.offset = Vector2(-line.texture.get_size().x * 0.5, -h)  # anchor (0.5, 0): it grows from pos
	line.position = toView(pos)
	line.scale = Vector2.ONE * (pos.distance_to(fishPos) / (h * 0.9))
	var angle := rad_to_deg(atan2(fishPos.y - pos.y, fishPos.x - pos.x)) - 90
	line.rotation_degrees = -angle - 17  # basicAngle; imageInGame already turns with myRotation
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	line.material = m
	line.modulate = Color(color, 150 / 255.0)
	_effectLayer.add_child(line, true)
	var frames := FrameAnim.names("Electric2_Fx_", 5, 1, 1, 1)
	FrameAnim.play(line, frames, 0.3 / frames.size(), 0)
	var t := line.create_tween()
	t.tween_interval(0.5)
	t.tween_callback(line.queue_free)
	return line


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
	initBuffItemLayout()
	guiSkillItemList.visible = not PrototypeQA.enabled()  # checkHideDistraction (no tutorial yet)


## FREEMODE items of the inventory -> the item bar
func initItemSkillListInRoom() -> void:
	if PrototypeQA.enabled():
		return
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
## (GuiBuffItemList.setAllItemEnabled = the item bar buff slots)
func checkToUnlockBuffItems() -> void:
	if myGun == null:
		return
	setBuffItemEnabled(not (myGun.haveBuff() or myGun.haveBuffGold))


func setBuffItemEnabled(enabled: bool) -> void:
	guiSkillItemList.setEnableAllSkillBuff(enabled)
	if _buffItemLayout:
		_buffItemLayout.setAllItemEnabled(enabled)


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
## JackpotInfo.freeze holds the jackpot time too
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
				var b5 := ShareBoardUtils.showBombBoard(user, ItemConstants.ITEM_ID.BOMB_5, rewardTotal)
				if b5:
					_shieldUpAntiBombFishes(b5.getLifeTime())
				user.isPlayBombX5 = false)
	else:
		var b1 := ShareBoardUtils.showBombBoard(user, ItemConstants.ITEM_ID.BOMB, rewardTotal)
		if b1:
			_shieldUpAntiBombFishes(b1.getLifeTime())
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
	var life := fish.poolLife
	get_tree().create_timer(delay).timeout.connect(func():
		if not is_instance_valid(fish) or not is_instance_valid(user) or fish.poolLife != life:
			return
		fishManager.removeFish(fish)
		fish.z_index = Z_GAME_CAUGHT
		fish.performEffectCatch(user.pointFrom, reward, toView, recycleFish.bind(fish), 1.0, user, true)
		user.updateGold(reward))


## onReceiveBombExploreBlocked: anti-bomb shields stopped it (the protect animation from the user's corner)
## EffectAntiBombLayer over the table (above the fish, in imageBgr) from that user's corner
func onReceiveBombExploreBlocked(userId: int) -> void:
	var user := getUserById(userId)
	if user == null:
		return
	if userId == myUserId:
		ItemFreemode.whenFinishUsing(ItemConstants.ITEM_ID.BOMB_5 if user.isPlayBombX5 else ItemConstants.ITEM_ID.BOMB, userId, self)
		guiSkillItemList.blockAllSkillBomb(true)
	user.isPlayBombX5 = false
	var effectLayer := EffectAntiBombLayer.create()
	imageBgr.add_child(effectLayer)  # zOrderItemSkill + 1: over the HUD (last child)
	effectLayer.position = (imageBgr.size - effectLayer.size) * 0.5  # normalized (0.5, 0.5)
	effectLayer.setChair(user._chair, myRotation != 0)
	effectLayer.play()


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
## Done: wings, bullet trails, gun skins, HUD, gems. Shield icon. The guild medal does nothing (empty branch in the JS)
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
			C.SHIELD:
				if userId == myUserId:
					user.showIconShield()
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
	var previousGunModeId := g._superModeId if g else 0  # GunModeId.NORMAL
	if g:
		g.updateSuperMode(gunMode)
	if userID == myUserId:
		EventBus.dispatchCustomEvent(CustomEvent.ON_SUPER_MODE_CHANGED)
		mySuperModeChange()
		if gunMode > 1 and g and previousGunModeId != g._superModeId:  # the effect only when the mode changes
			playEffectChangSuperMode()
		if g and previousGunModeId != g._superModeId:
			autoFireAndNotEnoughGold = 0
		EventBus.dispatchCustomEvent(CustomEvent.ON_INGAME_ZONE_INFO)


## onUserChangeGunPower(userId, gunPower, onSuperModeEffectFinished) (INGAME_CHANGE_GUN): the server's gun + super
## mode for a seat; mine plays the super mode effect only when the mode changes, the callback runs after it (at once
## without it)
func onUserChangeGunPower(userId: int, gunPower: int, onSuperModeEffectFinished: Callable = Callable()) -> void:
	var info := _room.gunPowerToGunInfo(gunPower)
	var isMe := userId == myUserId
	var previousGunModeId: int = myGun._superModeId if isMe and myGun else 0  # GunModeId.NORMAL
	var user := getUserById(userId)
	if user:
		user.updateSuperMode(info["gunModeValue"])
		if user.gunId != info["gunId"]:
			user.changeGun(info["gunId"])
	if isMe:
		var shouldPlaySuperModeEffect: bool = info["gunModeValue"] > 1 and previousGunModeId != info["gunModeId"]
		if shouldPlaySuperModeEffect:
			playEffectChangSuperMode(func():
				if onSuperModeEffectFinished.is_valid():
					onSuperModeEffectFinished.call())
		mySuperModeChange()
		if guiSkillItemList:
			guiSkillItemList.refreshFreeItemTrialUI()
		EventBus.dispatchCustomEvent(CustomEvent.ON_SUPER_MODE_CHANGED)
		EventBus.dispatchCustomEvent(CustomEvent.ON_GUN_CHANGED)
		if previousGunModeId != info["gunModeId"]:
			autoFireAndNotEnoughGold = 0  # the next out-of-gold in super mode can drop the mode by itself again
			EventBus.dispatchCustomEvent(CustomEvent.ON_INGAME_ZONE_INFO)
		if not shouldPlaySuperModeEffect and onSuperModeEffectFinished.is_valid():
			onSuperModeEffectFinished.call()


func mySuperModeChange() -> void:
	if guiSkillItemList:
		guiSkillItemList.updateItemFactor()


## EffectSuperMode (src/game/room/ui/effect/EffectSuperMode.js): the super mode background fades in, "Bản năng vô cực"
## pops, it fades out (1.35 s); show(onFinish): onFinish runs as it ends
func playEffectChangSuperMode(onFinish: Callable = Callable()) -> void:
	var bg := TextureRect.new()
	bg.name = "EffectSuperMode"
	bg.texture = load(Res.background_super_mode)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bg.texture == null:
		if onFinish.is_valid():
			onFinish.call()
		return
	var ts := bg.texture.get_size()
	bg.size = ts
	bg.pivot_offset = ts * 0.5
	bg.scale = Vector2.ONE * maxf(size.x / ts.x, size.y / ts.y)
	bg.position = size * 0.5 - ts * 0.5
	bg.modulate.a = 0
	bg.z_index = layerZ(1)  # playEffectChangSuperMode: addChild(effect, 1)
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
	t.tween_callback(func():
		if onFinish.is_valid():
			onFinish.call()
		bg.queue_free())


func setLevelUpByUserId(userId: int, newLevel: int) -> void:
	var user := getUserById(userId)
	if user:
		user.setLevel(newLevel)


func leaveRoom(userId: int) -> void:
	var user := getUserById(userId)
	if user:
		user.updateUserInRoom(null)
	if _room.guiUseItem and is_instance_valid(_room.guiUseItem) and _room.guiUseItem.isShowing():
		_room.guiUseItem.onUserLeaveRoom(userId)


# ──────────────────────── Touch / fire ────────────────────────

func onTouchEndEvent(sender: Control) -> void:
	if sender == btnQuit:
		onBtnQuitClicked()
	elif sender == btnChat:
		if isShowGuiChat:
			_room.hideGuiChat()
		else:
			_room.showGuiChat()
	elif sender == btnScreenshot:
		PopupManager.showPopupUnavailable()  # TODO: ShareImageModule


## onOk: also run after the leave request (ItemCollecter: enter the wheel)
## An active free item trial that would lose more than exitWarningRemainingSeconds (30 s by default) asks with
## FreeItemTrialConfirmPopup instead (close to its end the normal leave popup is enough)
func onBtnQuitClicked(ignoreSummary: bool = false, onOk: Callable = Callable()) -> void:
	if PrototypeQA.enabled():
		_leaveRoomAfterConfirm(true, onOk)
		return
	var leave := func(): _leaveRoomAfterConfirm(ignoreSummary, onOk)
	var trial = _room.freeItemTrial
	var warnSeconds: int = int(trial.get("exitWarningRemainingSeconds", 0)) if trial else 0
	var hasTrialWarning: bool = trial != null \
		and int(trial.get("state", 0)) == ProtoEnum.ingame.FreeItemTrialState.FREE_ITEM_TRIAL_STATE_ACTIVE \
		and float(trial.get("expireAt", 0)) > RoomModule.nowMs() + (warnSeconds if warnSeconds else 30) * 1000
	if hasTrialWarning:
		FreeItemTrialConfirmPopup.showLeave(trial, leave)
	else:
		PopupManager.showPopupConfirm("leave_zone", Localization.text("notice_confirm_leave_zone"), "emo_6.png", leave)


func _leaveRoomAfterConfirm(ignoreSummary: bool = false, onOk: Callable = Callable()) -> void:
	_room.sendIngameLeaveZone(ignoreSummary)
	if onOk.is_valid():
		onOk.call()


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
## out of gold: super mode off, a cheaper gun, else the bankrupt popup (_checkGoldBeforeFire)
func _onTouchBegan(screen: Vector2) -> bool:
	if myGun == null:
		return false
	var location := _toLogic(screen)
	if isShowGuiChat:
		_room.hideGuiChat()
	if myGun.isShowSelectGun:
		myGun.setShowSelectGun(false)
	if myGun.useHongTam:
		if jackpotIsAvailableHit() and _jackpot.isTouchOn(location):
			showFishSpriteHongTam(myGun.getFishTarget(), false)
			resetAutoFire(AUTO_FIRE_TYPE.AUTO_AIM)
			myGun.setFishTarget(_jackpot)
			showFishSpriteHongTam(_jackpot, true)
			showSpriteHongTam(myGun, location, false)
			myGun.rotateGun(location)
			return true
		var fish := selectFishTarget(location)
		var oldFish = myGun.getFishTarget()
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
	_createTouchBubble(location, 0.4, 0.65)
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
## (no fish to continue: the jackpot while it can be hit, then the best fish). TODO(GĐ3): auto shoot priorities
func autoSelectFishTarget() -> void:
	var fish: Fish = null
	if _isAutoUseTracker and _lastTrackingFishId >= 0:
		fish = fishManager.getFishByHordeId(_lastTrackingFishId)
		_lastTrackingFishId = -1
	if fish == null:
		if jackpotIsAvailableHit():
			myGun.setFishTarget(_jackpot)
			typeAutoFire = AUTO_FIRE_TYPE.AUTO_AIM
			targetAutoFire = _jackpot.getTrackerPos()
			showFishSpriteHongTam(_jackpot, true)
			showSpriteHongTam(myGun, targetAutoFire, false)
			return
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
		var fish = myGun.getFishTarget()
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
		if myGun and not myGun.canFire():
			if myGun.isStunTime:
				_notifyStun()
			elif typeAutoFire == AUTO_FIRE_TYPE.AUTO_AIM:
				_checkGoldBeforeFire(false)
			return
		fire(targetAutoFire)


## RoomScene.fire(target): my gun turns, recoils and shoots when allowed; the locked fish goes with the shot
## out of gold: a cheaper gun (getGunIdEnoughCurrGold). TODO(GĐ3): auto shoot item
func fire(target: Vector2) -> void:
	if myGun == null or not myGun.canFire():
		return
	if is_instance_valid(_skinPuzzleIcon) and not myGun.havePhoenixBuff() and not _checkGoldBeforeFire(false):
		return
	if typeAutoFire == AUTO_FIRE_TYPE.AUTO_AIM:
		myGun.rotateGun(target)
	myGun.runEffectFire(target)
	var b := genBullet(myGun, target, true)
	_stats["fire"] += 1
	if typeAutoFire == AUTO_FIRE_TYPE.TOUCH_MOVE:  # touchBubblePool.get(target) in imageBgr at z 0: under the fish
		PoolIngame.getTouchBubble(toView(target), _trailLayer)
	Event35Manager.getInstance().getData().addBullet(1)  # each of my shots fills the Event35 bar
	TutorialRoom.onPlayerFire()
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
	var t := Time.get_ticks_usec()  # DebugOverlay.addPart: the [FrameLog] parts of a shot
	var b := PoolIngame.getBullet(gun.gunId)  # BulletManager.getBullet: bulletPool.get
	_bulletLayer.add_child(b)
	t = DebugOverlay.addPart(&"gbPool", t)
	var lockFish = null  # a fish or the jackpot
	if is_mine:
		if gun.useHongTam:
			lockFish = gun.getFishTarget()
	else:
		if hordeId >= 0:
			if not gun.useHongTam:
				gun.activeItemHongTam()
			var fish = fishManager.getFishByHordeId(hordeId)
			if _jackpot and is_instance_valid(_jackpot) and hordeId == _jackpot.hordeId:
				fish = _jackpot  # their tracker on the jackpot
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
		t = DebugOverlay.addPart(&"gbTarget", t)
		gun.runEffectFire(target)
		t = DebugOverlay.addPart(&"gbGunEffect", t)
	b.setup(gun.gunId, gun.userInfo["userId"], gun.getHeadPoint(target), target, getMapElementScale())
	b.setFishTarget(lockFish)
	b.botId = gun.getBotId()
	b.power = int(gun.userInfo.get("gunPower", 0))
	b.trailParent = _trailLayer
	b.toView = toView
	t = DebugOverlay.addPart(&"gbSetup", t)
	b.powerUp(gun._superModeId)
	b.updateTypeTrail(gun.bulletVIPType)
	b.createTrail()
	t = DebugOverlay.addPart(&"gbTrail", t)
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
	b.set_costume_element(gun.gun.get_costume_skin())
	if is_mine:
		b.catchable = true
		b.id = _bulletIdCounter
		_bulletIdCounter += 1
		b.onSendHit = func(bullet: Bullet): _room.cmdSendIngamePiranhaSkill(bullet.id, bullet.hitIDs)
	b.updateView(toView)  # a pooled bullet is not drawn one frame where its last life ended
	bullets.append(b)
	_bulletsAdded += 1
	DebugOverlay.addPart(&"gbRest", t)
	return b


## RoomScene.update: freeze / wave clock -> fish paths + collisions + aim lines -> bullets -> auto fire -> views
func _process(dt: float) -> void:
	var t := Time.get_ticks_usec()  # DebugOverlay.addPart: the [FrameLog] parts
	if _hint and _hint.visible:  # update: the call-out follows its fish (_getHintPosition)
		_hint.global_position = _getHintPosition()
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
	_updateGoldToadSum(dt)
	_updateHint(dt)
	_updateBots(dt)
	if _room.megalotInfoTicking:
		_room.checkAndRequestBossInfoInterval()
	t = DebugOverlay.addPart(&"misc", t)
	_bulletSnapAt = -1  # checkCollision: this frame's bullets
	var i := fishManager.liveFish.size() - 1
	while i >= 0:
		var fish := fishManager.liveFish[i]
		if not isFreeze and not fish.updateClock(fishManager.currentTime):
			_removeFish(fish)
		else:
			checkCollision(fish)
		i -= 1
	t = DebugOverlay.addPart(&"fishClockHit", t)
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
	t = DebugOverlay.addPart(&"bulletMove", t)
	if _selectFishTimer:
		_updateSelectFish()
	autoFire(dt)
	t = DebugOverlay.addPart(&"autoFire", t)
	var viewRect := _fishViewRect()
	for fish in fishManager.liveFish:
		fish.updateView(fishManager.currentTime, toView)
		fish.updateCulling(viewRect)
	t = DebugOverlay.addPart(&"fishView", t)
	for b in bullets:
		b.updateView(toView)
	DebugOverlay.addPart(&"bulletView", t)


## the dotted line from each tracking seat to its fish
func _updateLineTargets() -> void:
	for p: GuiUserInRoom in listPlayers:
		if not p.isReady or not p.useHongTam:
			continue
		var line := _lineFor(p._chair)
		var fish = p.getFishTarget()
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


## the bullets one fish is tested against: one copy a frame (a bullet removed by a hit is no longer valid), taken
## again when a bullet was fired since (the same bullets as a copy per fish)
var _bulletSnap: Array[Bullet] = []
var _bulletSnapAt := -1
var _bulletsAdded := 0


func checkCollision(fish: Fish) -> void:
	if not fish.isAlive():
		return
	if _bulletSnapAt != _bulletsAdded:
		_bulletSnap.assign(bullets)
		_bulletSnapAt = _bulletsAdded
	# the broad test of PhysBody.collision2Circle / collision3Circle inline: most bullet / fish pairs are far apart
	var body := fish.body
	var bx := body.position.x
	var by := body.position.y
	var br := body.radius * body.scale
	for b in _bulletSnap:
		if not b.isValid:
			continue
		var dx := b.posX - bx
		var dy := b.posY - by
		var rr := br + b.radius
		if dx * dx + dy * dy > rr * rr:
			continue
		if b.fishTarget != null and b.fishTarget == _jackpot:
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
				if has_hit and b.botId:
					BotFreemodeManager.getInstance().onBulletBotCollision(fish.hordeId, b.power, b.botId)
			elif b.fromElectricEel:
				has_hit = true
				if b.botId:
					BotFreemodeManager.getInstance().onBulletBotCollision(fish.hordeId, b.power, b.botId)
				var fishIds := getEffectedFishes(fish.hordeId, fish.getPos(), b.electricSkillInfo)
				if b.userId == myUserId and myGun and myGun.hasSkill(RoomConstants.BuffId.ELECTRIC_EEL):
					_room.cmdSendIngameShockwaveSkill(b.id, fishIds)
			else:
				has_hit = true
				if b.catchable:
					b.catchable = false
					_room.cmdSendIngameFire(fish.hordeId, 1, b.id)
					Sound.playSoundEffect(SoundEffects.hit)
				elif b.botId:
					BotFreemodeManager.getInstance().onBulletBotCollision(fish.hordeId, b.power, b.botId)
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
		var fish = myGun.getFishTarget()
		if fish:
			_lastTrackingFishId = fish.hordeId if fish is Fish else -1  # re-used tracker aims at the same fish
			showFishSpriteHongTam(fish, false)
		myGun.setFishTarget(null)
	else:
		_lineFor(user._chair).visible = false
		var mine = myGun.getFishTarget()
		var fish = user.getFishTarget()
		if fish and fish != mine:
			showFishSpriteHongTam(fish, false)


## showFishSpriteHongTam(fish, show, location): the marker on the fish (location = touched board point)
func showFishSpriteHongTam(fish, b: bool, location = null) -> void:
	if fish == null or not is_instance_valid(fish):
		return
	fish.showSpriteHongTam(b, location)
	fish.z_index = 2 if b else fish.getBaseZIndex()  # zOrderFishOnTarget: over the other fish, under the bullets (Z_GAME_BULLETS)


## showSpriteHongTam(gun, pos, show): the free crosshair of a seat (no fish locked), spinning and pulsing
func showSpriteHongTam(gun: GuiUserInRoom, pos, b: bool) -> void:
	var s: Sprite2D = spriteHongTam.get(gun._chair)
	if b:
		if s == null:
			s = Sprite2D.new()
			s.name = "sprite"
			s.texture = ResMgr.getFrame("common_icon_HongTam.png")
			s.z_index = Z_GAME_TOP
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
	resetStarBoardInGame(cmd.starInRoom)  # RoomModule.updateChannel
	users.clear()
	for u in cmd.userList:
		users[u["userId"]] = u
		_room.sendGetPlayerProfile(u["userId"])  # sendGetPlayersProfile(cmd.userIds): me too (my interact profile tab)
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
		_room.sendGetPlayerProfile(u["userId"])


func onUserChangeGun(cmd: RoomPackets.CmdReceiveIngameChangeGun) -> void:
	if cmd.userId == myUserId:  # mine: the gun if it differs, then the item costs of the new gun (mySuperModeChange)
		var gunId := _room.getGunClientID(cmd.gunPower)
		if myGun and myGun.gunId != gunId:
			myGun.changeGun(gunId)
		mySuperModeChange()
		return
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
		var info: Dictionary = cmd.myCurrInfo
		if not _room.ignoreGuiSummary and not info.is_empty() and info.get("exp", -1) >= 0:
			showGuiResultEndGame(info["gold"], info["exp"], info.get("expBonus", 0), info.get("rankingScore", 0),
				info.get("guildPointBonus", 0))
		else:
			ScreenMgr.goToLobby()
		_room.ignoreGuiSummary = false
		if cmd.reason != "":
			GuiSystemToast.showSystemToast(cmd.reason)
	else:
		users.erase(cmd.userId)
		leaveRoom(cmd.userId)
		var leaveName: String = cmd.userName if cmd.userName != "" else str(cmd.userId)
		if not _closing:
			NotificationLayer.getInstance().notifyLeaveRoom(leaveName, cmd.avatar)


var jackpotData = null  # the jackpot horde of the wave


func onHordes(cmd: RoomPackets.CmdReceiveIngameGetHordes) -> void:
	if cmd.getError() != 0:
		return
	if cmd.isNewWave:
		JackpotInfo.getInstance().setId(-1)
		onNewWave()
	if cmd.jackpot != null:
		jackpotData = cmd.jackpot
		# appear time in wall-clock seconds, + the remaining freeze of the wave
		var freezeRemain := 0.0
		if cmd.extendedTime > 0 and cmd.beginFreeze >= 0:
			freezeRemain = getRemainFreeze(cmd.beginFreeze, cmd.waveDt / 1000.0)
		var info := JackpotInfo.getInstance()
		info.setId(cmd.jackpot["hordeId"])
		info.setAppearTime(cmd.jackpot["appearSecond"] - fishManager.currentTime + JackpotInfo.now() + freezeRemain)
		updateShowJackpot()
	if cmd.isNewWave:
		fishManager.removeAllTempFishNewWave()
		for f in fishManager.resetAllLiveFishToNewGame():
			recycleFish(f)  # resetAllLiveFish: fishTypePool.put
		var waveDt: float = cmd.waveDt / 1000.0
		# joined during a freeze: the fish stay frozen for what is left, the wave clock skips the frozen part
		if cmd.extendedTime > 0 and not isFreeze:
			if cmd.beginFreeze >= 0:
				var remain := getRemainFreeze(cmd.beginFreeze, waveDt)
				if remain > 0:
					freeze(remain)
				waveDt -= cmd.extendedTime - remain
			elif waveDt >= cmd.extendedTime:
				waveDt -= cmd.extendedTime
		fishManager.startCountTime(waveDt)
	for fd in cmd.fishList:
		if fd["appearSecond"] <= fishManager.currentTime:
			addFishToWave(fd)
		else:
			fishManager.addFishDataToTemp(fd)
	for p in cmd.playerList:
		if p["userId"] == myUserId:
			_room.guiUsingItemUpdateRoseAmount(p["roseAmount"], p["roseBonusAt"])
			break


## RoomModule.getRemainFreeze: the freeze started at beginFreeze (wave s) lasts the freeze item's time (TIME_FREEZE_ONE)
func getRemainFreeze(beginFreezeSec: float, joinTime: float) -> float:
	if beginFreezeSec <= 0:
		return 0.0
	return beginFreezeSec + float(LobbyModule.getInstance().getInventoryItem(ItemConstants.ITEM_ID.FREEZE).get("time", 0)) - joinTime


## receiveOpenFire: other players' bullets; everyone's gold
func onOpenFire(cmd: RoomPackets.CmdReceiveIngameOpenFire) -> void:
	var user := getUserById(cmd.userId)
	if user == null:
		return
	var t0 := Time.get_ticks_usec()
	user.accumulateExpPoint(cmd.exp)
	DebugOverlay.addPart(&"ofExp", t0)
	if cmd.userId == myUserId:
		# receiveOpenFireByMe: the server's gun / mode win (a refused change)
		user.updateSuperMode(cmd.gunMode)
		var gunId := _room.getGunClientID(cmd.gunPower)
		if user.gunId != gunId:
			user.changeGun(gunId)
		updateGoldFromServer(cmd.gold)
		_room.sendGetMegalotBossInfoWhenUserFire()
		return
	if user.inEffectShowWing or not user.isReady:
		return
	genBullet(user, cmd.target, false, cmd.hordeId)
	var t := Time.get_ticks_usec()
	if not user.havePhoenixBuff():
		var lion := getLionActiveByUserId(cmd.userId) if user.haveLionBuff() else null
		user.setGoldTotal(cmd.gold - (lion.getGold() if lion else 0.0))
	DebugOverlay.addPart(&"ofGold", t)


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
	if isJackpot and res.get("lionHordeId", 0) > 0:
		_catchJackpotByLion(user, res)  # the lion check comes first in receiveFireMsg
		return
	if isJackpot and res["amountDead"] > 0:
		_catchJackpotByUserInRoom(user, res["gold"], res["reward"])
		if res["userId"] == myUserId:  # collectTokenFunction at the screen centre
			_record_skin_pearl_boss(RoomConstants.FishType.JACKPOT, int(res["hordeId"]))
			_collectEvent15Tokens(_getEvent15Accum(RoomConstants.FishType.JACKPOT, res["reward"]), WIN * 0.5)
			_checkCollectGuildLeagueToken(RoomConstants.FishType.JACKPOT, WIN * 0.5)
		return
	var fish := fishManager.getFishByHordeId(res["hordeId"])
	if fish == null:
		return
	var isMe: bool = res["userId"] == myUserId
	if res["amountDead"] <= 0:
		if res["prize"] > 0 and res["hitRate"] > 0:
			fish.setScaleFactor(res["prize"], res["hitRate"])
		if fish.type == RoomConstants.FishType.FISH_COC:
			_onGoldToadHit(user, fish, res, isMe)
		return
	if res.get("lionHordeId", 0) > 0:
		_processLionCatchFish(fish, res)  # caught by a lion: the gold goes to its board
		return
	var reward: float = res["reward"]
	var FT := RoomConstants.FishType
	if not fish.type in [FT.THUNDER_CAT, FT.LION, FT.WHEEL_BOSS]:
		showRewardEff(reward - res["goldBonus"], res["goldBonus"], fish.getPos())
	showExpEff(res["userId"], res["exp"] + user.getAccomulateExpPoint(), fish.getPos())  # + the shots' exp
	_checkAndAddParticleBigReward(reward, fish)
	var fishType := fish.type
	var board := catchFish(user, fish, reward)
	if board and float(res.get("bonusPercent", 0)) > 0 and board.has_method(&"setBonusPercent"):
		board.setBonusPercent(res["bonusPercent"], fishType)
	if isMe:
		onFishCaught(fishType, int(res["hordeId"]))
		var e15 := _getEvent15Accum(fishType, reward)
		var tokenPos := _cocosWorldOf(fish)
		if board and not board._hideCallback.is_valid():  # collectTokenFunction(tokenPos, board) when the board hides
			board.setHideCallback(func():
				if is_instance_valid(self):
					_collectEvent15Tokens(e15, tokenPos)
					_checkCollectTokenFromBoss(board)
					_checkCollectGuildLeagueToken(fishType, tokenPos))
		elif board == null:
			_collectEvent15Tokens(e15, tokenPos)
			_checkCollectGuildLeagueToken(fishType, tokenPos)
	if fishType in [FT.THUNDER_CAT, FT.LION]:
		return  # fishNotUpdateGoldRightNow: the skill / board brings the gold
	if isMe and DragonGachaLayer.isDragonGacha(fishType):
		_dragonGachaGold = reward  # paid when my dragon gacha ends
		_isDragonGachaGoldFromLion = false
		_dragonGachaHordeId = res["hordeId"]
		return
	if isMe and fishType == FT.WHEEL_BOSS:
		_turtleBossGold = reward  # paid when my wheel stops
		_isTurtleBossGoldFromLion = false
		_turtleBossHordeId = res["hordeId"]
		return
	if isMe and fishType == FT.MEGALOT:
		_megalotGachaGold = reward  # paid when my megalot gacha ends (not shown twice meanwhile)
	if not isMe:
		user.setGoldTotal(res["gold"])  # setUserGoldTotal
	else:
		_stats["dead"] += 1
		_stats["rewardSum"] += reward
		var numSkill := user.getNumSkill()
		var hasBuffNotLion := numSkill > 1 or (numSkill == 1 and not user.haveLionBuff())
		if hasBuffNotLion:
			addBuffGold(reward)
		user.updateGoldBK(_getClientDisplayGold(res["gold"]))  # without the gacha gold still to come / lion / pegasus


## EffectUtils.catchFish: skill bosses play their "eat" effect and give the skill, boss fish show their reward board,
## the others fly to the shooter's cannon
## the dragon's hordeId waits for its BoardInfo (cacheShareBoardHordeId); the golden mermaid board follows its skin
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
			fish.disappear(true, recycleFish.bind(fish))
			user.activeSkill(B.PHOENIX, 0)
		T.FISH_FOX:
			Sound.playSoundEffect(SoundEffects.fox_dead)
			fish.dead(recycleFish.bind(fish))
			if not user.haveFoxBuff():
				EffectEatAura.fox(self, user)
			user.activeSkill(B.FOX, 0)
		T.PIRANHA:
			fish.disappear(true, recycleFish.bind(fish))
			if not user.hasSkill(B.PIRANHA):
				EffectEatAura.piranha(self, user)
			user.activeSkill(B.PIRANHA, 0)
			Sound.playSoundEffect(SoundEffects.an_ca_ho)
		T.ELECTRIC_EEL:
			fish.disappear(true, recycleFish.bind(fish))
			if not user.hasSkill(B.ELECTRIC_EEL):
				EffectEatElectricEel.create(self, user)
			user.activeSkill(B.ELECTRIC_EEL, 0)
		T.PEGASUS_WHITE, T.PEGASUS_SKY, T.PEGASUS_DIVINE:
			fish.disappear(true, recycleFish.bind(fish))
			if not user.hasSkill(B.PEGASUS):
				EffectEatPegasus.create(self, user, Callable(), fish.type)
			if user.isMe():
				resetPegasusBuffGold()
			user.activeSkill(B.PEGASUS, 0)
		T.LION:
			var uid: int = user.userInfo["userId"]
			_activeLions[uid] = fish
			(fish as Lion).onCatch(reward, uid, LobbyLayer.getDisplayName(user.userInfo), str(user.userInfo.get("avatar", "")))
		T.THUNDER_CAT:
			# it waits for the server's THUNDER_CAT_SKILL: catch animation, shock, then the flight to the cannon
			_caughtThunderCats.append(fish)
			_thunderCatBoardHordeIds[user.userInfo["userId"]] = fish.hordeId
			(fish as ThunderCat).setCallback(func():
				if is_instance_valid(fish) and is_instance_valid(user):
					fish.performEffectCatch(user.pointFrom, reward, toView, recycleFish.bind(fish), 1.0, user))
		T.DRAGON:
			if user.userInfo:
				cacheShareBoardHordeId(user.userInfo["userId"], fish.type, reward, fish.hordeId)
			fish.dead(recycleFish.bind(fish))
			Sound.playSoundEffect(SoundEffects.explosion_phoenix)
		T.FISH_TIENCAVANG, T.OCTOPUS_MERMAID, T.DRAGON_MERMAID, T.MERMAID_UNICORN, T.FESTIVAL_FISH, T.FISH_CATHANTAI, \
				T.GOLDEN_CARP, T.FISH_COC, T.KING_DRAGON, T.MINI_JACKPOT:
			board = ShareBoardUtils.showShareBoard(self, user, fish.type, reward, -1, fish.hordeId,
				fish.skinId if fish.type == T.FISH_TIENCAVANG else 0)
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
	fish.z_index = Z_GAME_CAUGHT
	fish.performEffectCatch(user.pointFrom, reward, toView, recycleFish.bind(fish), 1.0, user)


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
	_effectLayer.add_child(textGold, true)
	textGold.position = toView(position_)
	_floatUp(textGold, 225 / 255.0, PoolIngame.putLabelRewardBm)
	if goldBuff > 0:
		var textGoldBuff := _rewardLabel("+" + RoomUtil.numberToStr(goldBuff))
		textGoldBuff.name = "textGoldBuff"
		textGoldBuff.modulate = Color.GREEN
		_effectLayer.add_child(textGoldBuff, true)
		var w0 := (textGold.get_child(0) as Label).get_minimum_size().x * textGold.scale.x
		var w1 := (textGoldBuff.get_child(0) as Label).get_minimum_size().x * textGoldBuff.scale.x
		# right of "+gold" as seen: on the turned board (top seats) the other side in board space
		var side := -1.0 if myRotation != 0 else 1.0
		textGoldBuff.position = textGold.position + Vector2((w0 * 0.5 + w1 * 0.5 + 5) * side, 0)
		_floatUp(textGoldBuff, 210 / 255.0, PoolIngame.putLabelRewardBm)


## showExpEff(userId, exp, position): "+exp" with the exp icon, 50 px under the fish, floats up
func showExpEff(_userId: int, exp: float, position_: Vector2) -> void:
	var textExp := PoolIngame.getLabelExp(exp)  # labelExpPool.get(exp)
	textExp.name = "textExp"
	_effectLayer.add_child(textExp, true)
	textExp.position = toView(position_ + Vector2(0, -50 if myRotation == 0 else 50))
	_floatUp(textExp, 225 / 255.0, PoolIngame.putLabelExp)


## labelRewardBmPool.get(str): cc.LabelBMFont(str, res.font.reward_coin), scale 0.5
func _rewardLabel(text: String) -> Control:
	return PoolIngame.getLabelRewardBm(text)


## scaleTo(1.0, 1.0) + moveBy(1.0, (0, 30)) then fadeOut(0.3), back to its pool; the board turn keeps it upright
func _floatUp(node: Control, alpha: float, putBack: Callable) -> void:
	node.scale = Vector2(0.5, 0.5)
	node.modulate.a = alpha
	node.rotation_degrees = myRotation
	var t := PoolIngame.trackTween(node, node.create_tween())
	t.tween_property(node, "scale", Vector2.ONE, 1.0)
	var dmove := 30.0 if myRotation == 0 else -30.0  # Cocos up; reversed on the turned board so it goes up on screen
	t.parallel().tween_property(node, "position", node.position + Vector2(0, -dmove), 1.0)
	t.tween_property(node, "modulate:a", 0.0, 0.3)
	t.tween_callback(putBack.bind(node))


func addFishToWave(fish_data: Dictionary) -> void:
	# the Megalot fish spawns only when the server confirms its jelly (MegalotBossModule)
	if fish_data["fishId"] == RoomConstants.FishType.MEGALOT:
		_room.sendCheckMegalotSpawnValid(fish_data)
		return
	spawnFish(fish_data)


## FishManager.addFishByType: fishTypePool.get(type) (FishManager.createNewFishByType when its pool is empty)
## setPath places and turns the node at once (Fish.js setPos / setRotation): it is drawn there from its first frame,
## even when it spawns after this frame's update (a fresh node at (0, 0), a pooled one where its last life ended)
func spawnFish(fish_data: Dictionary) -> void:
	var fish := PoolIngame.getFish(int(fish_data["fishId"]))
	_fishLayer.add_child(fish)
	fish.setup(fish_data, getMapElementScale(), fishManager.currentTime)
	fishManager.addToLiveFish(fish)
	onFishAppear(fish)
	fish.updateView(fishManager.currentTime, toView)
	fish.updateCulling(_fishViewRect())


## onFishAppear(fish): it appears; the tutorial's quest fish gets its crosshair / "catch me" (also from
## RoomModule.checkFishAlive for a fish already swimming)
func onFishAppear(fish: Fish) -> void:
	if fish == null:
		return
	fish.appear()
	TutorialRoom.onFishAppear(fish)


## NetUtil.spawnNet: the net opens where the bullet hit; phoenix / fox (3 nets) / piranha pictures
## lion bullets net where the tracker would aim (getPosAutoFire2); EVENT_SUN trails open a star_net particle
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
	var nets: Array[Node2D] = []
	if bulletType == RoomUtil.ID_FOX_BULLET:
		for off in [Vector2(0, 30), Vector2(-30, -30), Vector2(30, -30)]:
			nets.append(_createNet(bulletType, p + off * netScale))
	elif bulletType == RoomUtil.ID_LION_BULLET and _fish:
		var lp = _fish.getPosAutoFire2(_rect)  # RoomScene.getTargetPositionByFish
		nets.append(_createNet(bulletType, lp if lp != null else _fish.getPos()))
	elif b.typeTrail == ItemConstants.ITEM_ID.EVENT_SUN:
		var star := CCParticleSystem.create(Res.star_net_plist)
		star.name = "starNet"
		star.setAutoRemoveOnFinish(true)
		star.blendDst = 1  # setBlendAdditive(true)
		star._updateBlend()
		_effectLayer.add_child(star, true)
		star.position = toView(p)
		nets.append(star)
	else:
		var net := _createNet(bulletType, p)
		if b.fromPiranha:
			net.texture = ResMgr.getFrame("piranha_net.png")
		nets.append(net)
	for n in nets:
		b.apply_costume_to_effect(n)
		n.scale = Vector2.ONE * netScale
		n.rotation_degrees = myRotation


## NetUtil.createNet: spawn(fadeOut(0.5), scale 1.4 -> 0.9 -> 1.1 (fox 1.2 -> 0.7 -> 0.9)) x Bullet.SCALE_VALUE * netScale
## (netPool.get / put)
func _createNet(bulletType: int, p: Vector2) -> Sprite2D:
	var net := PoolIngame.getNet(bulletType)
	Bullet.Element.apply_visual(net, "")
	net.position = toView(p)
	_effectLayer.add_child(net)
	var s := 0.8 * getMapElementScale()
	var steps := [1.2, 0.7, 0.9] if bulletType == RoomUtil.ID_FOX_BULLET else [1.4, 0.9, 1.1]
	var t := PoolIngame.trackTween(net, net.create_tween())
	for k in steps:
		t.tween_property(net, "scale", Vector2.ONE * k * s, 0.1 * s)
	var f := PoolIngame.trackTween(net, net.create_tween())
	f.tween_property(net, "modulate:a", 0.0, 0.5)
	f.tween_callback(PoolIngame.putNet.bind(net))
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
	if not b.costume_element.is_empty():
		net.modulate = Color(1, 1, 1, 150 / 255.0)
		b.apply_costume_to_effect(net)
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


## BulletManager.removeBullet: bulletPool.put
func _removeBullet(b: Bullet) -> void:
	b.removeTrail()
	b.isValid = false
	bullets.erase(b)
	PoolIngame.putBullet(b)


## removeFishIdxAndPutToPool: the fish's path ended
func _removeFish(fish: Fish) -> void:
	recycleFish(fish)


## fishTypePool.put(fish) once it is gone (path end, catch flight / fade over, new wave): the guns, bullets and the
## hint that still point at it let it go (a pooled fish comes back as another fish)
func recycleFish(fish: Fish) -> void:
	if not is_instance_valid(fish) or PoolIngame.isPooled(fish):
		return
	fishManager.removeFish(fish)
	for p: GuiUserInRoom in listPlayers:
		if is_instance_valid(p) and p.fishTarget == fish:
			p.setFishTarget(null)
	for b in bullets:
		if b.fishTarget == fish:
			b.fishTarget = null
	if _hintFish == fish:
		_hintFish = null
	PoolIngame.putFish(fish)


# ──────────────────────── Helpers ────────────────────────

## the visible rect in the fish layer's space (its turn / the screen shake included): Fish.updateCulling
func _fishViewRect() -> Rect2:
	return _fishLayer.get_global_transform_with_canvas().affine_inverse() * get_viewport().get_visible_rect()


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
## (the SHIP skin and setJackpotType SMALL / BIG only matter for JackpotShip, which getJackpotSkin never picks)
func showJackpot() -> void:
	if _jackpot == null:
		var skin := JackpotInfo.getInstance().getSkin()
		_jackpot = JackpotSpine.new(myRotation, skin) if JackpotSpine.CONFIG.has(skin) else JackpotCrab.new(myRotation)  # Jackpot.create(skin)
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
	# ItemsManager.onNewWaveFreemode: a new wave allows the summon again
	EffectSummonBoss.CURRENT_USING = 0
	if guiSkillItemList:
		guiSkillItemList.blockItem(ItemConstants.ITEM_ID.SUMMON_BOSS, EffectSummonBoss.checkCanUse())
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
		FreemodeData.getInstance().catchFish(RoomConstants.FishType.JACKPOT, 1)


## updateFishes jackpot part: bullets (no target) hit the crab circle; mine send FIRE on the jackpot horde
func _checkJackpotCollision() -> void:
	_updateJackpotWatch()
	if not jackpotIsAvailableHit():
		return
	var jp := _jackpot.getPos()
	var jr := _jackpot.getRadius()
	var jid := JackpotInfo.getInstance().getId()
	for b in bullets.duplicate():
		if not b.isValid or (b.haveTarget() and b.getFishTarget() != _jackpot):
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
## (PopupRuleManager.popupBankrupt: offers / daily support gold / shop, as far as those modules are ported)
func _checkGoldBeforeFire(fromTouch: bool) -> bool:
	if myGun == null or myGun.userInfo == null:
		return false
	var x := 2 if myGun.isUsingItem(ItemConstants.ITEM_ID.SPEED_UP) else 1
	var spentGold := myGun.getPower() * x
	if myGun.getCurrentTotalUserGold() >= spentGold:
		return true
	if myGun.getSuperModeId() >= 1:
		# auto aim asks once (autoFireAndNotEnoughGold), a touch every time
		if fromTouch or autoFireAndNotEnoughGold == 0:
			if not fromTouch:
				autoFireAndNotEnoughGold = 1
			_room.changeSuperMode(RoomConstants.GunModeId.NORMAL)
		return false
	var tempGunId := getGunIdEnoughCurrGold(x)
	if tempGunId >= 0:
		if _room.doChangeGun(tempGunId):
			return false
		return fromTouch
	if DailyModule.getInstance().canReceiveGoldSupport():
		if _turtleBossGold <= 0:  # the turtle wheel gold still to come
			PopupRuleManager.popupBankrupt()
	else:
		var my := LobbyModule.getInstance().getMyUserInfo()
		my["gold"] = myGun.getRawTotalUserGold()
		PopupRuleManager.popupBankrupt()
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
	if PrototypeQA.enabled():
		return
	_itemCollecter = ItemCollecter.new()
	_itemCollecter.z_index = layerZ(0)  # addChild(this._itemCollecter): over the layout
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
## the item card on the notification layer
func onItemCollected(itemID: int, itemAmount: float) -> void:
	FreemodeData.getInstance().collectItem(itemID, itemAmount)
	NotificationLayer.getInstance().notifyItemCollected(itemID, itemAmount)


func setItemCollecterVisible(v: bool) -> void:
	if _itemCollecter:
		_itemCollecter.visible = v


func setGuiSkillItemListVisible(v: bool) -> void:
	if guiSkillItemList:
		guiSkillItemList.visible = v and not PrototypeQA.enabled()


## JACKPOT_INFO: the accumulated gold moves the milestones (reset = a new round)
func onJackpotInfoResponse(r) -> void:
	if r == null or r.accGold <= 0:
		return
	if r.isAccReset:
		resetMilestone(r.accGold)
	else:
		setMilestoneScore(r.accGold)


# ──────────────────────── Megalot gacha gold ────────────────────────

var _megalotGachaGold := 0.0
var _isMegalotGachaGoldFromLion := false


## updateGoldFromServer: my gold from OPEN_FIRE without what the running gachas will still give
## with a buff the pegasus board takes the server gold when nothing is left to show; the gacha gold still to come
## (turtle wheel / dragon / megalot) is not shown yet
func updateGoldFromServer(goldFromServer: float) -> void:
	if myGun == null:
		return
	if myGun.haveBuff():
		var gold := _getClientDisplayGold(goldFromServer)
		if gold <= 0 and myGun.getPegasusGold() > 0:
			myGun.setPegasusGold(goldFromServer)
			_pegasusAccuFrom = goldFromServer - 1
			updateTextGoldPegasusAccu()
		myGun.updateGoldBK(gold)
	else:
		myGun.setGoldTotal(maxf(0, goldFromServer - getGoldPendingFromGacha()))


func getGoldPendingFromGacha() -> float:
	return _turtleBossGold + _dragonGachaGold + _megalotGachaGold


func onMegalotGacha(userId: int, reward: float) -> void:
	if userId == myUserId:
		_megalotGachaGold = reward


func onMegalotGachaDone() -> void:
	var reward := _megalotGachaGold
	var fromLion := _isMegalotGachaGoldFromLion
	_megalotGachaGold = 0
	_isMegalotGachaGoldFromLion = false
	addRewardAfterAnimGacha(reward, fromLion)


## addRewardAfterAnimGacha(reward, isFromLion): my lion's board gets it while it is still active
func addRewardAfterAnimGacha(reward: float, isFromLion: bool = false) -> void:
	if myGun == null or reward <= 0:
		return
	if isFromLion:
		var lion := getLionActiveByUserId(myUserId)
		if lion:
			lion.earnGold(reward)
			return
	if myGun.haveBuff():
		addBuffGold(reward)
	else:
		myGun.updateGold(reward)


# ──────────────────────── Session summary ────────────────────────

## onFishCaught: counted bosses go to the session summary (MapSaga / tutorial hooks: TODO(GĐ2))
func skin_pearl_event_id(horde_id: int, simulated := false) -> String:
	return "%s/%d/%d/%d" % [_skin_pearl_room_key, myUserId, horde_id, int(simulated)]


func refresh_event_skin_art() -> void:
	if is_instance_valid(myGun) and is_instance_valid(myGun.gun):
		myGun.gun.refresh_event_skin_art()
	if is_instance_valid(fishManager):
		for fish in fishManager.liveFish:
			if is_instance_valid(fish) and fish.type == RoomConstants.FishType.DRAGON:
				fish.refresh_event_skin_art()


func _record_skin_pearl_boss(fish_type: int, horde_id: int) -> void:
	if horde_id >= 0 and is_instance_valid(_skinPuzzleIcon) and not TutorialData.getInstance().inTutorial():
		_skinPuzzleIcon.call("record_boss_catch", fish_type, skin_pearl_event_id(horde_id))


func onFishCaught(fishType: int, horde_id := -1) -> void:
	_record_skin_pearl_boss(fishType, horde_id)
	MapSagaModule.getInstance().onFishCaught(fishType)  # the aquarium / dragon palace quest progress
	TutorialRoom.onFishCaught(fishType)
	if RoomConstants.COUNTED_BOSSES.has(fishType):
		FreemodeData.getInstance().catchFish(fishType, 1)
		if myGun and myGun.gun:
			myGun.gun.onCaughtBoss()


## showGuiResultEndGame(gold, exp, expBonus, rankingScore, guildPointBonus): the summary popup over the room
func showGuiResultEndGame(gold: float, exp: float, expBonus: float, rankingScore: float, guildPointBonus: float) -> GuiResultEndGame:
	var gui := GuiResultEndGame.new()
	add_child(gui)
	gui.position = size * 0.5 if size.x > 0 else Vector2(WIN) * 0.5
	gui.z_index = Z_RESULT  # GuiResultEndGame 2999
	var fd := FreemodeData.getInstance()
	gui.showGuiWithExtraExp(gold, exp, expBonus, rankingScore, fd.getAllCaughtFish(), fd.getCollectedItems(),
		fd.getAllAchievementFinished(), guildPointBonus)
	return gui


# ──────────────────────── Chat / emo ────────────────────────

var isShowGuiChat := false


## where a seat's emoticon starts and bobs (receiveChatEmo / addEmoFreeze): [Cocos point, deltaY, offsetY]
func _seatEmoAnchor(user: GuiUserInRoom) -> Array:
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
	return [RoomUtil.convertPosForMyView(p, myRotation), deltaY, offsetY]


## receiveChatEmo(userId, emo, emoStr): the emoticon (150 px) rises from the seat, bobs 3 times and fades
func receiveChatEmo(userId: int, emo: int, emoStr: String = "") -> void:
	var user := getUserById(userId)
	if user == null:
		return
	var e := _emoSprite(emoStr if emoStr != "" else RoomUtil.EMO_NAME + str(emo) + ".png")
	if e == null:
		return
	e.name = "emoticon"
	e.scale = Vector2.ONE * (150 / e.size.x)
	var a := _seatEmoAnchor(user)
	var p: Vector2 = a[0]
	var deltaY: float = a[1]
	var offsetY: float = a[2]
	imageBgr.add_child(e, true)  # readable names: emoticon, emoticon2...
	e.position = _bgrPos(p) - e.pivot_offset
	var t := e.create_tween()
	t.tween_property(e, "position:y", e.position.y - deltaY, 0.35)
	var up := e.position.y - deltaY - offsetY
	var base := e.position.y - deltaY
	for i in 3:
		t.tween_property(e, "position:y", up, 0.5)
		t.tween_property(e, "position:y", base, 0.5)
	t.tween_property(e, "position:y", up, 0.5)
	t.parallel().tween_property(e, "modulate:a", 0.0, 0.5)
	t.tween_callback(e.queue_free)


## receiveShowTitle(userId, id, level): the personal record medal pops above / below the seat for 2 s (one per user)
func receiveShowTitle(userId: int, id: int, level: int) -> void:
	var user := getUserById(userId)
	if user == null:
		return
	var nm := "IconTitle_%d" % userId
	var old := imageBgr.get_node_or_null(nm)
	if old:
		old.name = "_removed"
		old.queue_free()
	var icon := PersonalRecordIcon.create()
	icon.name = nm
	# record 40 (biggest boss gold) needs the amount: only known for my own title
	var bossGold = null
	if id == PersonalRecordUtils.ID.BIGGEST_BOSS_GOLD and userId == myUserId:
		var m := PersonalRecordData.getInstance().getMilestone(id)
		bossGold = m.getCurrentAccumulate() if m else null
	icon.setInfo(id, level, -1, bossGold)
	icon.showTitle()
	var ux := user._getCocosPos().x
	var turned := myRotation != 0
	var p := Vector2.ZERO
	match user._chair:
		CHAIR.BOTTOM_LEFT:
			p = Vector2(ux + 130, 240)
			if turned:
				icon.setTitleBottom()
				p = Vector2(ux + 130, 220)
		CHAIR.TOP_LEFT:
			p = Vector2(ux + 130, WIN.y - 240)
			if not turned:
				icon.setTitleBottom()
		CHAIR.TOP_RIGHT:
			p = Vector2(ux - 70, WIN.y - 240)
			if not turned:
				icon.setTitleBottom()
		CHAIR.BOTTOM_RIGHT:
			p = Vector2(ux - 70, 240)
			if turned:
				icon.setTitleBottom()
				p = Vector2(ux - 70, 220)
	imageBgr.add_child(icon)
	icon.z_index = 5  # zOrderEmoicon
	icon.position = _bgrPos(RoomUtil.convertPosForMyView(p, myRotation))
	PersonalRecordUtils.runActionShow(icon)


## showToastChatText(userId, text): the speech bubble next to the seat (mirrored per side), 3 s
func showToastChatText(userId: int, text: String) -> void:
	var user := getUserById(userId)
	if user == null:
		return
	var tex := ResMgr.getFrame("common_chat_speed.png")
	if tex == null:
		return
	var w := tex.get_size().x
	var turned := myRotation != 0
	var pr := user.pointReact
	var pos := Vector2.ZERO
	var rx := 0  # rotationX 180 = upside down
	var ry := 0  # rotationY 180 = mirrored
	match user._chair:
		CHAIR.BOTTOM_LEFT:
			pos = Vector2(pr.x - w / 2 + 230, pr.y + 80)
			if turned:
				rx = 180
				ry = 180
		CHAIR.TOP_LEFT:
			pos = Vector2(pr.x - w / 2 + 230, pr.y - 70)
			rx = 0 if turned else 180
			ry = 180 if turned else 0
		CHAIR.TOP_RIGHT:
			pos = Vector2(pr.x - w / 2 + 100, pr.y - 70)
			rx = 0 if turned else 180
			ry = 0 if turned else 180
		CHAIR.BOTTOM_RIGHT:
			pos = Vector2(pr.x - w / 2 + 100, pr.y + 80)
			rx = 180 if turned else 0
			ry = 0 if turned else 180
	createToastChat(text, RoomUtil.convertPosForMyView(pos, myRotation), 3, rx, ry, 250, 130)


## createToastChat(text, pos, delay, rotateX, rotateY, width, height): bubble scaled to width x height, the text
## (max 40 chars, white, 24) upright in its upper part, fade in 0.2 s, stay, fade out
func createToastChat(text: String, pos: Vector2, delayTime: float = 3, rotateX: int = 0, rotateY: int = 0,
		width: float = 250, height: float = 130, bgImg: String = "common_chat_speed.png", fontSize: int = 24) -> Control:
	var tex := ResMgr.getFrame(bgImg)
	if tex == null:
		return null
	var toast := Control.new()
	toast.name = "toast"
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := TextureRect.new()
	bg.name = "bg"
	bg.texture = tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.size = Vector2(width, height)
	bg.position = -bg.size * 0.5
	bg.flip_v = rotateX == 180
	bg.flip_h = rotateY == 180
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(bg)
	var sy := 0.6 if bgImg == "common_chat_speed.png" else 0.5
	var shown := text if text.length() <= 40 else text.substr(0, 37) + "..."  # Utility.getDisplayTextByMaxLength
	var txt := CustomRichText.create(shown, Vector2(width * 0.9, height * 0.7), Utility.getDefaultFont(), fontSize)
	txt.name = "textChat"
	toast.add_child(txt)
	var dy := (sy - 0.5) * height * (1 if rotateX == 180 else -1)  # the flip moves the text part too
	txt.position = Vector2(0, dy) - txt.size * 0.5
	imageBgr.add_child(toast)
	toast.position = _bgrPos(pos)
	toast.modulate.a = 10 / 255.0
	var t := toast.create_tween()
	t.tween_property(toast, "modulate:a", 1.0, 0.2)
	t.tween_interval(delayTime)
	t.tween_property(toast, "modulate:a", 0.0, 0.2)
	t.tween_callback(toast.queue_free)
	return toast


# ──────────────────────── Thunder cat ────────────────────────

var _caughtThunderCats: Array = []  # ThunderCat.CATCH_BOSS (the cats waiting for the skill)
var _thunderCatBoardHordeIds: Dictionary = {}  # userId -> hordeId


## THUNDER_CAT_SKILL active (CUSTOM_EVENT.ON_THUNDER_CAT_CATCH): every caught cat plays its shock
func onThunderCatSkill(userId: int) -> void:
	var cats := _caughtThunderCats.duplicate()
	_caughtThunderCats.clear()
	for c in cats:
		if is_instance_valid(c):
			c.playAnimShock(userId)


func playEffectShockAllFish() -> void:
	for f in fishManager.liveFish:
		f.affectShock()


func deActiveShockAllFish() -> void:
	for f in fishManager.liveFish:
		f.deActiveShock()


## receiveThunderCatShockMsg: gold now, the cat board after 1.2 s, the stunned fish fly to the cannon one by one,
## the shock ends 3 s after the board
func receiveThunderCatShockMsg(userId: int, deadFishList: Array, totalReward: float, bonusPercent: float) -> void:
	var user := getUserById(userId)
	if user == null:
		return
	if userId == myUserId and user.haveBuff():
		addBuffGold(totalReward)
	else:
		user.updateGold(totalReward)
	get_tree().create_timer(1.2).timeout.connect(func():
		if is_instance_valid(user):
			_showThunderCatBoardAndEffect(user, deadFishList, totalReward, bonusPercent))


func _showThunderCatBoardAndEffect(user: GuiUserInRoom, deadFishList: Array, totalReward: float, bonusPercent: float) -> void:
	var uid: int = user.userInfo["userId"] if user.userInfo else -1
	var hordeId: int = _thunderCatBoardHordeIds.get(uid, -1)
	_thunderCatBoardHordeIds.erase(uid)
	var board := ShareBoardUtils.showShareBoard(self, user, RoomConstants.FishType.THUNDER_CAT, totalReward, -1, hordeId)
	if board:
		_shieldUpAntiShockFishes(board.getLifeTime())
		if board.has_method("setBonusPercent"):
			board.setBonusPercent(bonusPercent, RoomConstants.FishType.THUNDER_CAT)
	get_tree().create_timer(0.4).timeout.connect(func():
		var dt := 2.0 / maxi(1, deadFishList.size())
		for i in deadFishList.size():
			var fish := fishManager.getFishByHordeId(int(deadFishList[i]["hordeId"]))
			if fish:
				_doCatchFishByThunderCat(fish, user, deadFishList[i]["reward"], dt * (i + 1)))
	get_tree().create_timer(3.0).timeout.connect(deActiveShockAllFish)


## the gold of these fish is already in totalReward
func _doCatchFishByThunderCat(fish: Fish, user: GuiUserInRoom, reward: float, delay: float) -> void:
	var life := fish.poolLife
	get_tree().create_timer(delay).timeout.connect(func():
		if not is_instance_valid(fish) or not is_instance_valid(user) or fish.poolLife != life:
			return
		fishManager.removeFish(fish)
		fish.z_index = Z_GAME_CAUGHT
		fish.performEffectCatch(user.pointFrom, reward, toView, recycleFish.bind(fish), 1.0, user))


# ──────────────────────── Lion ────────────────────────

var _activeLions: Dictionary = {}  # userId -> Lion (FishManager.getLionActiveByUserId)


func getLionActiveByUserId(userId: int) -> Lion:
	var l = _activeLions.get(userId)
	return l if is_instance_valid(l) and l.isActiveSkill() else null


func onLionGone(lion: Lion) -> void:
	for k in _activeLions.keys():
		if _activeLions[k] == lion:
			_activeLions.erase(k)


## _getClientDisplayGold: the server gold without the buff gold, my lion's board and the gacha gold to come
func _getClientDisplayGold(goldFromServer: float) -> float:
	var lion := getLionActiveByUserId(myUserId)
	return goldFromServer - getGoldPendingFromGacha() - totalBuffGold - (lion.getGold() if lion else 0.0) 		- (myGun.getPegasusGold() if myGun else 0.0)


## FishManager.getFishAffectByLion: every living fish (+ the jackpot)
func getFishAffectByLion() -> Array:
	var ids: Array = fishManager.liveFish.filter(func(f): return f.isLiving() and f.type != RoomConstants.FishType.LION) \
		.map(func(f): return f.hordeId)
	if jackpotIsAvailableHit():
		ids.append(JackpotInfo.getInstance().getId())
	return ids


## FishManager.playEffectHitAllFishes(bulletType): every living fish flashes and gets a net
func playEffectHitAllFishes(bulletType: int) -> void:
	for f in fishManager.liveFish:
		if f.isLiving():
			f.takeHit()
			var n := _createNet(bulletType, f.getPos())
			n.rotation_degrees = myRotation
	if jackpotIsAvailableHit():
		_jackpot.beHit(0)


## _processLionCatchFish: the fish flies into the lion (3x), the lion board counts it; boss fish still show their
## board / skill
func _processLionCatchFish(fish: Fish, res: Dictionary) -> void:
	var userId: int = res["userId"]
	var user := getUserById(userId)
	var lion = fishManager.getFishByHordeId(res["lionHordeId"])
	if not lion is Lion:
		lion = getLionActiveByUserId(userId)
	if res["amountDead"] <= 0 or lion == null or user == null:
		return
	var reward: float = res["reward"]
	var isMe := userId == myUserId
	var T := RoomConstants.FishType
	if isMe and fish.type == T.MEGALOT:
		_isMegalotGachaGoldFromLion = true
		_megalotGachaGold = reward
	elif isMe and DragonGachaLayer.isDragonGacha(fish.type):
		_dragonGachaGold = reward
		_isDragonGachaGoldFromLion = true
		_dragonGachaHordeId = res["hordeId"]
	elif isMe and fish.type == T.WHEEL_BOSS:
		_turtleBossGold = reward
		_isTurtleBossGoldFromLion = true
		_turtleBossHordeId = res["hordeId"]
	else:
		lion.earnGold(reward)
	if fish.type in [T.FISH_GA, T.FISH_FOX, T.PIRANHA, T.PEGASUS_SKY, T.PEGASUS_WHITE, T.PEGASUS_DIVINE, T.FISH_COC,
			T.FISH_CATHANTAI, T.FISH_TIENCAVANG, T.FESTIVAL_FISH]:
		var board := catchFish(user, fish, 0)
		if isMe and board and board.has_method("setBonusPercent"):
			board.setBonusPercent(res.get("bonusPercent", 0), fish.type)
	else:
		fishManager.removeFish(fish)
		fish.performEffectCatch(_toLogicOf(lion), reward, toView, recycleFish.bind(fish), 3, user)
	if isMe:
		onFishCaught(fish.type, int(res["hordeId"]))


## a node of the fish layer as a Cocos point of the board
func _toLogicOf(n: Node2D) -> Vector2:
	return Vector2(n.position.x, imageInGame.size.y - n.position.y)


## INGAME_LION_AOE: the fish the roar killed fly into the lion
func receiveLionAOE(userId: int, lionHordeId: int, deadFishList: Array) -> void:
	var user := getUserById(userId)
	var lion := getLionActiveByUserId(userId)
	if user == null or lion == null:
		return
	for d in deadFishList:
		var fish := fishManager.getFishByHordeId(int(d["hordeId"]))
		if fish:
			if userId == myUserId:
				_record_skin_pearl_boss(fish.type, int(d["hordeId"]))
			lion.earnGold(d["reward"])
			fishManager.removeFish(fish)
			fish.performEffectCatch(_toLogicOf(lion), d["reward"], toView, recycleFish.bind(fish), 1.0, user)


## onLionBoardResponse(userId, reward) (BOARD_INFO LION): the lion's total to the owner, minus the gachas it paid
func onLionBoardResponse(userId: int, reward: float) -> ShareBoard:
	if userId == myUserId and _dragonGachaGold > 0 and _isDragonGachaGoldFromLion:
		reward = maxf(0, reward - _dragonGachaGold)
	if userId == myUserId and _turtleBossGold > 0 and _isTurtleBossGoldFromLion:
		reward = maxf(0, reward - _turtleBossGold)
	if userId == myUserId and _megalotGachaGold > 0 and _isMegalotGachaGoldFromLion:
		reward = maxf(0, reward - _megalotGachaGold)
	var user := getUserById(userId)
	if user == null:
		return null
	user.updateGold(reward)
	var lion := getLionActiveByUserId(userId)
	var board := ShareBoardUtils.showShareBoard(self, user, RoomConstants.FishType.LION, reward, -1, lion.hordeId if lion else -1)
	if board:  # LionBoard onDone: the lion gifts to every seat
		board.setHideCallback(func():
			if is_instance_valid(self):
				allUserReceiveLionCaughtGifts(Lion.caughtGifts))
	return board


## RoomModule.addLionSoul: a player joined with LION_AOE on — their lion comes back (no gold yet, the server sends
## its board with SKILL_UPDATE), on their extra gun slot
func addLionSoul(owner: Dictionary) -> void:
	var uid := int(owner.get("userId", -1))
	var fd := {"hordeId": -1, "fishId": RoomConstants.FishType.LION, "orbitId": 220, "appearSecond": fishManager.currentTime,
		"transform": {"transformType": 0, "angle": 0.0, "translate": Vector2.ZERO, "center": 0, "params": []}}
	spawnFish(fd)
	var lion: Lion = null
	for f in fishManager.liveFish:
		if f is Lion and f.hordeId == -1 and not (f as Lion).isActiveSkill():
			lion = f
	if lion == null:
		return
	_activeLions[uid] = lion
	lion.onCatch(0, uid, LobbyLayer.getDisplayName(owner), str(owner.get("avatar", "")))
	_room.cmdSendSkillUpdate(uid, RoomConstants.BuffId.LION_AOE)  # Lion.updateRewardFirst
	activeBossSkill(RoomConstants.BuffId.LION_AOE, uid, 0)


## _catchJackpotByLion: the jackpot crab is caught into the lion (bubble, flies to it); its gold goes to the lion
func _catchJackpotByLion(user: GuiUserInRoom, res: Dictionary) -> void:
	var lion = fishManager.getFishByHordeId(res["lionHordeId"])
	if not lion is Lion:
		lion = getLionActiveByUserId(res["userId"])
	if res["amountDead"] <= 0 or lion == null:
		return
	JackpotInfo.getInstance().setId(-1)
	if _jackpot:
		_jackpot.beCaught((lion as Node2D).get_global_transform_with_canvas().origin)
	_jackpotWatch = 0
	(lion as Lion).earnGold(res["reward"])
	if user and user.isMe():
		onFishCaught(RoomConstants.FishType.JACKPOT, int(res["hordeId"]))


## allUserReceiveLionCaughtGifts(gifts): each gift bursts at the centre and flies to every seated player (1 s delay,
## 1.5 s), "+N" on each seat, and goes into my inventory
func allUserReceiveLionCaughtGifts(gifts: Array) -> void:
	if gifts.is_empty():
		return
	var listPosTo: Array = []
	for p in listPlayers:
		if p and p.userInfo:
			listPosTo.append(RoomUtil.convertPosForMyView(p.pointReact, myRotation))
	if listPosTo.is_empty():
		return
	var posFrom := WIN * 0.5
	for g in gifts:
		var itemID := int(g["id"])
		var amount := int(g["amount"])
		var onFinish := func():
			for pos in listPosTo:
				var txt := GameUtils.animEarnItem(itemID, amount, imageBgr, pos, 0, 111)
				if txt:
					txt.setFontSize(60)
					txt.setIconScale(0.5 if itemID == ItemConstants.ITEM_ID.LIXI else 0.75)
					txt.setColor(Color("#FFEA03"))
					txt.enableOutline(Color("#6E2F08"), 4)
		ActionUtils.collectItems(imageBgr, RewardActions.COLLECTING_ANIM_PREFIX + str(itemID), GameUtils.getAnimFrames(itemID),
			amount * listPosTo.size(), posFrom, listPosTo, Callable(), 1.5, Vector2(120, 120), null, onFinish, Callable(), 1, 111)
		ItemsManager.getInstance().addItemInventoryAmount(itemID, amount, 0)


# ──────────────────────── Medal shop quick buy (hooks of MedalShopQuickBuyPopup) ────────────────────────

## getQuickBuyTargetPosition(itemId): where the bought icon flies, as a Cocos world point — its button on the item
## bar, else the quick buy button
func getQuickBuyTargetPosition(itemId: int) -> Vector2:
	var target: Control = guiSkillItemList.getSkillById(itemId) if guiSkillItemList else null
	if ItemsManager.getInstance().checkItemCategory(itemId, ItemConstants.CATEGORY.SHIELD) and myGun and myGun.iconShield:
		target = myGun.iconShield
	if target == null and guiSkillItemList:
		target = guiSkillItemList.btnQuickBuy
	if target == null:
		return Vector2(WIN.x * 0.5, 80)
	var g := target.get_global_transform_with_canvas() * (target.size * 0.5)
	return Vector2(g.x, get_viewport_rect().size.y - g.y)


## onQuickBuyItemArrived(itemId, amount): the item bar gets the quantity; in super mode the mode is re-checked.
## The JS adds amount; the button takes the inventory's count instead (it got amount at MEDAL_SHOP_BUY_ITEM), so an
## inventory list synced during the flight (GuiSkillItemList.syncItemsFromInventory) is not counted twice
func onQuickBuyItemArrived(itemId: int, _amount: int) -> void:
	if guiSkillItemList:
		guiSkillItemList.setItemQuantityFromInventory(itemId)
	if myGun and myGun.getSuperModeId() >= 1:
		mySuperModeChange()


# ──────────────────────── Daily support (hooks of DailyModule) ────────────────────────

## DAILY_SUPPORT_GOLD with the shield support used: my seat's shield icon greys out
func setMyShieldActive(active: bool) -> void:
	if myGun:
		myGun.setIconShieldActive(active)


func onBankrupt() -> void:
	if myGun and myGun.gun:
		myGun.gun.onBankrupt()


# ──────────────────────── Turtle wheel boss ────────────────────────

var _turtleWheel: TurtleWheel = null
var _turtleBossGold := 0.0
var _turtleBossHordeId := -1
var _isTurtleBossGoldFromLion := false


## INGAME_WHEEL_BOSS_MULTIPLE for me: the wheel (origin reward = final / multiple without the bonus)
func showTurtleWheel(multiples: Array, finalReward: float, multipleResult: int, boardType: int, bonusPercent: int) -> void:
	if _turtleWheel == null:
		_turtleWheel = TurtleWheel.new()
		_turtleWheel.setOnSpinDoneCallback(_onTurtleWheelSpinDone)
		add_child(_turtleWheel)
		_turtleWheel.z_index = Z_MY_BOARD
	_turtleWheel.resetUI()
	_turtleWheel.setBoardType(boardType)
	_turtleWheel.setMultiples(multiples)
	var originReward := floorf(finalReward / maxf(1, multipleResult) / (1 + bonusPercent / 100.0))
	_turtleWheel.setResult(originReward, finalReward, multipleResult, bonusPercent)
	_turtleWheel.show_()


func getTurtleWheel() -> TurtleWheel:
	return _turtleWheel


## the wheel stopped: my board, then the gold that waited (to my lion if it caught the turtle)
func _onTurtleWheelSpinDone(_multiple: int, finalReward: float, boardType: int, bonusPercent: int) -> void:
	_turtleWheel.hide_()
	var board := ShareBoardUtils.showShareBoard(self, myGun, RoomConstants.FishType.WHEEL_BOSS, finalReward, boardType, _turtleBossHordeId)
	if board and board.has_method("setBonusPercent"):
		board.setBonusPercent(bonusPercent, RoomConstants.FishType.WHEEL_BOSS)
	var reward := _turtleBossGold
	var fromLion := _isTurtleBossGoldFromLion
	_turtleBossGold = 0
	_turtleBossHordeId = -1
	_isTurtleBossGoldFromLion = false
	addRewardAfterAnimGacha(reward, fromLion)


# ──────────────────────── Dragon gacha (dragon palace) ────────────────────────

var _dragonGacha: DragonGachaLayer = null
var _dragonGachaGold := 0.0
var _dragonGachaHordeId := -1
var _isDragonGachaGoldFromLion := false


func showDragonGacha(r: RoomPackets.WheelDragonResultResponse) -> void:
	if _dragonGacha == null:
		_dragonGacha = DragonGachaLayer.new()
		add_child(_dragonGacha)
		_dragonGacha.z_index = Z_MY_BOARD
	_dragonGacha.setHordeId(_dragonGachaHordeId)
	_dragonGacha.setFinalReward(r.reward)
	_dragonGacha.setBonusPercent(r.bonusPercent)
	_dragonGacha.setFinishGachaCallback(_onDragonGachaDone)
	_dragonGacha.showGacha(r.multiples, r.multipleResult, r.boardId, r.fishId)


func getDragonGacha() -> DragonGachaLayer:
	return _dragonGacha


func _onDragonGachaDone() -> void:
	var reward := _dragonGachaGold
	var fromLion := _isDragonGachaGoldFromLion
	_dragonGachaGold = 0
	_dragonGachaHordeId = -1
	_isDragonGachaGoldFromLion = false
	addRewardAfterAnimGacha(reward, fromLion)


# ──────────────────────── Anti-bomb shields ────────────────────────

## the protected fish raise their shield and mock, 0.3 s before the bomb / cat board ends
## (the jackpot is not a Fish: it is checked on its own)
func _shieldUpAntiBombFishes(delay: float) -> void:
	get_tree().create_timer(maxf(0, delay - 0.3)).timeout.connect(func():
		for f in fishManager.getAllAliveAntiBombFishes():
			f.shieldUp()
			f.emoTroll()
		if jackpotIsAvailableHit() and _jackpot.isAntiBomb():
			_jackpot.shieldUp()
			_jackpot.emoTroll())


func _shieldUpAntiShockFishes(delay: float) -> void:
	get_tree().create_timer(maxf(0, delay - 0.3)).timeout.connect(func():
		for f in fishManager.getAllAliveAntiShockFishes():
			f.shieldUp()
			f.emoTroll()
		if jackpotIsAvailableHit() and _jackpot.isAntiShock():
			_jackpot.shieldUp()
			_jackpot.emoTroll())


# ──────────────────────── Pause / resume (ScreenMgr) ────────────────────────

var _pausedTime := 0
var _isPaused := false
var _beginWaitingServer := 0
const INTERRUPT_MIN_PAUSE_MS := 10000
const WAIT_SERVER_MS := 5000


func onGamePaused() -> void:
	_pausedTime = int(Time.get_unix_time_from_system() * 1000)
	_isPaused = true


## onGameResumed: after 10 s away the room waits for the server (my timestamp emo), the fish are dropped
func onGameResumed() -> void:
	if not _isPaused:
		return
	_isPaused = false
	var cur := int(Time.get_unix_time_from_system() * 1000)
	if cur - _pausedTime < INTERRUPT_MIN_PAUSE_MS:
		return
	_room.waitingTcpReceive = true
	SystemManager.showProcessing()  # showDisableScreen
	_room.removeFishAfterInterrupt()
	_room.cmdSendChatEmo(str(cur))
	_beginWaitingServer = cur
	_checkTimeWaiting()


## checkTimeWaiting: no echo in 5 s -> reconnect
func _checkTimeWaiting() -> void:
	if not _room.waitingTcpReceive or not is_inside_tree():
		return
	if int(Time.get_unix_time_from_system() * 1000) - _beginWaitingServer >= WAIT_SERVER_MS:
		reconnect()
		return
	get_tree().create_timer(0.25).timeout.connect(_checkTimeWaiting)


## reconnect: a new connection and login (back to the lobby)
## (as in the JS: LoginManager.connectAndLogin -> the lobby, the room is not rejoined)
func reconnect() -> void:
	_room.stopWaitingReceive()
	Net.disconnectServer()
	LoginManager.getInstance().connectAndLogin()


# ──────────────────────── Interact items (rose / heart / ring / brick / shrimp paste / cash / lucky money) ────────────────────────

## receiveUsingReactItem: the item flies from the sender to the receiver; the receiver gets the item gold; the
## sender pays (money). The stun of the brick / cash is off in the JS too (startCountdownStunTime returns at once).
## a bot receiver takes the item's gold and stun (BotModule.onReceiveInteractItem); LuckyMoneyInteractionBigLayer is
## off in the JS
func receiveUsingReactItem(itemId: int, userId: int, toUserId: int, money: float, _toMoney: float, _stunToSecond: float,
		giftsSender: Array, giftsReceiver: Array) -> void:
	var sender := getUserById(userId)
	var receiver := getUserById(toUserId)
	if sender == null or receiver == null or myGun == null:
		return
	if receiver.getBotId() < 0:
		BotFreemodeManager.getInstance().onReceiveInteractItem(receiver.getBotId(), itemId)
	var ID := ItemConstants.ITEM_ID
	var posSender := RoomUtil.convertPosForMyView(sender.pointReact, myRotation)
	var posReceiver := RoomUtil.convertPosForMyView(receiver.pointReact, myRotation)
	var dx := 0.0
	var dy := 0.0
	var flipX := false
	var flipEmoX := false
	match receiver._chair:
		CHAIR.BOTTOM_LEFT:
			dx = -60
			dy = -10
			flipEmoX = true
		CHAIR.TOP_LEFT:
			dx = -60
			flipEmoX = true
		CHAIR.TOP_RIGHT:
			dx = -30
			flipX = true
		CHAIR.BOTTOM_RIGHT:
			dx = -30
			dy = -10
			flipX = true
	var tmp := Vector2(100, 80)
	match sender._chair:
		CHAIR.TOP_LEFT: tmp = Vector2(100, -80)
		CHAIR.TOP_RIGHT: tmp = Vector2(-100, -80)
		CHAIR.BOTTOM_RIGHT: tmp = Vector2(-100, 80)
	var receiverIsMe := toUserId == myUserId
	var goldSend := float(LobbyModule.getInstance().getGameItem(itemId).get("goldReceivedByChannel", 0))
	if itemId in [ID.HEART, ID.RING, ID.LIXI] and userId == myUserId:
		ItemsManager.getInstance().addItemInventoryAmount(itemId, -1)
	var payReceiver := func(): if is_instance_valid(receiver): receiver.updateGold(goldSend)
	match itemId:
		ID.ROSE, ID.HEART, ID.RING:
			InteractFx.createEffectMove(itemId, imageBgr, posSender, posReceiver, payReceiver)
			var snd := {ID.ROSE: SoundEffects.tang_hoa_hong, ID.HEART: SoundEffects.tang_trai_tim, ID.RING: SoundEffects.tang_nhan}
			Sound.playSoundEffect(snd[itemId])
		ID.BRICK:
			var posTo := posReceiver + Vector2(dx + 100, dy)
			InteractFx.createEffectBrick(imageBgr, posSender, posTo, func():
				InteractAni.createEffectReceivedGold(imageBgr, goldSend, posReceiver, 0.0, payReceiver))
			Sound.playSoundEffect(SoundEffects.choi_gach)
		ID.SHIT:
			InteractFx.createEffectFaceMaskMove(imageBgr, posSender, posReceiver, payReceiver)
			Sound.playSoundEffect(SoundEffects.choi_mam_ruoc)
		ID.CASH:
			if receiverIsMe:
				var c := Vector2(imageBgr.size.x / 2, imageBgr.size.y / 2)
				InteractFx.createEffReceiveCard(imageBgr, c + Vector2(150, -250), c, c)
			else:
				InteractFx.createEffThrowCard(imageBgr, posSender, posSender + tmp, posReceiver + Vector2(dx, dy), flipX, false)
			var t := create_tween()
			t.tween_interval(1.5)
			t.tween_callback(func(): InteractAni.createEffectReceivedGold(imageBgr, goldSend, posReceiver, 0.0, payReceiver))
			t.tween_interval(1.0)
			t.tween_callback(func():
				var e := Vector2(80, 80)
				match receiver._chair:
					CHAIR.TOP_LEFT: e.y = -e.y
					CHAIR.TOP_RIGHT: e = -e
					CHAIR.BOTTOM_RIGHT: e.x = -e.x
				InteractFx.createEmoReceive(imageBgr, posReceiver, posReceiver + e, flipEmoX, false))
		ID.LIXI:
			InteractFx.createEffectLuckyMoneyMove(imageBgr, posSender, posReceiver, giftsSender, giftsReceiver, func():
				var gs = _findGift(giftsReceiver, ID.GOLD)  # (the JS reads the receiver list for both)
				if is_instance_valid(sender):
					sender.updateGold(gs.get("amount", 0) if gs else 0)
				if is_instance_valid(receiver):
					receiver.updateGold(gs.get("amount", 0) if gs else 0))
	if userId == myUserId:
		updateGoldFromServer(money)
	else:
		sender.setGoldTotal(money)


static func _findGift(gifts: Array, id: int) -> Variant:
	for g in gifts:
		if int(g.get("id", 0)) == id:
			return g
	return null


## notifyBot(TXT_STUNING) while stunned (at most every 2 s)
var _lastStunNotify := -10.0


func _notifyStun() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _lastStunNotify < 2.0:
		return
	_lastStunNotify = now
	NotificationLayer.getInstance().notifyBot(Localization.text("TXT_STUNING"))


# ──────────────────────── Touch bubble ────────────────────────

## 0 = may cancel super mode when auto aim runs out of gold, 1 = asked, 2 = the player kept it (SuperModeConfirmPopup)
var autoFireAndNotEnoughGold := 0
var _touchCirclePool: Array[TextureRect] = []
const TOUCH_CIRCLE_POOL_MAX := 5


## _createTouchBubble(location): room_touch_circle.png grows to firstScale (opacity 80 -> 200), then to secondScale fading
func _createTouchBubble(location: Vector2, firstScale: float, secondScale: float) -> TextureRect:
	var c: TextureRect = _touchCirclePool.pop_back() if not _touchCirclePool.is_empty() else null
	if c == null:
		c = TextureRect.new()
		c.texture = ResMgr.getFrame("room_touch_circle.png")
		if c.texture == null:
			return null
		c.size = c.texture.get_size()
		c.pivot_offset = c.size * 0.5
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.rotation_degrees = randf() * 360
	c.name = "touchBubble"
	c.z_index = Z_GAME_TOP  # imageBgr, over the seats
	imageInGame.add_child(c, true)
	c.position = toView(location) - c.size * 0.5
	c.scale = Vector2.ZERO
	c.modulate.a = 80 / 255.0
	var t := c.create_tween()
	t.tween_property(c, "scale", Vector2.ONE * firstScale, 0.35)
	t.parallel().tween_property(c, "modulate:a", 200 / 255.0, 0.35)
	t.tween_property(c, "scale", Vector2.ONE * secondScale, 0.2)
	t.parallel().tween_property(c, "modulate:a", 0.0, 0.2)
	t.tween_callback(func():
		c.get_parent().remove_child(c)
		if _touchCirclePool.size() < TOUCH_CIRCLE_POOL_MAX:
			_touchCirclePool.append(c)
		else:
			c.queue_free())
	return c


# ──────────────────────── Dragon board horde ids (BoardInfo comes later) ────────────────────────

var _shareBoardHordeIdCache: Array = []


## cacheShareBoardHordeId: the last 20 dragons caught, waiting for their BoardInfo
func cacheShareBoardHordeId(userId: int, fishType: int, reward: float, hordeId: int) -> void:
	if hordeId < 0:
		return
	_shareBoardHordeIdCache.append({"userId": userId, "fishType": fishType, "reward": reward, "hordeId": hordeId})
	if _shareBoardHordeIdCache.size() > 20:
		_shareBoardHordeIdCache.pop_front()


## consumeShareBoardHordeId: the cached horde with the same reward, else the first of that user / fish, else -1
func consumeShareBoardHordeId(userId: int, fishType: int, reward: float) -> int:
	var fallback := -1
	for i in _shareBoardHordeIdCache.size():
		var info: Dictionary = _shareBoardHordeIdCache[i]
		if info["userId"] != userId or info["fishType"] != fishType:
			continue
		if info["reward"] == reward:
			_shareBoardHordeIdCache.remove_at(i)
			return info["hordeId"]
		if fallback < 0:
			fallback = i
	if fallback >= 0:
		var f: Dictionary = _shareBoardHordeIdCache[fallback]
		_shareBoardHordeIdCache.remove_at(fallback)
		return f["hordeId"]
	return -1


# ──────────────────────── Next feature icon (IconUnlockFeature) ────────────────────────

var _iconUnlockFeature: IconUnlockFeature = null


## addIconUnlockFeature: at the side of my seat (x = half its width from the edge, y = 300 Cocos, +100 with gems)
func addIconUnlockFeature() -> void:
	if UnlockFeatureData.getInstance().getNextFeature() == null:
		return
	_iconUnlockFeature = IconUnlockFeature.new()
	imageBgr.add_child(_iconUnlockFeature)
	var w := _iconUnlockFeature.getIconWidth()
	var x := w / 2 if myGun._chair % 2 == 0 else imageBgr.size.x - w / 2  # my gun on the left / right
	var y := 300.0 + (100.0 if myGun.hasGem() else 0.0)
	_iconUnlockFeature.position = _bgrPos(Vector2(x, y))
	_refreshIconUnlockFeature(true)


## runAnimUnlockFeature: a level up reached the feature (RoomModule.checkUnlockFeature)
func runAnimUnlockFeature() -> void:
	if _iconUnlockFeature and not _iconUnlockFeature.isUnlocking():
		_iconUnlockFeature.runAnimUnlock(_refreshIconUnlockFeature.bind(false))


func _refreshIconUnlockFeature(firstTime: bool) -> void:
	if _iconUnlockFeature == null:
		return
	var nextFeature = UnlockFeatureData.getInstance().getNextFeature()
	if nextFeature == null:
		_iconUnlockFeature.queue_free()
		_iconUnlockFeature = null
		return
	if firstTime:
		_iconUnlockFeature.refreshIcon(nextFeature)
		return
	var icon := _iconUnlockFeature
	var t := icon.create_tween()
	t.tween_property(icon, "scale", Vector2.ONE * 1.2, 0.1)
	t.tween_property(icon, "scale", Vector2.ZERO, 0.1)
	t.tween_callback(func(): icon.refreshIcon(nextFeature))
	t.tween_property(icon, "scale", Vector2.ONE, 0.1)


func getIconUnlockFeature() -> IconUnlockFeature:
	return _iconUnlockFeature


# ──────────────────────── Buff items (GuiBuffItemList) ────────────────────────

var _buffItemLayout: GuiBuffItemList = null
var _itemBuffEffects: Array = []  # ItemBuffEffect


## initBuffItemLayout: my buff items for this map on the right edge (55 % up, scale 0.8)
func initBuffItemLayout() -> void:
	if PrototypeQA.enabled():
		return
	if _buffItemLayout == null or not is_instance_valid(_buffItemLayout):
		_buffItemLayout = GuiBuffItemList.create()
		_buffItemLayout.scale = Vector2.ONE * 0.8
		imageBgr.add_child(_buffItemLayout)
		imageBgr.move_child(_buffItemLayout, guiSkillItemList.get_index() + 1)  # zOrderPlayer, after the item bar
		_buffItemLayout.position = _bgrPos(Vector2(imageBgr.size.x, imageBgr.size.y * 0.55))
	var buffItems := ItemsManager.getInstance().getBuffItemsForCurrentMap()
	_buffItemLayout.visible = buffItems.size() > 0
	if buffItems.size() > 0:
		_buffItemLayout.setBuffItems(buffItems)


func getBuffItemLayout() -> GuiBuffItemList:
	return _buffItemLayout


func useBuffItemFail(userId: int, buff) -> void:
	if userId != myUserId or _buffItemLayout == null:
		return
	var w := _buffItemLayout.getItemWidget(buff.getId())
	if w:
		w.useItemFail()


## useBuffItem(userId, buff, isAutoUse): my widget spends and starts; a tap (not auto use) shows the buff effect,
## the item-cost / time buffs fly into the item bar
func useBuffItem(userId: int, buff, isAutoUse: bool) -> void:
	var buffItemId: int = buff.getId()
	if userId != myUserId:
		return
	if _buffItemLayout:
		_buffItemLayout.startUsingItem(buffItemId, buff)
		_buffItemLayout.disableBuffsConflictWith(buffItemId)
	if isAutoUse:
		return
	var fx: ItemBuffEffect = null
	for e in _itemBuffEffects:
		if is_instance_valid(e) and not e.isActive():
			fx = e
			break
	if fx == null:
		fx = ItemBuffEffect.create()
		fx.name = "availableEffect"
		imageBgr.add_child(fx, true)
		_itemBuffEffects.append(fx)
	fx.setIsActive(true)
	fx.modulate.a = 1.0
	fx.scale = Vector2.ONE
	fx.visible = true
	fx.position = _bgrPos(imageBgr.size * Vector2(0.5, 0.55))
	fx.setData(buff)
	var ID := ItemConstants.ITEM_ID
	fx.playAnimShow(func():
		if buffItemId != ID.BUFF_ITEM_COST and buffItemId != ID.BUFF_TIME_ACTIVE:
			fx.playAnimHide(func(): fx.setIsActive(false))
			return
		fx.hideTextDesc()
		var bar := guiSkillItemList.imageBg if guiSkillItemList and guiSkillItemList.imageBg else null
		var dest := fx.position
		if bar:
			dest = imageBgr.get_global_transform_with_canvas().affine_inverse() * (bar.get_global_transform_with_canvas() * (bar.size * 0.5))
		var t := fx.create_tween()
		t.tween_interval(0.7)
		t.tween_property(fx, "position", dest, 0.5)
		t.parallel().tween_property(fx, "scale", Vector2.ONE * 2, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(fx, "scale", Vector2.ONE, 0.25).set_delay(0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		t.tween_callback(func():
			guiSkillItemList.jellyImageBg()
			fx.setIsActive(false)
			if buffItemId == ID.BUFF_ITEM_COST:
				guiSkillItemList.updateItemFactor())
		t.tween_property(fx, "modulate:a", 0.0, 0.1)
		t.parallel().tween_property(fx, "scale", Vector2.ZERO, 0.2))


## onBuffTimeExpired(buffItemId): an empty buff leaves the list; a gold buff unlocks the others; while a boss skill
## runs the buff stays grey
func onBuffTimeExpired(buffItemId: int) -> void:
	if _buffItemLayout:
		_buffItemLayout.checkItemAmount(buffItemId)
	if ItemConstants.isBuffGold(buffItemId):
		checkToUnlockBuffItems()
		return
	if myGun and myGun.haveBuff() and _buffItemLayout:
		_buffItemLayout.setBuffEnabled(buffItemId, false)
	if buffItemId == ItemConstants.ITEM_ID.BUFF_ITEM_COST:
		guiSkillItemList.updateItemFactor()


# ──────────────────────── Feature icons on the left (GuiRoomLayoutFeature) ────────────────────────

var _featureLayout: GuiRoomLayoutFeature = null
var _skinPuzzleIcon: EventItem = null


## _initFeatureLayout: the column at the left edge, 55 % up, scale 0.81; shown once a module adds an icon
func _initFeatureLayout() -> void:
	_featureLayout = GuiRoomLayoutFeature.create()
	_featureLayout.scale = Vector2.ONE * 0.81
	_featureLayout.visible = false
	imageBgr.add_child(_featureLayout)
	var after: Node = _buffItemLayout if _buffItemLayout and _buffItemLayout.get_parent() == imageBgr else guiSkillItemList
	imageBgr.move_child(_featureLayout, after.get_index() + 1)  # zOrderPlayer, after the item bar / buff list
	_featureLayout.position = _bgrPos(Vector2(0, imageBgr.size.y * 0.55))
	_featureLayout.setOnLayoutChange(_updateFreemodeStreakIconPosition)
	_initComponentsLayoutLeft()


## _initComponentsLayoutLeft: my icons in the column (the other modules add theirs with addFeatureNode; the JS
## Event14 icon: event 14 dropped)
func _initComponentsLayoutLeft() -> void:
	if PrototypeQA.enabled():
		_skinPuzzleIcon = EventItem.create(EventConstant.EVENT_ID.SKIN_PUZZLE_DEMO)
		_skinPuzzleIcon.name = "SkinOutfitIcon"
		_skinPuzzleIcon.call("enable_room_tracker")
		addFeatureNode(_skinPuzzleIcon, true)
		return
	_initOffer()
	_initEvent15()
	addEvent16Icon()
	addEvent35Icon()
	addIconQuest()
	LuckyStarManager.getInstance().addRoomIcon(self)  # addIconLuckyStar
	addGuildQuestIcon()
	if PrototypeQA.enabled() or (OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX and not TutorialData.getInstance().inTutorial()):
		_skinPuzzleIcon = EventItem.create(EventConstant.EVENT_ID.SKIN_PUZZLE_DEMO)
		_skinPuzzleIcon.name = "SkinOutfitIcon"
		_skinPuzzleIcon.call("enable_room_tracker")
		addFeatureNode(_skinPuzzleIcon, true)


var _guildQuestIcon: GuildQuestIcon = null


## addGuildQuestIcon: the guild quest button in the column while my guild has a quest
func addGuildQuestIcon() -> void:
	if not GuildManager.getInstance().hasQuest():
		return
	_guildQuestIcon = GuildQuestIcon.create()
	_guildQuestIcon.setIsInRoom(true)
	_guildQuestIcon.name = "_guildQuestIcon"
	_guildQuestIcon.scale = Vector2.ONE * 0.8
	addFeatureNode(_guildQuestIcon)


var iconQuest: QuestIcon = null
var _offerIconContainer: OfferIconContainer = null


## _initOffer: the freemode offers' icons (one per offer group) at the top of the column, kept in sync with OFFER_INFO
func _initOffer() -> void:
	_offerIconContainer = OfferIconContainer.new()
	_offerIconContainer.scale = Vector2.ONE * 0.83
	_offerIconContainer.setDY(15)
	_syncOfferData()
	OfferNetworkManager.getInstance().addDelegate(self)
	addFeatureNode(_offerIconContainer, true)


func _syncOfferData() -> void:
	if _offerIconContainer:
		_offerIconContainer.setIcons(OfferManager.getInstance().createIcons([OfferConstant.TYPE.FREEMODE], true, 1.0, self))


## OFFER_INFO of the freemode type: the icons again
func onOfferInfoResponse(r) -> void:
	if r.type == OfferConstant.TYPE.FREEMODE and _offerIconContainer:
		_syncOfferData()
		_featureLayout.layoutNodes()
var _iconEvent16: Event16Item = null
var _iconEvent35: Control = null
var _iconEvent15: Control = null


## _initEvent15: the piggy bank icon (preferred: shown folded too) while Event15 runs
func _initEvent15() -> void:
	if not Event15Data.getInstance().isAvailable() or is_instance_valid(_iconEvent15):
		return
	var icon := Event15Views.Icon.new(Event15Views.Icon.FROM.FREE_MODE)
	icon.name = "_iconEvent15"
	icon.custom_minimum_size = Vector2(120, 140)  # setContentSize(120, 140)
	icon.scale = Vector2.ONE * 0.625
	_iconEvent15 = icon
	addFeatureNode(icon, true)


## _getCollectedTokensFromReward (Event15 part): the piggy fill a catch of mine brings
func _getEvent15Accum(fishType: int, reward: float) -> float:
	var data := Event15Data.getInstance()
	if not data.isAvailable() or myGun == null:
		return 0.0
	var maxGun: float = _room.curGunChannel[-1]["gunPower"] if not _room.curGunChannel.is_empty() else float(myGun.getPowerOri())
	return data.getAccumByCatchFish(fishType, reward, myGun.getPowerOri(), maxGun)


## _collectEvent15Tokens(amount, pos): piggy tokens (1 per 3, at most 30) fly to the Event15 icon; full: only refresh
func _collectEvent15Tokens(amount: float, pos = null) -> void:
	if TutorialData.getInstance().inTutorial() or amount == 0:
		return
	if Event15Data.getInstance().isFullAccumulate():
		EventBus.dispatchCustomEvent(CustomEvent.EVENT15_ACCUMULATE)
		return
	var nIcon := mini(ceili(amount / 3.0), 30)
	collectEventToken("event15_token.png", nIcon, pos, _iconEvent15,
		func(): highlightEventIcon(_iconEvent15),
		func(): EventBus.dispatchCustomEvent(CustomEvent.EVENT15_ACCUMULATE))


## addEvent35Icon (RoomFeatureIconBehavior): the Event35 icon (its countdown, red dot, bullet bar) while the event
## runs; also called by Event35 INFO
func addEvent35Icon() -> void:
	var data := Event35Manager.getInstance().getData()
	if not data.isAvailable() or is_instance_valid(_iconEvent35):
		return
	var icon := Event35Widgets.Icon.new()
	icon.name = "_iconEvent35"
	icon.scale = Vector2(0.8, 0.8)
	icon.setTime(data.getTimeLeft())
	icon.setRedDotVisible(data.hasReddot())
	icon.showItem()
	_iconEvent35 = icon
	addFeatureNode(icon)


## _collectEvent35Tokens(amount, fromPos): the Event35 tokens fly to its icon ("+N")
func _collectEvent35Tokens(amount: float, _fromPos = null) -> void:
	if amount <= 0 or TutorialData.getInstance().inTutorial() or not is_instance_valid(_iconEvent35):
		return
	animEarnEventToken(_iconEvent35, ItemConstants.ITEM_ID.EVENT_35_TOKEN, amount)


## addEvent16Icon: the festival fruits icon in the column while the event runs (its countdown, its red dot)
func addEvent16Icon() -> void:
	var data := Event16Data.getInstance()
	if not data.isAvailable() or _iconEvent16:
		return
	_iconEvent16 = Event16Item.new()
	_iconEvent16.scale = Vector2.ONE * 0.75
	_iconEvent16.setTime(data.getTimeLeft())
	_iconEvent16.setRedDotVisible(data.hasReddot())
	_iconEvent16.name = "_iconEvent16"
	addFeatureNode(_iconEvent16)


func addIconQuest() -> void:
	if iconQuest == null:
		iconQuest = QuestIcon.create()
		iconQuest.scale = Vector2.ONE * 0.5
		iconQuest.name = "iconQuest"
		addFeatureNode(iconQuest)


func getFeatureLayout() -> GuiRoomLayoutFeature:
	return _featureLayout


## addFeatureNode(node, preferred): another module's icon (offer, quest, lucky star, event ...) in the column
## (the node's origin is its centre; getNIcons() / setOnIconHideCallback(cb) are optional)
func addFeatureNode(node: Node, preferred: bool = false) -> void:
	if _featureLayout == null:
		return
	var first := _featureLayout.getNodes().is_empty()
	_featureLayout.addNodeFeature(node, preferred)
	_featureLayout.layoutNodes()
	if first:
		_featureLayout.show_()



# ──────────────────────── Streak icon above the feature column ────────────────────────

var _freemodeStreakIcon: EventItemStreak = null


## showFreemodeStreakIcon (StreakManager, through has_method): the streak icon above the column while today's streak
## quest can be claimed (streak unlocked, not in the tutorial)
func showFreemodeStreakIcon() -> void:
	if _freemodeStreakIcon and is_instance_valid(_freemodeStreakIcon):
		return
	if not UnlockFeatureData.getInstance().isFeatureUnlocked(UnlockFeatureData.FEATURE_ID.STREAK):
		return
	var q = StreakManager.getInstance().getData().getDailyQuest()
	if q == null or not q.canClaim():
		return
	var icon := EventItemStreak.new()
	icon.setRedDotVisible(StreakManager.getInstance().hasRedDot())
	icon.z_index = 5  # zOrder 200 in imageBgr
	imageBgr.add_child(icon)
	icon.showItem()
	_freemodeStreakIcon = icon
	_updateFreemodeStreakIconPosition()


func hideFreemodeStreakIcon() -> void:
	if _freemodeStreakIcon and is_instance_valid(_freemodeStreakIcon):
		_freemodeStreakIcon.queue_free()
	_freemodeStreakIcon = null


func getFreemodeStreakIcon() -> EventItemStreak:
	return _freemodeStreakIcon if _freemodeStreakIcon and is_instance_valid(_freemodeStreakIcon) else null


## anchor (0.5, 0) 10 px above the top centre of the column
func _updateFreemodeStreakIconPosition() -> void:
	var icon := getFreemodeStreakIcon()
	if icon == null or _featureLayout == null:
		return
	var top := imageBgr.get_global_transform_with_canvas().affine_inverse() * _featureLayout.getInnerTopWorldPos()
	icon.position = top - Vector2(icon.size.x * 0.5, icon.size.y + 10)



# ──────────────────────── Star board (the table's channel) ────────────────────────

var channel := 1
var nodeStar: Control = null


## resetStarBoardInGame(starNum): "<n>★" (gold number font x0.6, 60 % opacity) on room_star_level_bg at 17.5 % height
func resetStarBoardInGame(starNum: int) -> void:
	channel = starNum
	var bg: Control = ui("imageStarLevelBg")
	if bg == null:
		return
	if nodeStar and is_instance_valid(nodeStar):
		nodeStar.queue_free()
	bg.visible = true
	bg.set_anchors_preset(Control.PRESET_TOP_LEFT)
	bg.position = Vector2(imageBgr.size.x * 0.5, imageBgr.size.y * (1 - 0.175)) - bg.size * 0.5
	nodeStar = Control.new()
	nodeStar.name = "nodeStar"
	nodeStar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nodeStar.modulate.a = 0.6
	var l := Label.new()
	l.name = "labelStarNum"
	var ls := LabelSettings.new()
	ls.font = load(Res.font_gold_number)
	ls.font_size = 32  # the .fnt size
	l.label_settings = ls
	l.text = str(starNum)
	l.size = l.get_minimum_size()
	l.scale = Vector2.ONE * 0.6
	nodeStar.add_child(l)
	var star := TextureRect.new()
	star.name = "star"
	star.texture = ResMgr.getFrame("room_star_level.png")
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if star.texture:
		star.size = star.texture.get_size()
	nodeStar.add_child(star)
	# both centred around the node: label (scaled) then the star
	var lw := l.size.x * 0.6
	var width := l.size.x + star.size.x  # (the JS sums the unscaled label width)
	var lx := lw * 0.5 - width * 0.5
	var sx := lx + lw * 0.5 + star.size.x * 0.5
	l.position = Vector2(lx - lw * 0.5, -l.size.y * 0.6 * 0.5)
	star.position = Vector2(sx - star.size.x * 0.5, -star.size.y * 0.5 - 1.5)
	bg.add_child(nodeStar)
	nodeStar.position = Vector2(bg.size.x * 0.5, bg.size.y * (1 - 0.67))


func getChannel() -> int:
	return channel



# ──────────────────────── Gold toad (FISH_COC) coins / big reward particle ────────────────────────

const EAT_GOLD_NORMAL := 4
const EAT_GOLD_TB := 15
var m_gold_recive := 0.0
var _goldDropCounts: Dictionary = {}  # user -> [count, countEnd] (m_count_recive_gold / m_count_end_recive_gold)
var _goldResetTime := 0.0


## a hit on the gold toad (not dead): coins jump out to my cannon — or into the lion's board when a lion bit it
func _onGoldToadHit(user: GuiUserInRoom, fish: Fish, res: Dictionary, isMe: bool) -> void:
	var reward: float = res["reward"]
	var from := RoomUtil.convertPosForMyView(fish.getPos(), myRotation)
	if res.get("lionHordeId", 0) > 0:
		var lion = fishManager.getFishByHordeId(res["lionHordeId"])
		if lion == null:
			lion = getLionActiveByUserId(res["userId"])
		if lion:
			lion.earnGold(reward)
		showGoldDrop(reward, from, from, isMe, user, true)
		return
	showGoldDrop(reward, from, RoomUtil.convertPosForMyView(user.pointReact, myRotation), isMe, user, false)
	if isMe and user.haveBuff():
		user.updateGoldBK(_getClientDisplayGold(res["gold"]))
		addBuffGold(reward)
		if user.haveFoxBuff():
			user.setGoldTotal(_getClientDisplayGold(res["gold"]))
	elif isMe:
		user.updateGold(reward)
	else:
		user.setGoldTotal(res["gold"])


## showGoldDrop(num, pos, gotoP, isMe, user, isLion): a spinning coin (bigger for 5+ / 16+ gold) jumps out of the fish,
## waits, flies to gotoP; "+gold" (summed over the burst) pops there (not for a lion). Positions: Cocos, my view.
func showGoldDrop(num: float, pos: Vector2, gotoP: Vector2, _isMe: bool, user: GuiUserInRoom, isLion: bool = false) -> void:
	var coin := Sprite2D.new()
	coin.name = "item"
	coin.texture = ResMgr.getFrame("xu_00000.png")
	if coin.texture == null:
		return
	coin.scale = Vector2.ONE * (1.3 * (1.5 if num > EAT_GOLD_NORMAL and num <= EAT_GOLD_TB else (2.0 if num > EAT_GOLD_TB else 1.0)))
	coin.z_index = 3
	imageBgr.add_child(coin)
	FrameAnim.play(coin, FrameAnim.names("xu_", 30, 1, 5), 1 / 30.0, 1, func():
		if is_instance_valid(coin):
			FrameAnim.play(coin, FrameAnim.names("xu_", 30, 1, 5, 21), 1 / 30.0, 0))  # animGoldLoop
	var t := coin.create_tween()
	t.tween_interval(1.0 + 50 / 30.0)
	t.tween_callback(func():
		m_gold_recive += num
		var c: Array = _goldDropCounts.get(user, [0, 0])
		if c[0] + 1 > 20 or c[1] <= 0:
			c = [1, 1]
		else:
			c = [c[0] + 1, c[1] + 1]
		_goldDropCounts[user] = c
		if not isLion:
			InteractAni.createEffectReceivedGold(imageBgr, m_gold_recive, gotoP, 0, func():
				var cc: Array = _goldDropCounts.get(user, [0, 0])
				_goldDropCounts[user] = [cc[0], cc[1] - 1]))
	showItemDrop(coin, pos, gotoP, 20 / 30.0)


## showItemDrop: a jump to a random point near pos (kept on screen), a little hop, then a dive to gotoP (scale 2), fade
func showItemDrop(item: Sprite2D, pos: Vector2, gotoP: Vector2, delrand: float) -> void:
	var dx := 100.0
	var dy := 50.0
	var sx := -1.0 if randi() % 2 == 0 else 1.0
	var sy := -1.0 if randi() % 2 == 0 else 1.0
	var randPos := pos + Vector2(sx * (randi() % int(dx) + dx / 2), sy * ((randi() % 10) * 10 % int(dy) + dy / 2))
	var p2 := randPos + (randPos - pos) / 2
	var sz := item.texture.get_size()
	p2.x = clampf(p2.x, sz.x, WIN.x - sz.x)
	p2.y = clampf(p2.y, sz.y, WIN.y - sz.y)
	var jumpH := float(randi() % 20)
	var a := _bgrPos(pos)
	var b := _bgrPos(p2)
	var g := _bgrPos(gotoP)
	item.position = a
	var t := item.create_tween()
	t.tween_method(func(k: float): item.position = a.lerp(b, k) + Vector2(0, -(jumpH + 30) * 4 * k * (1 - k)), 0.0, 1.0, delrand) 		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_interval(delrand * 0.3 + 0.5)
	t.tween_method(func(k: float): item.position = b + Vector2(0, -(jumpH + 15) * 4 * k * (1 - k)), 0.0, 1.0, delrand * 0.3)
	t.tween_property(item, "position", g, delrand * 1.8).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(item, "scale", Vector2.ONE * 2, delrand)
	t.tween_property(item, "modulate:a", 0.0, 0.5)
	t.tween_callback(item.queue_free)


## (update) m_time_reset_gold_coc: every 2 s the "+gold" sum restarts once my burst is over
func _updateGoldToadSum(dt: float) -> void:
	_goldResetTime += dt
	if _goldResetTime > 2:
		var c: Array = _goldDropCounts.get(myGun, [0, 0]) if myGun else [0, 0]
		if c[1] <= 0:
			_goldResetTime = 0
			m_gold_recive = 0


## _checkAndAddParticleBigReward: a fire burst (fire.plist, 200 particles, life 0.25, end size 30, 100 alpha) under a
## fish worth more than 150 of the smallest gun
func _checkAndAddParticleBigReward(reward: float, fish: Fish) -> void:
	if not is_instance_valid(fish) or reward <= _room.getGunMinCurChannel() * 150:
		return
	var p := PoolIngame.getParticleReward(toView(fish.getPos()))  # particleRewardPool.get
	p.name = "particle"
	p.z_index = Z_GAME_TOP  # imageBgr at the fish z - 1: over the seats
	imageInGame.add_child(p, true)
	var t := PoolIngame.trackTween(p, p.create_tween())
	t.tween_interval(1.0)
	t.tween_callback(PoolIngame.putParticleReward.bind(p))


# ──────────────────────── Entering: my position, hints, unlocked guns ────────────────────────

const HINT_COOLDOWN := 60.0  # tutorial.config.HINT_COOLDOWN
const HINT_LIFETIME := 5.0
const N_HINTS := 8

var _hint: GuiCallOut = null
var _hintFish: Node = null
var _forceHint := ""
var _hintTimer := 0.0
var _hintCooldown := HINT_COOLDOWN
var _hintRunning := false
var _lastHintIndex := 0


## checkUnlockGuns: the guns a payment opened (RoomModule.saveUnlockGunPowers) pop on entering
func checkUnlockGuns() -> void:
	var guns: Array = _room.getSaveUnlockGunPowers()
	if not guns.is_empty():
		_room.popupUnlockGuns(guns)


## checkForNew (zone info): the hints every 60 s up to tutorialLimitedLevel (USE_HINT_FREEMODE), then the newbie
## gift / my position. The newbie gift popup (tutorial) is not ported: the tutorial is off on the server.
func checkForNew() -> void:
	var limit := int(LobbyModule.getInstance()._data.get("tutorialLimitedLevel", 100))
	if int(LobbyModule.getInstance().getMyUserInfo().get("level", 0)) <= limit:
		_hintRunning = true
	if not TutorialRoom.checkNewbieGift(self):  # the tutorial's welcome gift popup shows the begin effect on OK
		showBeginEffect()


## showBeginEffect: a black spotlight opening from my corner (background_freemode_black grows 2 s then fades), the
## guide arrow nudging toward my gun and the "text_pos_me" toast
func showBeginEffect() -> void:
	if myGun == null:
		return
	var flight := Sprite2D.new()
	flight.name = "flight"
	flight.texture = load(Res.background_freemode_black)
	if flight.texture == null:
		return
	var ts := flight.texture.get_size()
	var win := imageInGame.size
	var anchor := Vector2.ZERO  # cocos anchor
	var corner := Vector2.ZERO  # cocos position
	var guideLineRotate := -45.0
	var sign := Vector2.ONE
	var d := Vector2.ZERO
	match myGun._chair:
		CHAIR.BOTTOM_LEFT:
			flight.flip_v = true
			d = Vector2(210, 210)
		CHAIR.TOP_LEFT:
			corner = Vector2(0, win.y)
			anchor = Vector2(0, 1)
			guideLineRotate = 45
			sign = Vector2(1, -1)
			d = Vector2(210, -130)
		CHAIR.TOP_RIGHT:
			corner = win
			anchor = Vector2(1, 1)
			flight.flip_h = true
			guideLineRotate = 135
			sign = Vector2(-1, -1)
			d = Vector2(-130, -130)
		CHAIR.BOTTOM_RIGHT:
			corner = Vector2(win.x, 0)
			anchor = Vector2(1, 0)
			flight.flip_h = true
			flight.flip_v = true
			guideLineRotate = 225
			sign = Vector2(-1, 1)
			d = Vector2(-130, 210)
	flight.centered = false
	flight.offset = Vector2(-anchor.x * ts.x, -(1 - anchor.y) * ts.y)
	flight.position = Vector2(corner.x, win.y - corner.y)
	flight.scale = Vector2.ONE * maxf(WIN.x / ts.x, WIN.y / ts.y)
	flight.z_index = Z_GAME_TOP  # 201: the top of imageInGame
	imageInGame.add_child(flight)
	var scaleX := maxf(win.x / WIN.x, win.y / WIN.y)
	var t := flight.create_tween()
	t.tween_interval(0.3)
	t.tween_property(flight, "scale", Vector2.ONE * (10 + scaleX), 2.0)
	t.tween_property(flight, "modulate:a", 0.0, 0.1)
	t.tween_callback(flight.queue_free)
	var guideline := Sprite2D.new()
	guideline.name = "guideline"
	guideline.texture = ResMgr.getFrame("room_guideline.png")
	if guideline.texture == null:
		return
	var gs := guideline.texture.get_size()
	guideline.rotation_degrees = guideLineRotate + myRotation
	var pr := myGun.pointReady
	var pos := Vector2(pr.x - gs.x / 2 * sign.x * 0.707 + d.x, pr.y - gs.y / 2 * sign.y * 0.707 + d.y)
	guideline.position = _bgrPos(RoomUtil.convertPosForMyView(pos, myRotation))
	guideline.z_index = 10  # zOrderItemSkill
	imageBgr.add_child(guideline)
	var m := Vector2(30 * sign.x, -30 * sign.y)  # cocos moveBy (y up)
	if myRotation != 0:
		m = -m
	guideline.modulate.a = 10 / 255.0
	var g := guideline.create_tween()
	g.tween_property(guideline, "modulate:a", 1.0, 0.2)
	g.tween_property(guideline, "position", guideline.position + m, 0.5)
	g.tween_property(guideline, "position", guideline.position, 0.55)
	g.tween_property(guideline, "modulate:a", 0.0, 0.2)  # (after it: _checkTutorial, not ported)
	g.tween_callback(guideline.queue_free)
	pos = Vector2(pos.x + sign.x * 60, pos.y + sign.y * 90)
	var toast := createToastChat(Localization.text("text_pos_me"), RoomUtil.convertPosForMyView(pos, myRotation), 2, 0, 0,
		200, 50, "common_toast_bg.png")
	if toast:
		toast.name = "toastPosMe"


func setForceHint(hint: String) -> void:
	_forceHint = hint


func setHintCooldown(cooldown: float) -> void:
	_hintCooldown = cooldown


func stopUpdateHint() -> void:
	_hintRunning = false


## the version 1 tutorial's gold step arrow (NewTutorialLayer._createStep02Arrow): a Cocos point of the upright
## tutorial layer (this.width: the game frame it covers) by my gold, pointing down, bobbing dy
func getTutorialStep02Config() -> Dictionary:
	var x := 0.0
	var y := 0.0
	var rotation_ := 90.0
	var dy := 25.0
	var _dx := 130.0
	var _dy := 80.0
	var width: float = imageInGame.size.x if imageInGame else size.x
	match myGun._chair if myGun else -1:
		CHAIR.BOTTOM_LEFT, CHAIR.TOP_RIGHT:
			x = _dx
			y = _dy
			rotation_ = 90
		CHAIR.BOTTOM_RIGHT, CHAIR.TOP_LEFT:
			x = width - _dx
			y = _dy
			rotation_ = 90
	return {"x": x, "y": y, "rotation": rotation_, "dy": dy}


## updateHint: a hint over a random fish every cooldown
func _updateHint(dt: float) -> void:
	if not _hintRunning:
		return
	_hintTimer += dt
	if _hintTimer >= _hintCooldown:
		_hintTimer = 0
		showHint()


## TutorialModule.getHint: HINT_1..8, never the same twice in a row
func _randomHint() -> String:
	var index := randi_range(1, N_HINTS)
	while index == _lastHintIndex:
		index = randi_range(1, N_HINTS)
	_lastHintIndex = index
	return Localization.text("HINT_" + str(index))


## showHint(fish, hint, time, opacity): the call-out (GuiCallOut TOP_RIGHT, font 20) at the fish (a random live
## one), hidden after `time`
func _getHintPosition() -> Vector2:
	var fish = _hintFish
	if fish == null or not is_instance_valid(fish) or not fish.is_inside_tree():
		return Vector2(-500, -500)
	return (fish as Node2D).global_position if fish is Node2D \
		else ((fish as Control).get_global_rect().get_center() if fish is Control else Vector2(-500, -500))


func showHint(fish: Node = null, hint: String = "", time: float = 0, opacity: int = GuiCallOut.OPACITY) -> void:
	if fish == null and not fishManager.liveFish.is_empty():
		fish = fishManager.liveFish.pick_random()
	_hintFish = fish
	if hint == "":
		hint = _forceHint if _forceHint != "" else _randomHint()
	if time <= 0:
		time = HINT_LIFETIME
	if _hint == null:
		_hint = GuiCallOut.create("", GuiCallOut.TYPE_TOP_RIGHT)
		_hint.name = "_hint"
		_hint.z_index = Z_HINT
		add_child(_hint)
		_hint.setFontSize(20)
	_hint.global_position = _getHintPosition()
	_hint.setString(hint)
	_hint.show_callout(time)
	_hint.setFrameOpacity(opacity)


# ──────────────────────── Event tokens / items collected in the room ────────────────────────

const Z_ORDER_ITEM_COLLECT := Z_LAYER + Z_HUD_SPAN + 200  # zOrderItemCollect: over the boards, under the popup (201)
var _iconIsHighlighting: Dictionary = {}


## a node's centre as a Cocos world point (meow.cc.worldPosition)
func _cocosWorldOf(node: CanvasItem) -> Vector2:
	var local := (node as Control).size * 0.5 if node is Control else Vector2.ZERO
	var g := node.get_global_transform_with_canvas() * local
	return Vector2(g.x, get_viewport_rect().size.y - g.y)


## collectEventToken(frameName, nIcon, fromPos, desNode, itemCallback, onFinish, firstDelay) (_collectEventToken):
## nIcon icons burst at fromPos (Cocos world, default the centre) and fly to desNode (default under the screen)
func collectEventToken(frameName: String, nIcon: int, fromPos = null, desNode: CanvasItem = null,
		itemCallback: Callable = Callable(), onFinish: Callable = Callable(), firstDelay: float = 0.0) -> void:
	if nIcon <= 0:
		return
	var from: Vector2 = fromPos if fromPos != null else WIN * 0.5
	var to := _cocosWorldOf(desNode) if is_instance_valid(desNode) else Vector2(WIN.x * 0.5, -100)
	ActionUtils.collectItems(self, "AnimCollect" + frameName, [frameName], nIcon, from, to, itemCallback, 1, null, null,
		onFinish, Callable(), firstDelay, Z_ORDER_ITEM_COLLECT)


## highlightEventIcon(icon): a 0.1 s pulse, one at a time per icon
func highlightEventIcon(icon: CanvasItem) -> void:
	if not is_instance_valid(icon) or _iconIsHighlighting.get(icon.name, false):
		return
	_iconIsHighlighting[icon.name] = true
	var s: Vector2 = icon.scale
	var t := icon.create_tween()
	t.tween_property(icon, "scale", s + Vector2(0.15, 0.15), 0.05)
	t.tween_property(icon, "scale", s, 0.05)
	t.tween_callback(func(): _iconIsHighlighting[icon.name] = false)


## animEarnEventToken(desNode, itemId, amount): "+N" with the item icon at desNode
func animEarnEventToken(desNode: CanvasItem, itemId: int, amount: float) -> TextWithIcon:
	if amount < 1 or not is_instance_valid(desNode):
		return null
	return GameUtils.animEarnItem(itemId, amount, self, _cocosWorldOf(desNode), 0, layerZ(0))  # RoomLayer, z 0


## collectItem(item {id, amount}, fromPos): the item icons fly to where it lives (item bar / quest icon / my avatar)
func collectItem(item: Dictionary, fromPos = null) -> void:
	if item.is_empty() or myGun == null:
		return
	var id := int(item["id"])
	var icon := ItemUtils.getItemImage(id)
	var nIcon := GameUtils._getItemAmountForCollectingAmin(id, item["amount"])
	if nIcon <= 0:
		return
	var desNode := getDesNode(id)
	var from: Vector2 = fromPos if fromPos != null else WIN * 0.5
	var to := _cocosWorldOf(desNode) if is_instance_valid(desNode) else Vector2(WIN.x * 0.5, -100)
	ActionUtils.collectItems(self, "AnimCollect" + icon, [icon], nIcon, from, to, Callable(), 1, Vector2(100, 100),
		Vector2(50, 50), func(): EventBus.dispatchCustomEvent("FINISHED_CLAIM_ITEMS"), Callable(), 0, Z_ORDER_ITEM_COLLECT)


func getDesNode(itemID: int) -> CanvasItem:
	var I := ItemConstants.ITEM_ID
	if itemID in [I.BOMB_5, I.SPEED_UP, I.TRACKER] and guiSkillItemList:
		return guiSkillItemList.getSkillById(itemID)
	if itemID == UnlockFeatureData.FEATURE_ID.QUEST:
		return iconQuest
	return myGun.avatar if myGun else null


## _checkCollectTokenFromBoss(board): the Event16 fruit shown on my boss board flies to the Event16 icon
func _checkCollectTokenFromBoss(board: ShareBoard) -> void:
	if board == null or not board.has_method(&"getAttachedItemData"):
		return
	var attached: RewardItemData = board.getAttachedItemData()
	if attached and Event16Constants.isFruitId(attached.getID()):
		_collectEvent16Fruit(attached)


## _collectEvent16Fruit: amount fruit icons (the theme's) fly to the event icon of the feature column, which pulses
func _collectEvent16Fruit(drop: RewardItemData) -> void:
	if TutorialData.getInstance().inTutorial() or drop == null:
		return
	Event16Data.getInstance().getDropFruitInfo()  # clear it once more
	var tex := Event16Manager.getInstance().getFrame(Event16Constants.getFruitImageFromId(drop.getID()))
	if tex == null:
		return
	var from := WIN * 0.5
	var to := _cocosWorldOf(_iconEvent16) if is_instance_valid(_iconEvent16) else Vector2(WIN.x * 0.5, -100)
	ActionUtils.collectItems(self, "AnimCollectFruit", [tex], int(drop.getAmount()), from, to,
		func(): highlightEventIcon(_iconEvent16), 1, null, null, Callable(), Callable(), 0.0, Z_ORDER_ITEM_COLLECT)


## _checkCollectGuildLeagueToken(fishType, fromPos): a fish of my guild league -> where its tokens come from
func _checkCollectGuildLeagueToken(fishType: int, fromPos: Vector2) -> void:
	if GuildManager.getInstance().hasFishInLeague(fishType):
		GuildManager.POS_SPAWN_TOKEN_LEAGUE.append(fromPos)


## GuildNetworkHandler.onEarnScoreLeagueResponse (room part): FreemodeData.collectItem(GUILD_LEAGUE_SCORE) + the tokens
func onGuildLeagueScoreEarned(score) -> void:
	FreemodeData.getInstance().collectItem(ItemConstants.ITEM_ID.GUILD_LEAGUE_SCORE, float(score))
	if myGun:
		collectGuildLeagueTokens(int(score), null)


## GuildNetworkHandler.onGetUserFreemodeInfoResponse (room part): {userId: {guildId, guildName, guildMedal,
## guildAvatar}} -> chair.updateGuildInfo
func onGuildUsersInfoUpdate(usersInfo) -> void:
	if not usersInfo is Dictionary:
		return
	for userId in usersInfo:
		var chair := getUserById(int(userId))
		var info: Dictionary = usersInfo[userId]
		if chair:
			chair.updateGuildInfo(int(info.get("guildId", 0)), int(info.get("guildAvatar", 0)),
				str(info.get("guildName", "")), int(info.get("guildMedal", 0)), int(userId))


## collectGuildLeagueTokens(amount, pos): up to 20 league score icons fly to my avatar, then "+N" (gold-coloured
## with the membership guild score benefit)
func collectGuildLeagueTokens(amount: int, pos = null) -> void:
	if myGun == null:
		return
	var onFinish := func():
		if is_instance_valid(self) and myGun and myGun.imageAvatar:
			var text := animEarnEventToken(myGun.labelStunTime, ItemConstants.ITEM_ID.GUILD_LEAGUE_SCORE, amount)
			if text and MemberShipData.getInstance().getCurrentBenefitBuff2(8) > 0:  # CardBenefit.GuildScore
				text.setColor(Color("#FCCE00"))
	collectEventToken("icon_guild_league_score.png", mini(amount, 20), pos, myGun.imageAvatar, Callable(), onFinish, 1)


## collectCardCollectionBossFreeChestReward(chest {id, amount}): the chest icon flies to my avatar, "+1" there
func collectCardCollectionBossFreeChestReward(chest: Dictionary) -> bool:
	if chest.is_empty() or myGun == null:
		return false
	var target: CanvasItem = myGun.imageAvatar if is_instance_valid(myGun.imageAvatar) else myGun.avatar
	if not is_instance_valid(target):
		return false
	var itemId := int(chest.get("id", chest.get("itemId", 0)))
	var amount: float = chest.get("amount", chest.get("quantity", 1))
	collectEventToken(ItemUtils.getItemImageSmall(itemId), 1, null, target, Callable(), func():
		if is_instance_valid(self) and myGun:
			myGun.earnItem(itemId, amount))
	return true


# ──────────────────────── Client bots (bot-freemode, GAME_FUNCTION.USE_BOT_CLIENT) ────────────────────────

const TIME_INTERVAL_CHECK_BOT := 30.0
var _timeToCheckBot := 0.0


func _updateBots(dt: float) -> void:
	var mgr := BotFreemodeManager.getInstance()
	mgr.updateBotAction(dt)
	if BotFreemodeManager.isEnabled():
		_timeToCheckBot -= dt
		if _timeToCheckBot <= 0:
			_timeToCheckBot = TIME_INTERVAL_CHECK_BOT
			_checkAddBot()


## _checkAddBot: 3 .. 6 s later, a bot when I am the only real player
func _checkAddBot() -> void:
	get_tree().create_timer(BotConstants.random(3, 6)).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree() and getNumberRealUser() == 1:
			BotFreemodeManager.getInstance().checkAddBotToFreeMode())


func getNumberRealUser() -> int:
	var n := 0
	for seat in 4:
		var u := getUserInRoomBySeat(seat)
		if u and not u.isFree() and u.getBotId() == 0:
			n += 1
	return n


## a random free seat, or null
func getFreeSeat() -> Variant:
	var free := []
	for seat in 4:
		var u := getUserInRoomBySeat(seat)
		if u and u.isFree():
			free.append(seat)
	return free.pick_random() if not free.is_empty() else null


## getRandomFish(hasTracker): the tracker's fish, else one of 5 random tries that is on screen, alive and away
## from the edges (RoomUtil.checkFishIsCatchableWithBot)
func getRandomFish(hasTracker: bool) -> Fish:
	if hasTracker:
		var f := fishManager.getFishTarget(_rect)
		if f:
			return f
	var live := fishManager.liveFish
	if live.is_empty():
		return null
	for i in 5:
		var f: Fish = live[int(BotConstants.random(0, live.size() - 1))]
		if f and f.isValid(_rect) and not f.isDead and _isCatchableWithBot(f):
			return f
	return null


func _isCatchableWithBot(fish: Fish) -> bool:
	if fish.type == RoomConstants.FishType.JACKPOT:
		return false
	var p := fish.getPos()
	return p.x > 30 and p.x < WIN.x - 30 and p.y > 30 and p.y < WIN.y - 30


func getTargetPositionByFish(fish: Fish) -> Variant:
	return fish.getPosAutoFire2(_rect)


func checkFishInRect(fish: Fish) -> bool:
	return is_instance_valid(fish) and fish.isValid(_rect)
