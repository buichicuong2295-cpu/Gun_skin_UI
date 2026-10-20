## GunItem — ported from src/game/room/ui/GunItem.js (layout Res.GnItem): one gun of the seat's gun list.
## Locked by gold (blocked icon), by the zone (gun not active) or by level (lock + "Lv. n"); tap -> doChangeGun.
## The node is the Cocos layer (70 x 70, origin bottom-left in Cocos) placed in imageBgGunList.
class_name GunItem
extends BaseNode

const GUN_POWER_TYPE := {"GUN_1": 1, "GUN_2": 2, "GUN_3": 4, "GUN_4": 8, "GUN_5": 15, "GUN_6": 30, "GUN_7": 60,
	"GUN_8": 120, "GUN_9": 250, "GUN_10": 500, "GUN_11": 1000}

var imageBg: Control
var btnBg: BaseButton
var imageGun: Control
var labelType: Label
var imageLock: Control
var imageLockIcon: Control
var labelLevel: Label
var gunId := 0
var gunPower := 0
var posStart := Vector2.ZERO
var posTarget := Vector2.ZERO
var userParent = null  # the seat's userInfo


func _init() -> void:
	super()
	syncAllChild(Res.GnItem)
	updateChild()


func updateChild() -> void:
	imageBg = ui("imageBg")
	btnBg = ui("btnBg")
	imageGun = ui("imageGun")
	labelType = ui("labelType")
	imageLock = ui("imageLock")
	imageLockIcon = ui("imageLockIcon")
	labelLevel = ui("labelLevel")
	var font := Utility.getNumberFont()
	if font:
		Utility._settings(labelType).font = font
	Utility.setOutline(labelType, Color.BLACK, 1)


func initGunItem(chair: int, power: int, start: Vector2, target: Vector2, parentInfo, myRotation: int) -> void:
	posStart = start
	posTarget = target
	updateGunItem(power, parentInfo)
	match chair:
		RoomUtil.CHAIR.BOTTOM_RIGHT:
			imageBg.rotation_degrees = 0
		RoomUtil.CHAIR.TOP_RIGHT:
			imageBg.rotation_degrees = 90 + myRotation
		RoomUtil.CHAIR.TOP_LEFT:
			imageBg.rotation_degrees = -180 + myRotation
		RoomUtil.CHAIR.BOTTOM_LEFT:
			imageBg.rotation_degrees = -90


func updateGunItem(power: int, parentInfo = null) -> void:
	var module := RoomModule.getInstance()
	gunPower = power
	gunId = module.getGunClientID(gunPower)
	if parentInfo != null:
		userParent = parentInfo
	var myProfile = userParent if userParent != null else LobbyModule.getInstance().getMyUserInfo()
	var res := RoomUtil.getGunIconImageByGunPower(gunPower)
	if myProfile != null and myProfile["gold"] < gunPower and gunPower != GUN_POWER_TYPE.GUN_1:
		res = RoomUtil.getGunIconBlockedImageByGunPower(gunPower)
	if not module.gunIsActive(gunPower):
		res = RoomUtil.getGunIconBlockedImageByGunPower(gunPower)
	Utility.reloadImageTexture(imageGun, res)
	labelType.text = gunPowerToString(gunPower)
	checkUnlockByLevel()


func checkUnlockByLevel() -> void:
	var module := RoomModule.getInstance()
	var gunLevel := module.getLevelForGun(gunPower)
	var isUnlock := module.checkGunByLevel(gunPower, int(LobbyModule.getInstance().getMyUserInfo()["level"]))
	imageLock.visible = not isUnlock
	imageLockIcon.visible = not isUnlock
	labelType.visible = isUnlock
	labelLevel.visible = not isUnlock
	labelLevel.text = "Lv. " + str(gunLevel)


func gunPowerToString(power: int) -> String:
	return str(power).lpad(2, "0")


func onTouchEndEvent(sender: Control) -> void:
	if sender != btnBg:
		return
	var myProfile = userParent if userParent != null else LobbyModule.getInstance().getMyUserInfo()
	var module := RoomModule.getInstance()
	if not module.gunIsActive(gunPower):
		return
	if myProfile["gold"] < gunPower:
		PopupManager.inform(Localization.text("notice_not_enought_gold_to_change_gun"))  # SYSTEM_SHOW_MESSAGE_BOX
		updateGunItem(gunPower, userParent)
		return
	if not module.checkGunByLevel(gunPower, int(myProfile["level"])):
		var s := Localization.text("TXT_LEVEL_REQUIRED").replace("@level@", str(module.getLevelForGun(gunPower)))  # Utility.getTextLevelRequired
		if RoomScene.instance:
			RoomScene.instance.toastNotifyMess(s, Vector2(RoomUtil.WIN_SIZE.x * 0.5, RoomUtil.WIN_SIZE.y * 0.30), 1.5)
		return
	module.doChangeGun(gunId)


## Cocos position of this layer (bottom-left) in the parent
func setCocosPos(p: Vector2) -> void:
	var parent := get_parent() as Control
	var ph: float = parent.size.y if parent else 0.0
	position = Vector2(p.x, ph - p.y - size.y)
