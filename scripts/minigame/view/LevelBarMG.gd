## LevelBarMG — ported from src/game/ui/LevelBarMG.js (layout Res.ccs_level_bar)
## "Lv. N" + exp progress of the player inside mini-games; level up: fills to 100, "level up" pops, text counts up.
## Exp per level from LevelInfo (game.levelData). Node = Cocos widget (zero size).
class_name LevelBarMG
extends BaseNode

var _exp := -1.0
var _level := -1
var _posImgLvUp := Vector2.ZERO
var _glowTween: Tween = null


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	syncAllChild(Res.ccs_level_bar)
	var up: Control = ui("_imgLevelUp")
	_posImgLvUp = up.position
	up.modulate.a = 0.0
	up.z_index = 2


func _ready() -> void:
	updateLevelExp(false)


func updateLevelExp(hasAnim: bool) -> void:
	var me := LobbyModule.getInstance().getMyUserInfo()
	_setExpAndLevel(float(me.get("exp", 0)), int(me.get("level", 0)), hasAnim)


func _setExpAndLevel(exp: float, level: int, hasAnim: bool) -> void:
	if _exp == exp and _level == level:
		return
	_exp = exp
	var mx = LevelInfo.getInstance().getExpOfLevel(level)
	if mx == null or mx == 0:
		_setLevel(level)
		return
	var newPercent: float = exp / mx * 100
	if not hasAnim:
		_setLevelPercent(newPercent)
		_setLevel(level)
	else:
		_runAnimUpdateLevel(level, newPercent)


func _setLevelPercent(percent: float) -> void:
	(ui("_progressLevel") as Range).value = percent


func _setLevel(level: float) -> void:
	_level = int(level)
	(ui("_txtLevel") as Label).text = "Lv. " + MeowUtils.numberToStringWithComma(_level)


func _runAnimUpdateLevel(newLevel: int, newPercent: float) -> void:
	var current: float = (ui("_progressLevel") as Range).value
	if newLevel <= _level:
		_updatePercent(current, newPercent, Callable())
		return
	Sound.playSoundEffect(SoundEffects.penalty_combine_piece)
	_updatePercent(current, 100, func():
		_updateLevel(newLevel, func(): _updatePercent(0, newPercent, Callable())))


func _updatePercent(fromPercent: float, toPercent: float, onFinish: Callable) -> void:
	updateValueInTime(self, _setLevelPercent, fromPercent, toPercent, onFinish, 0.03, 0.5)


func _updateLevel(newLevel: int, onFinish: Callable) -> void:
	var timeUpdateLevel := 0.9
	var up: Control = ui("_imgLevelUp")
	up.pivot_offset = up.size * 0.5
	up.position = _posImgLvUp
	up.scale = Vector2.ZERO
	up.modulate.a = 0.0
	var t := up.create_tween()
	t.tween_property(up, "scale", Vector2.ONE, 0.2)
	t.parallel().tween_property(up, "modulate:a", 1.0, 0.1)
	t.tween_property(up, "position:y", _posImgLvUp.y - 20, timeUpdateLevel)
	t.tween_property(up, "modulate:a", 0.0, 0.2)
	var txt: Control = ui("_txtLevel")
	txt.pivot_offset = txt.size * 0.5
	var s := txt.create_tween()
	s.tween_property(txt, "scale", Vector2.ONE * 1.5, 0.2)
	s.tween_callback(func(): updateValueInTime(self, _setLevel, _level, newLevel, onFinish, 0.1, timeUpdateLevel))
	s.tween_interval(timeUpdateLevel)
	s.tween_property(txt, "scale", Vector2.ONE, 0.1)


func enableEffectUseItemX2Exp(enable: bool) -> void:
	var glow: Control = ui("_imgGlow")
	if _glowTween:
		_glowTween.kill()
		_glowTween = null
	if not enable:
		glow.visible = false
		return
	glow.visible = true
	_glowTween = ActionUtils.fadeIdle(glow, 1.5)


## meow.action.updateValueInTime(node, onChange, current, new, onFinish, delayPerFrame, duration, isCeil = true)
static func updateValueInTime(node: Node, onChange: Callable, current: float, newValue: float, onFinish: Callable,
		delayPerFrame: float = 0.03, duration: float = 0.9, isCeil: bool = true) -> void:
	if newValue <= current:
		onChange.call(newValue)
		if onFinish.is_valid():
			onFinish.call()
		return
	var nFrame := duration / delayPerFrame
	var step := (newValue - current) / nFrame
	var v := [current]
	var t := node.create_tween()
	for i in int(nFrame + 1):
		t.tween_callback(func():
			v[0] += step
			if isCeil:
				v[0] = ceilf(v[0])
			v[0] = minf(v[0], newValue)
			onChange.call(v[0]))
		t.tween_interval(delayPerFrame)
	t.tween_callback(func():
		onChange.call(newValue)
		if onFinish.is_valid():
			onFinish.call())
