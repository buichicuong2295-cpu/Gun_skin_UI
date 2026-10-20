## LevelInfo — ported from src/game/lobby/logic/LevelInfo.js (game.levelData, + LevelObject)
## Exp needed per level, filled by LEVEL_INFO (LevelInfoNetworkHandler; JS LobbyModule.onLevelInfoResponse).
class_name LevelInfo
extends RefCounted

static var _instance: LevelInfo = null

## [{level, exp}] sorted by level
var _levelList: Array = []


static func getInstance() -> LevelInfo:
	if _instance == null:
		_instance = LevelInfo.new()
	return _instance


func setListLevelData(levelList: Array) -> void:
	_levelList = levelList
	_levelList.sort_custom(func(a, b): return a["level"] < b["level"])


## getExpOfLevel(level): null when unknown; levels past the last entry use the last one
func getExpOfLevel(level: int) -> Variant:
	var n := _levelList.size()
	if n == 0:
		return null
	if _levelList[n - 1]["level"] <= level:
		return _levelList[n - 1]["exp"]
	for li in _levelList:
		if li["level"] == level:
			return li["exp"]
	return null


func getRangeAtLevel(level: int) -> Array:
	return [getExpOfLevel(level), getExpOfLevel(level + 1)]
