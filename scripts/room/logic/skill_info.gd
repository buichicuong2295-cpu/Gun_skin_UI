## SkillInfo — ElectricSkillInfo (src/game/room/logic/fish/electric-eel/ElectricEel.js) and PegasusSkillInfo
## (logic/fish/pegasus/Pegasus.js): per-user level / radius / attack speed of the eel and pegasus skills.
class_name SkillInfo
extends RefCounted

var userId := 1
var level := 1
var radius := 1.0  # electric eel: fraction of the board width
var bonusAttackSpeed := 1.0  # pegasus: percent

static var electricCache: Dictionary = {}  # userId -> level
static var pegasusCache: Dictionary = {}  # userId -> SkillInfo


## ElectricSkillInfo.create(level, radius, userId)
static func createElectric(p_level: int, p_radius: float, p_userId: int) -> SkillInfo:
	var info := SkillInfo.new()
	info.level = p_level
	info.radius = p_radius
	info.userId = p_userId
	electricCache[p_userId] = p_level
	return info


static func getElectricLevel(p_userId: int) -> int:
	return electricCache.get(p_userId, 1)


static func getElectricSprite(skillLevel: int) -> Dictionary:
	match skillLevel:
		2: return {"bullet": "electric_bullet_2.png", "countdown": "electric_countdown_2.png"}
		3: return {"bullet": "electric_bullet_3.png", "countdown": "electric_countdown_3.png"}
	return {"bullet": "electric_bullet_1.png", "countdown": "electric_countdown_1.png"}


static func getElectricColor(skillLevel: int) -> Color:
	match skillLevel:
		2: return Color("#28e3e5")
		3: return Color("#b933ec")
	return Color("#32e73f")


## PegasusSkillInfo.create(level, bonusAttackSpeed, userId)
static func createPegasus(p_level: int, p_bonus: float, p_userId: int) -> SkillInfo:
	var info := SkillInfo.new()
	info.level = p_level
	info.userId = p_userId
	info.bonusAttackSpeed = p_bonus
	pegasusCache[p_userId] = info
	return info


static func getPegasusInfo(p_userId: int) -> SkillInfo:
	return pegasusCache.get(p_userId)


static func getPegasusSprite(p_userId: int) -> Dictionary:
	var info: SkillInfo = pegasusCache.get(p_userId)
	if info == null:
		return {"bullet": "electric_bullet_1.png", "countdown": "electric_countdown_1.png"}
	match info.level:
		2: return {"bullet": "pegasus_bullet_2.png", "countdown": "pegasus_countdown.png"}
		3: return {"bullet": "pegasus_bullet_3.png", "countdown": "pegasus_countdown.png"}
	return {"bullet": "pegasus_bullet_1.png", "countdown": "pegasus_countdown.png"}
