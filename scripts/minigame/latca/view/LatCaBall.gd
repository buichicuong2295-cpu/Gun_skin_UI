## LatCaBall — ported from src/game/mini-game/menu/LatCa/ui/LatCaBall.js and its generated base _ccs.LatCaBall
## (src/game/_ccs/minigames/latca/latca-billiard.js, built in code like the JS: the ccs timelines are cc actions).
## A billiard ball (spine "billiards_ball", 18 colour skins) with a hidden fish number: "show_number" turns it,
## the fish image pops out, "boss_open_*" lights it (track 1). My own ball can be peeked by dragging up / down
## (the animation follows the finger) and turns by itself after 2 s.
## Node2D: origin = ball centre (Cocos LatCaBall origin).
class_name LatCaBall
extends Node2D

const ANIM := {showNumber = "show_number", ballOnly = "billiard", showBoss = "boss_open_normal",
	showBossWin = "boss_open_win", idleLight = "boss_idle_normal", idleLightWin = "boss_idle_win"}
const ROOT_SIZE := Vector2(126, 126)

var _nodeInner: Node2D
var _spineBall: SpineSprite
var _imgOverlay: Sprite2D
var _nodeFish: Node2D
var _imgFish: Sprite2D
var _showNumberDoneCallback: Callable = Callable()
var _colorIndex := -1
var _ballIsRotated := false
var _peekEnabled := false
var _peeking := false
var _posTouchBegin := Vector2.ZERO
var _number := 0
var _isWinner := false
var _jumpTween: Tween = null
var _fishTween: Tween = null
var _rotateTimer: SceneTreeTimer = null
var _fallbackTimer: SceneTreeTimer = null


static func create() -> LatCaBall:
	return LatCaBall.new()


func _init() -> void:
	name = "LatCaBall"
	_nodeInner = Node2D.new()  # (63, 63) in a 126 x 126 root anchored at 0.5 = the origin
	add_child(_nodeInner)
	var nodeBall := Node2D.new()
	_nodeInner.add_child(nodeBall)
	_spineBall = SpineUtils.createFromAtlas(Res.spine_minigames_billiards_ball)
	if _spineBall == null:
		_spineBall = SpineSprite.new()
	nodeBall.add_child(_spineBall)
	_spineBall.animation_completed.connect(_onSpineCompleted)
	_imgOverlay = Sprite2D.new()
	_imgOverlay.texture = ResMgr.getTexture("latca/balls/10_front.png")
	if _imgOverlay.texture:
		_imgOverlay.scale = ROOT_SIZE / _imgOverlay.texture.get_size()
	_imgOverlay.modulate = Color(0, 0, 0, 153.0 / 255)
	_imgOverlay.visible = false
	nodeBall.add_child(_imgOverlay)
	_nodeFish = Node2D.new()
	_nodeFish.position = Vector2(0, -30)
	_nodeInner.add_child(_nodeFish)
	_imgFish = Sprite2D.new()
	_imgFish.centered = false
	_nodeFish.add_child(_imgFish)
	reset()


# ──────────────────────── ccs timelines ────────────────────────

func resetCCSAnimShowFish() -> void:
	if _fishTween:
		_fishTween.kill()
	_nodeFish.modulate.a = 0
	_nodeFish.position = Vector2(0, -30)


