## SlotThreeResultLayer — ported from src/game/mini-game/menu/slot-three/view/SlotThreeResultLayer.js
## (layout Res.ccs_slot3_SlotThreeResultLayer with timeline "reset" / "x2" / "x3" / "rotate")
## x2 / x3 win animation over a dark layer, then the reward: big board (icons 9..12 on x3) or coins + exp flying
## to the HUD. Node = Cocos widget (zero size, origin = centre of the HUD).
class_name SlotThreeResultLayer
extends BaseNode

const RT := SlotThreeData.RESULT_TYPE

var _bgr: ColorRect = null
var _bgrOpacity := 180.0 / 255
var _iconId := 0
var _reward := 0.0
var _isJackpot := false
var _expGained := 0.0
var _callbackExp: Callable = Callable()
var _resultType: int = RT.X1
## _playRotate stacks rotateBy-forever actions like Cocos (each call adds speed): node -> deg / s
var _rotSpeed := {}


func _init() -> void:
	super()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	offTouchSound()
	var root := syncAllChild(Res.ccs_slot3_SlotThreeResultLayer)
	root.position.y += 80  # _ccs.node.y = -80
	_ownAnimations()
	_initBgr()


## the timelines are copied per layer: _loadIcon shifts their icon keys (the scene's Animation resources are shared)
func _ownAnimations() -> void:
	if _action == null:
		return
	for lib in _action.get_animation_library_list():
		var src := _action.get_animation_library(lib)
		var copy := AnimationLibrary.new()
		for a in src.get_animation_list():
			copy.add_animation(a, src.get_animation(a).duplicate(true))
		_action.remove_animation_library(lib)
		_action.add_animation_library(lib, copy)


## UIUtils.addBlackLayer(this, 180) centred on the widget
func _initBgr() -> void:
	_bgr = ColorRect.new()
	_bgr.name = "_bgr"
	_bgr.color = Color.BLACK
	_bgr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bgr.modulate.a = _bgrOpacity
	_bgr.show_behind_parent = true
	add_child(_bgr)
	move_child(_bgr, 0)


func _layoutBgr() -> void:
	var win := GameUtils.getWinSize(self)
	_bgr.size = win
	_bgr.position = -win * 0.5


## onEnter
func _ready() -> void:
	_layoutBgr()
	_playRotate()
	if _action:
		_action.stop()
	playAction("reset")


func _process(dt: float) -> void:
	for n in _rotSpeed:
		if is_instance_valid(n):
			n.rotation_degrees += _rotSpeed[n] * dt


func resetAnim() -> void:
	playAction("reset")
	_resultType = RT.X1


func playX2(iconId: int, prize: float, isJackpot: bool, expGained: float, callbackGainExp: Callable) -> void:
	_play("x2", RT.X2, iconId, prize, isJackpot, expGained, callbackGainExp)


func playX3(iconId: int, prize: float, isJackpot: bool, expGained: float, callbackGainExp: Callable) -> void:
	_play("x3", RT.X3, iconId, prize, isJackpot, expGained, callbackGainExp)


func _play(anim: String, type: int, iconId: int, prize: float, isJackpot: bool, expGained: float, cb: Callable) -> void:
	resetAnim()
	visible = true
	_layoutBgr()
	_bgr.create_tween().tween_property(_bgr, "modulate:a", 0.6, 0.2)
	Sound.playSoundEffect(SoundEffects.wheel_get_item)
	_iconId = iconId
	_reward = prize
	_isJackpot = isJackpot
	_expGained = expGained
	_callbackExp = cb
	_resultType = type
	_loadIcon(iconId)
	playAction(anim)
	_onLastFrame(func():
		onFinishAction()
		Sound.playSoundEffect(SoundEffects.oracle_sphere_match))


## ActionTimeline.setLastFrameCallFunc(cb): once, when the current animation ends
func _onLastFrame(cb: Callable) -> void:
	if _action == null:
		cb.call()
		return
	for c in _action.animation_finished.get_connections():
		_action.animation_finished.disconnect(c["callable"])
	_action.animation_finished.connect(func(_n): cb.call(), CONNECT_ONE_SHOT)


## _playRotate: glows / backgrounds spin (the JS spins _imgBackgroundX2 twice and never _imgBackgroundX3)
func _playRotate() -> void:
	for pair in [["_imgGlowX2", -120.0], ["_imgBackgroundX2", 120.0], ["_imgGlowX3", -120.0], ["_imgBackgroundX2", 120.0]]:
		var n: Control = ui(pair[0])
		if n:
			n.pivot_offset = n.size * 0.5
			_rotSpeed[n] = _rotSpeed.get(n, 0.0) + pair[1]


