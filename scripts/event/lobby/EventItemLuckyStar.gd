## EventItemLuckyStar — ported from src/game/lobby/ui/EventItem.js (EventItemLuckyStar): the lucky star icon (gray
## while the next quest is still locked). On time out it asks for the next quest (active) or the info again.
class_name EventItemLuckyStar
extends EventItem

var active := false


func _init() -> void:
	super()
	_id = EID.LUCKY_STAR


func getBtnFileName() -> String:
	return "NgoisaohyVong_Icon.png"


func onBtnClicked(_sender = null) -> void:
	LuckyStarManager.getInstance().showLuckyStarPopup()


func getDefaultSize() -> Vector2:
	return Vector2(99, 70)


func adjust() -> void:
	_setTimeTextPos(size.x * 0.5, -12)


func setActive(v: bool) -> void:
	active = v
	_btn.modulate = Color8(255, 255, 255) if v else Color8(147, 144, 144)


func setWhenTimeOut() -> void:
	super()
	if active:
		LuckyStarNetworkHandler.getInstance().sendLuckyStarNextRequest()
	else:
		LuckyStarNetworkHandler.getInstance().sendLuckyStarInfoRequest()


## onEnterTransitionDidFinish -> showIcon (meow.cc.actionMaker.showPopup)
func _ready() -> void:
	super()
	visible = true
	ActionGame.showPopup(self, Callable())
