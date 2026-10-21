## AllEventMenu — ported from src/game/lobby/ui/EventMenu.js (AllEventMenu, layout Ccs.EventMenu)
## The drop-down under the lobby "events" icon: one EventItem per running event, in a column on a background that
## grows downwards. This node is the Cocos widget: zero size, origin = its Cocos position.
class_name AllEventMenu
extends BaseNode

var _items: Array = []
var _isShow := true
var __scaleX := 0.0
var __scaleY := 0.0
var _isAniming := false
var _hideTimer := 0

var _layoutBackground: Control
var _layoutIcon: Control
var _imgBackground: Control
var _imgPoint: Control
var _btnEvent: BaseButton
var _btnPoint: BaseButton


func _init() -> void:
	super()
	syncAllChild(Ccs.EventMenu)
	_layoutBackground = ui("_layoutBackground")
	_layoutIcon = ui("_layoutIcon")
	_imgBackground = ui("_imgBackground")
	_imgPoint = ui("_imgPoint")
	_btnEvent = ui("_btnEvent")
	_btnPoint = ui("_btnPoint")
	_imgBackground.mouse_filter = Control.MOUSE_FILTER_STOP
	_imgPoint.mouse_filter = Control.MOUSE_FILTER_STOP
	_imgBackground.gui_input.connect(func(e: InputEvent):
		if _isPress(e) and not _isShow:
			toggleShowHide())
	_imgPoint.gui_input.connect(func(e: InputEvent):
		if _isPress(e):
			toggleShowHide())


static func _isPress(e: InputEvent) -> bool:
	return e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed


func onTouchEndEvent(sender: Control) -> void:
	if sender == _btnEvent or sender == _btnPoint:
		toggleShowHide()


func toggleShowHide() -> void:
	if _isAniming:
		return
	_isShow = not _isShow
	_setMenuVisible(_isShow)


func _setMenuVisible(isVisible: bool) -> void:
	_isShow = isVisible
	_isAniming = true
	var node := _layoutBackground
	var t := node.create_tween()
	var f := _layoutIcon.create_tween()
	if isVisible:
		setItemsVisible(true)
		node.scale = Vector2(__scaleX, __scaleY)
		t.tween_property(node, "scale", Vector2(1.1, 1.1), 0.15)
		t.tween_property(node, "scale", Vector2.ONE, 0.1)
		_isAniming = false  # callFunc inside the spawn: runs at once
		_layoutIcon.modulate.a = 0
		f.tween_property(_layoutIcon, "modulate:a", 1.0, 0.25)
	else:
		t.tween_property(node, "scale", Vector2(1.1, 1.1), 0.1)
		t.tween_property(node, "scale", Vector2.ZERO, 0.15)
		t.tween_callback(func():
			setItemsVisible(false)
			_isAniming = false)
		_layoutIcon.modulate.a = 1
		f.tween_property(_layoutIcon, "modulate:a", 0.0, 0.25)


func addItem(item: EventItem) -> void:
	if not item or getItem(item.getId()):
		return
	if item.get_parent():
		item.get_parent().remove_child(item)
	item.name = "item"
	_layoutIcon.add_child(item)
	_items.append(item)


func layoutItems() -> void:
	var nIcon := _items.size()
	var nSlot := nIcon + 1
	var nRow := nSlot
	var slotSizeX := 105.0
	var slotSizeY := 90.0
	var h := slotSizeY * (nRow - 1)
	var marginY := 100.0
	_layoutBackground.size.y = h + marginY  # anchor (0.5, 1): grows downwards
	# startPoint = (_layoutIcon.x - 42, _layoutIcon.y - 15): _layoutIcon fills the background, anchor (1, 1)
	var w := _layoutBackground.size.x  # _layoutIcon fills it (its own size is not laid out before entering the tree)
	for i in range(1, nSlot):
		var icon: EventItem = _items[i - 1]
		var dx := floorf(float(i) / nRow) * slotSizeX
		var gy := 15.0 + (i % nRow) * slotSizeY  # Godot y from the top of _layoutIcon
		icon.position = Vector2(w - 42 - dx, gy) - icon.pivot_offset


func getTotalHeight() -> float:
	return _layoutBackground.size.y


func setItemsVisible(v: bool) -> void:
	for item in _items:
		if is_instance_valid(item):
			item.visible = v


func haveItem() -> bool:
	return _items.size() > 0


func removeItem(id: int) -> void:
	for item in _items.duplicate():
		if is_instance_valid(item) and item.getId() == id:
			item.queue_free()
			_items.erase(item)


func removeAllItems() -> void:
	_items = []
	for c in _layoutIcon.get_children():
		c.queue_free()


func loadEvents(events: Array, showAnim: bool) -> void:
	refreshEvents(events)
	if not showAnim:
		_hideTimer += 1
		var gen := _hideTimer
		var t := create_tween()  # scheduleOnce(_setMenuVisible(false), 2)
		t.tween_interval(2.0)
		t.tween_callback(func():
			if gen == _hideTimer:
				_setMenuVisible(false))


## Refresh danh sách event con nhưng giữ trạng thái collapse hiện tại.
func refreshEvents(events: Array) -> void:
	_items = []
	for c in _layoutIcon.get_children():
		_layoutIcon.remove_child(c)
		c.queue_free()
	for event in events:
		var item := EventItem.create(event["id"])
		if item.has_method("setEXP"):
			item.call("setEXP", event.get("time", 0) + TimeUtil.now())
		item.setTime(event.get("time", 0))
		item.setRedDotVisible(event["reddot"])
		if event["id"] == EventConstant.EVENT_ID.LUCKY_STAR and item.has_method("setActive"):
			item.setActive(event.get("active", false))
		item.scale = Vector2(0.9, 0.9)
		addItem(item)
	layoutItems()


func refreshEvent(id: int) -> void:
	var item := getItem(id)
	if item:
		var reddot := false
		var data := EventManager.getInstance().getEventDataById(id)
		if data:
			reddot = data.isAvailable() and data.hasReddot()
		elif id == EventConstant.EVENT_ID.STREAK:
			reddot = StreakManager.getInstance().hasRedDot()
		elif id == EventConstant.EVENT_ID.EVENT_01:
			var acc := AccumulatePayModule.getInstance()
			reddot = acc.haveAccumulate() and acc.haveReddot()
		# TODO: CARD_COLLECTION red dots
		item.setRedDotVisible(reddot)


func getItem(itemID: int) -> EventItem:
	for item in _items:
		if is_instance_valid(item) and item.getId() == itemID:
			return item
	return null


func isShow() -> bool:
	return _isShow
