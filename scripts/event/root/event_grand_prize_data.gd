## EventGrandPrizeData — ported from src/game/event/root/data/EventGrandPrizeData.js
## (Event30GrandPrizeData adds only createFromProtobuf / clone, see fromProtobuf below)
class_name EventGrandPrizeData
extends RefCounted

var _currentAccumulate: float = 0
var _milestones: Array = []  # EventMilestoneData[]


func setCurrentAccumulate(accumulate: float) -> void: _currentAccumulate = accumulate
func getCurrentAccumulate() -> float: return _currentAccumulate


func setMilestones(milestones: Array) -> void:
	_milestones = milestones
	_milestones.sort_custom(func(a, b): return a.getAccumulate() < b.getAccumulate())


func getMilestones() -> Array: return _milestones


func getMilestone(index: int) -> EventMilestoneData:
	return _milestones[index] if index >= 0 and index < _milestones.size() else null


func updateRequired(mapsRequired: Array) -> void:
	for i in mapsRequired.size():
		var milestone := getMilestone(i)
		if milestone:
			milestone.setAccumulate(mapsRequired[i])


func getShowingMilestones() -> Array:
	var maxShow := 2
	var milestones := []
	var i := 0
	while i < _milestones.size():
		var milestone: EventMilestoneData = _milestones[i]
		if milestone and milestone.getAccumulate() > _currentAccumulate:
			milestones.append(milestone)
		if milestones.size() >= maxShow:
			break
		i += 1
	if i < _milestones.size() - 1:
		milestones.append(_milestones[_milestones.size() - 1])
	return milestones


## returns EventGiftData[] earned while adding score (wraps at the last milestone)
func earnScore(score: float) -> Array:
	if score <= 0:
		return []
	var gifts := []
	var lastMilestone := getLastMilestone()
	var lastScore: float = lastMilestone.getAccumulate() if lastMilestone else 1.0
	while score > 0:
		var nextMilestone := getNextMilestone()
		if not nextMilestone:
			break
		var needScore := nextMilestone.getAccumulate() - _currentAccumulate
		if needScore > score:
			_currentAccumulate += score
			score = 0
		else:
			_currentAccumulate += needScore
			score -= needScore
			gifts.append_array(nextMilestone.getGifts())
		if _currentAccumulate >= lastScore:
			_currentAccumulate = fmod(_currentAccumulate, lastScore)
	return gifts


func getNextMilestone() -> EventMilestoneData:
	for milestone in _milestones:
		if milestone and milestone.getAccumulate() > _currentAccumulate:
			return milestone
	return null


func getLastMilestone() -> EventMilestoneData:
	return _milestones[_milestones.size() - 1] if not _milestones.is_empty() else null


## returns the accumulate before wrapping
func addScore(score: float) -> float:
	_currentAccumulate += score
	var cacheAccumulate := _currentAccumulate
	var lastMilestone := getLastMilestone()
	var lastScore: float = lastMilestone.getAccumulate() if lastMilestone else 1.0
	if _currentAccumulate >= lastScore:
		_currentAccumulate = fmod(_currentAccumulate, lastScore)
	return cacheAccumulate


func hasItem(id: int) -> bool:
	for milestone in _milestones:
		if milestone and milestone.hasItem(id):
			return true
	return false


func getNormalMilestones() -> Array:
	return _milestones.slice(0, _milestones.size() - 1)


func getFinalMilestone() -> EventMilestoneData:
	return getLastMilestone()


func getPenultimateMilestone() -> EventMilestoneData:
	return _milestones[_milestones.size() - 2] if _milestones.size() >= 2 else null


func getPrevMilestone(token: float) -> EventMilestoneData:
	var milestones := getNormalMilestones()
	for i in range(milestones.size() - 1, -1, -1):
		var milestone: EventMilestoneData = milestones[i]
		if milestone and milestone.getAccumulate() <= token:
			return milestone
	return null


func getNextMilestoneFromToken(token: float) -> EventMilestoneData:
	for milestone in getNormalMilestones():
		if milestone and milestone.getAccumulate() > token:
			return milestone
	return null


static func clone(data: EventGrandPrizeData) -> EventGrandPrizeData:
	if not data:
		return null
	var info: EventGrandPrizeData = data.get_script().new()
	info.setCurrentAccumulate(data.getCurrentAccumulate())
	var milestones := []
	for m in data.getMilestones():
		milestones.append(EventMilestoneData.clone(m))
	info.setMilestones(milestones)
	return info


## Event30GrandPrizeData.createFromProtobuf: {currentAccumulate, milestones: MilestoneInfo[]}
static func fromProtobuf(pb: Dictionary) -> EventGrandPrizeData:
	var data := EventGrandPrizeData.new()
	data.setCurrentAccumulate(float(pb.get("currentAccumulate", 0)))
	var milestones := []
	for m in pb.get("milestones", []):
		milestones.append(EventMilestoneData.createFromProtobuf(m))
	data.setMilestones(milestones)
	return data
