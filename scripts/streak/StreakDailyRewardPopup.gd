## StreakDailyRewardPopup — ported from src/game/streak/ui/daily-reward/StreakDailyRewardPopup.js (layout
## Ccs.StreakDailyRewardPopup) with daily-reward/StreakCalendarWidget.js as Calendar (over the nested instance).
## After claiming today's streak quest: the reward + congratulations; opened from the quest widget: only the week.
## The calendar shows 7 days T2 .. CN (StreakWeekDayWidget); a fire bar covers the chain of completed days that
## ends at today (only when >= 2 days); the first time in a session, today's check pops and the bar grows to it.
## StreakManager.showDailyRewardPopup() / _showDailyRewardPopup(rewards). The JS TEST_MODE cases are not ported.
class_name StreakDailyRewardPopup
extends PopupBehavior

var calendar: Calendar = null


static func create() -> StreakDailyRewardPopup:
	return StreakDailyRewardPopup.new()


func _init() -> void:
	super()
	syncAllChild(Ccs.StreakDailyRewardPopup)
	_initFrames()
	_initPopup()
	_initEvents()
	calendar = Calendar.new(ui("_calendarWidget"), self)


## the converter misses the "streak/daily-rewards/*" frames (setImageTexture): set here with the JS cap insets
func _initFrames() -> void:
	var popup: Control = ui("_layoutPopup")
	for n in ["_imgPopup", "_imgPopup2"]:
		var img: Control = ui(n)
		setFrame(img, "streak/daily-rewards/popup.png", Rect2(198, 76, 189, 120))
		setFrame(img.get_node("_imgLine"), "streak/daily-rewards/line.png")
	setFrame(popup.find_child("_imgLight", true, false), "streak/daily-rewards/glow.png")


## ck.ImageView.loadItemId with setLimitSize(limit, limit): the frame's size, fitted (fitMin, not forced)
static func loadItemId(img: Control, itemId: int, limit: float) -> void:
	Utility.reloadImageTexture(img, ItemUtils.getItemImage(itemId))
	img.pivot_offset = img.size * 0.5
	img.scale = Vector2.ONE
	# ck.ImageView LimitSize: the layout size (csd2tscn metadata/limit_size), else the given square
	var lim: Vector2 = img.get_meta(&"limit_size", Vector2(limit, limit))
	EventUiUtils.fitMin(img, lim.x, lim.y, false)


## UIUtils.setImageTexture (+ setCapInsets(cc.rect) on a NinePatchRect); the node shows (alpha of a missing frame)
static func setFrame(node: Control, frame: String, capInsets := Rect2()) -> void:
	if node == null:
		return
	var tex := ResMgr.getTexture(frame)
	if tex == null:
		push_warning("StreakDailyRewardPopup.setFrame: no frame " + frame)
		return
	if node is NinePatchRect:
		var np := node as NinePatchRect
		np.texture = tex
		if capInsets.size != Vector2.ZERO:
			var ts := tex.get_size()
			np.patch_margin_left = int(capInsets.position.x)
			np.patch_margin_top = int(capInsets.position.y)
			np.patch_margin_right = int(ts.x - capInsets.end.x)
			np.patch_margin_bottom = int(ts.y - capInsets.end.y)
	elif node is TextureRect:
		(node as TextureRect).texture = tex
	node.self_modulate.a = 1.0


func _initEvents() -> void:
	GameUtils.initPressableWidget(ui("_layoutOkay"), _close)


func _close() -> void:
	hide_popup()


func _setText(nodeName: String, t: String) -> void:
	var c = ui(nodeName)
	if c is Label:
		(c as Label).text = t
	elif c != null and c.has_method(&"setString"):
		c.setString(t)


## rewards: RewardItemData (the claimed quest's, or empty); weekDays: StreakData.WeekdayInfo; currentWeekDay 0-6
func setData(rewards: Array, _currentStreak: int, weekDays: Array, currentWeekDay: int, isClaimedToday: bool) -> void:
	_setReward(rewards[0] if rewards.size() > 0 else null)
	_setCalendar(weekDays, currentWeekDay)
	var remindKey := "txt_streak_comeback_tomorrow" if isClaimedToday else "txt_streak_complete_quest_to_keep_streak"
	_setText("_txtRemindComback", Localization.text(remindKey))


func _setReward(reward: RewardItemData) -> void:
	if reward:
		playCCSAnimHasReward()
		loadItemId(ui("_imgReward"), reward.getID(), 85)
		_setText("_txtReward", GameUtils.formatTextAmountItem(reward.getID(), reward.getAmount(), 4))
	else:
		playCCSAnimNoReward()


