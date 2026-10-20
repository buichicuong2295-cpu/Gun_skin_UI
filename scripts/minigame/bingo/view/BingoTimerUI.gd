## BingoTimerUI — ported from src/game/mini-game/menu/bingo/view/BingoTimerUI.js (layout Res.GBingoTimer)
## Bet countdown of Bingo: the Bầu Cua timer on the wall clock, shows seconds + 1, plays "start" (vn) and hides at 0.
class_name BingoTimerUI
extends GuiBCTimer

var _lastMs := 0


func _layout() -> String:
	return Res.GBingoTimer


func _onTimeData(_t: float) -> void:
	pass


func reset() -> void:
	super()
	_lastMs = 0


func updateRemainingBetTime(time: float) -> void:
	_lastMs = Time.get_ticks_msec()
	super(time)


## updateTime: Date.now delta
func _process(_delta: float) -> void:
	if not _running:
		return
	var now := Time.get_ticks_msec()
	var dt := (now - _lastMs) / 1000.0
	_lastMs = now
	remainingBetTime -= dt
	if remainingBetTime <= 5 and not _isHighlighting:
		_isHighlighting = true
		hightLightTime()
	if remainingBetTime <= 0:
		if GC.MARKET == LangsConfig.CONFIG[LangsConfig.VN]:  # gc.isvn()
			Sound.playSoundEffect(SoundEffects.bingo_start)
		doActionDisappear()
	(ui("labelTime") as Label).text = str(roundi(remainingBetTime) + 1)
	progressTimer.value = remainingBetTime / totalBetTime * 100 if totalBetTime > 0 else 0.0


func doActionDisappear() -> void:
	remainingBetTime = 0
	visible = false
	_isHighlighting = false
	stopHightLight()
	_running = false
