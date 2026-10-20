## BingoEffectUI — ported from src/game/mini-game/menu/bingo/view/BingoEffectUI.js
## (BingoEffectUI + BingoGuiEffectWin / BingoGuiEffectLose): the result badge over a seat that bobs twice and fades.
## Win = layout Res.BINGO_WIN_CSS (mermaid, turning wheel, title); Lose = a random sad emoticon.
## Node = Cocos widget (zero size). JS setScale(v) (scales the inner picture) / show / hide ->
## setEffectScale / showEffect / hideEffect.
class_name BingoEffectUI
extends BaseNode

const SCALE_VALUE := {WIN = {USER = 1.0, PLAYER = 0.3}, LOSE = {USER = 1.3, PLAYER = 0.6}}
const TIME_ROT_WHEEL := 4.0
const LIST_EMO_LOSE := [1, 3, 4, 6, 10, 12, 14, 15, 16]

var isWin := false
var _scale := 1.0
var _img: Node = null
var _tween: Tween = null
var _wheelTween: Tween = null


static func createWin() -> BingoEffectUI:
	var e := BingoEffectUI.new()
	e.isWin = true
	e.syncAllChild(Res.BINGO_WIN_CSS)
	e._img = e.ui("_imgMermaid")
	return e


static func createLose() -> BingoEffectUI:
	var e := BingoEffectUI.new()
	var sp := Sprite2D.new()
	sp.texture = ResMgr.getTexture("emo_%d.png" % LIST_EMO_LOSE.pick_random())
	e.add_child(sp)
	e._img = sp
	return e


func _reset() -> void:
	if _tween:
		_tween.kill()
	visible = false


func setEffectScale(v: float) -> void:
	_scale = v
	if _img:
		_img.scale = Vector2.ONE * v


## up 40/3 px (scaled) and back, twice, then fade out
func showEffect() -> void:
	visible = true
	modulate.a = 1.0
	var start := position
	var up := Vector2(0, -40 * _scale / 3.0)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	for i in 2:
		_tween.tween_property(self, "position", start + up, 0.5)
		_tween.tween_property(self, "position", start, 0.5)
	_tween.tween_property(self, "modulate:a", 0.0, 0.5)
	_tween.tween_callback(hideEffect)
	if isWin:
		var wheel: Control = ui("_imgWheel")
		wheel.pivot_offset = wheel.size * 0.5
		if _wheelTween:
			_wheelTween.kill()
		_wheelTween = wheel.create_tween()
		_wheelTween.tween_property(wheel, "rotation_degrees", 360.0, TIME_ROT_WHEEL).as_relative()


func hideEffect() -> void:
	visible = false
