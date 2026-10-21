## EndlessBossHudOrb — ported from EndlessBossHudOrb in src/game/endless-boss/view/play/EndlessBossOrb.js
## An orb of the HUD / pause list: level ring (radial progress), "Lv.n" / MAX, level-up flash, tap = tooltip; while
## its overflow skill runs: the skill picture, a draining yellow ring and the seconds left (pausable).
class_name EndlessBossHudOrb
extends EndlessBossOrb

var _isOrbHeal := false
var _buffData = null
var _tooltip = null
var _level := 0
var _levelMax := 0
var _isMax := false
var _countdownMs := 0.0
var _totalCountdownMs := 0.0
var _countdownRunning := false
var _circleProgressLevel: TextureProgressBar = null
var _circleCountdown: TextureProgressBar = null


static func createHud(type: int = 0) -> EndlessBossHudOrb:
	var orb := EndlessBossHudOrb.new()
	orb._build()
	orb._initCircleProgressLevel()
	orb._initCountdownUI()
	(orb.ui("_imgFrame") as Control).visible = true
	orb.mouse_filter = Control.MOUSE_FILTER_STOP
	orb.gui_input.connect(orb._onTouch)
	orb._spineLevelMax.get_parent().visible = false
	if type:
		orb.setData(0, type)
	return orb


func _radial(frame: String, reverse: bool) -> TextureProgressBar:
	var frameNode: Control = ui("_imgFrame")
	var bar := TextureProgressBar.new()
	bar.texture_progress = ResMgr.getTexture(frame)
	bar.fill_mode = TextureProgressBar.FILL_COUNTER_CLOCKWISE if reverse else TextureProgressBar.FILL_CLOCKWISE
	bar.max_value = 100
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if bar.texture_progress:
		bar.size = bar.texture_progress.get_size()
	bar.position = frameNode.size * 0.5 - bar.size * 0.5
	frameNode.add_child(bar)
	return bar


func _initCircleProgressLevel() -> void:
	_circleProgressLevel = _radial("endless-boss-play/orb_progress_full.png", false)


## fill 100% -> drain to 0%
func _initCountdownUI() -> void:
	_circleCountdown = _radial("endless-boss-play/orb_progress_yellow.png", true)
	_circleCountdown.value = 100
	_circleCountdown.visible = false


func setData(id: int, type: int) -> void:
	super(id, type)
	_isOrbHeal = EndlessBossConfig.EBOrb.isHealOrb(type)
	if not _spineLevelMax.get_parent().visible:
		var txtLevel: Label = ui("_txtLevel")
		if not _isOrbHeal:
			txtLevel.visible = true
			txtLevel.text = "Lv.0"
			(ui("_imgBlack") as Control).visible = true
		else:
			txtLevel.visible = false
			(ui("_imgBlack") as Control).visible = false


## EndlessBossBuffData.OrbBuff
func setBuffData(buffData) -> void:
	_buffData = buffData
	setData(0, buffData.getType())
	_setLevel(buffData.getLevel(), buffData.getLevelMax(), buffData.isMaxLevel())


func _setLevel(level: int, levelMax: int, isMax: bool) -> void:
	_checkToPlayOrbEffect(_level, level - _level, isMax)
	_level = level
	_levelMax = levelMax
	_isMax = isMax
	if not _isOrbHeal and not _spineLevelMax.get_parent().visible:
		(ui("_txtLevel") as Label).text = "Lv." + str(level)
		(ui("_imgBlack") as Control).visible = level <= 0
		(ui("_txtMax") as Control).visible = isMax
	_circleProgressLevel.value = float(_level) / _levelMax * 100 if _levelMax > 0 else 0.0


func _checkToPlayOrbEffect(currentLevel: int, deltaLevel: int, _isMax_: bool) -> void:
	if currentLevel < 1 or deltaLevel < 1:
		return
	onLevelUp()


func getBuffData(): return _buffData
func isOrbHeal() -> bool: return _isOrbHeal
func setTooltip(tooltip) -> void: _tooltip = tooltip


## TOUCH_BEGAN: the tooltip
func _onTouch(e: InputEvent) -> void:
	var pressed: bool = (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and e.pressed) \
		or (e is InputEventScreenTouch and e.pressed)
	if pressed:
		Sound.playSoundEffect(SoundEffects.button_click)
		_showOrbTooltip(self)


func _showOrbTooltip(orb) -> void:
	if not is_instance_valid(_tooltip):
		return
	_tooltip.setOrb(orb)
	_tooltip.show_tooltip(3)


func _hideOrbTooltip() -> void:
	if is_instance_valid(_tooltip):
		_tooltip.hide_tooltip()


func onLevelUp() -> void:
	_spineLevelUp.get_parent().visible = true
	_spineLevelUp.setTimeScale(1)
	_spineLevelUp.setAnimation(0, "fx_orb", false)


## durationMs: the countdown (0 = none); a running one is extended
func onOverflowActive(durationMs: float = 0) -> void:
	_spineLevelMax.get_parent().visible = true
	_spineLevelMax.setTimeScale(1)
	if not durationMs or durationMs <= 0:
		return
	if _countdownMs > 0:
		_countdownMs += durationMs
		_totalCountdownMs = _countdownMs
	else:
		_countdownMs = durationMs
		_totalCountdownMs = durationMs
		_countdownRunning = true
	(ui("_txtMax") as Control).visible = false
	(ui("_txtLevel") as Control).visible = false
	_circleProgressLevel.visible = false
	(ui("_txtCountdown") as Control).visible = true
	_circleCountdown.visible = true
	(ui("_imgOrbSkill") as Control).visible = true
	_updateCountdownUI()
	if EndlessBossConfig.EBOrb.isHealOrb(_type):
		visible = true


func onOverflowInactive() -> void:
	(ui("_txtMax") as Control).visible = true
	(ui("_txtLevel") as Control).visible = true
	_circleProgressLevel.visible = true
	_spineLevelMax.get_parent().visible = false
	_spineLevelMax.setTimeScale(0)
	(ui("_imgOrbSkill") as Control).visible = false
	_stopCountdown()


## the countdown tick (no fly here)
func _process(dt: float) -> void:
	if not _countdownRunning or _countdownMs <= 0:
		return
	_countdownMs -= dt * 1000
	if _countdownMs <= 0:
		_countdownMs = 0
		onOverflowInactive()
		return
	_updateCountdownUI()


func _updateCountdownUI() -> void:
	(ui("_txtCountdown") as Label).text = str(ceili(_countdownMs / 1000)) + "s"
	_circleCountdown.value = _countdownMs / _totalCountdownMs * 100 if _totalCountdownMs > 0 else 0.0


func _stopCountdown() -> void:
	_countdownMs = 0
	_totalCountdownMs = 0
	_circleCountdown.visible = false
	(ui("_txtCountdown") as Control).visible = false
	if EndlessBossConfig.EBOrb.isHealOrb(_type):
		visible = false
	_countdownRunning = false


func pauseCountdown() -> void:
	if _countdownMs > 0:
		_countdownRunning = false


func resumeCountdown() -> void:
	if _countdownMs > 0:
		_countdownRunning = true
