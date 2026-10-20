## SkillIngame — ported from src/game/room/logic/skillIngame.js: one active boss skill of a seat (time left, countdown)
class_name SkillIngame
extends RefCounted

var _id := 0
var _beginActive := 0  # ms
var _remainTime := 0.0
var _totalTime := 0.0
var _coolDown: TextureProgressBar = null
var blockTime := true


func _init(skillID: int, beginActive: int, totalTime: float) -> void:
	_id = skillID
	_beginActive = beginActive
	_totalTime = totalTime
	_remainTime = _totalTime
	refill()
	blockTime = true


func refill() -> void:
	if _beginActive > 0:
		var dtime := (Time.get_ticks_msec() - _beginActive) / 1000.0
		_totalTime -= dtime
		_remainTime = _totalTime


func getID() -> int: return _id


func addTime(t: float) -> void:
	_totalTime += t
	_remainTime += t


func updateTime(dt: float) -> void:
	_remainTime = maxf(_remainTime - dt, 0.0)
	updatePerent()


func updatePerent() -> void:
	if blockTime:
		return
	if is_instance_valid(_coolDown):
		_coolDown.value = clampf(getPercent(), 0, 100)  # GameUtils.formatPercent


func isFinished() -> bool:
	if blockTime:
		return false
	return _remainTime <= 0


func getPercent() -> float:
	return _remainTime * 100.0 / _totalTime if _totalTime > 0 else 0.0


func setCooldownDelegate(c: TextureProgressBar) -> void: _coolDown = c
func getCooldown() -> TextureProgressBar: return _coolDown


func showCooldown() -> void:
	refill()
	updatePerent()
	blockTime = false
	if is_instance_valid(_coolDown):
		_coolDown.visible = true


func setRemainTime(t: float) -> void: _remainTime = t
func getRemainTime() -> float: return _remainTime
func setTotalTime(t: float) -> void: _totalTime = t
