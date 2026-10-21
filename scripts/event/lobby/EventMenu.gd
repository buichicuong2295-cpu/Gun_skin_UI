## EventMenu — ported from src/game/lobby/ui/EventMenu.js (EventMenu)
## A column of EventItems going down from this node (zero size, origin = the Cocos position of the menu).
class_name EventMenu
extends Control

enum Type { Event = 1, Feature = 2 }

const EID := EventConstant.EVENT_ID

var _items: Array = []
var _type: int = Type.Event


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _exit_tree() -> void:
	EventManager.getInstance().setMenuType(null, _type)


## Cocos y of an item's centre (menu space, y up)
static func _itemY(item: EventItem) -> float:
	return -(item.position.y + item.pivot_offset.y)


static func _setItemPos(item: EventItem, x: float, y: float) -> void:
	item.position = Vector2(x, -y) - item.pivot_offset


func addItem(item: EventItem) -> void:
	if not item or getItem(item.getId()):
		return
	if item.get_parent():
		item.get_parent().remove_child(item)
	layoutItem(item)
	item.name = "item"
	add_child(item)
	_items.append(item)


func layoutItems() -> void:
	for i in range(1, _items.size()):
		var item: EventItem = _items[i]
		var prevItem: EventItem = _items[i - 1]
		if is_instance_valid(item) and is_instance_valid(prevItem):
			_setItemPos(item, 0, _itemY(prevItem) - prevItem.size.y * 0.5 - item.size.y * 0.5)


func layoutItem(item: EventItem) -> void:
	var lastItem: EventItem = _items.back() if not _items.is_empty() else null
	if lastItem:
		_setItemPos(item, 0, _itemY(lastItem) - lastItem.size.y * 0.5 - item.size.y * 0.5)
	else:
		_setItemPos(item, 0, -item.size.y * 0.5 * item.getIconScaleY())


func getHeight() -> float:
	var lastItem: EventItem = _items.back() if not _items.is_empty() else null
	return absf(_itemY(lastItem)) if lastItem else 0.0


func getTotalHeight() -> float:
	var item0: EventItem = _items[0]
	var itemLast: EventItem = _items.back()
	return _itemY(item0) - _itemY(itemLast) + item0.size.y


func haveItem() -> bool:
	return _items.size() > 0


func removeItem(id: int) -> void:
	for item in _items.duplicate():
		if is_instance_valid(item) and item.getId() == id:
			item.queue_free()
			_items.erase(item)


func removeAllItems() -> void:
	_items = []
	for c in get_children():
		remove_child(c)
		c.queue_free()


## events: EventInfoObject[]
func loadEvents(events: Array, showAnim: bool) -> void:
	removeAllItems()
	visible = events.size() > 0
	for event in events:
		var item := EventItem.create(event["id"])
		if item.has_method("setEXP"):
			item.call("setEXP", event.get("time", 0) + TimeUtil.now())
		item.setTime(event.get("time", 0))
		item.setRedDotVisible(event["reddot"])
		if event["id"] == EID.LUCKY_STAR and item.has_method("setActive"):
			item.setActive(event.get("active", false))
		if event["id"] == EID.EVENT_ALL and item.has_method("refreshEvents"):
			item.refreshEvents(EventManager.getInstance().getEvents())
		item.visible = not showAnim
		addItem(item)
	if showAnim:
		showMenu()


func refreshEvent(id: int) -> void:
	var item := getItem(id)
	var itemAllEvent := getItem(EID.EVENT_ALL)
	if item:
		var reddot := false
		var data := EventManager.getInstance().getEventDataById(id)
		if data:
			reddot = data.isAvailable() and data.hasReddot()
		elif id == EID.STREAK:
			reddot = StreakManager.getInstance().hasRedDot()
		elif id == EID.EVENT_01:
			var acc := AccumulatePayModule.getInstance()
			reddot = acc.haveAccumulate() and acc.haveReddot()
		elif id == EID.EVENT_ALL:
			var info = EventManager.getInstance().getLastEventInfo()
			reddot = info["reddot"] if info else false
			item.refreshEvent(id)
		# TODO: CARD_COLLECTION
		item.setRedDotVisible(reddot)
	else:
		var lastEventInfo = EventManager.getInstance().getLastEventInfo()
		if itemAllEvent:
			itemAllEvent.refreshEvent(id)
			itemAllEvent.setRedDotVisible(lastEventInfo != null and lastEventInfo["reddot"])


func getItem(itemID: int) -> EventItem:
	for item in _items:
		if is_instance_valid(item) and item.getId() == itemID:
			return item
	return null


func showMenu() -> void:
	for item in _items:
		showItem(item)


func showItem(item: EventItem) -> void:
	if not is_instance_valid(item):
		return
	item.visible = true
	item.showItem()


func getEventItem(itemID: int) -> EventItem:
	var eventIcon := getItem(EID.EVENT_ALL) as AllEventItem
	if eventIcon and not eventIcon.isShow():
		return eventIcon
	return eventIcon.getItem(itemID) if eventIcon else null


func setType(type: int) -> void:
	_type = type
	EventManager.getInstance().setMenuType(self, type)
