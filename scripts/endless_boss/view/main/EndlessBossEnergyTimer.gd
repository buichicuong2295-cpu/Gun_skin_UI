## EndlessBossEnergyTimer — ported from src/game/endless-boss/view/main/EndlessBossEnergyTimer.js (+ ck.CountdownTimer)
## Energy tooltip: "+N {energy}/regen time", the countdown to the next unit, "full".
class_name EndlessBossEnergyTimer
extends BaseNode

var _countdown: EndlessBossUi.Countdown = null


static func adoptFrom(placeholder: Control) -> EndlessBossEnergyTimer:
	var t := EndlessBossEnergyTimer.new()
	EventUiUtils.adopt(t, placeholder)
	t._countdown = EndlessBossUi.Countdown.new(t, t.ui("_txtTimeLeft"))
	t._countdown.formatFunc = func(s): return TimeUtil.formatCountdownTime2(s)
	return t


func setExpiredCallback(cb: Callable) -> void:
	_countdown.expiredCallback = cb


func stopUpdateTime() -> void:
	_countdown.stopUpdateTime()


func updateEnergy(energyData: EndlessBossEnergyData) -> void:
	var s := "<stroke = 1;#000000><shadow = 0;-1;#000000>+" + MeowUtils.formatNumber(energyData.getEnergyPerUnit(), 13) \
		+ "</shadow></stroke>" + EndlessBossUtils.richImage(EndlessBossUtils.getEnergyImgPath(), 0.3) \
		+ "<color=@color@>/{unitRegenTime}</color>"
	s = s.replace("@color@", "#4E4E4E")
	s = s.replace("{unitRegenTime}", TimeUtil.formatDurationTime(energyData.getUnitRegenTime() / 1000.0))
	ui("_txtEnergy").setString(HtmlText.richTextStrToHtmlStr(s))
	(ui("_imgTimeBgr") as Control).visible = not energyData.isFull()
	(ui("_txtFull") as Control).visible = energyData.isFull()
	if not energyData.isFull():
		_countdown.setExpireTime(energyData.getEnergyIncreaseAt())