## ShowFish: fish fades in and moves up to (0, 50) (easeBackOut), 15 frames
func playCCSAnimShowFish(delay: float = 0.0, callback: Callable = Callable()) -> void:
	resetCCSAnimShowFish()
	_fishTween = _nodeFish.create_tween()
	_fishTween.tween_interval(delay)
	_fishTween.tween_property(_nodeFish, "modulate:a", 1.0, 0.5)
	_fishTween.parallel().tween_property(_nodeFish, "position", Vector2(0, -50), 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if callback.is_valid():
		_fishTween.tween_callback(callback)
	# LatCaBall.playCCSAnimShowFish: the light turns on with the fish
	get_tree().create_timer(delay).timeout.connect(func():
		if is_instance_valid(self):
			_spineBall.get_animation_state().set_animation(ANIM.showBoss, false, 1))


func resetCCSAnimMoveDown() -> void:
	_nodeFish.modulate.a = 1.0


func resetCCSAnimJump() -> void:
	if _jumpTween:
		_jumpTween.kill()
	_nodeInner.position = Vector2.ZERO
	_nodeInner.scale = Vector2.ONE


## Jump: up 47 px (easeQuadOut 7 f) and bounce back (18 f), scale 1.25 then back
func playCCSAnimJump() -> void:
	resetCCSAnimJump()
	_jumpTween = _nodeInner.create_tween()
	_jumpTween.tween_property(_nodeInner, "position", Vector2(0, -47), 7.0 / 30) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_jumpTween.tween_property(_nodeInner, "position", Vector2.ZERO, 18.0 / 30) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var s := _nodeInner.create_tween()
	s.tween_property(_nodeInner, "scale", Vector2.ONE * 1.25, 3.0 / 30)
	s.tween_interval(17.0 / 30)
	s.tween_property(_nodeInner, "scale", Vector2.ONE, 5.0 / 30)


# ──────────────────────── LatCaBall.js ────────────────────────

func _state() -> SpineAnimationState:
	return _spineBall.get_animation_state()


func _onSpineCompleted(_sp, _st, entry) -> void:
	var anim := ""
	if entry and entry.get_animation():
		anim = entry.get_animation().get_name()
	match anim:
		ANIM.showNumber:
			_onBallRotated()
			playCCSAnimShowFish(0, onShowNumberDone)
		ANIM.showBoss:
			_state().set_animation(ANIM.idleLight, true, 1).set_mix_duration(0.2)
		ANIM.showBossWin:
			_state().set_animation(ANIM.idleLightWin, true, 1).set_mix_duration(0.2)


func reset() -> void:
	_state().clear_tracks()
	_state().set_time_scale(1)
	_state().set_animation(ANIM.ballOnly, false, 0)
	_nodeFish.visible = false
	resetCCSAnimJump()
	resetCCSAnimShowFish()
	resetCCSAnimMoveDown()
	_colorIndex = -1
	_ballIsRotated = false
	_peekEnabled = false
	_peeking = false


func setImgOverlayVisible(v: bool) -> void:
	_imgOverlay.visible = v


func setColorIndex(index: int) -> void:
	if _colorIndex == index:
		return
	_colorIndex = index
	_spineBall.get_skeleton().set_skin_by_name(str(index).pad_zeros(2))
	_spineBall.get_skeleton().set_slots_to_setup_pose()


## setNumber(value): fish latca/fish/<value + 1>.png fitted in 120 x 140 (anchor 0.5, 0 at (0, 15))
func setNumber(value: int) -> void:
	_number = value
	var tex := ResMgr.getTexture("latca/fish/%d.png" % (value + 1))
	_imgFish.texture = tex
	var sz := tex.get_size() if tex else Vector2.ONE
	var k := minf(minf(120 / sz.x, 140 / sz.y), 1.0)  # UIUtils.fitMin(img, 120, 140, false): only shrink
	_imgFish.scale = Vector2.ONE * k
	_imgFish.offset = Vector2(-sz.x * 0.5, -sz.y)
	_imgFish.position = Vector2(0, -15)
	_updateSpineNumber()


func enablePeekNumber() -> void:
	_peekEnabled = true


func disablePeekNumber() -> void:
	_peekEnabled = false


## the touch listener on _root (126 x 126 around the ball): press = start turning (paused), drag = scrub, release = turn
func _input(event: InputEvent) -> void:
	if not _peekEnabled or not is_visible_in_tree():
		_peeking = false
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var local: Vector2 = get_global_transform().affine_inverse() * event.position
			if Rect2(-ROOT_SIZE * 0.5 * _nodeInner.scale, ROOT_SIZE * _nodeInner.scale).has_point(local):
				LatCaModule.getInstance().eventCallback(LatCaModule.EVENT_ID.TAP_OPEN_MY_CARD)
				_posTouchBegin = event.position
				_peeking = true
				playSpineAnimShowNumber(0)
		elif _peeking:
			_peeking = false
			disablePeekNumber()
			animRotateBall()
	elif event is InputEventMouseMotion and _peeking:
		var dy: float = -(event.position.y - _posTouchBegin.y)  # Cocos y up
		var dt := -dy / 1000.0
		var e := _state().get_current(0)
		if e:
			var nextTime := e.get_animation_last() + dt
			if nextTime > e.get_animation_start() and nextTime < e.get_animation_end():
				_fastForwardThenPause(dt)


## ck.Spine.fastForwardThenPause(seconds)
func _fastForwardThenPause(seconds: float) -> void:
	_state().set_time_scale(1)
	_spineBall.update_skeleton(seconds)
	_state().set_time_scale(0)


func playSpineAnimShowNumber(timeScale: float) -> void:
	_state().set_animation(ANIM.showNumber, false, 0)
	_state().set_time_scale(timeScale)


## my ball: peek enabled, turns by itself after 2 s
func startShowNumber(callback: Callable) -> void:
	_showNumberDoneCallback = callback
	_nodeFish.visible = true
	resetCCSAnimShowFish()
	enablePeekNumber()
	var t := get_tree().create_timer(2)
	_rotateTimer = t
	t.timeout.connect(func():
		if _rotateTimer == t and is_instance_valid(self):
			animRotateBall())


## other players: just turn, callback (fallback after 3 s)
func justShowNumber(callback: Callable) -> void:
	_nodeFish.visible = true
	resetCCSAnimShowFish()
	playSpineAnimShowNumber(1)
	_showNumberDoneCallback = callback
	var t := get_tree().create_timer(3)
	_fallbackTimer = t
	t.timeout.connect(func():
		if _fallbackTimer == t and is_instance_valid(self):
			onShowNumberDone())


func onShowNumberDone() -> void:
	if _showNumberDoneCallback.is_valid():
		var cb := _showNumberDoneCallback
		_showNumberDoneCallback = Callable()
		cb.call()


func animRotateBall() -> void:
	_rotateTimer = null
	if _ballIsRotated:
		return
	LatCaModule.getInstance().eventCallback(LatCaModule.EVENT_ID.TAP_OPEN_MY_CARD)
	_state().set_time_scale(2)
	var e := _state().get_current(0)
	var n := e.get_animation().get_name() if e and e.get_animation() else ""
	if n != ANIM.showNumber:
		playSpineAnimShowNumber(2)


func _onBallRotated() -> void:
	_ballIsRotated = true
	disablePeekNumber()


func _updateSpineNumber() -> void:
	_spineBall.get_skeleton().set_attachment("number2", str(_number + 1).pad_zeros(2))


func getValue() -> int:
	return _number


func playAnimWin(callback: Callable) -> void:
	_state().set_animation(ANIM.showBossWin, false, 1)
	playCCSAnimJump()
	var t := create_tween()
	t.tween_interval(0.7)
	t.tween_callback(callback)


func setIsWinner(v: bool) -> void:
	_isWinner = v
