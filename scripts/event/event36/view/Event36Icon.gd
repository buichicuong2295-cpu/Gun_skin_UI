## Event36Icon — ported from src/game/event/event36/view/Event36Icon.js
## Lobby event icon: opens the event (enter request); "ended" during the ranking phase.
class_name Event36Icon
extends EventItem


func _init() -> void:
	super()
	_id = EID.EVENT_36


func getBtnFileName() -> String:
	return "event36_icon.png"


func onBtnClicked(_sender = null) -> void:
	Event36Manager.getInstance().showPopup()


func setTime(remainTime: float) -> void:
	_ticking = false
	var data := Event36Manager.getInstance().getData()
	if remainTime <= 0 or (data and data.isRanking()):
		_remainTime = 0
		_timeText.visible = true
		_timeText.text = Localization.text("TXT_ENDED")
		TextUtils.fitTextWidth(_timeText, 110)
		return
	super(remainTime)


func updateRemainTime(dt: float) -> void:
	var data := Event36Manager.getInstance().getData()
	if _remainTime - dt <= 0 or (data and data.isRanking()):
		setTime(-1)
		return
	super(dt)


func _onEarnToken() -> void:
	_refreshReddot()


func _refreshReddot() -> void:
	var data := Event36Manager.getInstance().getData()
	setRedDotVisible(data != null and data.isAvailable() and data.hasReddot())


## onEnter
func _enter_tree() -> void:
	Event36Manager.getInstance().setIcon(self)


func _ready() -> void:
	super()
	EventBus.addListenerToNode(self, Event36Constants.Event.UpdateInfo, func(_d = null): _refreshReddot())
	EventBus.addListenerToNode(self, Event36Constants.Event.UpdateToken, func(_d = null): _refreshReddot())
	_refreshReddot()


## onExit
func _exit_tree() -> void:
	if Event36Manager.getInstance().getIcon() == self:
		Event36Manager.getInstance().setIcon(null)
