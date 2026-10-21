## EndlessBossRandomData — ported from src/game/endless-boss/data/random/EndlessBossRandomData.js
## (+ EndlessBossCriticalHitData.js as the inner class CriticalHit) Server-drawn critical hits, a queue per actor and key.
class_name EndlessBossRandomData
extends RefCounted

## actor type -> CriticalHit
var _criticalHitDatas := {}


## endless_boss.RandomConfig
func setRandomConfig(randomConfig) -> void:
	if not randomConfig:
		return
	_criticalHitDatas.clear()
	for config in randomConfig.criticalHitConfigs:
		_criticalHitDatas[config.actorType] = CriticalHit.new(config.criticalHits)


func addRandomConfig(randomConfig) -> void:
	if not randomConfig:
		return
	for config in randomConfig.criticalHitConfigs:
		var data: CriticalHit = _criticalHitDatas.get(config.actorType)
		if data:
			data.addCriticalHits(config.criticalHits)


func pollCriticalHit(actorType: int, key: int) -> bool:
	var data: CriticalHit = _criticalHitDatas.get(actorType)
	return data.pollCriticalHit(key) if data else false


## key -> queue of booleans (endless_boss.BoolList)
class CriticalHit extends RefCounted:
	var _criticalHits := {}

	func _init(criticalHits: Dictionary) -> void:
		for key in criticalHits:
			_criticalHits[int(key)] = Array(criticalHits[key].get("values", []))

	func addCriticalHits(criticalHits: Dictionary) -> void:
		for key in criticalHits:
			var values := Array(criticalHits[key].get("values", []))
			if not _criticalHits.has(int(key)):
				_criticalHits[int(key)] = values
			else:
				_criticalHits[int(key)].append_array(values)

	func pollCriticalHit(key: int) -> bool:
		var queue: Array = _criticalHits.get(key, [])
		if queue.is_empty():
			return false
		return bool(queue.pop_front())
