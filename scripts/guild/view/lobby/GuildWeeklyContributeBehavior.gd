## GuildWeeklyContributeBehavior — ported from src/game/guild/view/guild-lobby/GuildWeeklyContributeWidget.js
## (GuildWeeklyContributeBehavior = ck.CountdownTimer + the weekly exp progress), mixed into the weekly widgets and
## popups in JS; here a helper object owned by the view (the view forwards _setWeeklyContributeData / setExpireTime).
## Nodes of the owner's layout: _txtProgress, _imgProgress, _layoutProgress, and when present _txtTimeLeft /
## _imgTimeLeft (the countdown to the weekly reset).
class_name GuildWeeklyContributeBehavior
extends RefCounted

var _owner: BaseNode = null
var _currentExp := 0.0
var _nextExp := 0.0
var _expireTime := 0.0  # seconds
var _timer: Timer = null
var _tween: Tween = null


func _init(owner: BaseNode) -> void:
	_owner = owner


func _ui(n: String) -> Node:
	return _owner.ui(n) if _owner.hasUi(n) else null


func _setWeeklyContributeData(currentExp: float, nextExp: float, hasAnim: bool = false) -> void:
	if not hasAnim:
		_setExpTxt(currentExp, nextExp)
		return
	# meow.action.updateValueInTime(txtProgress, onUpdate, from, to, onFinish)
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = _owner.create_tween()
	_tween.tween_method(func(v: float): _setExpTxt(roundf(v), nextExp), _currentExp, currentExp, 0.5)
	_tween.tween_callback(func(): _setExpTxt(currentExp, nextExp))


func _setExpTxt(currentExp: float, nextExp: float) -> void:
	var currentExpStr := GuildUtils.formatNumber(currentExp)
	var progressStr := ""
	var percent := 0.0
	if nextExp > 0:
		progressStr = currentExpStr + "/" + GuildUtils.formatNumber(nextExp)
		percent = currentExp / nextExp
	else:
		progressStr = currentExpStr + " (MAX)"
		percent = 1.0
	GuildLobbyUtils.setText(_ui("_txtProgress"), progressStr)
	percent = clampf(percent, 0, 1)
	var img := _ui("_imgProgress") as Control
	var layout := _ui("_layoutProgress") as Control
	if img and layout:
		if img.anchor_right != img.anchor_left:  # percent width in the layout: the width is set by code now
			img.set_anchor(SIDE_RIGHT, img.anchor_left, true)
		UIUtils.setCocosWidth(img, layout.size.x * percent)
		img.visible = percent > 0
	_currentExp = currentExp
	_nextExp = nextExp


# ──────────────────────── ck.CountdownTimer ────────────────────────

func _setTimeString(seconds: float) -> void:
	GuildLobbyUtils.setText(_ui("_txtTimeLeft"), TimeUtil.formatCountdownTime(seconds))


func _updateTime() -> void:
	var timeLeft := _expireTime - TimeUtil.now()
	if _expireTime < 0 or timeLeft <= 0:
		onTimeExpired()
	else:
		_setTimeString(timeLeft)


func _startUpdateTime() -> void:
	if not is_instance_valid(_timer):
		_timer = Timer.new()
		_timer.wait_time = 0.5
		_timer.timeout.connect(_updateTime)
		_owner.add_child(_timer)
	if _timer.is_inside_tree():
		_timer.start()
	else:
		_timer.autostart = true


func stopUpdateTime() -> void:
	if is_instance_valid(_timer):
		_timer.stop()


func onTimeExpired() -> void:
	stopUpdateTime()
	setTimeLeftVisible(false)


func setExpireTime(seconds: float) -> void:
	_expireTime = seconds
	if _expireTime <= 0:
		onTimeExpired()
		return
	var timeLeft := _expireTime - TimeUtil.now()
	if timeLeft <= 0:
		onTimeExpired()
		return
	setTimeLeftVisible(true)
	_setTimeString(timeLeft)
	if timeLeft < 86400:  # only tick under a day
		_startUpdateTime()


func setTimeLeftVisible(v: bool) -> void:
	for n in ["_txtTimeLeft", "_imgTimeLeft"]:
		var node := _ui(n) as CanvasItem
		if node:
			node.visible = v


func isExpired() -> bool:
	return _expireTime <= TimeUtil.now()


## "<font color={color1}>" markup of the weekly notes with the JS colours
static func colorNote(s: String) -> String:
	return s.replace("{color1}", "#ad41f9").replace("{color2}", "#f53534")
