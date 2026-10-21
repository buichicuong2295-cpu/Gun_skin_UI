## EndlessBossFragmentMilestone — ported from src/game/endless-boss/view/play/EndlessBossFragmentMilestone.js
## The fragment bar of the play: current / next milestone, its reward; reaching milestones plays their rewards one
## by one ("+item" at the gift box, 0.3 s apart after 0.6 s) then shows the next one, MAX after the last; hidden when
## all are done.
class_name EndlessBossFragmentMilestone
extends BaseNode

var _milestones: Array = []
var _currentMilestoneIndex := 0
var _currentFragments := 0.0
var _isPlayingRewardAnimations := false


static func adoptFrom(placeholder: Control) -> EndlessBossFragmentMilestone:
	var m := EndlessBossFragmentMilestone.new()
	EventUiUtils.adopt(m, placeholder)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m


## EndlessBossFragmentData.Milestone[]
func initWithMilestones(milestones: Array) -> void:
	if milestones.is_empty():
		visible = false
		return
	visible = true
	_currentMilestoneIndex = 0
	_currentFragments = 0
	_milestones = milestones
	_updateUI()


func getImgProgressIcon() -> Control:
	return ui("_imgProgressIcon")


func addFragments(amount: float, onRewardAnimStart: Callable = Callable(), onRewardAnimComplete: Callable = Callable()) -> void:
	_currentFragments += amount
	var completed := _checkAndAdvanceMilestone()
	_updateProgressUI()
	if not completed.is_empty():
		_isPlayingRewardAnimations = true
		if onRewardAnimStart.is_valid():
			onRewardAnimStart.call(completed.size())
		_playRewardAnimations(completed, func():
			_isPlayingRewardAnimations = false
			_updateUI()
			if onRewardAnimComplete.is_valid():
				onRewardAnimComplete.call())
	else:
		_updateUI()


func _checkAndAdvanceMilestone() -> Array:
	var completed := []
	while _currentMilestoneIndex < _milestones.size():
		if _currentFragments >= _milestones[_currentMilestoneIndex].getMilestone():
			completed.append(_currentMilestoneIndex)
			_currentMilestoneIndex += 1
		else:
			break
	return completed


func _playRewardAnimations(completedIndices: Array, onComplete: Callable) -> void:
	if _milestones.is_empty() or not hasUi("_imgGiftBox"):
		return
	var parent := get_tree().current_scene
	var pos := GameUtils.getWorldPosition(ui("_imgGiftBox"))
	var startDelay := 0.6
	var animDuration := 0.3
	var totalDelay := startDelay
	for idx in completedIndices:
		var rewards: Array = _milestones[idx].getRewards()
		if rewards.is_empty():
			continue
		var reward = rewards[0]
		_scheduleMilestoneAnimation(parent, pos, totalDelay, animDuration, reward.getID(), reward.getAmount(), idx,
			idx == _milestones.size() - 1)
		totalDelay += animDuration
	if onComplete.is_valid():
		get_tree().create_timer(totalDelay - startDelay).timeout.connect(func():
			if is_instance_valid(self):
				onComplete.call())


func _scheduleMilestoneAnimation(parent: Node, pos: Vector2, delay: float, animDuration: float, itemId: int, amount: float,
		milestoneIndex: int, isLast: bool) -> void:
	get_tree().create_timer(delay).timeout.connect(func():
		if is_instance_valid(parent):
			GameUtils.animEarnItem(itemId, amount, parent, GameUtils.toLocal(parent, pos)))
	get_tree().create_timer(delay + animDuration).timeout.connect(func():
		if not is_instance_valid(self):
			return
		_updateProgressUI()
		if isLast:
			(ui("_imgGift") as Control).visible = false
			(ui("_txtGiftAmount") as Control).visible = false
			(ui("_txtMaxGift") as Control).visible = true
		elif milestoneIndex + 1 < _milestones.size():
			_showReward(_milestones[milestoneIndex + 1].getRewards()))


func getCurrentFragments() -> float: return _currentFragments


## continue game: no animation
func setFragments(fragments: float) -> void:
	if _milestones.is_empty():
		return
	_currentFragments = fragments
	_currentMilestoneIndex = 0
	while _currentMilestoneIndex < _milestones.size() and _currentFragments >= _milestones[_currentMilestoneIndex].getMilestone():
		_currentMilestoneIndex += 1
	_updateUI()


func _updateUI() -> void:
	if _milestones.is_empty():
		visible = false
		return
	if _currentMilestoneIndex >= _milestones.size():
		if not _isPlayingRewardAnimations:
			visible = false
		return
	_updateProgressUI()
	_showReward(_milestones[_currentMilestoneIndex].getRewards())


func _updateProgressUI() -> void:
	if _milestones.is_empty():
		return
	var m = _milestones[mini(_currentMilestoneIndex, _milestones.size() - 1)]
	var target: float = m.getMilestone()
	var bar: Range = ui("_progressBar")
	bar.value = minf(100, floorf(_currentFragments / target * 100)) / 100.0 * bar.max_value if target > 0 else 0.0
	(ui("_txtAmount") as Label).text = str(int(_currentFragments)) + "/" + str(int(target))


func _showReward(rewards: Array) -> void:
	var img: Control = ui("_imgGift")
	if rewards.is_empty():
		img.visible = false
		return
	var reward = rewards[0]
	img.visible = true
	UIUtils.loadTexture(img, ItemUtils.getItemImage(reward.getID()))
	(ui("_txtGiftAmount") as Label).text = GameUtils.formatTextAmountItem(reward.getID(), reward.getAmount(), 4)
