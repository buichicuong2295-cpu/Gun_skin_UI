## AllEventItem — ported from src/game/lobby/ui/EventItem.js (AllEventItem)
## The lobby "events" icon: countdown of the nearest event, and the AllEventMenu drop-down it toggles.
class_name AllEventItem
extends EventItem

var _menu: AllEventMenu = null


func _init() -> void:
	super()
	_id = EID.EVENT_ALL


func getBtnFileName() -> String:
	return "icon_event.png"


func onBtnClicked(_sender = null) -> void:
	if _menu:
		_menu.toggleShowHide()


func adjust() -> void:
	_setBtnScale(0.85)
	var p := _cocosPos(_btn)
	_place(_btn, p.x - 5, p.y - 10)
	_setTimeTextPos(size.x * 0.5, -7.5)
	var x := size.x * 0.5 + _btn.size.x * _btn.scale.x * 0.35
	var y := size.y * 0.45 + _btn.size.y * _btn.scale.y * 0.3
	_reddot.scale = Vector2(0.85, 0.85)
	_place(_reddot, x, y)
	_addSubMenu()


func _addSubMenu() -> void:
	_menu = AllEventMenu.new()
	_menu.name = "_menu"
	add_child(_menu)
	move_child(_menu, 0)  # z -1: under the button
	_menu.position = Vector2(48, size.y - 48)


func getTotalHeight() -> float:
	return _menu.getTotalHeight()


func getDefaultSize() -> Vector2:
	return Vector2(99, 105)


func loadEvents(events: Array, showAnim: bool) -> void:
	if _menu:
		_menu.loadEvents(events, showAnim)


func refreshEvents(events: Array) -> void:
	if _menu:
		_menu.refreshEvents(events)


func getItem(itemID: int) -> EventItem:
	return _menu.getItem(itemID) if _menu else null


func isShow() -> bool:
	return _menu.isShow() if _menu else false


func refreshEvent(id: int) -> void:
	if _menu:
		_menu.refreshEvent(id)


func setWhenTimeOut() -> void:
	var info = EventManager.getInstance().getLastEventInfo()
	if info:
		setTime(info["time"])
	else:
		super()
