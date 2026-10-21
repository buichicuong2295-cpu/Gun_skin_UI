## EndlessBossFragmentData — ported from src/game/endless-boss/data/play/EndlessBossFragmentData.js
## (+ EndlessBossFragmentMilestoneData.js as the inner class Milestone) Fragment milestones of a play.
class_name EndlessBossFragmentData
extends RefCounted

var _milestones: Array = []


## endless_boss.FragmentMilestone[]
func initMilestones(milestones: Array) -> void:
	_milestones = milestones.map(func(m): return Milestone.new(m))


func getMilestones() -> Array: return _milestones


class Milestone extends RefCounted:
	var _milestone := 0.0
	var _rewards: Array = []

	func _init(config: Dictionary) -> void:
		_milestone = float(config.milestone)
		_rewards = ItemGiftData.createFromDataGifts(config.rewards)

	func getMilestone() -> float: return _milestone
	func getRewards() -> Array: return _rewards