## the layout's timelines HasReward / NoReward (visibility only)
func playCCSAnimHasReward() -> void:
	_setRewardMode(true)


func playCCSAnimNoReward() -> void:
	_setRewardMode(false)


func _setRewardMode(hasReward: bool) -> void:
	for n in ["_layoutTouch", "_imgPopup", "_layoutReward", "_imgCongra"]:
		ui(n).visible = hasReward
	for n in ["_layoutTouch2", "_imgPopup2"]:
		ui(n).visible = not hasReward


func _setCalendar(weekDays: Array, currentWeekDay: int) -> void:
	calendar.setWeekDaysData(weekDays, currentWeekDay)
	# the animation plays once per session: the final state at once when it already played (no flash)
	var data := StreakManager.getInstance().getData()
	if data.isDailyRewardAnimPlayed():
		calendar.skipAnimShowFinalState()


## after the show animation: today's completion plays (first time in the session only)
func _onShowDone() -> void:
	super()
	var data := StreakManager.getInstance().getData()
	if data.isDailyRewardAnimPlayed():
		return
	data.markDailyRewardAnimPlayed()
	get_tree().create_timer(0.3).timeout.connect(func():
		if is_instance_valid(self):
			calendar.animCompleteToday())


## StreakCalendarWidget: 7 StreakWeekDayWidget in _nodeWeekDays, 75 apart; _imgBgPrgress the fire bar
class Calendar extends StreakPopup.Part:
	const WEEKDAY_NAMES := ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]
	const DAY_DX := 75.0
	const DAY_HALF_W := 30.0

	var _weekDayWidgets: Array = []  # StreakWeekDayWidget
	var _weekDays: Array = []
	var _currentWeekDay := -1
	var _layoutRoot: Control
	var _imgBgPrgress: Control
	var _barTween: Tween = null

	func _init(r: Control, o: BaseNode = null) -> void:
		super(r, o)
		_layoutRoot = n("_layoutRoot")
		_imgBgPrgress = n("_imgBgPrgress")
		StreakDailyRewardPopup.setFrame(_imgBgPrgress, "streak/daily-rewards/base_fire_2.png", Rect2(30, 21, 453, 28))
		_initWeekDays()

	func _initWeekDays() -> void:
		var nodeWeekDays: Control = n("_nodeWeekDays")
		for i in 7:
			var widget := StreakWeekDayWidget.create()
			widget.setDayName(WEEKDAY_NAMES[i])
			nodeWeekDays.add_child(widget)
			_weekDayWidgets.append(widget)
		# meow.utils.layoutHorizontal(widgets, (0, 0), 75): centred on the node
		for i in 7:
			_weekDayWidgets[i].position = Vector2((i - 3) * DAY_DX, 0)

	func getWeekDayWidgets() -> Array:
		return _weekDayWidgets

	func setWeekDaysData(weekDays: Array, currentWeekDay: int) -> void:
		_currentWeekDay = currentWeekDay
		_weekDays = weekDays
		for i in 7:
			var widget: StreakWeekDayWidget = _weekDayWidgets[i]
			var info: StreakData.WeekdayInfo = weekDays[i] if i < weekDays.size() else null
			var isToday := i == currentWeekDay
			widget.setWeekdayInfo(info, isToday, i > currentWeekDay)
			# today's check is hidden, its animation plays later
			if isToday and info and info.isCompleted():
				widget.hideCheck()
		_refreshProgressBar()

	## the completed days right before today (the running chain), e.g. x v x v v v _ (today 6) -> [3, 4, 5]
	func _getCurrentStreakDaysBeforeToday() -> Array:
		var result := []
		var i := _currentWeekDay - 1
		while i >= 0:
			var info = _weekDays[i] if i < _weekDays.size() else null
			if info and info.isCompleted():
				result.push_front(i)
			else:
				break
			i -= 1
		return result

	func _isTodayCompleted() -> bool:
		var info = _weekDays[_currentWeekDay] if _currentWeekDay >= 0 and _currentWeekDay < _weekDays.size() else null
		return info != null and info.isCompleted()

	## the chain length up to and including today
	func _getCurrentStreakLength(assumeTodayCompleted: bool) -> int:
		var todayCompleted := assumeTodayCompleted or _isTodayCompleted()
		return _getCurrentStreakDaysBeforeToday().size() + (1 if todayCompleted else 0)

	## the bar shows for a chain (ending today) of 2 days or more
	func _shouldShowProgress(assumeTodayCompleted: bool) -> bool:
		return _getCurrentStreakLength(assumeTodayCompleted) >= 2

	## the bar over the chain before today (>= 2 days), the bg of those days hidden
	func _refreshProgressBar() -> void:
		var streakDays := _getCurrentStreakDaysBeforeToday()
		if streakDays.size() < 2:
			_imgBgPrgress.visible = false
			return
		_imgBgPrgress.visible = true
		_imgBgPrgress.modulate.a = 1.0
		_setProgressRange(streakDays[0], streakDays[-1])
		for d in streakDays:
			_weekDayWidgets[d].hideBg()

	## the centre x of the day's widget in _layoutRoot
	func _getCenterXForDay(dayIndex: int) -> float:
		var padding := (_layoutRoot.size.x - DAY_DX * 6) / 2
		return padding + dayIndex * DAY_DX

	func _getLeftXForDay(dayIndex: int) -> float:
		return _getCenterXForDay(dayIndex) - DAY_HALF_W

	func _getRightXForDay(dayIndex: int) -> float:
		return _getCenterXForDay(dayIndex) + DAY_HALF_W

	## the bar from the left edge of fromDay to the right edge of toDay
	func _setProgressRange(fromDay: int, toDay: int) -> void:
		var startX := _getLeftXForDay(fromDay)
		_setBar(startX, maxf(0, _getRightXForDay(toDay) - startX))

	## _disableBarPercentX + setPositionX + width: the bar's horizontal anchors pinned to the left
	func _setBar(x: float, width: float) -> void:
		_imgBgPrgress.anchor_left = 0
		_imgBgPrgress.anchor_right = 0
		_imgBgPrgress.offset_left = x
		_imgBgPrgress.offset_right = x + width

	## the final state of a completed today without animation (popup opened again in the session)
	func skipAnimShowFinalState() -> void:
		var dayIndex := _currentWeekDay
		if dayIndex < 0 or not _isTodayCompleted():
			return
		var todayWidget: StreakWeekDayWidget = _weekDayWidgets[dayIndex]
		todayWidget.showCheck()
		if not _shouldShowProgress(false):
			return
		var streakDays := _getCurrentStreakDaysBeforeToday()
		var fromDay: int = streakDays[0] if streakDays.size() > 0 else dayIndex
		_imgBgPrgress.visible = true
		_imgBgPrgress.modulate.a = 1.0
		_setProgressRange(fromDay, dayIndex)
		for d in streakDays:
			_weekDayWidgets[d].hideBg()
		todayWidget.hideBg()

	## the Duolingo animation: today's check pops, then the bar grows over today
	func animCompleteToday() -> void:
		var dayIndex := _currentWeekDay
		if dayIndex < 0 or dayIndex >= _weekDayWidgets.size():
			return
		# info mode (today not claimed): nothing, _refreshProgressBar set the static bar
		if not _isTodayCompleted():
			return
		var todayWidget: StreakWeekDayWidget = _weekDayWidgets[dayIndex]
		todayWidget.animShowCheck()
		if not _shouldShowProgress(true):
			return
		var streakDays := _getCurrentStreakDaysBeforeToday()
		var needFadeIn := streakDays.size() < 2
		var fromDay: int = streakDays[0] if streakDays.size() > 0 else dayIndex
		var anchorDay: int = fromDay if needFadeIn else streakDays[-1]
		var startX := _getLeftXForDay(fromDay)
		var fromWidth := maxf(0, _getRightXForDay(anchorDay) - startX)
		var toWidth := maxf(0, _getRightXForDay(dayIndex) - startX)
		var animDuration := 0.4
		root.get_tree().create_timer(0.5).timeout.connect(func():
			if not is_instance_valid(_imgBgPrgress):
				return
			_imgBgPrgress.visible = true
			_setBar(startX, fromWidth)
			if _barTween:
				_barTween.kill()
			_barTween = _imgBgPrgress.create_tween().set_parallel()
			if needFadeIn:
				_imgBgPrgress.modulate.a = 0.0
				_barTween.tween_property(_imgBgPrgress, "modulate:a", 1.0, animDuration)
			# meow.action.updateValueInTime: the width from fromWidth to toWidth
			_barTween.tween_method(func(w: float): _setBar(startX, w), fromWidth, toWidth, animDuration)
			if needFadeIn:
				for d in streakDays:
					_weekDayWidgets[d].animFadeOutBg(animDuration)
			todayWidget.animFadeOutBg(animDuration))
