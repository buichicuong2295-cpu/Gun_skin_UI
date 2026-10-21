## EndlessBossResultPopup — ported from src/game/endless-boss/view/play/EndlessBossResultPopup.js
## (EndlessBossResultPopupBehavior + EndlessBossWinPopup / EndlessBossLosePopup, `isWin`) The play result: boss damage,
## time, monsters killed, the rewards (tap = hint) or "no reward", the streak buff, exit / continue (continue only
## with enough energy); the lose one shows the reason.
class_name EndlessBossResultPopup
extends BaseNode

var _isWin := true
var _gridViewRewards: GridView = null
var _btnExitCallback: Callable = Callable()
var _btnContinueCallback: Callable = Callable()
var _hint: ItemHintDelegate = null
var _streakBuffTexts: Array = []
var _gridY := 0.5


static func adoptFrom(placeholder: Control, isWin: bool) -> EndlessBossResultPopup:
	var p := EndlessBossResultPopup.new()
	p._isWin = isWin
	EventUiUtils.adopt(p, placeholder)
	EndlessBossUi.preferOwnNodes(p)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p._gridViewRewards = GridView.create(6)
	p._gridViewRewards.setMargin(0)
	(p.ui("_layoutRewards") as Control).add_child(p._gridViewRewards)
	p._streakBuffTexts = [p.ui("_txtPearlStreakBuff"), p.ui("_txtFlameStreakBuff")]
	GameUtils.initPressableWidget(p.ui("_imgBtnExit"), func():
		if p._btnExitCallback.is_valid():
			p._btnExitCallback.call())
	if p.hasUi("_imgContinue"):
		GameUtils.initPressableWidget(p.ui("_imgContinue"), func():
			if p._btnContinueCallback.is_valid():
				p._btnContinueCallback.call())
	p._hint = ItemHintDelegate.new(p)
	p.visible = false
	return p


func setBtnExitCallback(cb: Callable) -> void: _btnExitCallback = cb
func setBtnContinueCallback(cb: Callable) -> void: _btnContinueCallback = cb


## endless_boss.ResponsePlayResult
func setPlayResult(response) -> void:
	(ui("_txtDamage") as Label).text = MeowUtils.formatNumber(float(response.get("damagedBoss", 0)), 13)
	(ui("_txtTime") as Label).text = TimeUtil.toMMSS(floorf(float(response.get("timeElapsed", 0)) * 0.001))
	(ui("_txtMonsters") as Label).text = MeowUtils.formatNumber(float(response.get("monstersKilled", 0)), 13)
	var rewards := ItemGiftData.createFromDataGifts(response.get("rewards", []))
	var layout: Control = ui("_layoutRewards")
	if rewards.is_empty():
		layout.visible = false
		(ui("_txtRewardsEmpty") as Control).visible = true
	else:
		layout.visible = true
		(ui("_txtRewardsEmpty") as Control).visible = false
		var cells := []
		for reward in rewards:
			var cell := EndlessBossItemReward.create(1)
			cell.setData(reward)
			cell.setPressedCallback(func(sender): _hint.showItemHintAtNode(sender.getID(), 5, sender, 30))
			cells.append(cell)
		EndlessBossUi.setGridCells(_gridViewRewards, cells)
	_reloadStreak()
	_placeGrid.call_deferred()
	_updateButtonsLayout()
	if not _isWin:
		var reasons := {
			ProtoEnum.endless_boss.PlayResultType.PlayResultTypeLose: "txt_kill_boss_fail_lose",
			ProtoEnum.endless_boss.PlayResultType.PlayResultTypeTimeRunOut: "txt_kill_boss_fail_time",
			ProtoEnum.endless_boss.PlayResultType.PlayResultTypeLeave: "txt_kill_boss_fail_leave",
			ProtoEnum.endless_boss.PlayResultType.PlayResultTypeError: "txt_kill_boss_fail_error",
		}
		var key: String = reasons.get(int(response.get("resultType", 0)), "")
		(ui("_txtReason") as Label).text = Localization.text(key) if key != "" else ""


## the grid centred at (0.5, _gridY) of the rewards layout (Cocos normalized position)
func _placeGrid() -> void:
	var layout: Control = ui("_layoutRewards")
	var g := _gridViewRewards
	g.position = Vector2(layout.size.x * 0.5 - g.size.x * 0.5, layout.size.y * (1 - _gridY) - g.size.y * 0.5)


func _updateButtonsLayout() -> void:
	if not hasUi("_imgContinue"):
		return
	var canContinue := EndlessBossManager.getInstance().getData().getInventory().getEnergyData().canPlay()
	var exitBtn: Control = ui("_imgBtnExit")
	var parent := exitBtn.get_parent() as Control
	(ui("_imgContinue") as Control).visible = canContinue
	EventUiUtils.setX(exitBtn, parent.size.x * (0.22 if canContinue else 0.5))


func _reloadStreak() -> void:
	var streakInfo = EndlessBossManager.getInstance().getData().getStreakInfo()
	if not streakInfo:
		(ui("_pnlStreak") as Control).visible = false
		_gridY = 0.5
		return
	(ui("_pnlStreak") as Control).visible = true
	_gridY = 0.65
	var currentDay := int(streakInfo.get("currentDay", 0))
	var info = getStreakTodayInfo(streakInfo.get("streakDays", []), currentDay)
	var buffValue: float = float(info.multiplier) * 100 - 100 if info else 0.0
	for t in _streakBuffTexts:
		if t:
			(t as Label).text = "+" + str(roundi(buffValue) if is_equal_approx(buffValue, roundf(buffValue)) else buffValue) + "%"
	(ui("_txtStreakDay") as Label).text = str(currentDay)


## endless_boss.StreakDay[]: the last day reached
func getStreakTodayInfo(streakDays: Array, currentDay: int):
	var info = null
	for d in streakDays:
		if d and int(d.get("day", 0)) <= currentDay and (info == null or int(d.day) >= int(info.day)):
			info = d
	return info
