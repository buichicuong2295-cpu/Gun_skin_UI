## EffectConfetti — ported from src/game/effect/EffectConfetti.js: a full-screen layer (cc.Layer) shooting 4 pairs of
## Confetti.plist bursts from the screen sides (2 left, 2 right mirrored), 0.07 / 0.15 / 0.07 s apart, after showAfter.
## Multi colours: Confetti2.plist, every system's start colour cycles through 8 colours. Takes no input (IGNORE).
## The JS web build skips confetti_2 (no plist map on web); the native app (the reference) runs both.
class_name EffectConfetti
extends Control

const LIST_POS_CONFETTI := [Vector2(-700, -60), Vector2(700, -60), Vector2(-700, -250), Vector2(700, -250)]
const MULTI_COLORS := [Color("#FF4E50"), Color("#FFA645"), Color("#FFD93D"), Color("#6DD47E"),
	Color("#4D9FFF"), Color("#A66CFF"), Color("#FF7AC8"), Color("#4AF2C3")]

var _showAfter := 0.0
var _totalParticles := 22500
var _isMultiColors := false
var _confettiPlist := ""
var _idxMultiColors := 0
var _idConfetti := 0
var _tween: Tween = null


## EffectConfetti.create(showAfter, totalParticles, isMultiColors)
static func create(showAfter: float = 0.0, totalParticles: int = 22500, isMultiColors: bool = false) -> EffectConfetti:
	var e := EffectConfetti.new()
	e._showAfter = showAfter
	e._totalParticles = totalParticles
	e._isMultiColors = isMultiColors
	e._confettiPlist = Res.confetti_plist if not isMultiColors else Res.confetti2_plist
	return e


func _init() -> void:
	_confettiPlist = Res.confetti_plist
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## run: delay(showAfter), f, delay(0.07), f, delay(0.15), f, delay(0.07), f
func run() -> void:
	if not is_inside_tree():  # set up before the popup is shown: start once it is in the tree
		if not tree_entered.is_connected(run):
			tree_entered.connect(run, CONNECT_ONE_SHOT)
		return
	_idConfetti = 0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(maxf(_showAfter, 0.0))
	_tween.tween_callback(_shoot)
	_tween.tween_interval(0.07)
	_tween.tween_callback(_shoot)
	_tween.tween_interval(0.15)
	_tween.tween_callback(_shoot)
	_tween.tween_interval(0.07)
	_tween.tween_callback(_shoot)


## the CallFunc: confetti_1 150 px further out and 100 px up, confetti_2 at the point; the right side is setScaleX(-1)
func _shoot() -> void:
	if _idConfetti >= LIST_POS_CONFETTI.size():
		return
	var off: Vector2 = LIST_POS_CONFETTI[_idConfetti]
	var p := Vector2(size.x * 0.5 + off.x, size.y * 0.5 + off.y)  # Cocos, y up
	var right := off.x > 0
	_addConfetti(p + Vector2(150 if right else -150, 100), right)
	_addConfetti(p, right)
	_idConfetti += 1


func _addConfetti(p: Vector2, flip: bool) -> void:
	var c := CCParticleSystem.create(_confettiPlist)
	c.setAutoRemoveOnFinish(true)  # BlendFunc.ALPHA_PREMULTIPLIED = the plist's normal mix
	c.setTotalParticles(_totalParticles)
	if _isMultiColors:
		c.startColor = _getNextColor()
	add_child(c)
	c.position = UIUtils.cocosToLocal(self, p)
	if flip:
		c.scale.x = -1


## CCParticleSystem colours are 0..255 per channel (cc.color)
func _getNextColor() -> Color:
	var col: Color = MULTI_COLORS[_idxMultiColors]
	_idxMultiColors = (_idxMultiColors + 1) % MULTI_COLORS.size()
	return Color(col.r * 255, col.g * 255, col.b * 255, 255)
