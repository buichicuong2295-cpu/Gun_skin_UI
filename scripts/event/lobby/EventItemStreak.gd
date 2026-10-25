## EventItemStreak — ported from src/game/lobby/ui/EventItem.js (EventItemStreak): the streak icon in the lobby
## feature menu. The button stays (invisible) for the touch; a spine plays on top (the freeze one while the streak
## is frozen). Registers itself with StreakManager (setIcon) while in the tree.
class_name EventItemStreak
extends EventItem

var _spine: EventSpine = null
var _currentSpineAtlas := ""
## false for the copy inside the unlocked feature icon (IconFeature): in the JS it takes StreakManager's icon over
## and clears it on exit, losing the lobby's (StreakUpPopup flies to it, the red dot / freeze spine refresh it)
var registerIcon := true


func _init() -> void:
	super()
	name = "EventItemStreak"
	visible = true
	_id = EID.STREAK


func adjust() -> void:
	_setBtnScale(0.825)
	_place(_reddot, 80, 72)
	refreshSpine()  # the red dot goes over the spine there (setLocalZOrder(1))
	_btn.modulate.a = 0  # setOpacity(0)


func refreshSpine() -> void:
	var atlas := _getStreakAtlas()
	if atlas == _currentSpineAtlas:
		return
	_currentSpineAtlas = atlas
	if is_instance_valid(_spine):
		_spine.queue_free()
	_spine = EventSpine.create(atlas, "animation", true)
	_spine.name = "_spine"
	add_child(_spine)
	_spine.position = Vector2(size.x * 0.5, size.y * (1 - 0.3))  # setPositionByPercent(0.5, 0.3)
	if is_instance_valid(_reddot):
		move_child(_reddot, -1)  # the red dot (local z 1) stays over the spine (z 0)


func _getStreakAtlas() -> String:
	return Res.spine_streak_icon_lobby_streak_freeze if StreakManager.getInstance().isStreakFreeze() \
		else Res.spine_streak_feature_icon


func getBtnFileName() -> String:
	return "icon_streak.png"


func onBtnClicked(_sender = null) -> void:
	StreakManager.getInstance().showView()
	if SystemModule.getInstance().has_method("sendClientLogRequest"):
		SystemModule.getInstance().call("sendClientLogRequest", "StreakIconClick")


func _onUpdateReddot() -> void:
	if is_instance_valid(self):
		setRedDotVisible(StreakManager.getInstance().hasRedDot())


func _ready() -> void:
	super()
	EventBus.addListenerToNode(self, StreakManager.EVENT_REFRESH_RED_DOT, func(_d = null): _onUpdateReddot())


func _enter_tree() -> void:
	if registerIcon:
		StreakManager.getInstance().setIcon(self)


func _exit_tree() -> void:
	if StreakManager.getInstance().getIcon() == self:
		StreakManager.getInstance().setIcon(null)
