## EndlessBossRankingButton — ported from src/game/endless-boss/view/ranking/EndlessBossRankingButton.js
## (+ timerBehavior) The ranking tab button: time left of the earliest ranking (or "ended" + red dot when a reward
## waits), my rank with the up / down mark.
class_name EndlessBossRankingButton
extends EndlessBossTabButton

var _lastRank := -1
var _exp := 0.0
var _timer: Timer = null


static func adoptFrom(placeholder: Control) -> EndlessBossTabButton:
	var b := EndlessBossRankingButton.new()
	EventUiUtils.adopt(b, placeholder)
	b._initTab()
	b._initUI()
	return b


func _initUI() -> void:
	EventBus.addListenerToNode(self, CustomEvent.ENDLESS_BOSS_RANKING_INFO, func(_d): syncData())
	EventBus.addListenerToNode(self, CustomEvent.ENDLESS_BOSS_RANKING_CLAIM, func(_d): (ui("_imgReddotRanking") as Control).visible = false)
	EventBus.addListenerToNode(self, CustomEvent.ENDLESS_BOSS_RANKING_TABLE, func(_d): syncData())
	EventBus.addListenerToNode(self, CustomEvent.ENDLESS_BOSS_RANKING_CHANGE_TAB, func(_d): changeTabRanking())


func _ready() -> void:
	syncData()


func changeTabRanking() -> void:
	updateRankingData(EndlessBossManager.getInstance().getCurrentRanking())


## a reward to claim -> "ended"; else the ranking ending first
func syncData() -> void:
	(ui("_imgReddotRanking") as Control).visible = false
	var minExp: RankingDataBehavior = null
	for r in EndlessBossManager.getInstance().getData().getAllRankingData():
		if r and r.hasReward():
			setEXP(0)
			setStatusFinished()
			break
		elif r.hasCurrentTable() and (minExp == null or r.getEXP() < minExp.getEXP()):
			minExp = r
	updateRankingData(minExp)


func updateRankingData(rankingData: RankingDataBehavior) -> void:
	var txtRank: Label = ui("_txtRankIndex")
	var imgStatus: Control = ui("_imgRankStatus")
	var lblTime: Label = ui("_labelTimeRemain")
	if rankingData:
		setEXP(rankingData.getEXP())
		var myRank := rankingData.getMyRank()
		if myRank:
			var drank := 0
			if _lastRank == -1:
				_lastRank = myRank.getRank()
			else:
				drank = myRank.getRank() - _lastRank
			if drank != 0:
				_lastRank = myRank.getRank()
				ActionGame.doZoomIn(txtRank, 0.0, func():
					txtRank.text = str(_lastRank)
					if imgStatus.visible:
						ActionGame.doZoomIn(imgStatus))
				imgStatus.visible = drank > 0
			else:
				txtRank.text = str(_lastRank)
			txtRank.visible = true
		else:
			txtRank.visible = false
	else:
		txtRank.visible = false
		imgStatus.visible = false
		lblTime.visible = true
		lblTime.text = Localization.text("txt_ranking")


func setStatusFinished() -> void:
	(ui("_imgReddotRanking") as Control).visible = true
	var lblTime: Label = ui("_labelTimeRemain")
	lblTime.text = Localization.text("TXT_ENDED")
	(ui("_imgRankStatus") as Control).visible = false
	lblTime.visible = true


# ──────────────────────── timerBehavior ────────────────────────

## exp: seconds (client clock)
func setEXP(expSecond: float) -> void:
	_exp = expSecond
	var t := _remain()
	if t <= 0:
		onTimeExpired()
		return
	(ui("_labelTimeRemain") as Control).visible = true
	_setTime(t)
	if not is_instance_valid(_timer):
		_timer = Timer.new()
		_timer.wait_time = 0.5
		_timer.timeout.connect(_updateRemainTime)
		add_child(_timer)
	if _timer.is_inside_tree():
		_timer.start()
	else:
		_timer.autostart = true  # starts when it enters the tree


func _remain() -> float:
	return _exp - Time.get_unix_time_from_system()


func _updateRemainTime() -> void:
	if _exp <= 0:
		(ui("_labelTimeRemain") as Control).visible = false
		_timer.stop()
		return
	var t := _remain()
	if t <= 0:
		onTimeExpired()
	else:
		_setTime(t)


func _setTime(seconds: float) -> void:
	(ui("_labelTimeRemain") as Label).text = TimeUtil.formatCountdownTime(seconds)


func onTimeExpired() -> void:
	if is_instance_valid(_timer):
		_timer.stop()
	setStatusFinished()
