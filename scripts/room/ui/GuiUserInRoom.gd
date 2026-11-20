## GuiUserInRoom — ported CORE of src/game/room/ui/GuiUserInRoom.js (layout Res.GUserInRoom): one player seat.
## Done: seat placement per chair, move in / out, gun image + change animation, gun rotation, fire recoil + flash,
## head point / pointFrom for bullets, gold / level / gun power labels, canFire.
## The node is the Cocos layer (72 x 72, origin bottom-left in Cocos); positions below are Cocos points in the parent
## (imageInGame), set with _setCocosPos.
## Also: avatar + HUDs (spine VIP), skills / auras, super mode buttons, gun list, wings, gun skins, gems, shield icon,
## lion extra gun, interact popup / quick inventory / super mode info buttons.
## Guild: the seat's userInfo keeps its guild (guildId / guildBadge / guildName / guildMedal from GuildManager), shown
## by the interact profile tab; the JS draws no guild medal on the seat (_addGuildMedal calls are commented out).
## Tutorial: setTouchEnabled (the avatar), TUT_VERSION_2_CAN_CHANGE_GUN, the hand tip on my avatar, highlightChangeGun.
class_name GuiUserInRoom
extends BaseNode

const CHAIR := RoomUtil.CHAIR
const GUN_SCALE := 1.0
## zOrder table of the JS class (applied as child order inside image_Bg)
## the JS zOrder table (key order = the JS order: same z ones keep this arrival order); each node in its own parent
## (imageFireEff in imageGun, imageReddotGun / labelMyGunPower in imageAvatar: over the avatar z 1)
const Z_ORDER := {"imageFireEff": -1, "imageNet": 0, "iconShield": 2, "imageBgUserInRoom": 4, "labelGold": 4,
	"labelLevel": 4, "imageGun": 5, "imageGunSkin": 5, "btnAvatar": 6, "imageAvatar": 7, "imageReddotGun": 8,
	"labelMyGunPower": 8, "labelStunTime": 7}

var myParent: Control = null
var _chair := 0
var gunId := 0
var userInfo = null  # Dictionary (UserInRoom) or null
var gun: Gun = null
var isActive := false
var isReady := false
var isMine := false
var isStunTime := false
var isCannonChanging := false
var typeGunSkin := -1
var _superModeId := -1
var _finishedMoveIn := false
var angleOrigin := 0.0
var pointReady := Vector2.ZERO
var pointWait := Vector2.ZERO
var pointReact := Vector2.ZERO  # where skill effects / gold boards gather near the seat (Cocos)
var pointFrom := Vector2.ZERO  # gun pivot, Cocos point in imageInGame
var pointOrigin := Vector2.ZERO  # imageGun position (Godot, in imageBg)
var pointHead := Vector2.ZERO
var goldBk := 0.0
var inEffectGold := false
var maxXImageGold := 0.0
var minXImageGold := 0.0
var _myRotation := 0
var _moveTween: Tween = null
var _gunTween: Tween = null

var imageBg: Control
var imageBgUserInRoom: Control
var imageGun: Control
var imagePointFire: Control
var imageFireEff: Control
var imageNet: Control
var imageBgGunList: Control
var imageBgSuperMode: Control
var imageBaseInventory: Control
var labelMyGunPower: Label
var labelLevel: Label
var labelGold: Label
var imageGold: Control
var imageAvatar: Control
var labelStunTime: Label
var avatar: Avatar


func _init(chair: int = 0) -> void:
	super()
	_chair = chair
	syncAllChild(Res.GUserInRoom)
	updateChild()
	# new Avatar(""): circle avatar in the middle of imageAvatar, scale 0.6
	avatar = Avatar.create("")
	avatar.name = "avatar"
	CCZOrder.addChild(imageAvatar, avatar, 1)  # imageAvatar.addChild(avatar, 1)
	avatar.position = imageAvatar.size * 0.5
	avatar.scale = Vector2(0.6, 0.6)
	initPositionByChair()
	initPosSkill()
	labelStunTime.visible = false
	resetNewGame()
	setZOrder()


## in the tree the anchored gun has its real place: its pivot on the centre of image_Bg (the layout's anchor). The
## position read in _init (initPositionByChair, out of the tree) put the pivot on image_Bg's top-left corner.
func _ready() -> void:
	pointOrigin = imageBg.size * 0.5 - imageGun.pivot_offset
	imageGun.position = pointOrigin
	var wing := imageBg.get_node_or_null("Wing") as Node2D
	if wing:
		wing.position = pointOrigin + imageGun.pivot_offset
	initPosSkill()  # the skill markers' places too (read through the same anchored parents)
	_placeChairLabels()  # gold / level labels, then the gold text against the gold icon
	updateGoldText(float(userInfo.get("gold", 0)) if userInfo else 0.0)
	EventBus.addListenerToNode(self, CustomEvent.TUT_VERSION_2_CAN_CHANGE_GUN, func(_d): _canChangeGun())


## _canChangeGun: the tutorial's change gun step gives my avatar its touch back
func _canChangeGun() -> void:
	if isMe():
		setTouchEnabled(true)


## setTouchEnabled(enabled): the avatar button only (RoomScene.setDistractionVisible)
func setTouchEnabled(enabled: bool) -> void:
	if hasUi("btnAvatar"):
		(ui("btnAvatar") as Control).mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE


