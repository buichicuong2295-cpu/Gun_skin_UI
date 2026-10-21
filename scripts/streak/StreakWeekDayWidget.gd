## StreakWeekDayWidget — ported from src/game/streak/ui/daily-reward/StreakWeekDayWidget.js (layout Ccs.StreakWeekDayWidget)
## One day of the streak week calendar (T2 .. CN): the day's reward, the day name, and the state: today (pending or
## done), future, past completed (check) or missed (cross). animShowCheck pops today's check; the calendar's fire bar
## covers the days of the running chain (hideBg / animFadeOutBg). The node's origin is the widget centre.
class_name StreakWeekDayWidget
extends BaseNode

const COLOR_BG_DEFAULT := Color8(232, 225, 190)  # #E8E1BE
const COLOR_BG_COMPLETED := Color8(254, 183, 70)  # #FEB746
const COLOR_BG_MISSED := Color8(151, 165, 172)  # #97A5AC
const COLOR_TXT_WEEKDAY_DEFAULT := Color8(198, 172, 139)  # #C6AC8B
const COLOR_TXT_WEEKDAY_TODAY := Color8(198, 62, 0)  # #C63E00
const COLOR_TXT_REWARD_BRIGHT := Color.WHITE
const COLOR_TXT_REWARD_DARK := Color8(225, 218, 192)  # #E1DAC0

var _imgBg: Control
var _imgBgToday: Control
var _imgReward: Control
var _nodeStatus: Control
var _imgCheck: Sprite2D
var _imgMissed: Sprite2D
var _txtReward: Label
var _txtWeekDays: Label
var _bgTween: Tween = null
var _txtTween: Tween = null
var _checkTween: Tween = null


static func create() -> StreakWeekDayWidget:
	return StreakWeekDayWidget.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.StreakWeekDayWidget)
	name = "StreakWeekDayWidget"
	_imgBg = ui("_imgBg")
	_imgBgToday = ui("_imgBgToday")
	_imgReward = ui("_imgReward")
	_nodeStatus = ui("_nodeStatus")
	_imgCheck = ui("_imgCheck")
	_imgMissed = ui("_imgMissed")
	_txtReward = ui("_txtReward")
	_txtWeekDays = ui("_txtWeekDays")
	StreakDailyRewardPopup.setFrame(_imgBg, "streak/daily-rewards/base.png")
	StreakDailyRewardPopup.setFrame(_imgBgToday, "streak/daily-rewards/base.png", Rect2(19, 23, 22, 24))
	# the converter drops the sprites' frames (setSpriteTexture)
	_imgCheck.texture = ResMgr.getTexture("streak/daily-rewards/check.png")
	_imgMissed.texture = ResMgr.getTexture("streak/daily-rewards/uncheck.png")
	# own label settings: the colours change per widget
	for l in [_txtReward, _txtWeekDays]:
		if l.label_settings:
			l.label_settings = l.label_settings.duplicate()
	_hideAllStates()


func _hideAllStates() -> void:
	_imgBgToday.visible = false
	_nodeStatus.visible = false
	_imgCheck.visible = false
	_imgMissed.visible = false
	if _bgTween:
		_bgTween.kill()
	_imgBg.modulate.a = 1.0


static func _setTextColor(l: Label, c: Color) -> void:
	if l.label_settings:
		l.label_settings.font_color = c
	else:
		l.add_theme_color_override(&"font_color", c)


## setColor (modulate, as the converter maps it); the opacity stays
static func _setColor(n: CanvasItem, c: Color) -> void:
	n.modulate = Color(c.r, c.g, c.b, n.modulate.a)


## dayName T2, T3, ..., CN
func setDayName(dayName: String) -> void:
	_txtWeekDays.text = dayName


func setWeekdayInfo(weekdayInfo: StreakData.WeekdayInfo, isToday: bool, isFuture: bool) -> void:
	_hideAllStates()
	if weekdayInfo == null:
		return
	var reward := weekdayInfo.getReward()
	if reward:
		StreakDailyRewardPopup.loadItemId(_imgReward, reward.getID(), 60)
		_txtReward.text = GameUtils.formatTextAmountItem(reward.getID(), reward.getAmount(), 4)
	var isCompleted := weekdayInfo.isCompleted()
	if isToday:
		_applyTodayState(isCompleted)
	elif isFuture:
		_applyFutureState()
	else:
		_applyPastState(isCompleted)


