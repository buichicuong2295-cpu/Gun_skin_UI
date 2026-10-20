## RebornData — ported from src/game/profile/reborn/data/RebornData.js: my reborn level, the account level needed
## for the next one and the buffs (EXP / quest reward / endless boss attack, in %) now and after the next reborn.
class_name RebornData
extends RefCounted

static var _instance: RebornData = null

var level := 0
var nextLevel := 0
var requireLevel := 0
var expBuff := 0
var nextExpBuff := 0
var rewardBuff := 0
var nextRewardBuff := 0
var endlessBossAttackBuff := 0
var nextEndlessBossAttackBuff := 0


static func getInstance() -> RebornData:
	if _instance == null:
		_instance = RebornData.new()
	return _instance


func setData(data) -> void:
	level = data.level
	nextLevel = data.nextLevel
	requireLevel = data.requireLevel
	expBuff = data.expBuff
	nextExpBuff = data.nextExpBuff
	rewardBuff = data.rewardBuff
	nextRewardBuff = data.nextRewardBuff
	endlessBossAttackBuff = data.endlessBossAttackBuff
	nextEndlessBossAttackBuff = data.nextEndlessBossAttackBuff


func getLevel() -> int: return level
func getExpBuff() -> int: return expBuff
func getNextExpBuff() -> int: return nextExpBuff
func getRewardBuff() -> int: return rewardBuff
func getNextRewardBuff() -> int: return nextRewardBuff
func getEndlessBossAttackBuff() -> int: return endlessBossAttackBuff
func getNextEndlessBossAttackBuff() -> int: return nextEndlessBossAttackBuff
func getRequireLevel() -> int: return requireLevel


func isMaxLevelReborn() -> bool:
	return level == nextLevel


## my account level reached the one needed for the next reborn (no info yet: requireLevel 0 -> JS says true too)
func hasRedDot() -> bool:
	return int(LobbyModule.getInstance().getMyUserInfo().get("level", 0)) >= requireLevel