func isTouchEnabled() -> bool:
	return hasUi("btnAvatar") and (ui("btnAvatar") as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE


func setReddotGunVisible(v: bool) -> void:
	ui("imageReddotGun").visible = v


func updateChild() -> void:
	imageBg = ui("imageBg")
	imageBgUserInRoom = ui("imageBgUserInRoom")
	imageGun = ui("imageGun")
	imagePointFire = ui("imagePointFire")
	imageFireEff = ui("imageFireEff")
	imageNet = ui("imageNet")
	imageBgGunList = ui("imageBgGunList")
	imageBgSuperMode = ui("imageBgSuperMode")
	imageBaseInventory = ui("imageBaseInventory")
	labelMyGunPower = ui("labelMyGunPower")
	labelLevel = ui("labelLevel")
	labelGold = ui("labelGold")
	imageGold = ui("imageGold")
	imageAvatar = ui("imageAvatar")
	labelStunTime = ui("labelStunTime")
	imageBgGunList.visible = false
	imageBgSuperMode.visible = false
	imageBaseInventory.visible = false
	var font := Utility.getNumberFont()
	for l in [labelMyGunPower, labelGold, labelLevel]:  # labelLevel: number font outside tw / cn
		if font:
			Utility._settings(l).font = font
		Utility.setOutline(l, Color.BLACK, 1)
	var ls := Utility._settings(labelMyGunPower)
	ls.font_color = Color.WHITE
	ls.shadow_color = Color.BLACK
	ls.shadow_offset = Vector2(2, 2)  # cc.size(2, -2)


func resetNewGame() -> void:
	imageFireEff.modulate.a = 0
	imageNet.visible = false
	imageBgGunList.rotation = 0
	imageBgSuperMode.rotation = 0
	setReddotGunVisible(false)  # shown by the unlock gun popup / the tutorial only
	setGunActive(false)
	setGunMine(false)
	isStunTime = false
	typeGunSkin = -1
	goldBk = 0
	inEffectGold = false
	removeAllCountDown()
	removeFoxAura()
	removePiranhaAura()
	removeElectricEelAura()
	removePegasusAura()
	_electricSkillInfo = null
	_pegasusSkillInfo = null
	_pegasusGold = 0.0
	stopUsingItemBuff()
	removeIconX2()
	removeIconAntiBomb()
	itemsUsing.clear()
	ItemActive = -1
	deactiveItemHongTam()
	fishTarget = null
	removeWing()
	typeWing = -1
	inEffectShowWing = false
	bulletVIPType = -1
	for a in [_anim_super, _anim_super_buff]:  # the super mode ring / cannon aura of the last player
		if a and is_instance_valid(a):
			_killTweens(a)
			var fa: Node = a.get_node_or_null("FrameAnim")
			if fa:
				a.remove_child(fa)  # detach + queue_free: never free() a node that may be processing now (FrameAnim.play)
				fa.queue_free()
			a.visible = false
	Utility.setOutline(labelLevel, Color.BLACK, 1)
	if gun:
		gun.reset()
	Utility.reloadImageTexture(imageBgUserInRoom, "room_gun_base.png")


func setZOrder() -> void:
	for k in Z_ORDER:
		var n = get(k) if k in self else (ui(k) if hasUi(k) else null)  # this[attr]: a field or a layout node
		if n is Node and is_instance_valid(n):
			CCZOrder.setLocalZOrder(n, Z_ORDER[k])


## gc.myRotation: labels / gold icon / avatar stay readable when the board is turned
func updateMyRotation(myRotation: int) -> void:
	_myRotation = myRotation
	for n in [labelGold, imageGold, imageAvatar]:
		n.rotation_degrees = myRotation
	if myRotation != 0:
		match _chair:
			CHAIR.BOTTOM_LEFT, CHAIR.TOP_LEFT:
				UIUtils.setCocosX(imageGold, 173.27)
			CHAIR.TOP_RIGHT, CHAIR.BOTTOM_RIGHT:
				UIUtils.setCocosX(imageGold, -25.64)
		_updateGoldIconBounds()
		if userInfo:
			updateGoldText(userInfo["gold"])


## per chair: labelGold, imageGold, labelLevel (Cocos points in image_Bg)
const CHAIR_LABELS := {
	CHAIR.BOTTOM_LEFT: [Vector2(162.81, 11.96), Vector2(68.53, 13.63), Vector2(11.14, 118.68)],
	CHAIR.TOP_LEFT: [Vector2(163.55, 33.74), Vector2(69.27, 33.74), Vector2(13.75, -85.37)],
	CHAIR.TOP_RIGHT: [Vector2(-42.37, 33.87), Vector2(-136.64, 33.74), Vector2(33.79, -85.98)],
	CHAIR.BOTTOM_RIGHT: [Vector2(-42.37, 11.87), Vector2(-136.64, 13.54), Vector2(33.49, 123.28)],
}


## the chair's gold / level labels (Cocos points: the parent's real size is only known in the tree, so _ready again)
func _placeChairLabels() -> void:
	var t: Array = CHAIR_LABELS.get(_chair, CHAIR_LABELS[CHAIR.BOTTOM_LEFT])
	UIUtils.setCocosPosition(labelGold, t[0])
	UIUtils.setCocosPosition(imageGold, t[1])
	UIUtils.setCocosPosition(labelLevel, t[2])
	if _myRotation != 0:
		updateMyRotation(_myRotation)
	_updateGoldIconBounds()


func initPositionByChair() -> void:
	var winSize := RoomUtil.WIN_SIZE
	var contentSize := size
	var bgSize := imageBgUserInRoom.size
	match _chair:
		CHAIR.BOTTOM_LEFT:
			imageBgUserInRoom.rotation_degrees = 0
			angleOrigin = -45
			labelLevel.rotation_degrees = 90
			labelStunTime.rotation_degrees = 0
			pointReady = Vector2(0, 0)
			pointWait = pointReady + Vector2(-bgSize.x, -bgSize.y)
			pointReact = pointReady + Vector2(130, 130)
		CHAIR.TOP_LEFT:
			imageBgUserInRoom.rotation_degrees = 90
			angleOrigin = 45
			labelLevel.rotation_degrees = -90
			labelStunTime.rotation_degrees = -90
			pointReady = Vector2(0, winSize.y - contentSize.y)
			pointWait = pointReady + Vector2(-bgSize.x, bgSize.y)
			pointReact = pointReady + Vector2(130, -50)
		CHAIR.TOP_RIGHT:
			imageBgUserInRoom.rotation_degrees = 180
			angleOrigin = 135
			labelLevel.rotation_degrees = -90
			labelStunTime.rotation_degrees = 180
			pointReady = Vector2(winSize.x - contentSize.x, winSize.y - contentSize.y)
			pointWait = pointReady + Vector2(bgSize.x, bgSize.y)
			pointReact = pointReady + Vector2(-70, -50)
		CHAIR.BOTTOM_RIGHT:
			imageBgUserInRoom.rotation_degrees = -90
			angleOrigin = -135
			labelLevel.rotation_degrees = 90
			labelStunTime.rotation_degrees = 90
			pointReady = Vector2(winSize.x - contentSize.x, 0)
			pointWait = pointReady + Vector2(bgSize.x, -bgSize.y)
			pointReact = pointReady + Vector2(-70, 130)
	labelGold.rotation_degrees = 0
	imageGold.rotation_degrees = 0
	setRotateGun(angleOrigin)
	_placeChairLabels()
	imageGun.scale = Vector2(GUN_SCALE, GUN_SCALE)
	imageFireEff.scale = imageFireEff.scale / GUN_SCALE
	pointOrigin = imageGun.position
	# pointFrom = imageGun.convertToWorldSpace(0, height / 2) with the seat at pointReady: the gun pivot
	var bgCenter := Vector2(contentSize.x * 0.5, contentSize.y * 0.5)  # image_Bg sits at the layer centre
	pointFrom = pointReady + bgCenter
	gun = Gun.new()
	gun.name = "gun"
	CCZOrder.addChild(imageGun, gun, 1)  # imageGun.addChild(gun, 1)
	gun.position = Vector2(0, imageGun.size.y * 0.5)
	gunId = 6
	gun.changeGun(gunId)
	isActive = false
	_setCocosPos(pointWait)
	updateGoldText(0)
	imageNet.rotation = imageBgUserInRoom.rotation


func _updateGoldIconBounds() -> void:
	var x := UIUtils.getCocosX(imageGold)
	var half := imageGold.size.x * 0.5 * imageGold.scale.x
	maxXImageGold = x + half + 2
	minXImageGold = x - half - 2


func rotateGun(target: Vector2) -> void:
	if not isActive or not isReady:
		return
	setRotateGun(getRotateGun(target))


func getRotateGun(target: Vector2) -> float:
	return -rad_to_deg(RoomUtil.getAngleXAxis(target.x - pointFrom.x, target.y - pointFrom.y))


## setRotateGun(angle): Cocos rotation (clockwise degrees) == Godot rotation_degrees
func setRotateGun(angle: float) -> void:
	imageGun.rotation_degrees = angle
	RotateWing(angle)


func changeGun(id: int, noActionChange: bool = false) -> void:
	gunId = id
	updatelabelPower()
	if typeWing >= 0 and inEffectShowWing:
		showWing()  # a gun change during the wings' unfold shows them at once
	if typeGunSkin != -1 or noActionChange:
		gun.changeGun(gunId)
		_placeFireEff()
		return
	if isMine and TutorialData.getInstance().inTutorial():
		highlightChangeGun()
	isCannonChanging = true
	# slide the cannon back along its axis by its size, swap the image, slide it back
	var sz := maxf(imageGun.size.x, imageGun.size.y)
	var dir := Vector2.from_angle(deg_to_rad(imageGun.rotation_degrees))  # Godot space (y down)
	var hide := pointOrigin - dir * sz
	if _gunTween and _gunTween.is_valid():
		_gunTween.kill()
	_gunTween = imageGun.create_tween()
	_gunTween.tween_property(imageGun, "position", hide, 0.2)
	_gunTween.tween_callback(func():
		gun.changeGun(gunId)
		_placeFireEff())
	_gunTween.tween_property(imageGun, "position", pointOrigin, 0.2)
	_gunTween.tween_interval(0.1)
	_gunTween.tween_callback(func(): isCannonChanging = false)


## the muzzle flash, the tracker ring and the super mode aura follow the cannon's length (changeGun / stopChangGun)
func _placeFireEff() -> void:
	UIUtils.setCocosPosition(imageFireEff, Vector2(gun.getGunWidth() * 0.88, imageGun.size.y * 0.50))
	updatePosHongTam()
	updateEffectSuperMode()


## updatePosHongTam: the tracker ring 0.7 along the barrel
func updatePosHongTam() -> void:
	var s := imageGun.get_node_or_null("spriteEffectHongTam") as Node2D
	if s and gun:
		s.position = UIUtils.cocosToLocal(imageGun, Vector2(gun.getGunWidth() * 0.7, imageGun.size.y * 0.5))


func updatelabelPower() -> void:
	var power := getPower()
	labelMyGunPower.text = RoomUtil.toMoneyString(power) if _superModeId >= 1 else RoomUtil.formatNumToStr(power, 2)


func stopChangGun() -> void:
	if _gunTween and _gunTween.is_valid():
		_gunTween.kill()
	imageGun.position = pointOrigin
	isCannonChanging = false
	gun.changeGun(gunId)
	_placeFireEff()


func setGunMine(value: bool) -> void:
	isMine = value
	imageNet.visible = isMine
	labelMyGunPower.visible = isMine
	imageBgSuperMode.visible = false
	imageBgGunList.visible = value
	imageBaseInventory.visible = value
	labelLevel.visible = isMine
	if isMine:
		z_index = RoomScene.Z_GAME_MY_SEAT  # setLocalZOrder(103): above the other seats


func setGunActive(value: bool) -> void:
	isActive = value
	if isActive:
		moveIn()
	else:
		moveOut()


func moveIn() -> void:
	_superModeId = -1
	setRotateGun(angleOrigin)
	_setCocosPos(pointWait)
	_newMoveTween().tween_method(_setCocosPos, pointWait, pointReady, 1.0)
	_moveTween.tween_callback(func():
		isReady = true
		_finishedMoveIn = true)
	imageBgUserInRoom.visible = true
	runEffectCarbon()


func moveOut() -> void:
	_superModeId = -1
	var from := _getCocosPos()
	_newMoveTween().tween_method(_setCocosPos, from, pointWait, 1.0)
	_moveTween.tween_callback(func(): isReady = false)
	_finishedMoveIn = false


var _netTween: Tween = null
var _rotTween: Tween = null
var _wingRotTween: Tween = null


## imageNet pulses forever (fade 128 / scale 1.0 <-> fade 255 / scale 1.1)
func runEffectCarbon() -> void:
	imageNet.visible = true
	imageNet.pivot_offset = imageNet.size * 0.5 if imageNet.pivot_offset == Vector2.ZERO else imageNet.pivot_offset
	if _netTween and _netTween.is_valid():
		_netTween.kill()  # imageNet.stopAllActions
	var t := imageNet.create_tween().set_loops()
	_netTween = t
	t.tween_property(imageNet, "modulate:a", 128 / 255.0, 1.0)
	t.parallel().tween_property(imageNet, "scale", Vector2.ONE, 1.0)
	t.tween_property(imageNet, "modulate:a", 1.0, 1.0)
	t.parallel().tween_property(imageNet, "scale", Vector2(1.1, 1.1), 1.0)


## Recoil (40 px back and forth, 0.05 s each), muzzle flash fade, turn to the target
func runEffectFire(target = null) -> void:
	if inEffectShowWing:
		return
	if isCannonChanging:
		stopChangGun()
	if _gunTween and _gunTween.is_valid():
		_gunTween.kill()
	imageGun.position = pointOrigin
	if typeGunSkin == -1:
		var dir := Vector2.from_angle(deg_to_rad(imageGun.rotation_degrees))
		_gunTween = imageGun.create_tween()
		_gunTween.tween_property(imageGun, "position", pointOrigin - dir * 40, 0.05)
		_gunTween.tween_property(imageGun, "position", pointOrigin, 0.05)
		imageFireEff.modulate.a = 1
		imageFireEff.create_tween().tween_property(imageFireEff, "modulate:a", 0.0, 0.2)
	else:
		gun.attack()
	if target != null:
		actionRotate(getRotateGun(target))


func actionRotate(rot: float) -> void:
	if _rotTween and _rotTween.is_valid():
		_rotTween.kill()
	var cur := imageGun.rotation_degrees
	_rotTween = imageGun.create_tween()
	_rotTween.tween_property(imageGun, "rotation_degrees", cur + wrapf(rot - cur, -180.0, 180.0), 0.18)  # cc.rotateTo
	var wing := imageBg.get_node_or_null("Wing") as Node2D
	if wing:
		if _wingRotTween and _wingRotTween.is_valid():
			_wingRotTween.kill()
		var wcur := wing.rotation_degrees
		_wingRotTween = wing.create_tween()
		_wingRotTween.tween_property(wing, "rotation_degrees", wcur + wrapf(rot - wcur, -180.0, 180.0), 0.18)


## setTypeGunSkin(type): the spine skin replaces the cannon (fire flash follows its width)
func setTypeGunSkin(type: int) -> void:
	typeGunSkin = type
	gun.setGunSkin(type, _chair)
	gun.idle()
	_placeFireEff()


## Bullet start point (Cocos, imageInGame): pointFrom + cannon length (imageGun width, GUN_SCALE + 0.2) toward target
func getHeadPoint(target: Vector2, dscale: float = 1.0) -> Vector2:
	var angle := atan2(target.y - pointFrom.y, target.x - pointFrom.x)
	var w := imageGun.size.x * dscale
	var point := Vector2(cos(angle), sin(angle)) * w
	pointHead = point * (GUN_SCALE + 0.2) + pointFrom
	return pointHead


func canFire() -> bool:
	if userInfo:
		var gunPower := getPower()
		if isUsingItem(ItemConstants.ITEM_ID.SPEED_UP):
			gunPower *= 2
		var isEnoughGold: bool = getCurrentTotalUserGold() >= gunPower
		return isReady and isEnoughGold and not isStunTime and not isCannonChanging
	return false


func updateUserInRoom(info) -> void:
	userInfo = info
	resetNewGame()
	if userInfo == null:
		setGunActive(false)
		return
	goldBk = userInfo["gold"]
	changeGun(RoomModule.getInstance().getGunClientID(userInfo["gunPower"]), true)
	Utility._settings(labelGold).font_size = 24
	updateGoldText(userInfo["gold"])
	labelLevel.text = "Lv. " + RoomUtil.numberToStr(userInfo["level"])
	setGunActive(true)
	setAvatar(str(userInfo.get("avatar", "")))
	if gun:
		gun.setUserId(userInfo["userId"])
	setCountry(int(userInfo.get("country", 0)))
	updateSkill(int(userInfo.get("skillType", 0)))
	_initReborn()
	if userInfo.get("gunMode", 0) > 1:
		updateSuperMode(userInfo["gunMode"])
	_getAndUpdateInfoGuild()


# ──────────────────────── Guild ────────────────────────

var guildMedalId := -1


## _getAndUpdateInfoGuild: the guild GuildManager already knows for this user (GET_USER_FREEMODE_INFO)
func _getAndUpdateInfoGuild() -> void:
	if userInfo == null:
		return
	var info = GuildManager.getInstance().getUserFreemodeInfo(int(userInfo["userId"]))
	if info:
		userInfo["guildId"] = int(info.get("guildId", -1))
		userInfo["guildBadge"] = int(info.get("guildAvatar", 0))
		userInfo["guildName"] = str(info.get("guildName", ""))
		userInfo["guildMedal"] = int(info.get("guildMedal", -1))


## updateGuildInfo(guildId, guildBadge, guildName, guildMedal, userId): GuildNetworkHandler's answer for this seat
func updateGuildInfo(guildId: int, guildBadge: int, guildName: String, guildMedal: int, userId: int) -> void:
	if userInfo and int(userInfo["userId"]) == userId:
		userInfo["guildId"] = guildId
		userInfo["guildBadge"] = guildBadge
		userInfo["guildName"] = guildName
		userInfo["guildMedal"] = guildMedal


## updateGuildMedal(guildMedalId): the worn guild medal item (kept only, like the JS)
func updateGuildMedal(id: int) -> void:
	guildMedalId = id
	if userInfo:
		userInfo["guildMedalId"] = id


func hasGuild() -> bool:
	return userInfo != null and int(userInfo.get("guildId", -1)) > 0


## exp of my shots (OPEN_FIRE), shown with the next catch (getAccomulateExpPoint)
var expOpenFire := 0.0


func accumulateExpPoint(exp: float) -> void:
	expOpenFire += exp


func getAccomulateExpPoint() -> float:
	var res := expOpenFire
	expOpenFire = 0.0
	return res


func updateGoldText(value: float) -> void:
	if isMe() and OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX:
		value = load("res://scenes/event/skin_puzzle_demo/progress.gd").sandbox_gold(value)
	labelGold.text = RoomUtil.numberToStr(value)
	# RoomModule.onUserGoldUpdate: the interact popup's gold follows
	var popup = RoomModule.getInstance().guiUseItem
	if popup and is_instance_valid(popup) and userInfo:
		popup.onUserGoldUpdate(int(userInfo.get("userId", 0)), value)
	var s := Utility._settings(labelGold)
	var w := _textWidth(labelGold)
	if w > 0:
		var fit := 107.0 / w * s.font_size  # calSizeGoldText
		if fit < s.font_size:
			s.font_size = int(fit)
			w = _textWidth(labelGold)
	# ignoreContentAdaptWithSize(true): the label is as wide as its text, centred on its anchor point
	UIUtils.setCocosWidth(labelGold, w)
	if _myRotation == 0:
		UIUtils.setCocosX(labelGold, maxXImageGold + w * 0.5)
	else:
		UIUtils.setCocosX(labelGold, minXImageGold - w * 0.5)


func updateGold(goldDelta: float) -> void:
	goldBk += goldDelta
	if inEffectGold:
		return
	if userInfo:
		userInfo["gold"] = maxf(userInfo["gold"] + goldDelta, 0)
		updateGoldText(userInfo["gold"])


## updateGoldFromLuckyStar(gold): the gold label counts up to the new total (45 steps of 0.03 s, then pops 1.5x),
## unless a buff / another count is running
func updateGoldFromLuckyStar(gold: float) -> void:
	if haveBuff() or inEffectGold:
		updateGold(gold)
		return
	inEffectGold = true
	goldBk += gold
	if userInfo == null:
		return
	if gold <= 0:
		inEffectGold = false
		userInfo["gold"] = goldBk
		updateGoldText(goldBk)
		return
	var step := int(gold / 45)
	var cur: float = userInfo["gold"]
	userInfo["gold"] = goldBk
	labelGold.pivot_offset = labelGold.size * 0.5
	labelGold.scale = Vector2.ONE * 1.15
	var t := labelGold.create_tween()
	for i in 45:
		t.tween_callback(func():
			if userInfo:
				cur = minf(cur + step, minf(userInfo["gold"], goldBk))
				updateGoldText(cur))
		t.tween_interval(0.03)
	t.tween_callback(func():
		if userInfo:
			userInfo["gold"] = goldBk
			updateGoldText(goldBk)
		inEffectGold = false)
	t.tween_property(labelGold, "scale", Vector2.ONE * 1.5, 0.4)
	t.tween_interval(0.8)
	t.tween_property(labelGold, "scale", Vector2.ONE, 0.4)


## earnItem(itemId, amount): "+N" with the item icon over my avatar
func earnItem(itemId: int, amount: float) -> void:
	if imageAvatar:
		GameUtils.animEarnItem(itemId, amount, imageBgUserInRoom, Vector2(UIUtils.getCocosX(imageAvatar), UIUtils.getCocosY(imageAvatar)),
			0, 1000, 0, false)


func setGoldTotal(goldTotal: float) -> void:
	goldTotal = maxf(goldTotal, 0)
	goldBk = goldTotal
	if inEffectGold:
		return
	if userInfo:
		userInfo["gold"] = goldTotal
		updateGoldText(goldTotal)


func setLevel(level: int) -> void:
	if userInfo:
		userInfo["level"] = maxi(level, 0)
		labelLevel.text = "Lv. " + RoomUtil.numberToStr(userInfo["level"])


# ──────────────────────── Gun list ────────────────────────

const MAX_GUN_ITEM_DISPLAY := 5
const GUN_ITEM_POS := [Vector2(5, 3), Vector2(30, 84), Vector2(77, 149), Vector2(144, 199), Vector2(223, 223)]

var gunItemList: Array = []
var gunItemDisplay: Array = []
var isShowSelectGun := false


## initGunItemList(gunItemList, modeList): the other guns of the zone on the arc around the seat
## (+ the super mode buttons of modeList: addListSuperModeItem)
func initGunItemList(list: Array, _modeList: Array = []) -> void:
	gunItemList = list.duplicate()
	RoomUtil.sortGunItemByGunPower(gunItemList)
	gunItemDisplay = []
	var count := 0
	var curGunPower := getPowerOri()
	for item in gunItemList:
		if count >= MAX_GUN_ITEM_DISPLAY:
			break
		if item["gunPower"] == curGunPower:
			continue
		var gunItem: GunItem = imageBgGunList.get_node_or_null("gunItem%d" % count)
		if gunItem == null:
			gunItem = GunItem.new()
			gunItem.name = "gunItem%d" % count
			imageBgGunList.add_child(gunItem)
			gunItem.initGunItem(_chair, item["gunPower"], Vector2(229, 1), GUN_ITEM_POS[count], userInfo, _myRotation)
			gunItem.setCocosPos(GUN_ITEM_POS[count])
		else:
			gunItem.updateGunItem(item["gunPower"], userInfo)
		gunItemDisplay.append(gunItem)
		count += 1
	imageBgSuperMode.visible = false
	if RoomModule.getInstance().isSuperModeAvailable():
		imageBgSuperMode.visible = true
		addListSuperModeItem(_modeList)
		var btnInfo: Control = ui("btnInfo")
		if btnInfo:
			if _chair == CHAIR.TOP_LEFT or _chair == CHAIR.BOTTOM_RIGHT:
				UIUtils.setCocosPosition(btnInfo, Vector2(imageBgSuperMode.size.x * 0.8978, imageBgSuperMode.size.y * 1.0354))
				btnInfo.rotation_degrees = 0
			else:
				UIUtils.setCocosPosition(btnInfo, Vector2(imageBgSuperMode.size.x * -0.0342, imageBgSuperMode.size.y * 0.0883))
				btnInfo.rotation_degrees = -90


func updateGunItemListAfterChangeGun() -> void:
	if gunItemList.is_empty():
		return
	var idx := 0
	for item in gunItemDisplay:
		if idx < gunItemList.size():
			if gunItemList[idx]["gunPower"] == getPowerOri():
				idx += 1
			if idx < gunItemList.size():
				item.updateGunItem(gunItemList[idx]["gunPower"], userInfo)
			idx += 1


## The gun list swings out around the seat (rotate to 90) or back (-5); the cannon hides while it is open
func setShowSelectGun(isShow: bool) -> void:
	var rotateTo := 90.0 if isShow else -5.0
	var wings := imageBg.get_node_or_null("Wing") as CanvasItem
	if wings:
		wings.visible = not isShow
	imageGun.visible = not isShow
	for panel in [imageBgGunList, imageBgSuperMode]:
		# stopAllActions first: a swing still running would end later with its old state (the list shut but
		# isShowSelectGun true, so the next avatar tap only "closes" it)
		var old = panel.get_meta(&"_selectGunTween") if panel.has_meta(&"_selectGunTween") else null
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		var t: Tween = panel.create_tween()
		panel.set_meta(&"_selectGunTween", t)
		t.tween_property(panel, "rotation_degrees", rotateTo, 0.2)
		if panel == imageBgGunList:
			t.tween_callback(func():
				isShowSelectGun = isShow
				RoomModule.getInstance().UpdateChangGun(isShowSelectGun))
	if isMe():
		labelLevel.visible = not isShow
		if is_instance_valid(_imgRank):
			_imgRank.visible = not isShow
	if RoomScene.instance and not TutorialData.getInstance().inTutorialV1():  # (setGuiAccumulateVisible is empty in the JS)
		RoomScene.instance.setGuiSkillItemListVisible(not isShow)
		RoomScene.instance.setItemCollecterVisible(not isShow)


func onTouchEndEvent(sender: Control) -> void:
	if sender == ui("btnAvatar"):
		onBtnAvatarTouched()
	elif sender == ui("btnInventory"):
		setShowSelectGun(false)
		QuickInventoryPopup.showPopup()
	elif sender == ui("btnInfo"):
		RoomModule.getInstance().showGuiSuperModeTut()


## my avatar toggles the gun list (not while a boss skill runs); another player's opens the interact popup
func onBtnAvatarTouched() -> void:
	if isMe():
		if not haveBuff():
			updateGunItemListAfterChangeGun()
			setShowSelectGun(not isShowSelectGun)
			ui("imageReddotGun").visible = false
		EventBus.dispatchCustomEvent("FINISHED_HAND_TIPS", avatar)  # the tutorial's hand on my avatar
	elif userInfo:
		RoomModule.getInstance().showGuiUseItem(userInfo)
	RoomModule.getInstance().hideGuiChat()


func setAvatar(url: String) -> void:
	if avatar:
		avatar.updateAvatar(url)


# ──────────────────────── Boss skills ────────────────────────

const SCALE_COUNT_DOWN_SECOND := 0.6  # GuiUserInRoom.ScaleCountDownSecond
const B := RoomConstants.BuffId

var _mapSkills: Dictionary = {}  # BUFF_ID -> SkillIngame (null when removed)
var _posSkills: Array = []  # pos_Skill0..3 in this layer (Godot)
var _posSkillLion := Vector2.ZERO
var _electricSkillInfo: SkillInfo = null
var _pegasusSkillInfo: SkillInfo = null


## initPosSkill: pos_Skill0..3 (inside the turned seat base) moved to this layer
func initPosSkill() -> void:
	_posSkills = []
	for i in 4:
		_posSkills.append(_localPos(ui("posSkill%d" % i)))
	_posSkillLion = _localPos(ui("posSkillLion"))


## the marker's origin in this layer's space (Utility.changeParent keeps the world position)
func _localPos(n: Control) -> Vector2:
	var t := Transform2D.IDENTITY
	var c: Node = n
	while c and c != self:
		if c is Control:
			t = (c as Control).get_transform() * t
		c = c.get_parent()
	return t.origin


func activeSkill(skillID: int, total_time: float) -> void:
	var skill: SkillIngame = getSkills(skillID)
	if skill == null:
		skill = SkillIngame.new(skillID, Time.get_ticks_msec(), total_time)
		_mapSkills[skillID] = skill
		var exceptNum := 1 if hasSkill(B.LION_AOE) else 0
		var num_skill := getNumSkill() - exceptNum
		var pos := getPosForNewSkill(skillID, num_skill)
		var spritePNG := "phoenix_countdown_ava.png"
		match skillID:
			B.FOX: spritePNG = "fox_countdown.png"
			B.LION_AOE: spritePNG = "lion_countdown.png"
			B.PIRANHA: spritePNG = "piranha_countdown.png"
			B.ELECTRIC_EEL: spritePNG = SkillInfo.getElectricSprite(SkillInfo.getElectricLevel(userInfo["userId"] if userInfo else 0))["countdown"]
			B.PEGASUS: spritePNG = SkillInfo.getPegasusSprite(userInfo["userId"] if userInfo else 0)["countdown"]
		var countDown := createProcessTimer(spritePNG, pos)
		countDown.visible = false
		countDown.name = "countdown%d" % skillID
		CCZOrder.addChild(self, countDown, 10)  # this.addChild(countDown, 10)
		skill.setCooldownDelegate(countDown)
		var s := 1.0 if num_skill == 1 else SCALE_COUNT_DOWN_SECOND
		if skillID == B.LION_AOE:
			s = 0.65
		s *= imageBg.scale.x
		countDown.scale = Vector2(s, s)
		if total_time > 0:  # from server
			showSkill(skillID)
	elif skillID == B.PHOENIX:
		skill.addTime(total_time)
	elif total_time > 0:
		skill.setTotalTime(total_time)
		skill.setRemainTime(total_time)


## GuiUserInRoom.createProcessTimer: radial countdown (cc.ProgressTimer TYPE_RADIAL) centred on pos
func createProcessTimer(frame: String, pos: Vector2) -> TextureProgressBar:
	var c := TextureProgressBar.new()
	c.texture_progress = ResMgr.getTexture(frame)
	c.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	c.min_value = 0
	c.max_value = 100
	c.value = 100
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if c.texture_progress:
		c.size = c.texture_progress.get_size()
	c.pivot_offset = c.size * 0.5
	c.position = pos - c.pivot_offset
	c.rotation_degrees = _myRotation
	return c


func deleteSkill(skill: SkillIngame) -> void:
	if skill == null:
		return
	var skillID := skill.getID()
	if skillID == B.PHOENIX:
		if is_instance_valid(effCirclePhoenix):
			_killTweens(effCirclePhoenix)
			var c := effCirclePhoenix
			var t := c.create_tween()
			t.tween_property(c, "position", _circlePhoenixPos(Vector2(-150, -150)), 0.75)
			t.parallel().tween_property(c, "modulate:a", 0.0, 0.75)
			t.tween_callback(func(): c.visible = false)
	elif skillID == B.FOX:
		hideFoxAura()
	elif skillID == B.PIRANHA:
		removePiranhaAura()
	elif skillID == B.ELECTRIC_EEL:
		removeElectricEelAura()
		_electricSkillInfo = null
	elif skillID == B.PEGASUS:
		removePegasusAura()
		_pegasusSkillInfo = null
	removeCountDown(skillID)
	_mapSkills.erase(skillID)
	layoutCountdownPosition()


func showSkill(skillID: int) -> void:
	var skill: SkillIngame = getSkills(skillID)
	if skill:
		skill.showCooldown()
	match skillID:
		B.FOX: showFoxAura()
		B.PHOENIX: createPhoenixAuraCircle()
		B.PIRANHA: showPiranhaAura()
		B.ELECTRIC_EEL: showElectricEelAura()
		B.PEGASUS: showPegasusAura()


# ──────────────────────── Skill auras ────────────────────────

## GuiUserInRoom.dPosFox: fox aura x on the cannon per gun
const D_POS_FOX := [Vector2(72.26, 22.07), Vector2(87.26, 39.07), Vector2(87.26, 34.07), Vector2(87.26, 52.07),
	Vector2(85.26, 45.07), Vector2(107.26, 32.07), Vector2(93.26, 36.07), Vector2(93.26, 55.07), Vector2(93.26, 55.07),
	Vector2(116.26, 63.07), Vector2(116.26, 63.07), Vector2(113.59, 116.40), Vector2(125.95, 70.59)]
const TIME_TO_COUNTDOWN_BUFF := 7.0

var effCirclePhoenix: Sprite2D = null


## two fire particles on the seat base (native only in the JS = the shipped apps) + the cannon aura fading in
func showFoxAura() -> void:
	if imageBgUserInRoom.get_node_or_null("particle_1") == null:
		var p1 := UIUtils.addParticleEffect(imageBgUserInRoom, Res.fire_Flame_02_plist, Vector2(100, -30))
		p1.name = "particle_1"
		p1.scale = Vector2.ONE * 0.4
		CCZOrder.setLocalZOrder(p1, 1)  # addChild(particle_1, 1)
	if imageBgUserInRoom.get_node_or_null("particle_2") == null:
		var p2 := UIUtils.addParticleEffect(imageBgUserInRoom, Res.fire_Flame_02_plist, Vector2(-30, 100))
		p2.name = "particle_2"
		p2.rotation_degrees = 90
		p2.scale = Vector2.ONE * 0.4
		CCZOrder.setLocalZOrder(p2, 1)
	var old := imageGun.get_node_or_null("foxGunAura")
	if old:  # detach + queue_free (see FrameAnim.play)
		imageGun.remove_child(old)
		old.queue_free()
	var aura := Sprite2D.new()
	aura.name = "foxGunAura"
	aura.texture = ResMgr.getFrame("fox_gun_aura.png")
	aura.scale = Vector2.ONE * 1.2
	aura.position = UIUtils.cocosToLocal(imageGun, Vector2(getPosFoxAura(gunId).x, imageGun.size.y * 0.5))
	aura.modulate.a = 0
	CCZOrder.addChild(imageGun, aura, 1)  # imageGun.addChild(foxGunAura, 1)
	aura.create_tween().tween_property(aura, "modulate:a", 1.0, 0.3)


func hideFoxAura() -> void:
	var aura := imageGun.get_node_or_null("foxGunAura") as CanvasItem
	if aura == null:
		return
	var t := aura.create_tween()
	t.tween_property(aura, "modulate:a", 0.0, 0.3)
	t.tween_callback(removeFoxAura)


func removeFoxAura() -> void:
	for n in [imageGun.get_node_or_null("foxGunAura"), imageBgUserInRoom.get_node_or_null("particle_1"),
			imageBgUserInRoom.get_node_or_null("particle_2")]:
		if n:
			n.name = "_removed"
			n.queue_free()


## the JS reads dPosFox[this.gunId] whatever gunID is passed
func getPosFoxAura(gunID: int) -> Vector2:
	if gunID >= 0 and gunID <= D_POS_FOX.size() - 1:
		return D_POS_FOX[gunId]
	return D_POS_FOX[D_POS_FOX.size() - 1]


## the "aura_Phoenix" ring under the seat base: frames loop, breathes (fade 128 / scale 1.1 <-> 255 / 1.15),
## slides from (-150, -150) to (0, 0); anchor (0, 0)
func createPhoenixAuraCircle() -> void:
	if not is_instance_valid(effCirclePhoenix):
		effCirclePhoenix = Sprite2D.new()
		effCirclePhoenix.name = "effCirclePhoenix"
		effCirclePhoenix.centered = false
		effCirclePhoenix.texture = ResMgr.getFrame("aura_Phoenix00.png")
		effCirclePhoenix.scale = Vector2.ONE * 1.1
		CCZOrder.addChild(imageBgUserInRoom, effCirclePhoenix, 0)  # addChild(effCirclePhoenix, 0)
		effCirclePhoenix.position = _circlePhoenixPos(Vector2(-150, -150))
	var c := effCirclePhoenix
	c.visible = true
	_killTweens(c)
	FrameAnim.play(c, FrameAnim.names("aura_Phoenix", 14, 2, 2), 0.05, 0)
	var breathe := c.create_tween().set_loops()
	breathe.tween_property(c, "modulate:a", 128 / 255.0, 0.7)
	breathe.parallel().tween_property(c, "scale", Vector2.ONE * 1.1, 0.7)
	breathe.tween_property(c, "modulate:a", 1.0, 0.7)
	breathe.parallel().tween_property(c, "scale", Vector2.ONE * 1.15, 0.7)
	var slide := c.create_tween()
	slide.tween_property(c, "position", _circlePhoenixPos(Vector2.ZERO), 0.75)
	c.set_meta(&"tweens", [breathe, slide])


## anchor (0, 0) at a Cocos point of imageBgUserInRoom = the sprite's bottom-left (Cocos scales from it too;
## approximated with the top-left origin of Sprite2D offset by the scaled height)
func _circlePhoenixPos(p: Vector2) -> Vector2:
	var h := effCirclePhoenix.texture.get_size().y * effCirclePhoenix.scale.y if effCirclePhoenix and effCirclePhoenix.texture else 0.0
	return UIUtils.cocosToLocal(imageBgUserInRoom, p) - Vector2(0, h)


## stopAllActions for the tweens kept on the node
func _killTweens(n: Node) -> void:
	for t in n.get_meta(&"tweens", []):
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()
	n.set_meta(&"tweens", [])


func showPiranhaAura() -> void:
	removePiranhaAura()
	var aura := Sprite2D.new()
	aura.name = "piranhaGunAura"
	aura.texture = ResMgr.getFrame("piranha_gun_aura.png")
	aura.scale = Vector2.ONE * 1.4
	aura.position = imageBg.size * 0.5
	aura.modulate.a = 0
	_addToImageBg(aura, 2)
	aura.create_tween().tween_property(aura, "modulate:a", 0.85, 0.3)
	var spin := aura.create_tween().set_loops()
	spin.tween_property(aura, "rotation_degrees", 360.0, 15).from(0.0)


func showElectricEelAura() -> void:
	if userInfo == null:
		return  # already left the room
	var level := SkillInfo.getElectricLevel(userInfo["userId"])
	removeElectricEelAura()
	var aura := Sprite2D.new()
	aura.name = "ElectricEelAura"
	aura.scale = Vector2.ONE * 1.5
	aura.position = UIUtils.cocosToLocal(imageBg, Vector2(50, 50))
	aura.modulate = SkillInfo.getElectricColor(level)
	aura.modulate.a = 0
	_addToImageBg(aura, 200)
	FrameAnim.play(aura, FrameAnim.names("BuffElectric_", 18, 1, 5), 1.0 / 17, 0)
	aura.create_tween().tween_property(aura, "modulate:a", 130 / 255.0, 0.3)


func showPegasusAura() -> void:
	removePegasusAura()
	var aura := Sprite2D.new()
	aura.name = "PegasusAura"
	aura.position = UIUtils.cocosToLocal(imageBg, Vector2(50, 50))
	aura.modulate.a = 0
	_addToImageBg(aura, 200)
	FrameAnim.play(aura, FrameAnim.names("pegasus_wind_", 15, 1, 2, 1), 1.0 / 14, 0)
	aura.create_tween().tween_property(aura, "modulate:a", 1.0, 0.3)


func removePiranhaAura() -> void:
	_removeFromImageBg("piranhaGunAura")


func removeElectricEelAura() -> void:
	_removeFromImageBg("ElectricEelAura")


func removePegasusAura() -> void:
	_removeFromImageBg("PegasusAura")


func _removeFromImageBg(n: String) -> void:
	var c := imageBg.get_node_or_null(n)
	if c:
		c.name = "_removed"
		c.queue_free()


## imageBg.addChild(node, z)
func _addToImageBg(node: Node, z: int) -> void:
	CCZOrder.addChild(imageBg, node, z)


func deactiveSkill(skillID: int) -> void:
	var skill: SkillIngame = getSkills(skillID)
	if skill:
		deleteSkill(skill)


## toActiveEffPhoenix(remainTime, timeAdd)
func toActiveEffPhoenix(remainTime: float, timeAdd: float) -> void:
	var skill: SkillIngame = getSkills(B.PHOENIX)
	if skill:
		skill.addTime(timeAdd)
		skill.setRemainTime(remainTime)
	else:
		activeSkill(B.PHOENIX, remainTime)


func getSkills(skillID: int) -> SkillIngame:
	return _mapSkills.get(skillID)


func hasSkill(skillID: int) -> bool:
	var s: SkillIngame = _mapSkills.get(skillID)
	return s != null and not s.isFinished()


func haveFoxBuff() -> bool:
	return hasSkill(B.FOX)


func havePhoenixBuff() -> bool:
	return hasSkill(B.PHOENIX)


func haveLionBuff() -> bool:
	return hasSkill(B.LION_AOE)


func haveBuff() -> bool:
	return getNumSkill() > 0


func getNumSkill() -> int:
	var n := 0
	for s in _mapSkills.values():
		if s and not s.isFinished():
			n += 1
	return n


func getPosForNewSkill(skillID: int, num_skill: int) -> Vector2:
	if skillID == B.LION_AOE:
		return _posSkillLion
	return _posSkills[clampi(num_skill - 1, 0, _posSkills.size() - 1)]


func layoutCountdownPosition() -> void:
	var id := 0
	for s in _mapSkills.values():
		if s and not s.isFinished():
			var c: TextureProgressBar = s.getCooldown()
			if not is_instance_valid(c):
				continue
			var sc := (1.0 if id == 0 else SCALE_COUNT_DOWN_SECOND) * imageBg.scale.x
			c.scale = Vector2(sc, sc)
			c.position = _posSkills[mini(id, _posSkills.size() - 1)] - c.pivot_offset
			id += 1


func removeCountDown(skillID: int) -> void:
	var c := get_node_or_null("countdown%d" % skillID)
	if c:
		c.queue_free()


func removeAllCountDown() -> void:
	for k in _mapSkills.keys():
		removeCountDown(k)
	_mapSkills.clear()


## updateSkillTimer: skills count down every frame, finished ones are removed
func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_processSkills(dt)
	DebugOverlay.addPart(&"seatProc", t0)


func _processSkills(dt: float) -> void:
	for s in _mapSkills.values():  # values() is already a copy (deleteSkill erases from the map)
		if s:
			s.updateTime(dt)
			if s.isFinished():
				deleteSkill(s)
	var room := RoomScene.instance
	if isMine and is_instance_valid(room):
		var bufftime := getRemainBuffTime()
		if bufftime <= TIME_TO_COUNTDOWN_BUFF and bufftime > 0:
			room.countdownBuff()
		else:
			room.hideCountDownBuff()
		bufftime = getRemainBuffTimePegasus()
		if bufftime <= TIME_TO_COUNTDOWN_BUFF and bufftime > 0:
			room.countdownBuff(true)
		else:
			room.hideCountDownBuff(true)


## the longest remaining time of the skills except pegasus
func getRemainBuffTime() -> float:
	var m := 0.0
	for s in _mapSkills.values():
		if s and s.getID() != B.PEGASUS and s.getRemainTime() > m:
			m = s.getRemainTime()
	return m


func getRemainBuffTimePegasus() -> float:
	var skill: SkillIngame = getSkills(B.PEGASUS)
	return skill.getRemainTime() if skill else 0.0


func setElectricSkillInfo(info: SkillInfo) -> void: _electricSkillInfo = info
func getElectricSkillInfo() -> SkillInfo: return _electricSkillInfo
func setPegasusSkillInfo(info: SkillInfo) -> void: _pegasusSkillInfo = info
func getPegasusSkillInfo() -> SkillInfo: return _pegasusSkillInfo


## getCurrentTotalUserGold: gold + what the skills collected meanwhile
var totalBuffGold := 0.0


func getCurrentTotalUserGold() -> float:
	var raw := getRawTotalUserGold()
	if isMe() and OS.is_debug_build() and GC.SERVER_ID == GC.SERVER_SANDBOX:
		return load("res://scenes/event/skin_puzzle_demo/progress.gd").sandbox_gold(raw)
	return raw


func getRawTotalUserGold() -> float:
	return (userInfo["gold"] if userInfo else 0.0) + totalBuffGold + _pegasusGold


var _pegasusGold := 0.0


# ──────────────────────── Items in use ────────────────────────

var haveBuffGold := false
var isPlayBombX5 := false
var ItemActive := -1  # the last item activated on this seat (-1 none)
var itemsUsing: Dictionary = {}
var effCircleBuff: Sprite2D = null
var iconX2: IconItemCooldown = null
var iconAntiBomb: IconItemCooldown = null


func setUsingItem(itemId: int, b: bool) -> void:
	itemsUsing[itemId] = b


func isUsingItem(itemId: int) -> bool:
	return itemsUsing.get(itemId, false)


## buff gold items (25 / 50 / 100 %): the lightning circle on the seat base
func startUsingItemBuff() -> void:
	showEffCircleBuff()
	haveBuffGold = true


## stopUsingItemBuff: the gold buff ring goes, the gold buff state ends
func stopUsingItemBuff() -> void:
	hideEffCircleBuff()
	haveBuffGold = false


func showEffCircleBuff() -> void:
	if not is_instance_valid(effCircleBuff):
		effCircleBuff = Sprite2D.new()
		effCircleBuff.name = "effCircleBuff"
		effCircleBuff.position = imageBgUserInRoom.size * 0.5
		CCZOrder.addChild(imageBgUserInRoom, effCircleBuff, 0)  # addChild(effCircleBuff, 0)
	FrameAnim.play(effCircleBuff, FrameAnim.names("effbuff_lightning_", 28, 2, 5), 0.05, 0)
	effCircleBuff.visible = true


func hideEffCircleBuff() -> void:
	if is_instance_valid(effCircleBuff):
		effCircleBuff.visible = false


func _addIconX2CoolDown() -> void:
	removeIconX2()
	iconX2 = _newItemIcon(ItemConstants.ITEM_ID.X2EXP, "iconX2")
	_layoutIconSkills()


func removeIconX2() -> void:
	if iconX2:
		iconX2.queue_free()
		iconX2 = null
		_layoutIconSkills()


func _addIconAntiBombCoolDown() -> void:
	removeIconAntiBomb()
	iconAntiBomb = _newItemIcon(ItemConstants.ITEM_ID.ANTI_BOMB, "iconAntiBomb")
	_layoutIconSkills()


func removeIconAntiBomb() -> void:
	if iconAntiBomb:
		iconAntiBomb.queue_free()
		iconAntiBomb = null
		_layoutIconSkills()


## IconItemCooldown on the seat base, turned so it reads upright (the base itself is turned per chair)
func _newItemIcon(itemId: int, n: String) -> IconItemCooldown:
	var icon := IconItemCooldown.new(itemId)
	icon.name = n
	icon.setIconScale(0.8)
	icon.startCountdown(ItemSkill.TypeCountDown.Using)
	CCZOrder.addChild(imageBgUserInRoom, icon, Z_ORDER.iconShield)  # addChild(iconX2, zOrder.iconShield)
	var rotation_ := _myRotation
	if _chair == CHAIR.TOP_RIGHT or _chair == CHAIR.TOP_LEFT:
		rotation_ += 180
	if _chair == CHAIR.BOTTOM_RIGHT or _chair == CHAIR.TOP_LEFT:
		rotation_ += 90
	icon.setIconRotation(rotation_)
	return icon


## the item icons in a row around pos_AntiBomb (x / y swapped on the chairs whose base is turned 90 degrees)
func _layoutIconSkills() -> void:
	var anchor: Control = ui("posAntiBomb")
	var x := UIUtils.getCocosX(anchor)
	var y := UIUtils.getCocosY(anchor)
	var center := Vector2(y, x) if _chair == CHAIR.TOP_LEFT or _chair == CHAIR.BOTTOM_RIGHT else Vector2(x, y)
	var icons := []
	if iconX2:
		icons.append(iconX2)
	if iconAntiBomb:
		icons.append(iconAntiBomb)
	var dx := 50.0
	var xFirst := center.x - 0.5 * (icons.size() - 1) * dx  # meow.utils.layoutHorizontal
	for i in icons.size():
		icons[i].position = UIUtils.cocosToLocal(imageBgUserInRoom, Vector2(xFirst + dx * i, center.y))


func resetPegasusBuffGold() -> void: _pegasusGold = 0.0
func updateGoldPegasus(gold: float) -> void: _pegasusGold += gold
func setPegasusGold(gold: float) -> void: _pegasusGold = gold
func getPegasusGold() -> float: return _pegasusGold


func updateGoldBK(gold: float) -> void:
	goldBk = gold
	if userInfo:
		userInfo["gold"] = gold
	updateGoldText(goldBk)


func getPointGoldLb() -> Vector2:
	return labelGold.get_global_transform() * labelGold.pivot_offset


## getPower: gun power x the super mode value
func getPower() -> int:
	var power := RoomModule.getInstance().getGunPowerByClientID(gunId)
	if _superModeId >= 1:
		power *= RoomModule.getInstance().getSuperModeValue(_superModeId)
	return power


func isPowerUp() -> bool:
	return _superModeId > 0


## the client bot id (negative) of the seat, 0 for a real player
func getBotId() -> int:
	return int(userInfo.get("botId", 0)) if userInfo else 0


func isFree() -> bool:
	return userInfo == null


func isMe() -> bool:
	return userInfo != null and userInfo["userId"] == RoomModule.getInstance().myUserId


func getChair() -> int:
	return _chair


## setElementScale(value): imageBg.setScale
func setElementScale(value: float) -> void:
	imageBg.scale = Vector2(value, value)


# ──────────────────────── Helpers ────────────────────────

## getVirtualRendererSize().width: width of the label's text with its current font
static func _textWidth(l: Label) -> float:
	var ls := l.label_settings
	var font: Font = ls.font if ls and ls.font else l.get_theme_font(&"font")
	var fs: int = ls.font_size if ls else l.get_theme_font_size(&"font_size")
	return font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + (ls.outline_size if ls else 0)


## Cocos position of this layer (bottom-left) in the parent
func _setCocosPos(p: Vector2) -> void:
	var ph: float = myParent.size.y if myParent else RoomUtil.WIN_SIZE.y
	position = Vector2(p.x, ph - p.y - size.y)


func _getCocosPos() -> Vector2:
	var ph: float = myParent.size.y if myParent else RoomUtil.WIN_SIZE.y
	return Vector2(position.x, ph - position.y - size.y)


func _newMoveTween() -> Tween:
	if _moveTween and _moveTween.is_valid():
		_moveTween.kill()
	_moveTween = create_tween()
	return _moveTween


# ──────────────────────── Tracker (hồng tâm) ────────────────────────

var useHongTam := false
var fishTarget = null  # Fish, or the jackpot (JackpotCrab answers the same calls)


func setFishTarget(f) -> void:
	fishTarget = f


func getFishTarget():
	return fishTarget if is_instance_valid(fishTarget) else null


## getPosLine: the avatar on the board (Cocos, imageInGame) — where the aim line starts
func getPosLine() -> Vector2:
	var room := RoomScene.instance
	if room == null or avatar == null:
		return _getCocosPos()
	return room._toLogic(avatar.get_global_transform_with_canvas().origin)


## activeItemHongTam: the tracker ring spins on the cannon
func activeItemHongTam() -> void:
	useHongTam = true
	var s := imageGun.get_node_or_null("spriteEffectHongTam") as Sprite2D
	if s == null:
		s = Sprite2D.new()
		s.name = "spriteEffectHongTam"
		s.texture = ResMgr.getFrame("effect_HongTam.png")
		CCZOrder.addChild(imageGun, s, 10)  # imageGun.addChild(spriteEffectHongTam, 10)
		s.position = UIUtils.cocosToLocal(imageGun, Vector2(gun.getGunWidth() * 0.7 if gun else 0.0, imageGun.size.y * 0.5))
	s.visible = true
	_killTweens(s)
	var t := s.create_tween().set_loops()
	t.tween_property(s, "rotation_degrees", -360.0, 1.5).as_relative()
	s.set_meta(&"tweens", [t])


func deactiveItemHongTam() -> void:
	useHongTam = false
	var s := imageGun.get_node_or_null("spriteEffectHongTam")
	if s:
		s.visible = false


# ──────────────────────── Wings ────────────────────────

var typeWing := -1
var inEffectShowWing := false
var bulletVIPType := -1  # the VIP trail item of the bullets of this seat


func updateBulletTrailVIP(t: int) -> void:
	bulletVIPType = t


## setWingType(type): -1 = none
func setWingType(type: int) -> void:
	typeWing = type
	removeWing()
	if typeWing > 0:
		updateWing()


## updateWing: some wings unfold first (WingEffectShow at the base, the cannon pops after 0.7 s), then showWing
func updateWing() -> void:
	inEffectShowWing = false
	if typeWing < 0:
		CCZOrder.setLocalZOrder(imageNet, 1)  # imageNet.setLocalZOrder(1)
		return
	CCZOrder.setLocalZOrder(imageNet, -2)  # net z -2: under the wings (-1)
	inEffectShowWing = true
	var show := Wings.createShow(typeWing) if Wings.ANIM_SHOW_IDS.has(typeWing) else null
	if show == null:
		showWing()
		return
	var old := imageBg.get_node_or_null("wingEffectShow")
	if old:  # detach + queue_free (see FrameAnim.play)
		imageBg.remove_child(old)
		old.queue_free()
	show.rotation_degrees = imageBgUserInRoom.rotation_degrees
	show.position = UIUtils.cocosToLocal(imageBg, Vector2(23, 23))
	CCZOrder.addChild(imageBg, show, -1)  # imageBg.addChild(wingEffectShow, -1): over the net (-2)
	var base := imageGun.scale
	var t := imageGun.create_tween()
	t.tween_interval(0.7)
	t.tween_property(imageGun, "scale", base + Vector2(0.3, 0.3), 0.1)
	t.tween_property(imageGun, "scale", base, 0.1)
	t.tween_callback(showWing)


## showWing: the wings under the cannon, turned with it
func showWing() -> void:
	isReady = true
	inEffectShowWing = false
	var show := imageBg.get_node_or_null("wingEffectShow")
	if show:
		show.queue_free()
		show.name = "_removed"
	removeWing()
	var wing := Wings.create(typeWing)
	if wing == null:
		return
	wing.position = imageGun.position + imageGun.pivot_offset  # pointOrigin (anchor point)
	wing.rotation_degrees = imageGun.rotation_degrees
	wing.scale = Vector2.ONE * Wings.scaleFor(typeWing)
	CCZOrder.addChild(imageBg, wing, -1)  # imageBg.addChild(wing, -1): under the cannon, over the net (-2)
	Wings.setSuperModeId(wing, typeWing, maxi(_superModeId, 0))


func RotateWing(rot: float) -> void:
	var wing := imageBg.get_node_or_null("Wing") as Node2D
	if wing:
		wing.rotation_degrees = rot


func removeWing() -> void:
	var wing := imageBg.get_node_or_null("Wing")
	if wing:
		wing.name = "_removed"
		wing.queue_free()


# ──────────────────────── HUD / gems (equipments) ────────────────────────

var hudId := -1
var avatarBorder: TextureRect = null
var _imgGems: Array[TextureRect] = []
var _gemIDs: Array = []


## updateHud(hudId): the item HUD = an avatar frame + the seat base picture (-1 = the normal seat)
## VIP gold / platinum / diamond: a new Avatar with the HUD border (it plays the VIP spine) fitting imageAvatar
func updateHud(p_hudId: int) -> void:
	hudId = p_hudId
	if hudId <= 0:
		if avatarBorder:
			avatarBorder.queue_free()
			avatarBorder = null
		_replaceAvatar("")
		_resetAvatar()
		Utility.reloadImageTexture(imageBgUserInRoom, "room_gun_base.png")
		return
	var cfg := ItemsManager.getInstance().getItemConfig(hudId)
	var hud: Dictionary = cfg.data.get("hud", {}) if cfg else {}
	var ID := ItemConstants.ITEM_ID
	var frame: String = hud.get("freemodeAvatar", "")
	if avatarBorder == null:
		avatarBorder = TextureRect.new()
		avatarBorder.name = "avatarBorder"
		avatarBorder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		CCZOrder.addChild(imageAvatar, avatarBorder, 2)  # imageAvatar.addChild(avatarBorder, 2)
		var bdx := 0.0
		var bdy := 3.0
		if hudId == ID.DRAGON_KNIGHT_HUD:
			bdx = 2
			bdy = 10
		elif hudId == ID.VIP_GOLD_HUD:
			bdy = 0
		avatarBorder.set_meta(&"offset", Vector2(bdx, bdy))
	avatarBorder.visible = true
	avatarBorder.texture = ResMgr.getFrame(frame)
	if avatarBorder.texture:
		avatarBorder.size = avatarBorder.texture.get_size()
	var bo: Vector2 = avatarBorder.get_meta(&"offset", Vector2.ZERO)
	avatarBorder.position = imageAvatar.size * 0.5 + Vector2(bo.x, -bo.y) - avatarBorder.size * 0.5
	var dx := 3.0
	var dy := 3.0
	match hudId:
		ID.VIP_GOLD_HUD:
			dx = -3
			dy = 0
		ID.VIP_PLATINUM_HUD:
			dx = -1
			dy = 3.5
		ID.VIP_DIAMOND_HUD:
			dx = -2
			dy = 3
		ID.ATW_HUD_GOLD:
			dx = 1.5
			dy = 3
		ID.ROYAL_HUD:
			dx = 0
			dy = 0
		ID.LABOUR_HUD:
			dx = 3
			dy = 4
		ID.HALLOWEEN_HUD:
			dx = 0
			dy = 4
		ID.MITSURI_HUD:
			dx = 2
			dy = 4
	if not Avatar.checkIsSpineHUD(hudId):
		_replaceAvatar("")
	avatar.setBorderVisible(false)
	avatar.position = imageAvatar.size * 0.5 + Vector2(dx, -dy)
	var base: String = hud.get("freemodeBase", "")
	if base != "":
		Utility.reloadImageTexture(imageBgUserInRoom, base)
	if Avatar.checkIsSpineHUD(hudId):
		_replaceAvatar(frame)
		avatarBorder.visible = false


## new Avatar(url, CIRCLE, border): border "" = the plain avatar (scale 0.6); a HUD border fits imageAvatar
func _replaceAvatar(borderFrame: String) -> void:
	if avatar and avatar.borderName == (borderFrame if borderFrame != "" else "ica_avatar.png"):
		return
	var url := ""
	var uid := -1
	if avatar:
		url = avatar.getUrl()
		uid = avatar.getUserID()
		imageAvatar.remove_child(avatar)
		avatar.queue_free()
	avatar = Avatar.create(url, Avatar.AVATAR_TYPE_CIRCLE, borderFrame)
	avatar.name = "avatar"
	avatar.setUserID(uid)
	# resetAvatar: addChild(avatar, 1); the spine HUD avatar: addChild(avatar) (z 0)
	CCZOrder.addChild(imageAvatar, avatar, 1 if borderFrame == "" else 0)
	avatar.position = imageAvatar.size * 0.5
	if borderFrame == "":
		avatar.scale = Vector2(0.6, 0.6)
	else:
		avatar.adaptWithSize(imageAvatar.size.x * imageAvatar.scale.x, imageAvatar.size.y * imageAvatar.scale.y)


## resetAvatar: the plain round avatar back in the middle of imageAvatar
func _resetAvatar() -> void:
	if avatar:
		avatar.position = imageAvatar.size * 0.5
		avatar.setBorderVisible(true)


## _initGems: three gem slots down the left of the seat base (scale 0.8)
func _initGems() -> void:
	var parent := imageBgUserInRoom
	var dy := 3.0
	var y := parent.size.x * 0.85
	for i in 3:
		var g := TextureRect.new()
		g.name = "_imgGem%02d" % i
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.texture = ResMgr.getFrame(["gem_001.png", "gem_002.png", "gem_007.png"][i])
		if g.texture:
			g.size = g.texture.get_size()
		g.pivot_offset = g.size * 0.5
		g.scale = Vector2.ONE * 0.8
		parent.add_child(g)
		UIUtils.setCocosPosition(g, Vector2(parent.size.x * 0.14, y))
		y -= g.size.y * 0.8 + dy
		g.visible = false
		_imgGems.append(g)


## setGems(gemIDs): the gem icons in order; the level label moves up when there are gems
func setGems(gemIDs: Array) -> void:
	if _imgGems.is_empty():
		_initGems()
	for g in _imgGems:
		g.visible = false
	_gemIDs = gemIDs
	var index := 0
	for id in gemIDs:
		var cfg := ItemsManager.getInstance().getItemConfig(id)
		if cfg and index < _imgGems.size():
			Utility.reloadImageTexture(_imgGems[index], cfg.getIcon())
			_imgGems[index].visible = true
			index += 1
	_layoutLv()


func hasGem() -> bool:
	return not _imgGems.is_empty() and _imgGems[0].visible


## _layoutLv: the level label above the gems (+60 with the reborn badge; TODO: + 60 with the guild medal)
func _layoutLv() -> void:
	var extra := 0.0
	if hasGem():
		extra = 140.0 + (60.0 if is_instance_valid(_imgRank) else 0.0)
	match _chair:
		CHAIR.BOTTOM_LEFT: UIUtils.setCocosPosition(labelLevel, Vector2(11.14, 118.68 + extra))
		CHAIR.TOP_LEFT: UIUtils.setCocosPosition(labelLevel, Vector2(13.75, -85.37 - extra))
		CHAIR.TOP_RIGHT: UIUtils.setCocosPosition(labelLevel, Vector2(33.79, -85.98 - extra))
		CHAIR.BOTTOM_RIGHT: UIUtils.setCocosPosition(labelLevel, Vector2(33.49, 123.28 + extra))


# ──────────────────────── Super mode ────────────────────────

var _anim_super: Sprite2D = null  # the ring on the avatar
var _anim_super_buff: Sprite2D = null  # the aura on the cannon


## addListSuperModeItem(modeList): the mode buttons in place of btnSuper0..2 (locked ones after 2 are skipped)
func addListSuperModeItem(modeList: Array) -> void:
	if modeList.is_empty():
		return
	for c in imageBgSuperMode.get_children():
		if c is SuperModeItem:
			c.queue_free()
	var numItem := 0
	for i in modeList.size():
		if modeList[i] < 0 and numItem >= 2:
			continue
		var node: Control = ui("btnSuper%d" % i) if hasUi("btnSuper%d" % i) else null
		if node == null:
			continue
		numItem += 1
		var item := SuperModeItem.new()
		item.updateInfo(_chair, modeList[i], i, _myRotation)
		imageBgSuperMode.add_child(item)
		item.position = node.position + node.pivot_offset
		node.visible = false


## updateSuperMode(newMode): the mode value -> its index; power x value, the avatar ring + cannon aura
func updateSuperMode(newMode: int) -> void:
	var list := RoomModule.getInstance().getListSuperMode()
	var newID := -1
	for i in list.size():
		if absi(list[i]) == newMode:
			newID = i
			break
	if newID == -1 or _superModeId == newID:
		return
	_superModeId = newID
	updatelabelPower()
	gun.setSuperModeId(_superModeId)
	var wingNode := imageBg.get_node_or_null("Wing")
	if wingNode:
		Wings.setSuperModeId(wingNode, typeWing, _superModeId)
	var buffFrames: Array = []
	if _superModeId == 0:
		if _anim_super:
			_anim_super.visible = false
		if _anim_super_buff:
			_anim_super_buff.visible = false
	else:
		if _anim_super == null:
			_anim_super = Sprite2D.new()
			_anim_super.name = "_anim_super"
			CCZOrder.addChild(imageAvatar, _anim_super, 0)  # z 0: under the avatar (1)
		_anim_super.visible = true
		_killTweens(_anim_super)
		var oldFrames := _anim_super.get_node_or_null("FrameAnim")
		if oldFrames:
			_anim_super.remove_child(oldFrames)  # stopAllActions: the x25 frames (detach + queue_free, see FrameAnim.play)
			oldFrames.queue_free()
		_anim_super.position = imageAvatar.size * 0.5
		_anim_super.rotation_degrees = 0
		if _superModeId == 1:
			_anim_super.texture = ResMgr.getFrame("x5_anim.png")
			_anim_super.centered = false
			var sz := _anim_super.texture.get_size() if _anim_super.texture else Vector2.ZERO
			_anim_super.offset = -Vector2(0.54 * sz.x, (1 - 0.51) * sz.y)
			_anim_super.scale = Vector2.ONE * 0.7
			var spin := _anim_super.create_tween().set_loops()
			spin.tween_property(_anim_super, "rotation_degrees", 360.0, 4.0).as_relative()
			_anim_super.set_meta(&"tweens", [spin])
			buffFrames = FrameAnim.names("Gun_Buff_0_", 3, 1, 1)
		else:
			_anim_super.centered = true
			_anim_super.offset = Vector2.ZERO
			_anim_super.scale = Vector2.ONE * 0.68
			FrameAnim.play(_anim_super, FrameAnim.names("anim_x25_", 16, 2, 2, 1), 1.0 / 15, 0)
			buffFrames = FrameAnim.names("Gun_Buff_1_", 3, 1, 1)
		var aura := RoomUtil.getGunAuraBySupermode(_superModeId)
		if _anim_super_buff == null:
			_anim_super_buff = Sprite2D.new()
			_anim_super_buff.name = "_anim_super_buff"
			_anim_super_buff.centered = false
			CCZOrder.addChild(imageGun, _anim_super_buff, 0)  # z 0: under the gun (1)
		_anim_super_buff.texture = ResMgr.getFrame(aura)
		_anim_super_buff.visible = true
	if _anim_super and _anim_super.visible:
		_anim_super.modulate.a = 0
		_anim_super.create_tween().tween_property(_anim_super, "modulate:a", 1.0, 0.5)
	if _anim_super_buff and _anim_super_buff.visible:
		var tex := _anim_super_buff.texture
		var sz := tex.get_size() if tex else Vector2.ZERO
		_anim_super_buff.offset = -Vector2(0.2 * sz.x, 0.5 * sz.y)  # anchor (0.2, 0.5)
		_anim_super_buff.scale = Vector2.ONE
		_anim_super_buff.modulate.a = 0
		_anim_super_buff.create_tween().tween_property(_anim_super_buff, "modulate:a", 0.8, 0.5)
		if not buffFrames.is_empty():
			FrameAnim.play(_anim_super_buff, buffFrames, 1.0 / 15, 0)
		updateEffectSuperMode()


func updateEffectSuperMode() -> void:
	if _anim_super_buff:
		_anim_super_buff.position = UIUtils.cocosToLocal(imageGun, Vector2(gun.getGunWidth() * 0.12, imageGun.size.y * 0.5))


## effectChangMode(value, pos): the chosen mode button flies from the panel into the avatar and fades
func effectChangMode(value: int, globalPos: Vector2) -> void:
	var list := RoomModule.getInstance().getListSuperMode()
	for i in list.size():
		if absi(list[i]) == value:
			var item := SuperModeItem.new()
			item.updateInfo(_chair, value, i, _myRotation)
			CCZOrder.addChild(imageBg, item, 1000)  # imageBg.addChild(item, 1000)
			item.global_position = globalPos
			var to := imageAvatar.position + imageAvatar.pivot_offset
			var t := item.create_tween().set_parallel()
			t.tween_property(item, "position", to, 0.25)
			t.tween_property(item, "modulate:a", 0.0, 0.25)
			t.chain().tween_callback(item.queue_free)
			break


func getSuperModeId() -> int:
	return _superModeId


func getPowerOri() -> int:
	return RoomModule.getInstance().getGunPowerByClientID(gunId)


# ──────────────────────── Lion extra gun ────────────────────────

var _extraGunLion: Lion = null
var _extraGunFixed := false


## a point of this seat (Godot, this layer) as a Cocos point of the board
func _seatToCocos(q: Vector2) -> Vector2:
	var p := _getCocosPos()
	return Vector2(p.x + q.x, p.y + size.y - q.y)


## addExtraGunLion(lion, callback): the caught lion takes the extra gun slot (turned like the cannon + 105 degrees);
## after the seat moved in it flies there (2x speed) and the activation effect runs, else it is put there at once
func addExtraGunLion(lion: Lion, callback: Callable) -> void:
	if not is_instance_valid(lion) or lion.get_parent() == null:
		return
	if is_instance_valid(_extraGunLion):
		lion.visible = false
		return
	lion.rotation_degrees = angleOrigin + 90 + 15
	lion.updateRewardBoard()  # setRotation -> updateRewardBoard: the board stays upright
	var node: Control = ui("nodeExtraGun")
	if (_chair == CHAIR.TOP_RIGHT or _chair == CHAIR.TOP_LEFT) and not _extraGunFixed:
		# nodeExtraGun.y = -(y - 59) when above its parent's origin (Cocos)
		_extraGunFixed = true
		var ph: float = (node.get_parent() as Control).size.y
		var cy := ph - node.position.y
		if cy > 0:
			node.position.y = ph + (cy - 59)
	var dest := _seatToCocos(_localPos(node))
	var room := RoomScene.instance
	if _finishedMoveIn and room:
		lion.performEffectCatch(dest, 0, room.toView, func():
			if is_instance_valid(self):
				EffectActiveLion.create(room, self, callback), 2)
	elif room:
		lion.position = room.toView(dest)
		callback.call()
	_extraGunLion = lion


func removeExtraGunLion(lion: Lion) -> void:
	if is_instance_valid(_extraGunLion) and lion and _extraGunLion.hordeId != lion.hordeId and _extraGunLion != lion:
		_extraGunLion.doBasicDisappear()
	_extraGunLion = null


func getExtraGunLion() -> Lion:
	return _extraGunLion if is_instance_valid(_extraGunLion) else null


## posSkillLion as a Cocos point of the board
func getExtraGunPosition() -> Vector2:
	return _seatToCocos(_posSkillLion)


# ──────────────────────── Bankrupt shield icon ────────────────────────

var iconShield: TextureRect = null
var imageBubble: TextureRect = null


## showIconShield: the shield (support when bankrupt) in its bubble next to my avatar, once
func showIconShield() -> void:
	if iconShield:
		iconShield.visible = true
	else:
		_addIconShield()


func _addIconShield() -> void:
	iconShield = TextureRect.new()
	iconShield.name = "icon_shield"
	iconShield.texture = ResMgr.getFrame("room_icon_shield.png")
	iconShield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if iconShield.texture:
		iconShield.size = iconShield.texture.get_size()
	iconShield.pivot_offset = iconShield.size * 0.5
	iconShield.scale = Vector2.ONE * 0.85
	iconShield.rotation_degrees = _myRotation
	imageBubble = TextureRect.new()
	imageBubble.name = "imageBubble"
	imageBubble.texture = ResMgr.getFrame("room_Bubble.png")
	imageBubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if imageBubble.texture:
		imageBubble.size = imageBubble.texture.get_size()
	imageBubble.pivot_offset = imageBubble.size * 0.5
	imageBubble.scale = Vector2.ONE * (0.15 / 0.7)
	imageBubble.position = iconShield.size * 0.5 - imageBubble.pivot_offset
	iconShield.add_child(imageBubble)
	CCZOrder.addChild(imageBg, iconShield, Z_ORDER.iconShield)  # addChild(iconShield, zOrder.iconShield)
	var dx := 42.0
	var dy := 165.0
	var flipX := false
	match _chair:
		CHAIR.BOTTOM_RIGHT:
			dx = -dx
			flipX = true
		CHAIR.TOP_LEFT:
			dy = -dy
		CHAIR.TOP_RIGHT:
			dy = -dy
			flipX = true
			dx = -dx
	# the avatar centre in imageBg space + (dx, dy) Cocos
	var t := Transform2D.IDENTITY
	var c: Node = imageAvatar
	while c and c != imageBg:
		if c is Control:
			t = (c as Control).get_transform() * t
		c = c.get_parent()
	var center := t * (imageAvatar.size * 0.5)
	iconShield.position = center + Vector2(dx, -dy) - iconShield.pivot_offset
	iconShield.flip_h = flipX
	setIconShieldActive(not DailyModule.getInstance().checkAlreadyReceivedShieldSupport())


## setIconShieldActive(v): grey (150) once today's shield support is used
func setIconShieldActive(v: bool) -> void:
	if iconShield == null or imageBubble == null:
		return
	var col := Color.WHITE if v else Color8(150, 150, 150)
	iconShield.self_modulate = col
	imageBubble.self_modulate = col
	if not v:
		iconShield.scale = Vector2.ONE



## haveBuffToWaitWhenBeingCallToAnotherRoom: a skill, the gold buff or a timed item still runs
func haveBuffToWaitWhenBeingCallToAnotherRoom() -> bool:
	var ID := ItemConstants.ITEM_ID
	return haveBuff() or haveBuffGold or isUsingItem(ID.FREEZE) or isUsingItem(ID.TRACKER) 		or isUsingItem(ID.SPEED_UP) or isUsingItem(ID.X2EXP)


# ──────────────────────── Joining a table: skills running, reborn badge ────────────────────────

const SKILL_DURATION_ON_JOIN := 20.0  # long enough to keep the anim; the server's deactive ends it
var _country := 0
var _imgRank: RebornArmorial = null


func setCountry(country: int) -> void:
	if country != 0:
		_country = country


## updateSkill(skillType): the boss skill a player already has when I see them join (bit flags); the lion comes
## back as a new lion fish on the extra gun slot
func updateSkill(type: int) -> void:
	var B := RoomConstants.BuffId
	if type & B.LION_AOE:
		activeLionSkillWhenJoinRoomRecent()
	elif type & B.PIRANHA:
		activeSkill(B.PIRANHA, SKILL_DURATION_ON_JOIN)
	elif type & B.ELECTRIC_EEL:
		activeSkill(B.ELECTRIC_EEL, SKILL_DURATION_ON_JOIN)
	elif type & B.FOX:
		activeSkill(B.FOX, SKILL_DURATION_ON_JOIN)
	elif type & B.PHOENIX:
		activeSkill(B.PHOENIX, SKILL_DURATION_ON_JOIN)


## activeLionSkillWhenJoinRoomRecent: 0.5 s later a lion (horde -1, orbit 220) joins the wave as this player's skill
## (RoomModule.addLionSoul: onCatch with no gold, ask the server for its board, LION_AOE on)
func activeLionSkillWhenJoinRoomRecent() -> void:
	var owner: Dictionary = userInfo.duplicate() if userInfo else {}
	get_tree().create_timer(0.5).timeout.connect(func():
		var room := RoomScene.instance
		if room == null or not is_instance_valid(self) or userInfo == null:
			return
		room.addLionSoul(owner))


## _initReborn: the mini reborn badge of regeneratesCount above the level (turned with my side of the table)
func _initReborn() -> void:
	if is_instance_valid(_imgRank):
		_imgRank.queue_free()
	_imgRank = null
	if userInfo == null:
		return
	var levelReborn := int(userInfo.get("regeneratesCount", 0))
	if levelReborn <= 0:
		return
	var bgH := imageBgUserInRoom.size.y
	var posY := bgH + 20.0  # imagePosReborn per chair
	match _chair:
		CHAIR.TOP_LEFT, CHAIR.TOP_RIGHT:
			posY = -bgH + 25.0
	_imgRank = RebornArmorial.new(levelReborn, RebornArmorial.TYPE_MINI)
	_imgRank.name = "_imgRank"
	imageBg.add_child(_imgRank)
	# anchor (0, 0.5) at x = width / 2 - 10 -> its centre at width - 10
	UIUtils.setCocosPosition(_imgRank, Vector2(_imgRank.getSize().x * _imgRank.scale.x - 10, posY))
	_imgRank.rotation_degrees = 180 if _myRotation != 0 else 0
	_layoutLv()


## highlightChangeGun: two circles pulse on my avatar (in 3 -> 0.4 -> 0.25, out 0.05 -> 0.4 -> 3), the gun power
## label pops (x4)
func highlightChangeGun() -> void:
	var pos := get_global_transform_with_canvas().affine_inverse() * (imageAvatar.get_global_transform_with_canvas() * (imageAvatar.size * 0.5))
	var tex := ResMgr.getFrame("circle_highlight.png")
	var spriteIn := Sprite2D.new()
	spriteIn.name = "highlightIn"
	spriteIn.texture = tex
	spriteIn.position = pos
	spriteIn.modulate.a = 0
	spriteIn.scale = Vector2.ONE * 3
	add_child(spriteIn)
	var tIn := spriteIn.create_tween()
	tIn.tween_property(spriteIn, "modulate:a", 1.0, 2.0 / 3)
	tIn.parallel().tween_property(spriteIn, "scale", Vector2.ONE * 0.4, 2.0 / 3)
	tIn.tween_property(spriteIn, "modulate:a", 0.0, 2.0 / 3)
	tIn.parallel().tween_property(spriteIn, "scale", Vector2.ONE * 0.25, 2.0 / 3)
	tIn.tween_callback(spriteIn.queue_free)  # the JS leaves the faded sprites on the seat
	var spriteOut := Sprite2D.new()
	spriteOut.name = "highlightOut"
	spriteOut.texture = tex
	spriteOut.position = pos
	spriteOut.modulate.a = 0
	spriteOut.scale = Vector2.ONE * 0.05
	add_child(spriteOut)
	var tOut := spriteOut.create_tween()
	tOut.tween_property(spriteOut, "modulate:a", 1.0, 22.0 / 30)
	tOut.parallel().tween_property(spriteOut, "scale", Vector2.ONE * 0.4, 22.0 / 30)
	tOut.tween_property(spriteOut, "modulate:a", 0.0, 13.0 / 30)
	tOut.parallel().tween_property(spriteOut, "scale", Vector2.ONE * 3, 33.0 / 30)
	tOut.tween_callback(spriteOut.queue_free)
	labelMyGunPower.pivot_offset = labelMyGunPower.size * 0.5
	var tl := labelMyGunPower.create_tween()
	tl.tween_interval(2.0 / 3)
	tl.tween_property(labelMyGunPower, "scale", Vector2.ONE * 4, 1.0 / 3)
	tl.tween_property(labelMyGunPower, "scale", Vector2.ONE * 0.8, 0.5)
	tl.tween_property(labelMyGunPower, "scale", Vector2.ONE, 1.0 / 3)