func _loadIcon(iconId: int) -> void:
	var f := SlotThreeData.getImageFlat(iconId)
	for n in ["_imgIcon00", "_imgIcon01", "_imgIcon02", "_imgIconX2", "_imgIconX3"]:
		var img: Control = ui(n)
		var oldPivot := img.pivot_offset
		Utility.reloadImageTexture(img, f)
		_shiftPositionKeys(img, oldPivot - img.pivot_offset)


## Cocos timeline keys are anchor points, the converted keys the top-left of the JSON size: once the texture changes
## the icon size, move its position keys so its anchor point stays on the Cocos key
func _shiftPositionKeys(n: Control, d: Vector2) -> void:
	if _action == null or d == Vector2.ZERO:
		return
	var path := NodePath(str(_action.get_node(_action.root_node).get_path_to(n)) + ":position")
	for a in _action.get_animation_list():
		var anim := _action.get_animation(a)
		var t := anim.find_track(path, Animation.TYPE_VALUE)
		if t < 0:
			continue
		for k in anim.track_get_key_count(t):
			anim.track_set_key_value(t, k, (anim.track_get_key_value(t, k) as Vector2) + d)


func onFinishAction() -> void:
	_playRotate()
	playAction("rotate", true)
	if _action:
		for c in _action.animation_finished.get_connections():
			_action.animation_finished.disconnect(c["callable"])
	var t := create_tween()
	t.tween_interval(1)
	t.tween_callback(func():
		var mgr := SlotThreeManager.getInstance()
		if mgr.hasBoard(_iconId) and _resultType == RT.X3:
			mgr.showRewardBoard(_iconId, _reward, _callbackExp)
			if mgr.getScene():
				mgr.getScene().onFinishCollectGold(_reward)
		else:
			spawnExp(_iconId, _expGained)
			spawnGold()
			Sound.playSoundEffect(SoundEffects.coin)
		visible = false
		_bgr.modulate.a = 0.0)


## coins from (60 %, 50 %) of the window to the HUD gold icon; "+gold" there, then the scene continues
func spawnGold(gold: float = 0.0) -> void:
	if gold == 0:
		gold = _reward
	var parent := ScreenMgr.getCurrScreen()
	if not is_instance_valid(parent):
		return
	var nIcon := GameUtils._getItemAmountForCollectingAmin(ItemConstants.ITEM_ID.GOLD, gold)
	var frames := GameUtils.getAnimFrames(ItemConstants.ITEM_ID.GOLD)
	var win := GameUtils.getWinSize(parent)
	var fromPos := Vector2(win.x * 0.6, win.y * 0.5)
	var desTo := SlotThreeManager.getInstance().getPosSpawnCoin()
	var onFinish := func():
		var text := GameUtils.animEarnItem(ItemConstants.ITEM_ID.GOLD, gold, parent, Vector2(desTo.x, desTo.y - 50), 0, 13, 0, false)
		if text:
			text.setColor(Color("#FCCE00"))
			text.enableOutline(Color.BLACK, 2)
		var scene := SlotThreeManager.getInstance().getScene()
		if scene:
			scene._onAnimShowRewardDone()
			scene.onFinishCollectGold(gold)
	ActionUtils.collectItems(parent, "", frames, nIcon, GameUtils.toNodeSpace(parent, fromPos),
		GameUtils.toNodeSpace(parent, desTo), Callable(), 1, null, Vector2(50, 50), onFinish, Callable(), 0, 1000)


## exp icons to the ranking icon; "+exp" there
func spawnExp(id: int, expGained: float, callback: Callable = Callable()) -> void:
	var parent := ScreenMgr.getCurrScreen()
	if not is_instance_valid(parent):
		return
	var nExp := GameUtils._getItemAmountForCollectingAmin(id, expGained)
	var frames := GameUtils.getAnimFrames(ItemConstants.ITEM_ID.EXP)
	var win := GameUtils.getWinSize(parent)
	var fromPos := Vector2(win.x * 0.5 if id <= 0 else win.x * 0.4, win.y * 0.5)
	var desTo := SlotThreeManager.getInstance().getPosSpawnExp()
	var onFinish := func():
		if callback.is_valid():
			callback.call()
		elif _callbackExp.is_valid():
			_callbackExp.call()
		var text := GameUtils.animEarnItem(ItemConstants.ITEM_ID.EXP, expGained, parent, Vector2(desTo.x + 20, desTo.y), 0, 13, 0, false)
		if text:
			text.setColor(Color8(168, 168, 246))
			text.enableOutline(Color.BLACK, 2)
		SlotThreeManager.getInstance().setBtnRankingVisible(false, 0.5)
	SlotThreeManager.getInstance().setBtnRankingVisible(true)
	ActionUtils.collectItems(parent, "", frames, nExp, GameUtils.toNodeSpace(parent, fromPos),
		GameUtils.toNodeSpace(parent, desTo), Callable(), 1, null, Vector2(50, 50), onFinish, Callable(), 0, 1000)