func _applyTodayState(isCompleted: bool) -> void:
	# _imgBgToday is not used for now (as in the JS)
	_setColor(_imgBg, COLOR_BG_DEFAULT)
	_setTextColor(_txtWeekDays, COLOR_TXT_WEEKDAY_TODAY)
	if isCompleted:
		_setColor(_imgBgToday, COLOR_BG_COMPLETED)
		_setTextColor(_txtReward, COLOR_TXT_REWARD_DARK)
		_nodeStatus.visible = true
		_imgCheck.visible = true
	else:
		_setColor(_imgBgToday, COLOR_BG_DEFAULT)
		_setTextColor(_txtReward, COLOR_TXT_REWARD_BRIGHT)


func _applyFutureState() -> void:
	_setColor(_imgBg, COLOR_BG_DEFAULT)
	_setTextColor(_txtWeekDays, COLOR_TXT_WEEKDAY_DEFAULT)
	_setTextColor(_txtReward, COLOR_TXT_REWARD_BRIGHT)


func _applyPastState(isCompleted: bool) -> void:
	_setTextColor(_txtWeekDays, COLOR_TXT_WEEKDAY_DEFAULT)
	_setTextColor(_txtReward, COLOR_TXT_REWARD_DARK)
	_nodeStatus.visible = true
	if isCompleted:
		_setColor(_imgBg, COLOR_BG_COMPLETED)
		_imgCheck.visible = true
	else:
		_setColor(_imgBg, COLOR_BG_MISSED)
		_imgMissed.visible = true


## hides the check (its animation plays later)
func hideCheck() -> void:
	_imgCheck.visible = false


## shows the check at once, without animation (the animation already played this session)
func showCheck() -> void:
	_nodeStatus.visible = true
	_imgCheck.visible = true
	if _checkTween:
		_checkTween.kill()
	_imgCheck.scale = Vector2.ONE
	_imgCheck.rotation = 0
	if _bgTween:
		_bgTween.kill()
	_setColor(_imgBg, COLOR_BG_COMPLETED)


## _imgBg hidden (covered by the calendar's progress bar)
func hideBg() -> void:
	_imgBg.modulate.a = 0.0


func animFadeOutBg(duration: float = 0.25) -> void:
	if _bgTween:
		_bgTween.kill()
	_bgTween = _imgBg.create_tween()
	_bgTween.tween_property(_imgBg, "modulate:a", 0.0, duration if duration > 0 else 0.25)


## today done: the bg tints to completed, the reward text tints + pulses, the check pops with a small rotation
func animShowCheck() -> void:
	var bgColor := COLOR_BG_COMPLETED
	if _bgTween:
		_bgTween.kill()
	_bgTween = _imgBg.create_tween()
	_bgTween.tween_property(_imgBg, "modulate", Color(bgColor.r, bgColor.g, bgColor.b, _imgBg.modulate.a), 0.45)
	if _txtTween:
		_txtTween.kill()
	_txtTween = _txtReward.create_tween().set_parallel()
	if _txtReward.label_settings:
		_txtTween.tween_property(_txtReward.label_settings, "font_color", COLOR_TXT_REWARD_DARK, 0.45)
	_txtTween.tween_property(_txtReward, "scale", Vector2.ONE * 1.15, 0.18)
	_txtTween.tween_property(_txtReward, "scale", Vector2.ONE, 0.225).set_delay(0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_nodeStatus.visible = true
	_imgCheck.visible = true
	_imgCheck.scale = Vector2.ZERO
	_imgCheck.rotation_degrees = -20  # Cocos rotation is clockwise, Godot's too
	if _checkTween:
		_checkTween.kill()
	_checkTween = _imgCheck.create_tween().set_parallel()
	_checkTween.tween_property(_imgCheck, "scale", Vector2.ONE * 1.4, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_checkTween.tween_property(_imgCheck, "scale", Vector2.ONE, 0.18).set_delay(0.3) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_checkTween.tween_property(_imgCheck, "rotation", 0.0, 0.375).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
