## GuiBCTimer — ported from src/game/mini-game/menu/baucua/ui/GuiBCTimer.js (layout Res.GBCTimer)
## Bet countdown: seconds + radial progress, pulses under 5 s, drops in with a squash when betting opens.
## Subclasses (Lật Cá) override _layout / _onTimeData / _displayTime.
## Node = Cocos widget (zero size).
class_name GuiBCTimer
extends BaseNode

const FIRST_POSITION := Vector2(0, 11)
const FIRST_SCALE := Vector2(1.2, 1.2)
const FIRST_OPACITY := 0.0

var remainingBetTime := 0.0
var totalBetTime := 0.0
var progressTimer: TextureProgressBar = null
var _isHighlighting := false
var _running := false
var _hlTween: Tween = null


func _init() -> void:
	super()
	syncAllChild(_layout())
	_addProgressTimer()
	Utility._settings(ui("labelTime")).font = Utility.getNumberFont()


## @override
func _layout() -> String:
	return Res.GBCTimer


## @override: XxxModule.updateRemainingBetTimeData(t)
func _onTimeData(t: float) -> void:
	BCModule.getInstance().updateRemainingBetTimeData(t)


## @override: number shown while counting
func _displayTime(t: float) -> int:
	return roundi(t)


func _addProgressTimer() -> void:
	var bg: Control = ui("imageBackground")
	progressTimer = TextureProgressBar.new()
	progressTimer.texture_progress = ResMgr.getTexture("timer_count_down.png")
	progressTimer.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	progressTimer.max_value = 100
	progressTimer.value = 0
	progressTimer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if progressTimer.texture_progress:
		progressTimer.size = progressTimer.texture_progress.get_size()
	bg.add_child(progressTimer)
	progressTimer.position = bg.size * 0.5 - progressTimer.size * 0.5


func reset() -> void:
	remainingBetTime = 0
	totalBetTime = 0


func updateRemainingBetTime(time: float) -> void:
	remainingBetTime = maxf(time, 0)
	totalBetTime = remainingBetTime
	(ui("labelTime") as Label).text = str(roundi(remainingBetTime))
	if remainingBetTime > 0:
		_running = true


func hightLightTime() -> void:
	var lbl: Control = ui("labelTime")
	lbl.pivot_offset = lbl.size * 0.5
	if _hlTween:
		_hlTween.kill()
	_hlTween = lbl.create_tween().set_loops()
	_hlTween.tween_property(lbl, "scale", Vector2.ONE * 1.5, 0.2)
	_hlTween.tween_property(lbl, "scale", Vector2.ONE, 0.2)
	_hlTween.tween_interval(0.6)


func stopHightLight() -> void:
	if _hlTween:
		_hlTween.kill()
		_hlTween = null
	(ui("labelTime") as Control).scale = Vector2.ONE


func _process(delta: float) -> void:
	if not _running:
		return
	remainingBetTime -= delta
	if remainingBetTime <= 5 and not _isHighlighting:
		_isHighlighting = true
		hightLightTime()
	if remainingBetTime <= 0:
		remainingBetTime = 0
		visible = false
		_isHighlighting = false
		stopHightLight()
		_running = false
	_onTimeData(remainingBetTime)
	(ui("labelTime") as Label).text = str(_displayTime(remainingBetTime))
	progressTimer.value = remainingBetTime / totalBetTime * 100 if totalBetTime > 0 else 0.0


## the background (anchor 0.5, 0.1) drops from (0, 11) to (0, -58), back to (0, -38), with a squash and fade in
func doActionAppear() -> void:
	totalBetTime = remainingBetTime
	visible = true
	var bg: Control = ui("imageBackground")
	bg.pivot_offset = Vector2(bg.size.x * 0.5, bg.size.y * 0.9)
	bg.modulate.a = FIRST_OPACITY
	bg.position = Vector2(FIRST_POSITION.x, -FIRST_POSITION.y) - bg.pivot_offset
	bg.scale = FIRST_SCALE
	var m := bg.create_tween()
	m.tween_property(bg, "position", Vector2(0, 58) - bg.pivot_offset, 5.0 / 30)
	m.tween_property(bg, "position", Vector2(0, 38) - bg.pivot_offset, 2.0 / 30)
	var s := bg.create_tween()
	for st in [[1.22, 1.18, 1], [1.3, 1.1, 4], [1.1, 1.3, 2], [1.25, 1.5, 2], [FIRST_SCALE.x, FIRST_SCALE.y, 1]]:
		s.tween_property(bg, "scale", Vector2(st[0], st[1]), st[2] / 30.0)
	bg.create_tween().tween_property(bg, "modulate:a", 1.0, 3.0 / 30)


## Cocos world point above the timer (tutorial callout)
func getTutorialPosition() -> Vector2:
	var p := GameUtils.getWorldPosition(self)
	return Vector2(p.x, p.y + (ui("imageBackground") as Control).size.y * 0.5 + 25)
