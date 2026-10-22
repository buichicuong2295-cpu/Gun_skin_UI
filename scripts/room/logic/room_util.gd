## RoomUtil — ported subset of src/game/room/logic/RoomUtil.js (+ PhysicConstant.CHAIR, RoomScene.BASE_ATTACK_SPEED,
## Utility.numberToStr). Grows with the room port.
class_name RoomUtil
extends RefCounted

const GUN_NAME := "new_gun_"
const GUN_SMALL_NAME := "new_gun_small_"
const GUN_SMALL_BLOCK_NAME := "new_gun_small_block_"
const BULLET_NAME := "new_bullet_"
const NET_NAME := "new_net_"
const EMO_NAME := "emo_"
const CHAT_TEXT_NAME := "text_chat_"
const ITEM_SKILL_NAME := "room_button_skill_"
const ITEM_BUFF_NAME := "icon_buff_"

const ID_PHOENIX_BULLET := 1000
const ID_FOX_BULLET := 1001
const ID_LION_BULLET := 9999

## PhysicConstant.CHAIR
const CHAIR := {"BOTTOM_LEFT": 0, "TOP_LEFT": 1, "TOP_RIGHT": 2, "BOTTOM_RIGHT": 3}
## RoomScene.BASE_ATTACK_SPEED
const BASE_ATTACK_SPEED := 0.222
## cc.winSize of the room (logic space): the visible screen, as in the JS (main.js FIXED_WIDTH / FIXED_HEIGHT: 640 wide
## with a taller height on tall phones, 1136 high with a wider width on tablets; imageInGame fills it). Headless runs
## (a 64x64 window, no screen) keep the design size.
static var WIN_SIZE: Vector2:
	get:
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null or tree.root == null or DisplayServer.get_name() == "headless":
			return BaseNode.DESIGN_SIZE
		return tree.root.get_visible_rect().size


static func getGunImageResById(id: int) -> String:
	if id < 0:
		id = 0
	return GUN_NAME + str(id + 1) + ".png"


static func getBulletImageResById(id: int) -> String:
	if id < 0:
		id = 10
	return BULLET_NAME + str(id + 1) + ".png"


static func getNetImageResById(id: int) -> String:
	if id < 0:
		id = 0
	match id:
		ID_PHOENIX_BULLET: return "phoenix_net.png"
		ID_FOX_BULLET: return "fox_net.png"
		ID_LION_BULLET: return "lion_net.png"
	return NET_NAME + str(id + 1) + ".png"


static func getGunIconImageByGunPower(gunPower: int) -> String:
	return GUN_SMALL_NAME + str(RoomModule.getInstance().getGunIdImage(gunPower)) + ".png"


static func getGunIconBlockedImageByGunPower(gunPower: int) -> String:
	return GUN_SMALL_BLOCK_NAME + str(RoomModule.getInstance().getGunIdImage(gunPower)) + ".png"


static func sortGunItemByGunPower(gunItemList: Array) -> void:
	gunItemList.sort_custom(func(a, b): return a["gunPower"] < b["gunPower"])


## RoomUtil.formatNumToStr(idx, digits): left-pad with zeros
static func formatNumToStr(idx: int, digits: int) -> String:
	return str(idx).lpad(digits, "0")


## Utility.numberToStr: 1234567 -> "1,234,567" (IN market format not ported)
static func numberToStr(number: float) -> String:
	return MeowUtils.numberToStringWithComma(number)


## RoomUtil.convertPosForMyView: top seats see the board turned 180 degrees
static func convertPosForMyView(pos: Vector2, myRotation: int) -> Vector2:
	if myRotation == 0:
		return pos
	return Vector2(WIN_SIZE.x - pos.x, WIN_SIZE.y - pos.y)


## PhysicConstant.getAngleXAxis(dx, dy): radians from the x axis
static func getAngleXAxis(dx: float, dy: float) -> float:
	return atan2(dy, dx)


## getPosEffectFoxPhoenix(chair): where another player's skill effect plays (Cocos, before convertPosForMyView)
static func getPosEffectFoxPhoenix(chair: int) -> Vector2:
	match chair:
		CHAIR.BOTTOM_LEFT: return Vector2(200, 200)
		CHAIR.TOP_LEFT: return Vector2(200, WIN_SIZE.y - 200)
		CHAIR.TOP_RIGHT: return Vector2(WIN_SIZE.x - 200, WIN_SIZE.y - 200)
		CHAIR.BOTTOM_RIGHT: return Vector2(WIN_SIZE.x - 200, 200)
	return WIN_SIZE * 0.5


## getPosLevelUp(chair): where my level-up badge shows (Cocos, before convertPosForMyView)
static func getPosLevelUp(chair: int) -> Vector2:
	match chair:
		CHAIR.BOTTOM_LEFT: return Vector2(170, 300)
		CHAIR.TOP_LEFT: return Vector2(170, WIN_SIZE.y - 300)
		CHAIR.TOP_RIGHT: return Vector2(WIN_SIZE.x - 170, WIN_SIZE.y - 300)
		CHAIR.BOTTOM_RIGHT: return Vector2(WIN_SIZE.x - 170, 300)
	return WIN_SIZE * 0.5



## getGunAuraBySupermode(id): the cannon aura frame of x5 / x25
static func getGunAuraBySupermode(id: int) -> String:
	if id == 1:
		return "Gun_Buff_0_0.png"
	if id == 2:
		return "Gun_Buff_1_0.png"
	return ""


## Utility.toMoneyString: 25000 -> "25K", 12500 -> "12.5K", 1500000 -> "1.5M" (toFixed(3) then the JS replaces;
## each String.replace of the JS changes the first match only)
static func toMoneyString(num: float) -> String:
	var neg := num < 0
	var n := absf(num)
	var suffix := ""
	var s := ""
	if n >= 1000000000:
		suffix = "B"
		s = "%.3f" % (n / 1000000000.0)
	elif n >= 1000000:
		suffix = "M"
		s = "%.3f" % (n / 1000000.0)
	elif n >= 1000:
		suffix = "K"
		s = "%.3f" % (n / 1000.0)
	else:
		s = str(int(n)) if n == floorf(n) else str(n)
	s = _replaceFirst(_replaceFirst(_replaceFirst(s, ".000", suffix), ".00", suffix), ".0", suffix)
	var dot := s.find(".")
	if dot > 0:
		var buff := s.substr(dot + 1)
		if buff.length() > 2 and buff[2] == "0":
			s = s.substr(0, dot + 1) + buff.replace("0", "") + suffix
		else:
			s = _replaceFirst(s, ".", suffix)
			if s.ends_with("00"):
				s = s.substr(0, s.length() - 2)
			if s.ends_with("0"):
				s = s.substr(0, s.length() - 1)
	return ("-" if neg else "") + s


static func _replaceFirst(s: String, what: String, by: String) -> String:
	var i := s.find(what)
	return s if i < 0 else s.substr(0, i) + by + s.substr(i + what.length())
