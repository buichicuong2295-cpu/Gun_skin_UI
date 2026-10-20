## GuiGachanimalMachine — ported from GuiGachanimalMachine in src/game/mini-game/menu/baucua/ui/GuiBCDealer.js
## (layout Res.ccs_minigames_gachanimal_Dealer, timeline idle / play / play_left / play_right / reset)
## The claw machine of Bầu Cua: "idle" before a round, picks a ball on open, lock / arm spines.
## The rest of GuiBCDealer.js (the old dealer) is unused; its constants live here.
## Node = Cocos widget (zero size, origin = Cocos position).
class_name GuiGachanimalMachine
extends BaseNode

## GuiBCDealer.N_SHAKE_TIME / SHAKE_TIME / SHAKE_FRAMES / TEXT_FLY_X / TEXT_FLY_Y
const N_SHAKE_TIME := 1
const SHAKE_TIME := 0.5
const SHAKE_FRAMES := 3
const TEXT_FLY_X := 15
const TEXT_FLY_Y := 40

var _spineLock: SpineSprite = null
var _spineString: SpineSprite = null


func _init() -> void:
	super()
	offTouchSound()
	syncAllChild(Res.ccs_minigames_gachanimal_Dealer)
	_initSpine()


func _initSpine() -> void:
	var cabinet: Control = ui("_imgCabinet")
	_spineLock = SpineUtils.createFromAtlas(Res.spine_minigames_gachanimal_machine)
	if _spineLock:
		_spineLock.position = Vector2(291.04, cabinet.size.y - 155)
		_spineLock.get_animation_state().set_time_scale(1.5)
		_spineLock.get_animation_state().set_animation("lock", false, 0)
		cabinet.add_child(_spineLock)
	var base: Control = ui("_imgBase")
	_spineString = SpineUtils.createFromAtlas(Res.spine_minigames_gachanimal_machine)
	if _spineString:
		_spineString.position = Vector2(base.size.x * 0.5, base.size.y - 30)
		_spineString.get_animation_state().set_animation("arm_idle", true, 0)
		_spineString.show_behind_parent = true  # zOrder -1
		base.add_child(_spineString)


## ActionTimeline.setLastFrameCallFunc(cb) / clearLastFrameCallFunc()
func _onLastFrame(cb: Callable) -> void:
	if _action == null:
		return
	for c in _action.animation_finished.get_connections():
		_action.animation_finished.disconnect(c["callable"])
	if cb.is_valid():
		_action.animation_finished.connect(func(_n): cb.call(), CONNECT_ONE_SHOT)


func idle() -> void:
	if _action:
		_action.stop()
	playAction("idle")
	_onLastFrame(func(): BCModule.getInstance().onActionDealerShakeDone())


func doActionOpenBox() -> void:
	var anims := ["play", "play_left", "play_right"]
	var anim: String = anims[randi_range(0, anims.size() - 1)]
	_randomBall()
	if _action:
		_action.stop()
	playAction(anim)
	_onLastFrame(func():
		BCModule.getInstance().onActionOpenBoxDone()
		if _spineString:
			_spineString.rotation = 0
			_spineString.get_animation_state().set_time_scale(1.0)
			_spineString.get_animation_state().set_animation("arm_idle", true, 0))
	doAnimString()
	if _spineLock:
		_spineLock.get_animation_state().set_animation("lock", false, 0)
	Sound.playSoundEffect(SoundEffects.gachanimal_pick)


func doAnimString() -> void:
	if not _spineString:
		return
	_spineString.get_animation_state().clear_track(0)
	_spineString.get_animation_state().set_time_scale(1.5)
	_spineString.rotation_degrees = randf_range(-30, 30)  # Cocos clockwise = Godot clockwise
	_spineString.get_animation_state().set_animation("arm_active", false, 0)


func doActionCloseBox() -> void:
	_onLastFrame(Callable())
	playAction("reset")


func _randomBall() -> void:
	var balls := ["GachaBall_1.png", "GachaBall_2.png", "GachaBall_3.png"]
	Utility.reloadImageTexture(ui("_imgBall"), balls[randi_range(0, balls.size() - 1)])
