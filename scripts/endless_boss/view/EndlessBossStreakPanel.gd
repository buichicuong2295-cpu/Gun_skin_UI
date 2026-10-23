## EndlessBossStreakPanel — ported from src/game/endless-boss/view/EndlessBossStreakPanel.js (layout
## Ccs.EndlessBossStreakPanel, the _streakPanel placeholder of the home tab and the win / lose popups)
## The fire streak: the streak day, today's pearl / flame buff, the callout telling the state (setCalloutEnabled).
class_name EndlessBossStreakPanel
extends BaseNode

var _streakBuffTexts: Array = []
var _isCalloutEnabled := false
var _isCalloutShown := false


static func adoptFrom(placeholder: Control) -> EndlessBossStreakPanel:
	var p := EndlessBossStreakPanel.new()
	EventUiUtils.adopt(p, placeholder)
	p._streakBuffTexts = [p.ui("_txtPearlStreakBuff"), p.ui("_txtFlameStreakBuff")]
	return p


## a tap on the icon / the panel toggles the callout
func setCalloutEnabled(enabled: bool) -> void:
	if _isCalloutEnabled == enabled:
		return
	_isCalloutEnabled = enabled
	var icon: Control = ui("_imgStreakIcon")
	var pnl: Control = ui("_pnlStreak")
	if enabled:
		GameUtils.initPressableWidget(icon, toggleCallout)
		pnl.mouse_filter = Control.MOUSE_FILTER_STOP
		if not pnl.gui_input.is_connected(_onPnlInput):
			pnl.gui_input.connect(_onPnlInput)
	else:
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _onPnlInput(e: InputEvent) -> void:
	if _isCalloutEnabled and e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		toggleCallout()


## filled again from the current StreakInfo, none -> the whole panel hides. Returns whether a streak shows
func reload() -> bool:
	var streakInfo = EndlessBossManager.getInstance().getData().getStreakInfo()
	if not streakInfo:
		visible = false
		return false
	visible = true
	var currentDay := int(streakInfo.get("currentDay", 0))
	var streakDays: Array = streakInfo.get("streakDays", [])
	var dayInfo = getStreakTodayInfo(streakDays, currentDay)
	var nextInfo = getStreakNextInfo(streakDays, currentDay)
	var buffValue: float = float(dayInfo.multiplier) * 100 - 100 if dayInfo else 0.0
	for t in _streakBuffTexts:
		if t:
			(t as Label).text = "+" + _num(buffValue) + "%"
	(ui("_txtStreakDay") as Label).text = str(currentDay)
	var S := ProtoEnum.endless_boss.StreakState
	var T := ProtoEnum.endless_boss.StreakTodayStatus
	var info := ""
	var icon := "endless-boss-lobby/icon_fire_streak.png"
	var todayMultiplier: float = float(dayInfo.multiplier) * 100 if dayInfo else 100.0
	if int(streakInfo.get("todayStatus", 0)) == T.Played:
		var tomorrow: float = (float(nextInfo.multiplier) * 100 if nextInfo and int(nextInfo.day) - currentDay == 1 \
			else todayMultiplier) - 100
		info = Localization.text("txt_endless_boss_streak_comeback_tomorrow").replace("{value}", _num(tomorrow) + "%")
	elif int(streakInfo.get("state", 0)) == S.Broken:
		info = Localization.text("txt_endless_boss_streak_broken")
		icon = "endless-boss-lobby/icon_fire_streak_freeze.png"
	elif int(streakInfo.get("state", 0)) == S.Alive:
		var value: float = todayMultiplier - 100
		if value > 0:
			info = Localization.text("txt_endless_boss_streak_play_now").replace("{value}", _num(value) + "%")
		else:
			info = Localization.text("txt_endless_boss_streak_note")
		icon = "endless-boss-lobby/icon_fire_streak_waiting.png"
	(ui("_txtStreakInfo") as Label).text = info
	UIUtils.loadTexture(ui("_imgStreakIcon"), icon)
	UIUtils.setPositionByPercent(ui("_txtStreakDay"), 0.5, 0.421)
	_isCalloutShown = false
	playAction("streakCalloutInit")
	return true


## JS number -> string (no trailing .0)
static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else str(snappedf(v, 0.01))


func toggleCallout() -> void:
	_isCalloutShown = not _isCalloutShown
	if _isCalloutShown:
		(ui("_streakCallout") as CanvasItem).modulate.a = 1
		playAction("streakCalloutPopIn")
	else:
		playAction("streakCalloutPopOut")


func isCalloutShown() -> bool: return _isCalloutShown


## the StreakDay with the biggest day <= currentDay
static func getStreakTodayInfo(streakDays: Array, currentDay: int):
	var info = null
	for d in streakDays:
		if d and int(d.get("day", 0)) <= currentDay and (info == null or int(d.day) >= int(info.day)):
			info = d
	return info


## the StreakDay with the smallest day > currentDay
static func getStreakNextInfo(streakDays: Array, currentDay: int):
	var info = null
	for d in streakDays:
		if d and int(d.get("day", 0)) > currentDay and (info == null or int(d.day) < int(info.day)):
			info = d
	return info
