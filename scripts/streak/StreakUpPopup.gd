## StreakUpPopup — ported from src/game/streak/ui/StreakUpPopup.js (layout Ccs.StreakUpPopup)
## Back in the lobby with today's streak quest done in the room but not claimed: the mascot (spine npc_noc_streak)
## and the streak number rolling up (StreakUp timeline); it cannot close before the roll ends, then "tap to close"
## blinks and it hides itself after 3 s, flying into the lobby's streak icon (StreakManager.getIcon()).
## StreakUpPopup.check(lobby) = MenuLayer._checkStreakUpPopup.
class_name StreakUpPopup
extends PopupBehavior

const ANIM_ACTIVE := "streak_active"
const ANIM_IDLE := "streak_idle"

var _spine: EventSpine = null
var _canClose := true
var _hideTargetNode: CanvasItem = null
var _streakCloseCallback := Callable()


static func create() -> StreakUpPopup:
	return StreakUpPopup.new()


## MenuLayer._checkStreakUpPopup: today's quest done (pending streak up) and its animation not shown yet
static func check(parent: Node) -> StreakUpPopup:
	var m := StreakManager.getInstance()
	if not m.hasPendingStreakUp():
		return null
	var data := m.getData()
	if data.getLastShownStreak() >= data.getCurrentStreak():
		return null
	if parent == null or parent.get_node_or_null("StreakUpPopup"):
		return null
	var layer := StreakUpPopup.create()
	layer.setStreakData(data.getCurrentStreak())
	var icon = m.getIcon()
	if icon != null and is_instance_valid(icon) and icon is CanvasItem:
		layer.setHideTargetNode(icon)
	PopupManager.showLayer(layer, "StreakUpPopup", parent)
	return layer


func _init() -> void:
	super()
	syncAllChild(Ccs.StreakUpPopup)
	_initPopup()
	_initSpine()
	ui("_txtTapToClose").modulate.a = 0.0


func _initSpine() -> void:
	var atlas := SpineUtils.resolveAtlas(StreakPopup.SPINE_ATLAS)
	if atlas == "":
		return
	_spine = EventSpine.attach(ui("_spineCharacter"), atlas, ANIM_IDLE, true)
	_spine.setCompleteListener(func(anim: String):
		if anim == ANIM_ACTIVE:
			_spine.setAnimation(0, ANIM_IDLE, true))


func _setText(nodeName: String, t: String) -> void:
	var c = ui(nodeName)
	if c is Label:
		(c as Label).text = t
	elif c != null and c.has_method(&"setString"):
		c.setString(t)


## the previous value first; the roll to currentStreak plays once shown
func setStreakData(currentStreak: int) -> void:
	_setStreakNumber(maxi(currentStreak - 1, 0))


func _onShowDone() -> void:
	super()
	var data := StreakManager.getInstance().getData()
	_canClose = false
	_animStreakUp(data.getCurrentStreak(), func():
		# this popup played the streak up: StreakPopup does not play it again
		data.updateLastShownStreakCache()
		_canClose = true
		ActionUtils.fadeIdle(ui("_txtTapToClose"))
		get_tree().create_timer(3.0).timeout.connect(func():
			if is_instance_valid(self):
				hide_popup()))


## no closing while the streak rolls up
func hide_popup() -> void:
	if not _canClose:
		return
	super()


func isStreakUpDone() -> bool:
	return _canClose


func _animStreakUp(newStreak: int, onDone: Callable) -> void:
	if _spine:
		_spine.setAnimation(0, ANIM_ACTIVE, false)
	_setStreakNumber(newStreak, true, onDone)


func _setStreakNumber(value: int, hasAnim: bool = false, onDone := Callable()) -> void:
	if not hasAnim:
		_setText("_txtStreakNumber", str(value))
		if onDone.is_valid():
			onDone.call()
		return
	_setText("_txtStreakNumberNext", str(value))
	_setText("_txtStreakNumberNext1", str(value))
	var done := func():
		_setText("_txtStreakNumber", str(value))
		resetCCSAnimStreakUp()
		if onDone.is_valid():
			onDone.call()
	resetCCSAnimStreakUp()
	# playCCSAnimStreakUp(1.3, callback): after 1.3 s
	get_tree().create_timer(1.3).timeout.connect(func():
		if not is_instance_valid(self):
			return
		if _action and _action.has_animation("StreakUp"):
			_action.play("StreakUp")
			_action.animation_finished.connect(func(_a): done.call(), CONNECT_ONE_SHOT)
		else:
			done.call())


## the timeline's first frame (numbers: current shown, next hidden)
func resetCCSAnimStreakUp() -> void:
	if _action and _action.has_animation("StreakUp"):
		_action.play("StreakUp")
		_action.seek(0, true)
		_action.stop(false)


func setStreakCloseCallback(callback: Callable) -> void:
	_streakCloseCallback = callback


## the node the popup flies into when it hides
func setHideTargetNode(node: CanvasItem) -> void:
	_hideTargetNode = node


func _onClaimPressed() -> void:
	StreakManager.getInstance().showView()
	hide_popup()


func _onHide() -> void:
	super()
	if _streakCloseCallback.is_valid():
		_streakCloseCallback.call()


## flies + shrinks into the streak icon instead of the default zoom out
func playHideAnimation(callback: Callable) -> void:
	var rootNode: Control = ui("_layoutPopup")
	if _bgr:
		_bgr.create_tween().tween_property(_bgr, "modulate:a", 0.0, 0.25)
	var target := _hideTargetNode
	if target == null or not is_instance_valid(target) or not target.is_visible_in_tree():
		super(callback)
		return
	# the target's centre in rootNode's parent space; the root scales about its centre
	var targetCanvas: Vector2 = target.get_global_transform_with_canvas() * \
		((target as Control).size * 0.5 if target is Control else Vector2.ZERO)
	var parent := rootNode.get_parent() as Control
	var local: Vector2 = parent.get_global_transform_with_canvas().affine_inverse() * targetCanvas
	rootNode.pivot_offset = rootNode.size * 0.5
	var duration := 0.35
	var t := rootNode.create_tween().set_parallel()
	t.tween_property(rootNode, "position", local - rootNode.size * 0.5, duration)
	t.tween_property(rootNode, "scale", Vector2.ONE * 0.05, duration)
	t.tween_property(rootNode, "modulate:a", 0.0, duration).set_delay(duration - 0.15)
	t.chain().tween_callback(func():
		if is_instance_valid(target):
			_scaleUpDown(target)
		callback.call())


## AnimationUtils.scaleUpDown(target, .., 1.1)
static func _scaleUpDown(node: CanvasItem) -> void:
	if node is Control:
		(node as Control).pivot_offset = (node as Control).size * 0.5
	var s: Vector2 = node.scale
	var t := node.create_tween()
	t.tween_property(node, "scale", s * 1.1, 0.1)
	t.tween_property(node, "scale", s, 0.1)
