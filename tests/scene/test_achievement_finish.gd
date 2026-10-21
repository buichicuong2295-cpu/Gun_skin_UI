## AchievementNetworkHandler.onAchievementFinish offline: a finished achievement goes to FreemodeData's session list
## (once per icon) and to the notification layer; the grand achievement does not.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_achievement_finish.gd
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


static func _item(id: int, type: int) -> AchievementData.Item:
	var it := AchievementData.Item.new()
	it.id = id
	it.achievementType = type
	it.param = 0
	for req in [10.0, 100.0, 1000.0]:
		var m := AchievementData.Milestone.new()
		m.requiredAccumulate = req
		it.milestones.append(m)
	return it


static func _finish(id: int, finished: int, cur: float) -> AchievementNetworkHandler.AchievementFinishResponse:
	var r := AchievementNetworkHandler.AchievementFinishResponse.new()
	r.achievementId = id
	r.claimedMilestone = 0
	r.finishedMilestone = finished
	r.currentAccumulate = cur
	return r


func run() -> int:
	var data := AchievementData.getInstance()
	data.setAchievements([_item(1, AchievementData.CATCH_FISH), _item(2, AchievementData.REACH_LEVEL), _item(99, AchievementData.GRAND)])
	var fd = FreemodeData.getInstance()
	if not fd.has_method(&"getAllAchievementFinished"):
		print("SKIP FreemodeData has no session achievements")
		return 0
	fd.getAllAchievementFinished().clear()
	var h := AchievementNetworkHandler.getInstance()
	h.onAchievementFinish(_finish(1, 1, 12))
	_check("finished -> session list", fd.getAllAchievementFinished().size() == 1 \
		and fd.getAllAchievementFinished()[0]["icon"] == data.getAchievementById(1).getIcon() \
		and data.getAchievementById(1).finishedMilestone == 1)
	h.onAchievementFinish(_finish(1, 2, 120))
	_check("same achievement once", fd.getAllAchievementFinished().size() == 1)
	h.onAchievementFinish(_finish(2, 1, 15))
	_check("another one", fd.getAllAchievementFinished().size() == 2)
	h.onAchievementFinish(_finish(99, 1, 3))
	_check("grand not listed", fd.getAllAchievementFinished().size() == 2 and data.getAchievementById(99).finishedMilestone == 1)
	return _fail
